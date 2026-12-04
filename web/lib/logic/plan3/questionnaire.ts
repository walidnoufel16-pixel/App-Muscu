/* Oxa Plan v3 — questionnaire (docs/oxa-plan-v3/plan.md §6) : 6 écrans + 1 facultatif pré-rempli.
   Les réponses (`ReponsesV3`, gardées dans `Etat.A.q3`) donnent le profil du moteur (ProfilPlan), les
   jours et la durée ; `creerProg` en tire le programme (`Etat.PROG`) avec son premier bloc.
   Les comptes existants partent de leurs réponses v2 (`depuisV2`). Rien ici ne touche à la v2. */
import { ACC, BLESN, SPORTS } from "@/lib/data/referentiels";
import { barreDeclaree, groupes, sportsChoisis } from "@/lib/logic/core";
import { exercicesFaits, type LigneHist } from "@/lib/logic/historique";
import type { Etat, Reponses } from "@/lib/logic/types";
import {
  AGE_MAX, AGE_MIN, DUREE_DEFAUT, DUREES_SEANCE, JOURS_DEFAUT, JOURS_MAX, JOURS_MIN, NIVEAU_QUESTIONNAIRE, type Niveau,
} from "./constantes";
import { construireBloc } from "./index";
import type { ProfilPlan, Prog } from "./types";

/** Réponses du questionnaire v3. Mêmes noms et mêmes codes que `Reponses` (v2) quand l'information est la
    même : les écrans de préférences de la v2 servent tels quels. */
export type ReponsesV3 = {
  /** 0 prendre du muscle, 1 force, 2 s'affiner, 3 forme. */
  objectif?: number;
  /** Jours d'entraînement (0 = lundi) et minutes par séance. */
  jours?: number[];
  duree?: number;
  /** Régularité des 6 derniers mois (0 pas du tout … 3 trois fois par semaine ou plus) et ancienneté
      (0 moins de 6 mois, 1 de 6 mois à 2 ans, 2 de 2 à 5 ans, 3 plus de 5 ans). */
  regularite?: number;
  anciennete?: number;
  /** Lieu : 0 salle complète, 1 home gym, 2 haltères, 3 poids du corps ; matériel en plus (index de ACC),
      sangles de suspension, barre de traction (absente = selon le lieu), machines absentes. */
  materiel?: number;
  acc?: number[];
  trx?: boolean;
  barre?: boolean;
  sansPostes?: string[];
  /** Zones à ménager (index de BLESN ; [] = rien à signaler). */
  blessure?: number[];
  /** Sports pratiqués (index de SPORTS, 0 exclu ; [] = aucun) et leur fréquence. */
  sport?: number[];
  sportFreq?: Record<number, number>;
  /** 0 homme, 1 femme, 2 non précisé ; âge en années. */
  sexe?: number;
  age?: number;
  /** Facultatif : groupes prioritaires (index de groupes(sexe), deux au plus), préférences de matériel,
      groupes écartés. */
  prio?: number[];
  prefs?: Record<string, number[]>;
  exclus?: string[];
  /** Écran où reprendre. */
  etape?: number;
};

/** Les écrans, dans l'ordre. Le dernier est facultatif. */
export const ECRANS_V3 = ["objectif", "dispo", "niveau", "materiel", "contraintes", "toi", "affiner"] as const;
export type EcranV3 = (typeof ECRANS_V3)[number];

export const niveauDe = (regularite: number, anciennete: number): Niveau =>
  NIVEAU_QUESTIONNAIRE[Math.max(0, Math.min(3, regularite))]?.[Math.max(0, Math.min(3, anciennete))] ?? "debutant";

const entier = (v: unknown, max: number) => (Number.isInteger(v) && (v as number) >= 0 && (v as number) <= max ? (v as number) : undefined);

/** Pré-remplissage depuis les réponses v2 (`Etat.A`) : socle → nombre de jours, durée 60 par défaut.
    Seules les réponses données sont reprises ; un nouveau compte part de la durée par défaut. */
export function depuisV2(A: Reponses): ReponsesV3 {
  const q: ReponsesV3 = { duree: DUREE_DEFAUT };
  const objectif = entier(A.objectif, 3), regularite = entier(A.regularite, 3), materiel = entier(A.materiel, 3), sexe = entier(A.sexe, 2);
  if (objectif !== undefined) q.objectif = objectif;
  if (regularite !== undefined) q.regularite = regularite;
  if (materiel !== undefined) { q.materiel = materiel; q.barre = barreDeclaree(A); }
  if (sexe !== undefined) q.sexe = sexe;
  const socle = entier(A.socle, 2);
  if (socle !== undefined) q.jours = [...JOURS_DEFAUT[2 + socle]];
  if (Array.isArray(A.acc)) q.acc = A.acc.filter((i) => ACC[i]);
  if (A.trx) q.trx = true;
  if (A.sansPostes?.length) q.sansPostes = [...A.sansPostes];
  if (Array.isArray(A.blessure)) q.blessure = A.blessure.filter((i) => BLESN[i] !== undefined);
  if (Array.isArray(A.sport)) {
    q.sport = sportsChoisis(A).filter((i) => SPORTS[i]);
    q.sportFreq = Object.fromEntries(q.sport.map((i) => [i, (A.sportFreq || {})[i] ?? 0]));
  }
  const age = A.profil?.["Âge"];
  if (typeof age === "number" && age >= AGE_MIN && age <= AGE_MAX) q.age = age;
  if (A.prio?.length) q.prio = A.prio.filter((i) => i < groupes(A).length);
  if (A.prefs) q.prefs = Object.fromEntries(Object.entries(A.prefs).map(([g, v]) => [g, [...v]]));
  if (A.exclus?.length) q.exclus = [...A.exclus];
  return q;
}

/* ---------- passage v2 → v3 (§8, lot 7) ---------- */

/** Un programme v2 est en cours (même règle que l'écran du programme v2) et aucun programme v3 n'existe. */
export const aPlanV2SansV3 = (E: Etat) => !E.PROG && (!!E.FINI || !!E.PLAN);

/** « Passer au nouvel Oxa Plan » : prépare le questionnaire v3, pré-rempli d'après les réponses v2 (ou repris
    là où il a été laissé). Ne touche ni à HIST (il sert au calibrage du premier bloc, `creerProg`), ni à
    PLAN, wk, FINI : le programme v2 reste intact tant que le questionnaire n'est pas terminé. */
export function passerEnV3(E: Etat): ReponsesV3 {
  if (!E.A.q3) E.A.q3 = { ...depuisV2(E.A), etape: 0 };
  return E.A.q3;
}

/** L'écran a-t-il ses réponses (pour activer « Continuer ») ? */
export function ecranRepondu(q: ReponsesV3, e: EcranV3): boolean {
  switch (e) {
    case "objectif": return q.objectif !== undefined;
    case "dispo": return !!q.jours && q.jours.length >= JOURS_MIN && q.jours.length <= JOURS_MAX
      && (DUREES_SEANCE as readonly number[]).includes(q.duree ?? 0);
    case "niveau": return q.regularite !== undefined && q.anciennete !== undefined;
    case "materiel": return q.materiel !== undefined;
    case "contraintes": return Array.isArray(q.blessure) && Array.isArray(q.sport) && q.sport.every((i) => (q.sportFreq || {})[i] !== undefined);
    case "toi": return q.sexe !== undefined && typeof q.age === "number" && q.age >= AGE_MIN && q.age <= AGE_MAX;
    case "affiner": return true;
  }
}

/** Le questionnaire est-il complet (tous les écrans obligatoires) ? */
export const complet = (q: ReponsesV3) => ECRANS_V3.every((e) => ecranRepondu(q, e));

/** Groupes prioritaires par leur nom (l'ordre des groupes dépend du sexe, comme en v2). */
export const prioNomsV3 = (q: ReponsesV3) => {
  const g = groupes({ sexe: q.sexe } as Reponses);
  return (q.prio || []).map((i) => g[i]).filter(Boolean);
};

/** Profil du moteur. À appeler sur un questionnaire complet. */
export function profilDe(q: ReponsesV3): ProfilPlan {
  const materiel = q.materiel ?? 0, sports = (q.sport || []).filter((i) => i > 0 && SPORTS[i]);
  const p: ProfilPlan = {
    objectif: q.objectif ?? 3,
    niveau: niveauDe(q.regularite ?? 0, q.anciennete ?? 0),
    materiel,
    acc: (q.acc || []).map((i) => ACC[i]?.[0]).filter(Boolean).concat(q.trx ? ["trx"] : []) as string[],
    barre: q.barre ?? materiel <= 1,
    blessures: (q.blessure || []).filter((i) => BLESN[i] !== undefined),
    exclus: [...(q.exclus || [])],
    prio: prioNomsV3(q).filter((g) => !(q.exclus || []).includes(g)),
  };
  if (q.sansPostes?.length) p.sansPostes = [...q.sansPostes];
  const prefs = Object.fromEntries(Object.entries(q.prefs || {}).filter(([, v]) => v.length).map(([g, v]) => [g, [...v].sort((a, b) => a - b)]));
  if (Object.keys(prefs).length) p.prefs = prefs;
  if (q.age !== undefined) p.age = q.age;
  if (sports.length) { p.sports = sports; p.sportFreq = Object.fromEntries(sports.map((i) => [i, q.sportFreq?.[i] ?? 0])); }
  if (q.sexe !== undefined) p.sexe = q.sexe;
  return p;
}

/** Crée le programme v3 (`Etat.PROG`) : profil figé, jours, durée et premier bloc (raison « depart »),
    qui préfère les exercices déjà faits (HIST) pour une base stable. */
export function creerProg(q: ReponsesV3, H: LigneHist[], maintenant: number): Prog {
  const profil = profilDe(q), jours = [...new Set(q.jours || [])].sort((a, b) => a - b), duree = q.duree ?? DUREE_DEFAUT;
  const bloc = construireBloc(profil, { n: 1, debut: maintenant, jours, duree, habitudes: exercicesFaits(H).map((x) => x.id) });
  return { v: 3, cree: maintenant, profil, jours, duree, blocs: [bloc] };
}

/** Correspondance v2 → v3 : chaque information envoyée à `generer` (questionnaire.ts, `payload`) a son
    équivalent dans le programme v3 (chemin dans `Prog`), ou la raison de sa disparition (§6).
    Vérifié par tests/plan3-questionnaire.test.ts. */
export const CORRESPONDANCE_V2: Record<string, { v3: string } | { retire: string }> = {
  objectif: { v3: "profil.objectif" },
  regularite: { v3: "profil.niveau" },
  socle: { v3: "jours" },
  axe: { retire: "plus de séance bonus : pour plus de volume, on ajoute un jour (§4.1)" },
  materiel: { v3: "profil.materiel" },
  sexe: { v3: "profil.sexe" },
  acc: { v3: "profil.acc" },
  blessure: { v3: "profil.blessures" },
  prefs: { v3: "profil.prefs" },
  profil: { v3: "profil.age" }, // taille et poids ne servent plus au plan (§6)
  sportFreq: { v3: "profil.sportFreq" },
  exclus: { v3: "profil.exclus" },
  sportNom: { v3: "profil.sports" },
  sportSeances: { v3: "profil.sportFreq" },
  actuelNom: { retire: "« Que fais-tu en ce moment ? » supprimé : le découpage suit les jours et la durée (§6)" },
  prioNoms: { v3: "profil.prio" },
  charges: { retire: "la première séance calibre les charges (chargeDepart, §6)" },
  langue: { retire: "réglage de l'app, pas une réponse : sert aux textes (lot 6)" },
  forcer: { retire: "commande technique (regénérer sans le cache), pas une réponse" },
};

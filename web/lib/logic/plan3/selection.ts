/* Oxa Plan v3 — créneaux d'une séance et choix de l'exercice de chaque créneau
   (docs/oxa-plan-v3/plan.md §4.2). Logique pure : le hasard passe par `rnd` (graine).
   Filtres stricts : matériel, préférences de matériel, blessures, groupes exclus.
   Score : rôle adapté, niveau, exercices déjà faits, variété dans le bloc, graine pour départager. */
import { EX } from "@/lib/data/exercices";
import { PAT2GRP } from "@/lib/data/referentiels";
import { exoFiltre, prefOk } from "@/lib/logic/core";
import { zonesDe } from "@/lib/logic/forme";
import { chargeLombaires } from "@/lib/logic/assistant";
import { roleDe as roleDeLent } from "@/lib/logic/roles";
import type { Reponses, RoleEx } from "@/lib/logic/types";
import { compteVolume, poidsMuscles, principaux, type Muscle } from "./muscles";
import type { ProfilPlan, TypeSeance } from "./types";

/* Rôle naturel d'un exercice, mis en cache (le moteur le demande des milliers de fois). */
const ROLES = new Map<string, RoleEx | undefined>();
const roleDe = (id: string) => { if (!ROLES.has(id)) ROLES.set(id, roleDeLent(id)); return ROLES.get(id); };

/** Un créneau : le muscle visé et le rôle de l'exercice (b principal, c complément, i isolation, g gainage). */
export type Creneau = { m: Muscle; r: RoleEx };
const C = (m: Muscle, r: RoleEx): Creneau => ({ m, r });

/** Gabarits par type de séance : principaux en tête, puis compléments, isolation, gainage en fin.
    Plusieurs variantes (A, B, C) quand le même type revient dans la semaine. */
export const GABARITS: Record<TypeSeance, Creneau[][]> = {
  full: [
    [C("quadri", "b"), C("pec", "b"), C("dorsal", "b"), C("ischio", "c"), C("deltLat", "i"), C("biceps", "i"), C("triceps", "i"), C("mollets", "i"), C("abdos", "g")],
    [C("ischio", "b"), C("dosEp", "b"), C("deltAnt", "b"), C("quadri", "c"), C("pec", "c"), C("deltPost", "i"), C("triceps", "i"), C("biceps", "i"), C("abdos", "g")],
    [C("quadri", "b"), C("pec", "b"), C("dorsal", "c"), C("fessiers", "c"), C("deltLat", "i"), C("deltPost", "i"), C("mollets", "i"), C("abdos", "g"), C("lombaires", "g")],
  ],
  haut: [
    [C("pec", "b"), C("dorsal", "b"), C("deltAnt", "b"), C("dosEp", "c"), C("deltLat", "i"), C("biceps", "i"), C("triceps", "i"), C("deltPost", "i")],
    [C("dosEp", "b"), C("deltAnt", "b"), C("pec", "c"), C("dorsal", "c"), C("deltLat", "i"), C("triceps", "i"), C("biceps", "i"), C("deltPost", "i")],
  ],
  bas: [
    [C("quadri", "b"), C("ischio", "b"), C("quadri", "c"), C("ischio", "i"), C("mollets", "i"), C("abdos", "g")],
    [C("ischio", "b"), C("quadri", "b"), C("fessiers", "c"), C("quadri", "i"), C("mollets", "i"), C("abdos", "g"), C("lombaires", "g")],
  ],
  push: [[C("pec", "b"), C("deltAnt", "b"), C("pec", "c"), C("deltLat", "i"), C("triceps", "i"), C("abdos", "g")]],
  pull: [[C("dorsal", "b"), C("dosEp", "c"), C("dorsal", "c"), C("deltPost", "i"), C("biceps", "i"), C("lombaires", "g")]],
  jambes: [[C("quadri", "b"), C("ischio", "b"), C("quadri", "c"), C("ischio", "i"), C("fessiers", "i"), C("mollets", "i"), C("abdos", "g")]],
};

/** Créneaux d'une séance d'après son type et sa lettre (A = 0, B = 1…). */
export const creneaux = (type: TypeSeance, k: number): Creneau[] => GABARITS[type][k % GABARITS[type].length];

/** Groupes du questionnaire (exclus, prioritaires) → muscles du moteur. */
export const MUSCLES_GROUPE: Record<string, Muscle[]> = {
  "Pectoraux": ["pec"], "Dos": ["dorsal", "dosEp"], "Épaules": ["deltAnt", "deltLat", "deltPost"],
  "Bras": ["biceps", "triceps"], "Quadriceps": ["quadri"], "Fessiers et ischio-jambiers": ["ischio", "fessiers"],
  "Abdominaux et lombaires": ["abdos", "lombaires"],
};
export const musclesDe = (groupes: string[]) => [...new Set(groupes.flatMap((g) => MUSCLES_GROUPE[g] || []))];

/* Jamais dans un plan : élévations frontales (le devant de l'épaule travaille sur tous les développés),
   machine à abducteurs (même liste que le générateur de séance). */
const JAMAIS = new Set(["elf", "elfp", "abd"]);
/* Exercices au poids du corps qu'un débutant ne sait souvent pas encore faire. */
const DURS_DEBUTANT = new Set(["tr", "trs", "dip", "dipt", "pv3", "pompe", "pompl", "roue", "nord", "mol1"]);

/** Matériel déclaré au format du filtre `exoFiltre` (core.ts). */
export function selDe(p: ProfilPlan): string[] {
  return [3, 2, 1, 0].filter((v) => v >= p.materiel).map((v) => "m" + v)
    .concat(p.acc, p.barre ? ["bt"] : [], (p.sansPostes || []).map((x) => "x:" + x));
}

/** Filtre strict d'un profil : exercice de musculation du programme, faisable avec le matériel,
    conforme aux préférences, sans zone à ménager, sans groupe exclu. */
export function filtreProfil(p: ProfilPlan): (id: string) => boolean {
  const sel = selDe(p), A = { prefs: p.prefs } as Reponses;
  const exclus = new Set(musclesDe(p.exclus)), groupesExclus = new Set(p.exclus);
  return (id) => {
    const x = EX[id];
    return !!x && !x.horsIA && !x.soin && x.ch !== "dist" && !JAMAIS.has(id) && compteVolume(id) && !!roleDe(id)
      && exoFiltre(id, sel) && prefOk(A, id) && zonesDe(id, p.blessures).length === 0
      && (id !== "pv3" || p.niveau === "confirme") // pompes en équilibre sur les mains : un exercice de confirmé
      && !groupesExclus.has(PAT2GRP[x.pat]) && !principaux(id).some((m) => exclus.has(m));
  };
}

/** Exercices disponibles pour un profil (ordre de la bibliothèque). */
export const pool = (p: ProfilPlan) => Object.keys(EX).filter(filtreProfil(p));

/** Un exercice du pool travaille-t-il ce muscle (principal ou secondaire) ? */
export const muscleFaisable = (ids: string[], m: Muscle) => ids.some((id) => (poidsMuscles(id)[m] ?? 0) > 0);

export type ContexteSelection = {
  profil: ProfilPlan;
  /** Pool filtré (pool()). */
  ids: string[];
  rnd: () => number;
  /** Exercices déjà faits par la personne (HIST). */
  habitudes?: Set<string>;
  /** Exercices à changer (principaux qui stagnent au bloc précédent). */
  eviter?: Set<string>;
  /** Bloc force : principal chargé à la barre de préférence. */
  force?: boolean;
};

/* Le rôle de l'exercice convient-il au créneau ? exact : 2 ; acceptable : 1 ; non : 0. */
function accord(r: RoleEx, id: string, m: Muscle): number {
  const x = roleDe(id);
  if (x === r) return 2;
  if ((r === "b" || r === "c") && (x === "b" || x === "c")) return 1;
  return principaux(id).includes(m) && r !== "g" && x !== "g" ? 0.5 : 0;
}

/** Score d'un exercice pour un créneau (plus haut = mieux), sans la graine. */
export function score(cr: Creneau, id: string, ctx: ContexteSelection, dansBloc: Set<string>): number {
  const x = EX[id], p = ctx.profil, debutant = p.niveau === "debutant";
  let s = accord(cr.r, id, cr.m) * 2;
  if (ctx.habitudes?.has(id)) s += 3;
  if (ctx.eviter?.has(id)) s -= 6;
  if (dansBloc.has(id)) s -= 3; // variété entre les séances A, B, C du bloc
  if (debutant) {
    if (DURS_DEBUTANT.has(id)) s -= 3;
    if (x.eq === 1 && chargeLombaires(id)) s -= 3;
    if (x.capDeb) s -= 1;
    if (x.ch === "lest") s -= 1;
  }
  if (cr.r === "b") {
    if (!x.cote) s += 2; // des deux côtés à la fois : plus lourd, deux fois plus court
    if (x.ch === "kg") s += 1;
    if (ctx.force && !debutant && x.eq === 1) s += 2;
  }
  return s;
}

/** Meilleur exercice pour un créneau, ou undefined s'il n'y en a aucun. `pris` : déjà dans la séance. */
export function choisir(cr: Creneau, ctx: ContexteSelection, pris: Set<string>, dansBloc: Set<string>): string | undefined {
  const libres = ctx.ids.filter((id) => !pris.has(id));
  let l = libres.filter((id) => principaux(id).includes(cr.m) && accord(cr.r, id, cr.m) >= 1);
  if (!l.length) l = libres.filter((id) => principaux(id).includes(cr.m) && accord(cr.r, id, cr.m) > 0);
  // en dernier recours : un exercice qui travaille le muscle en second (tractions supination pour les biceps)
  if (!l.length && cr.r !== "g") l = libres.filter((id) => poidsMuscles(id)[cr.m] && roleDe(id) !== "g");
  // débutant : pas d'exercice qu'il ne sait souvent pas encore faire, ni de charge lourde à la barre
  // sur le bas du dos, s'il y a autre chose
  if (ctx.profil.niveau === "debutant") {
    const facile = l.filter((id) => !DURS_DEBUTANT.has(id) && !(EX[id].eq === 1 && chargeLombaires(id)));
    if (facile.length) l = facile;
  }
  const seance = [...pris];
  let best: string | undefined, bs = -Infinity;
  for (const id of l) {
    let s = score(cr, id, ctx, dansBloc) + ctx.rnd() * 1.5;
    // un exercice qui vise surtout ce muscle plutôt qu'un mouvement qui en travaille plusieurs
    if (principaux(id).length === 1) s += 1.5;
    // pas deux mouvements qui chargent le bas du dos, ni deux fois les mêmes muscles principaux, dans une séance
    if (chargeLombaires(id) && seance.some(chargeLombaires)) s -= 5;
    if (seance.some((x) => principaux(x).filter((m) => principaux(id).includes(m)).length >= 2)) s -= 5;
    if (s > bs) { bs = s; best = id; }
  }
  return best;
}

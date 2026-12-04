/* Oxa Plan v3 — pondération exercice → muscles, pour compter le volume en séries effectives
   (docs/oxa-plan-v3/plan.md §3). Logique pure.
   Règle générale tirée des schémas moteurs (pat, pat2) : le schéma principal donne le muscle
   principal (poids 1), le second schéma et les muscles qui accompagnent toujours le mouvement
   donnent les secondaires (poids 0,5). Les cas que la règle classe mal sont corrigés à la main
   dans CORRECTIONS (comme POLY_OUI dans roles.ts). */
import { EX } from "@/lib/data/exercices";
import { POIDS_PRINCIPAL, POIDS_SECONDAIRE, RIR_EFFECTIF_MAX } from "./constantes";

/** Muscles suivis par le moteur : par muscle, pas par grand groupe. Les trois derniers sont
    des compléments (comptés, sans cible propre au départ). */
export const MUSCLES = [
  "pec", "dorsal", "dosEp", "deltAnt", "deltLat", "deltPost", "biceps", "triceps",
  "quadri", "ischio", "fessiers", "mollets", "abdos", "lombaires",
  "adducteurs", "avantBras", "trapezes",
] as const;
export type Muscle = (typeof MUSCLES)[number];

/** Noms affichés. */
export const NOM_MUSCLE: Record<Muscle, string> = {
  pec: "Pectoraux", dorsal: "Dos (largeur)", dosEp: "Dos (épaisseur)",
  deltAnt: "Deltoïdes antérieurs", deltLat: "Deltoïdes latéraux", deltPost: "Deltoïdes postérieurs",
  biceps: "Biceps", triceps: "Triceps", quadri: "Quadriceps", ischio: "Ischio-jambiers",
  fessiers: "Fessiers", mollets: "Mollets", abdos: "Abdominaux", lombaires: "Lombaires",
  adducteurs: "Adducteurs", avantBras: "Avant-bras", trapezes: "Trapèzes supérieurs",
};

/** Petits muscles : le travail indirect compte, l'isolation complète (§3.5). */
export const PETITS_MUSCLES: ReadonlySet<Muscle> = new Set<Muscle>(["deltLat", "deltPost", "biceps", "triceps", "mollets"]);

/** Muscles en complément : comptés mais sans cible hebdomadaire propre au départ. */
export const MUSCLES_COMPLEMENT: ReadonlySet<Muscle> = new Set<Muscle>(["adducteurs", "avantBras", "trapezes"]);

/** Grand groupe de l'app (clés de MUSC dans referentiels.ts) : pour les groupes exclus et prioritaires. */
export const GROUPE: Record<Muscle, string> = {
  pec: "pec", dorsal: "dos", dosEp: "dos", deltAnt: "epa", deltLat: "epa", deltPost: "epa",
  biceps: "bic", triceps: "tri", quadri: "qua", ischio: "isc", fessiers: "isc", mollets: "mol",
  abdos: "abd", lombaires: "lom", adducteurs: "add", avantBras: "avb", trapezes: "tra",
};

export type Poids = Partial<Record<Muscle, number>>;

/* Schémas qui ne comptent pas dans le volume : cardio, mobilité, soin. */
const PATS_HORS_VOLUME = new Set(["ca", "mo", "soin"]);
/* Rotations de la coiffe : utiles, mais elles ne font pas grossir un deltoïde. */
const HORS_VOLUME = new Set(["rot", "rotp", "elrot", "cuban"]);

/* Schéma principal → muscle principal (fh se tranche avec la description, voir plus bas). */
const PRINCIPAL: Record<string, Muscle> = {
  ph: "pec", pv: "deltAnt", tv: "dorsal", th: "dosEp", tra: "trapezes", lo: "lombaires",
  ep: "deltLat", re: "deltPost", fc: "biceps", ec: "triceps", avb: "avantBras", eg: "quadri",
  fh: "ischio", add: "adducteurs", mol: "mollets", ae: "abdos", ft: "abdos",
};

/* Second schéma → muscle secondaire. */
const SECOND: Record<string, Muscle> = {
  ph: "pec", pv: "deltAnt", tv: "dorsal", th: "dosEp", tra: "trapezes", lo: "lombaires",
  ep: "deltLat", re: "deltPost", fc: "biceps", ec: "triceps", avb: "avantBras", eg: "quadri",
  fh: "fessiers", add: "adducteurs", mol: "mollets", ae: "abdos", ft: "abdos",
};

/* Corrections à la main : poids complets, remplacent la règle générale. */
const P = POIDS_PRINCIPAL, S = POIDS_SECONDAIRE;
const CORRECTIONS: Record<string, Poids> = {
  // soulevés de terre : chaîne postérieure entière
  sdt: { fessiers: P, ischio: P, lombaires: S, quadri: S, trapezes: S, avantBras: S },
  sdts: { fessiers: P, adducteurs: S, ischio: S, quadri: S, lombaires: S },
  trap: { fessiers: P, quadri: P, ischio: S, lombaires: S, trapezes: S },
  rkp: { lombaires: P, fessiers: S, ischio: S, trapezes: S },
  revhyp: { fessiers: P, lombaires: S, ischio: S },
  // good morning : les fessiers travaillent aussi (absents de la description)
  gm: { ischio: P, fessiers: S, lombaires: S }, elgm: { ischio: P, fessiers: S, lombaires: S },
  // hip thrust : le second schéma (eg) n'en fait pas un exercice de quadriceps
  ht: { fessiers: P, ischio: S },
  // monster walk : moyen fessier, pas les adducteurs
  elmw: { fessiers: P },
  // rowing menton : les deltoïdes latéraux d'abord
  tir: { deltLat: P, trapezes: S }, tirp: { deltLat: P, trapezes: S },
  tirh: { deltLat: P, trapezes: S }, elrm: { deltLat: P, trapezes: S },
  // élévations frontales : faisceau antérieur
  elf: { deltAnt: P }, elfp: { deltAnt: P },
  // tractions scapulaires : omoplates (haut du dos)
  scappu: { dosEp: P, dorsal: S },
  // curl en pronation : avant-bras d'abord
  curlinv: { avantBras: P, biceps: S },
  // marche du fermier
  ferm: { avantBras: P, trapezes: S, abdos: S },
  // mouvements complets avec les jambes
  pp: { deltAnt: P, triceps: S, deltLat: S, quadri: S },
  kbthr: { quadri: P, deltAnt: P, fessiers: S, triceps: S },
  kbtgu: { abdos: P, deltAnt: S, fessiers: S },
  // squats avec adducteurs : fessiers aussi
  sumo: { adducteurs: P, quadri: S, fessiers: S },
  sqlat: { adducteurs: P, quadri: S, fessiers: S },
  sql: { quadri: P, fessiers: S, adducteurs: S },
  // gainage ventral : les lombaires tiennent aussi
  gai: { abdos: P, lombaires: S },
};

/** L'exercice compte-t-il dans le volume de musculation ? (non : cardio, mobilité, soin, coiffe) */
export function compteVolume(id: string): boolean {
  const x = EX[id];
  return !!x && !PATS_HORS_VOLUME.has(x.pat) && !HORS_VOLUME.has(id);
}

/* Règle générale à partir des schémas. */
function regle(id: string): Poids {
  const x = EX[id];
  const m = x.m.toLowerCase();
  let principal = PRINCIPAL[x.pat];
  const p: Poids = {};
  const sec = (k: Muscle) => { if (k !== principal && !p[k]) p[k] = S; };
  // hanche : ischio-jambiers ou fessiers selon le premier muscle cité ; l'autre en secondaire s'il est cité
  if (x.pat === "fh") {
    principal = /^ischio/.test(m) ? "ischio" : "fessiers";
    p[principal] = P;
    const autre: Muscle = principal === "ischio" ? "fessiers" : "ischio";
    if (m.includes(autre === "ischio" ? "ischio" : "fessier")) sec(autre);
  } else p[principal] = P;
  if (x.pat2 && x.pat2 !== x.pat && SECOND[x.pat2]) {
    // arrière d'épaule + trapèzes : le milieu du dos ; extension de hanche après des lombaires : ischios aussi
    sec(x.pat2 === "tra" && x.pat === "re" ? "dosEp" : SECOND[x.pat2]);
    if (x.pat2 === "fh" && x.pat === "lo") sec("ischio");
  }
  const poly = !!x.pat2 && !PATS_HORS_VOLUME.has(x.pat2);
  // muscles qui accompagnent toujours le mouvement polyarticulaire
  if (x.pat === "ph" && poly) { sec("deltAnt"); sec("triceps"); }
  if (x.pat === "pv" && poly) { sec("deltLat"); sec("triceps"); }
  if (x.pat === "ec" && x.pat2 === "ph") sec("deltAnt");
  if (x.pat === "tv" && x.pat2 === "fc") sec("dosEp");
  if (x.pat === "th") { sec("dorsal"); sec("deltPost"); sec("biceps"); }
  return p;
}

const CACHE = new Map<string, Poids>();

/** Poids d'un exercice par muscle : 1 pour les principaux, 0,5 pour les secondaires.
    Vide si l'exercice ne compte pas dans le volume ou n'existe pas. */
export function poidsMuscles(id: string): Poids {
  const c = CACHE.get(id);
  if (c) return c;
  const p = !compteVolume(id) ? {} : CORRECTIONS[id] ?? regle(id);
  CACHE.set(id, p);
  return p;
}

/** Muscles principaux d'un exercice (poids 1). */
const CACHE_PRINCIPAUX = new Map<string, Muscle[]>();
export function principaux(id: string): Muscle[] {
  let r = CACHE_PRINCIPAUX.get(id);
  if (!r) CACHE_PRINCIPAUX.set(id, (r = MUSCLES.filter((k) => poidsMuscles(id)[k] === POIDS_PRINCIPAL)));
  return r;
}

/** Une série de travail compte-t-elle comme effective ? (RIR inconnu : oui, c'est une série de travail.) */
export const estEffective = (rir?: number) => rir === undefined || rir <= RIR_EFFECTIF_MAX;

export type LigneVolume = { id: string; series: number; rir?: number };

/** Séries effectives pondérées par muscle pour une liste d'exercices (une séance, une semaine). */
export function seriesEffectives(lignes: LigneVolume[]): Partial<Record<Muscle, number>> {
  const r: Partial<Record<Muscle, number>> = {};
  for (const l of lignes) {
    if (!estEffective(l.rir) || l.series <= 0) continue;
    const p = poidsMuscles(l.id);
    for (const k in p) r[k as Muscle] = (r[k as Muscle] ?? 0) + p[k as Muscle]! * l.series;
  }
  return r;
}

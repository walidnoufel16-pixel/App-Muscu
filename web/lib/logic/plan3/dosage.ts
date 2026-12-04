/* Oxa Plan v3 — cibles de volume et dosage (séries, répétitions, repos, RIR) selon le bloc,
   la semaine et l'objectif (docs/oxa-plan-v3/plan.md §3, §4.4 et §5). Logique pure. */
import { EX } from "@/lib/data/exercices";
import { SPORTS } from "@/lib/data/referentiels";
import {
  AGE_SENIOR, ALLEGEMENT, AVEC_ALLEGEMENT, BONUS_PRIORITAIRE, CIBLES_HEBDO, PART_MAINTIEN, PART_TRONC,
  PLAFOND_SEANCE, REDUCTION_SENIOR, REPOS, REPS_FONDATION, REPS_FORCE, REPS_GAINAGE, REPS_OBJ, RETRAIT_SPORT,
  RIR_SEMAINE, SERIES_DEPART, SERIES_MAX, TENUE, type RoleTemps, type TypeBloc,
} from "./constantes";
import { MUSCLES, MUSCLES_COMPLEMENT, type Muscle } from "./muscles";
import { musclesDe } from "./selection";
import type { LigneSquelette, ProfilPlan } from "./types";

/* ---------------- cibles hebdomadaires ---------------- */

const TRONC: ReadonlySet<Muscle> = new Set<Muscle>(["abdos", "lombaires"]);
/* Traits des sports (SPORTS) → muscles qu'ils sollicitent déjà. */
const TRAITS: Record<"jambes" | "epaules" | "tirage", Muscle[]> = {
  jambes: ["quadri", "ischio", "fessiers", "mollets"],
  epaules: ["deltAnt", "deltLat", "deltPost"],
  tirage: ["dorsal", "dosEp", "biceps"],
};

/** Niveau qui règle le volume : un bloc fondation compte comme débutant. */
const niveauVolume = (p: ProfilPlan, type: TypeBloc) => (type === "fondation" ? "debutant" : p.niveau);

/** Plafond hebdomadaire de séries effectives par muscle. */
export const plafondHebdo = (p: ProfilPlan, type: TypeBloc) => CIBLES_HEBDO[niveauVolume(p, type)].plafond;

/** Plafond de séries effectives par muscle et par séance. */
export const plafondSeance = (p: ProfilPlan, type: TypeBloc) =>
  niveauVolume(p, type) === "debutant" ? PLAFOND_SEANCE.debutant : PLAFOND_SEANCE.autre;

/** Évolution des cibles d'un bloc à l'autre (§3.7) : séries ajoutées aux muscles prioritaires (cumul),
    séries ajoutées (ou retirées, si négatif) à tous les muscles suivis. */
export type AjustCibles = { prio?: number; tous?: number };

/** Séries effectives par semaine visées pour chaque muscle : [minimum, maximum]. */
export function ciblesDe(p: ProfilPlan, type: TypeBloc, ajust: AjustCibles = {}): Record<Muscle, [number, number]> {
  const niv = niveauVolume(p, type), { depart, plafond } = CIBLES_HEBDO[niv];
  const exclus = new Set(musclesDe(p.exclus)), prio = new Set(musclesDe(p.prio));
  const retrait: Partial<Record<Muscle, number>> = {};
  for (const i of p.sports || []) {
    const s = SPORTS[i] as unknown as Record<string, number> | undefined;
    if (!s) continue;
    for (const [t, ms] of Object.entries(TRAITS)) for (const m of ms) retrait[m] = Math.max(retrait[m] ?? 0, (s[t] || 0) * RETRAIT_SPORT);
  }
  const senior = (p.age ?? 0) > AGE_SENIOR ? REDUCTION_SENIOR[niv === "debutant" ? 1 : 0] : 0;
  const r = {} as Record<Muscle, [number, number]>;
  for (const m of MUSCLES) {
    if (MUSCLES_COMPLEMENT.has(m) || exclus.has(m)) { r[m] = [0, 0]; continue; }
    let [a, b] = depart;
    if (TRONC.has(m)) { a *= PART_TRONC; b *= PART_TRONC; }
    // prioritaire : +2 à +4 ; encore +2 quand des groupes sont exclus (volume redistribué)
    if (prio.has(m)) { const k = exclus.size ? 2 : 0; a += BONUS_PRIORITAIRE[0] + k; b += BONUS_PRIORITAIRE[1] + k; }
    a -= retrait[m] ?? 0; b -= retrait[m] ?? 0;
    a *= 1 - senior; b *= 1 - senior;
    if (type === "maintien") { a *= PART_MAINTIEN; b *= PART_MAINTIEN; }
    if (type === "allegement") { a *= 1 - ALLEGEMENT.retire; b *= 1 - ALLEGEMENT.retire; }
    const d = (prio.has(m) ? ajust.prio ?? 0 : 0) + (ajust.tous ?? 0);
    a += d; b += d;
    b = Math.min(plafond, Math.round(b));
    a = Math.max(0, Math.min(b, Math.round(a)));
    r[m] = [a, Math.max(a, b)];
  }
  return r;
}

/* ---------------- séries par exercice ---------------- */

export const seriesDepart = (role: RoleTemps) => SERIES_DEPART[role];
export const seriesMax = (role: RoleTemps, p: ProfilPlan, type: TypeBloc) =>
  SERIES_MAX[niveauVolume(p, type) === "debutant" ? "debutant" : "autre"][role];

/* ---------------- dosage d'une semaine ---------------- */

/** La semaine (1, 2…) est-elle une semaine d'allègement ? */
export const estAllegement = (type: TypeBloc, semaines: number, semaine: number) =>
  type === "allegement" || (AVEC_ALLEGEMENT.has(type) && semaine >= semaines);

/** RIR visé d'une semaine. */
export function rirDe(type: TypeBloc, semaines: number, semaine: number): number {
  if (estAllegement(type, semaines, semaine)) return ALLEGEMENT.rir;
  const l = RIR_SEMAINE[type as Exclude<TypeBloc, "allegement">];
  return l[Math.min(Math.max(semaine, 1), l.length) - 1];
}

/** Répétitions visées (fourchette de la double progression) ; secondes pour un exercice tenu. */
export function repsDe(id: string, role: RoleTemps, objectif: number, type: TypeBloc, semaine: number): [number, number] {
  if (EX[id]?.ch === "temps") return TENUE;
  if (role === "gainage") return REPS_GAINAGE;
  const obj = REPS_OBJ[objectif] ?? REPS_OBJ[3];
  if (role === "lourd") return REPS_FORCE[Math.min(Math.max(semaine, 1), REPS_FORCE.length) - 1];
  if (role === "principal") return type === "fondation" ? REPS_FONDATION : obj[0];
  return obj[1];
}

export type Dose = {
  series: number;
  reps: [number, number];
  /** Répétitions gardées en réserve. */
  rir: number;
  /** Repos après chaque série, en secondes. */
  repos: number;
  /** Exercice tenu : `reps` est une durée en secondes. */
  tenu: boolean;
};

/** Dosage d'un exercice pour une semaine du bloc. `series` : séries prévues cette semaine (avant allègement). */
export function dose(l: LigneSquelette, p: ProfilPlan, type: TypeBloc, semaines: number, semaine: number, series = l.series): Dose {
  const alleg = estAllegement(type, semaines, semaine);
  return {
    series: alleg ? Math.max(1, Math.round(series * (1 - ALLEGEMENT.retire))) : series,
    reps: repsDe(l.id, l.role, p.objectif, type, semaine),
    rir: rirDe(type, semaines, semaine),
    repos: REPOS[l.role],
    tenu: EX[l.id]?.ch === "temps",
  };
}

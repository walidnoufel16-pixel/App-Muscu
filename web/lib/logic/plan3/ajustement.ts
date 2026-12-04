/* Oxa Plan v3 — signaux calculés depuis l'historique (HIST) → décisions (docs/oxa-plan-v3/plan.md §5).
   Stagnation, fatigue, assiduité, pause. Logique pure : le temps vient de l'appelant (`maintenant`).
   Les décisions sont des propositions : l'app les montre, la personne choisit. */
import { courbe, dateDe, e1rm, jourDe, type LigneHist, type PointEx } from "@/lib/logic/historique";
import {
  ASSIDUITE_MIN, ASSIDUITE_SEMAINES, DUREES_SEANCE, FATIGUE_BAISSE, FATIGUE_SEANCES, JOURS_MIN, PAUSE_JOURS,
  SEANCES_DURES, SEANCES_REFERENCE, STAGNATION_SEANCES,
} from "./constantes";

/** Performance d'une séance sur un exercice : 1RM estimé ; au lest, 1RM du lest ; au poids du corps, les répétitions. */
export const perf = (pt: PointEx) => (pt.rm > 0 ? pt.rm : pt.max > 0 ? e1rm(pt.max, pt.reps) : pt.reps);

/** Performances d'un exercice, une par jour, dans l'ordre. */
export const perfs = (H: LigneHist[], id: string) => courbe(trie(H), id).map(perf);

/* HIST dans l'ordre des jours (il l'est déjà en principe). */
const trie = (H: LigneHist[]) => [...H].sort((a, b) => (a.d < b.d ? -1 : a.d > b.d ? 1 : (a.ts ?? 0) - (b.ts ?? 0)));

/* Les `n` dernières valeurs et la meilleure des SEANCES_REFERENCE d'avant (undefined s'il n'y a pas assez de séances). */
function fenetre(v: number[], n: number): { recent: number[]; ref: number } | undefined {
  if (v.length < n + 1) return undefined;
  return { recent: v.slice(-n), ref: Math.max(...v.slice(-n - SEANCES_REFERENCE, -n)) };
}

/** Stagnation : aucune des STAGNATION_SEANCES dernières séances ne dépasse les séances d'avant. */
export function stagne(H: LigneHist[], id: string): boolean {
  const f = fenetre(perfs(H, id), STAGNATION_SEANCES);
  return !!f && f.ref > 0 && Math.max(...f.recent) <= f.ref;
}

/** Baisse : les FATIGUE_SEANCES dernières séances sont toutes plus de FATIGUE_BAISSE sous les séances d'avant. */
export function enBaisse(H: LigneHist[], id: string): boolean {
  const f = fenetre(perfs(H, id), FATIGUE_SEANCES);
  return !!f && f.ref > 0 && f.recent.every((x) => x < f.ref * (1 - FATIGUE_BAISSE));
}

/** Séance notée « dur » : la moitié au moins des exercices notés l'ont été « trop dur » (ressenti 2). */
export function seanceDure(l: LigneHist): boolean {
  const notes = (l.det || []).map((x) => x.f).filter((f): f is number => f !== undefined && f !== null);
  return notes.length > 0 && notes.filter((f) => f === 2).length * 2 >= notes.length;
}

/** Les SEANCES_DURES dernières séances notées « dur » d'affilée. */
export function seancesDures(H: LigneHist[]): boolean {
  const l = trie(H).slice(-SEANCES_DURES);
  return l.length === SEANCES_DURES && l.every(seanceDure);
}

/* ---------------- dates ---------------- */

/** Jours entre deux jours AAAA-MM-JJ (b − a). */
export const ecartJours = (a: string, b: string) => Math.round((dateDe(b).getTime() - dateDe(a).getTime()) / 864e5);
/** Jour de la semaine d'un jour AAAA-MM-JJ, 0 = lundi. */
export const jourSemaine = (d: string) => (dateDe(d).getDay() + 6) % 7;

/** Jours prévus (jours d'entraînement) entre deux jours compris. */
export function joursPrevus(jours: number[], de: string, a: string): string[] {
  const r: string[] = [], J = new Set(jours), d = dateDe(de), fin = dateDe(a).getTime();
  for (let k = 0; k < 400 && d.getTime() <= fin; k++, d.setDate(d.getDate() + 1)) {
    const j = jourDe(d.getTime());
    if (J.has(jourSemaine(j))) r.push(j);
  }
  return r;
}

/** Jours avec au moins une séance de musculation entre deux jours compris. */
export const joursFaits = (H: LigneHist[], de: string, a: string) => new Set(H.filter((l) => l.d >= de && l.d <= a).map((l) => l.d));

/** Assiduité sur les ASSIDUITE_SEMAINES dernières semaines (jusqu'à hier : la séance du jour peut encore venir),
    sans remonter avant `depuis` (début du programme). `part` vaut null tant que la fenêtre n'est pas complète. */
export function assiduite(H: LigneHist[], jours: number[], depuis: number, maintenant: number) {
  const auj = jourDe(maintenant), hier = jourDe(dateDe(auj).getTime() - 864e5 / 2);
  const debut = jourDe(dateDe(auj).getTime() - ASSIDUITE_SEMAINES * 7 * 864e5 + 864e5 / 2);
  const de = debut < jourDe(depuis) ? jourDe(depuis) : debut;
  const prevues = de <= hier ? joursPrevus(jours, de, hier).length : 0;
  const faites = joursFaits(H, de, hier).size;
  const complete = de === debut && prevues > 0;
  return { faites, prevues, part: complete ? Math.min(1, faites / prevues) : null };
}

/** Jours depuis la dernière séance (null sans séance). */
export function joursSansSeance(H: LigneHist[], maintenant: number): number | null {
  if (!H.length) return null;
  const der = H.reduce((m, l) => (l.d > m ? l.d : m), H[0].d);
  return ecartJours(der, jourDe(maintenant));
}

/* ---------------- signaux et décisions ---------------- */

export type Signaux = {
  /** Principaux qui stagnent. */
  stagnants: string[];
  /** Principaux en baisse de performance. */
  enBaisse: string[];
  /** Deux séances « dur » d'affilée. */
  dures: boolean;
  /** Fatigue : la moitié au moins des principaux suivis en baisse, ou des séances « dur » d'affilée. */
  fatigue: boolean;
  assiduite: { faites: number; prevues: number; part: number | null };
  /** Jours depuis la dernière séance (null sans séance). */
  sansSeance: number | null;
  /** Plus de PAUSE_JOURS jours sans séance (et le programme a commencé avant). */
  pause: boolean;
};

export type EntreeSignaux = {
  H: LigneHist[];
  /** Exercices principaux du bloc en cours. */
  principaux: string[];
  /** Jours d'entraînement (0 = lundi). */
  jours: number[];
  /** Début du programme (horodatage). */
  depuis: number;
  maintenant: number;
};

export function signaux(e: EntreeSignaux): Signaux {
  const stagnants = e.principaux.filter((id) => stagne(e.H, id));
  const suivis = e.principaux.filter((id) => perfs(e.H, id).length > FATIGUE_SEANCES);
  const baisse = suivis.filter((id) => enBaisse(e.H, id));
  const dures = seancesDures(e.H);
  const sansSeance = joursSansSeance(e.H, e.maintenant);
  const pause = ecartJours(jourDe(e.depuis), jourDe(e.maintenant)) > PAUSE_JOURS && (sansSeance === null || sansSeance > PAUSE_JOURS);
  return {
    stagnants, enBaisse: baisse, dures,
    fatigue: dures || (baisse.length > 0 && baisse.length * 2 >= suivis.length),
    assiduite: assiduite(e.H, e.jours, e.depuis, e.maintenant),
    sansSeance, pause,
  };
}

export type Decision =
  /** Semaine de reprise allégée (appliquée d'office à la séance du jour). */
  | { k: "reprise" }
  /** Allègement anticipé : proposé, pas imposé. */
  | { k: "allegement" }
  /** Moins de jours ou des séances plus courtes : proposé (l'un ou l'autre, si possible). */
  | { k: "assiduite"; jours?: number; duree?: number }
  /** Principaux à changer au bloc suivant. */
  | { k: "changer"; ids: string[] };

/** Décisions à proposer d'après les signaux, la plus urgente d'abord. */
export function decisions(s: Signaux, prog: { jours: number[]; duree: number }): Decision[] {
  const r: Decision[] = [];
  if (s.pause) r.push({ k: "reprise" });
  else if (s.fatigue) r.push({ k: "allegement" });
  if (!s.pause && s.assiduite.part !== null && s.assiduite.part < ASSIDUITE_MIN) {
    const n = prog.jours.length, plusCourte = [...DUREES_SEANCE].reverse().find((d) => d < prog.duree);
    const d: Decision = { k: "assiduite" };
    if (n > JOURS_MIN) d.jours = n - 1;
    if (plusCourte) d.duree = plusCourte;
    if (d.jours || d.duree) r.push(d);
  }
  if (s.stagnants.length) r.push({ k: "changer", ids: s.stagnants });
  return r;
}

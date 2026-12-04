/* Oxa Plan v3 — découpage de la semaine selon les jours, la durée et le niveau
   (docs/oxa-plan-v3/plan.md §4.1). Logique pure.
   Les types de séance sont ensuite posés sur les jours réels pour éviter le même muscle
   principal deux jours de suite. */
import type { Niveau } from "./constantes";
import type { Muscle } from "./muscles";
import type { TypeSeance } from "./types";

/** Muscles principaux travaillés par chaque type de séance (pour l'espacement). */
export const MUSCLES_SEANCE: Record<TypeSeance, Muscle[]> = {
  full: ["pec", "dorsal", "dosEp", "deltAnt", "deltLat", "deltPost", "biceps", "triceps", "quadri", "ischio", "fessiers", "mollets"],
  haut: ["pec", "dorsal", "dosEp", "deltAnt", "deltLat", "deltPost", "biceps", "triceps"],
  bas: ["quadri", "ischio", "fessiers", "mollets"],
  push: ["pec", "deltAnt", "deltLat", "triceps"],
  pull: ["dorsal", "dosEp", "deltPost", "biceps"],
  jambes: ["quadri", "ischio", "fessiers", "mollets"],
};

/** Types de séance de la semaine, dans l'ordre conseillé, avant de les poser sur les jours.
    Jambes exclues (quadriceps, ischios et fessiers sans cible) : que du haut du corps, en séances complètes
    jusqu'à trois jours, en poussée / tirage alternés au-delà (pas deux jours de suite sur les mêmes muscles). */
export function typesSemaine(nbJours: number, duree: number, niveau: Niveau, sansJambes = false): TypeSeance[] {
  const n = Math.max(1, Math.min(7, nbJours));
  if (sansJambes) return Array.from({ length: n }, (_, i): TypeSeance => (n <= 3 ? "haut" : i % 2 ? "pull" : "push"));
  const debutant = niveau === "debutant";
  switch (n) {
    case 1: return ["full"];
    case 2: return ["full", "full"];
    case 3: return duree <= 60 ? ["full", "full", "full"] : ["haut", "bas", "full"];
    case 4: return ["haut", "bas", "haut", "bas"];
    // débutant : pas de push/pull/jambes (trop peu de fréquence par muscle pour apprendre les gestes)
    case 5: return debutant ? ["haut", "bas", "full", "haut", "bas"] : ["haut", "bas", "push", "pull", "jambes"];
    case 6: return debutant ? ["haut", "bas", "haut", "bas", "haut", "bas"] : ["push", "pull", "jambes", "push", "pull", "jambes"];
    default: return ["push", "pull", "jambes", "push", "pull", "jambes", "full"];
  }
}

/* Muscles principaux communs à deux types de séance. */
const commun = (a: TypeSeance, b: TypeSeance) => MUSCLES_SEANCE[a].filter((m) => MUSCLES_SEANCE[b].includes(m)).length;

/* Toutes les permutations, dans un ordre fixe (la première trouvée gagne à égalité). */
function permutations<T>(l: T[]): T[][] {
  if (l.length <= 1) return [l.slice()];
  const r: T[][] = [];
  const vus = new Set<string>();
  l.forEach((x, i) => {
    const cle = JSON.stringify(x);
    if (vus.has(cle)) return; // types répétés : une seule fois chaque ordre
    vus.add(cle);
    for (const p of permutations([...l.slice(0, i), ...l.slice(i + 1)])) r.push([x, ...p]);
  });
  return r;
}

/** Coût d'un placement : muscles principaux en commun entre deux jours qui se suivent
    (dimanche → lundi compris). */
export function chevauchement(jours: number[], types: TypeSeance[]): number {
  let c = 0;
  for (let i = 0; i < jours.length; i++) {
    const j = (i + 1) % jours.length;
    if (j === i) break;
    const ecart = (jours[j] - jours[i] + 7) % 7;
    if (ecart === 1) c += commun(types[i], types[j]);
  }
  return c;
}

export type JourSeance = { jour: number; type: TypeSeance; lettre: string };

/** Découpage de la semaine posé sur les jours choisis (0 = lundi), lettres A, B, C par type. */
export function decoupage(jours: number[], duree: number, niveau: Niveau, sansJambes = false): JourSeance[] {
  const J = [...new Set(jours)].filter((j) => j >= 0 && j <= 6).sort((a, b) => a - b);
  if (!J.length) return [];
  const types = typesSemaine(J.length, duree, niveau, sansJambes);
  let meilleur = types, cout = chevauchement(J, types);
  if (cout > 0)
    for (const p of permutations(types)) {
      const c = chevauchement(J, p);
      if (c < cout) { meilleur = p; cout = c; if (!c) break; }
    }
  const vus: Record<string, number> = {};
  return J.map((jour, i) => {
    const type = meilleur[i];
    const k = (vus[type] = (vus[type] ?? -1) + 1);
    return { jour, type, lettre: String.fromCharCode(65 + k) };
  });
}

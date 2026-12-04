/* Oxa Plan v3 — coût en temps d'une série, d'un exercice, d'une séance, des supersets
   (docs/oxa-plan-v3/plan.md §4.3). Logique pure, en secondes.
   Coût d'une série = exécution + repos ; chaque exercice ajoute un changement (installation) ;
   la séance ajoute l'échauffement du premier exercice principal. */
import { EX } from "@/lib/data/exercices";
import { roleDe } from "@/lib/logic/roles";
import { CHANGEMENT, ECHAUFFEMENT, EXECUTION, REPOS, TOLERANCE_DUREE, type RoleTemps } from "./constantes";
import { principaux } from "./muscles";

/** Rôle pour le temps d'après le rôle naturel de l'exercice (roles.ts). `lourd` : principal d'un bloc force. */
export function roleTemps(id: string, lourd = false): RoleTemps {
  const r = roleDe(id);
  if (r === "b") return lourd ? "lourd" : "principal";
  if (r === "c") return "complement";
  if (r === "g") return "gainage";
  return "isolation";
}

export type ExTemps = {
  id: string;
  series: number;
  role: RoleTemps;
  /** Durée d'exécution d'une série en secondes, si elle n'est pas la valeur par défaut du rôle
      (exercice tenu : la durée de la tenue, côté par côté compris). */
  execution?: number;
};

/** Durée d'exécution d'une série en secondes. Exercice tenu (`ch: "temps"`) : `reps` secondes, ×2 côté par côté. */
export function executionSerie(id: string, role: RoleTemps, reps?: number): number {
  const x = EX[id];
  if (x?.ch === "temps" && reps) return reps * (x.cote ? 2 : 1);
  return EXECUTION[role];
}

/** Coût d'une série : exécution + repos. */
export const tempsSerie = (e: Pick<ExTemps, "role" | "execution">) => (e.execution ?? EXECUTION[e.role]) + REPOS[e.role];

/** Coût d'un exercice seul : ses séries + un changement. */
export const tempsExercice = (e: ExTemps) => e.series * tempsSerie(e) + CHANGEMENT;

/** Coût de deux exercices en superset : on enchaîne A puis B, repos commun = le plus long des deux ;
    les séries en trop de l'un se font seules. Deux changements (deux postes à installer). */
export function tempsSuperset(a: ExTemps, b: ExTemps): number {
  const ea = a.execution ?? EXECUTION[a.role], eb = b.execution ?? EXECUTION[b.role];
  const communes = Math.min(a.series, b.series);
  const reste = a.series > b.series ? a : b;
  const enTrop = Math.abs(a.series - b.series);
  return communes * (ea + eb + Math.max(REPOS[a.role], REPOS[b.role])) + enTrop * tempsSerie(reste) + 2 * CHANGEMENT;
}

/** Deux exercices peuvent-ils se faire en superset ? Pas de muscle principal commun, et jamais
    un principal lourd (bloc force). */
export function supersetPossible(a: ExTemps, b: ExTemps): boolean {
  if (a.role === "lourd" || b.role === "lourd") return false;
  const pa = principaux(a.id), pb = principaux(b.id);
  return pa.length > 0 && pb.length > 0 && !pa.some((m) => pb.includes(m));
}

/** Un élément de séance : un exercice seul ou une paire en superset. */
export type ElementSeance = ExTemps | [ExTemps, ExTemps];

/** Coût d'une séance en secondes : ses éléments, plus l'échauffement s'il y a un exercice principal. */
export function tempsSeance(elements: ElementSeance[]): number {
  let t = 0, principal = false;
  for (const e of elements) {
    const l = Array.isArray(e) ? e : [e];
    if (l.some((x) => x.role === "lourd" || x.role === "principal")) principal = true;
    t += Array.isArray(e) ? tempsSuperset(e[0], e[1]) : tempsExercice(e);
  }
  return t + (principal ? ECHAUFFEMENT : 0);
}

/** En minutes, arrondi à la minute. */
export const enMinutes = (s: number) => Math.round(s / 60);

/** La séance tient-elle dans la durée choisie (minutes), tolérance comprise ? */
export const tientDans = (secondes: number, duree: number) => secondes <= (duree + TOLERANCE_DUREE) * 60;

/* Oxa Plan v3 — types de blocs, enchaînement, semaines du bloc (docs/oxa-plan-v3/plan.md §5).
   Logique pure : le temps vient de l'appelant (`maintenant`). */
import { jourDe } from "@/lib/logic/historique";
import { ecartJours } from "./ajustement";
import { CYCLE_OBJECTIF, SEMAINES_BLOC, SEMAINES_MAINTIEN, type EtapeCycle, type TypeBloc } from "./constantes";
import type { Bloc, ProfilPlan } from "./types";

export const JOUR_MS = 864e5;
export const SEMAINE_MS = 7 * JOUR_MS;

/** Blocs « de travail » qui font avancer le cycle de l'objectif. */
const DU_CYCLE: ReadonlySet<TypeBloc> = new Set<TypeBloc>(["hypertrophie", "force"]);

/** Cycle de l'objectif (0 muscle, 1 force, 2 s'affiner, 3 forme). */
export const cycleDe = (objectif: number): EtapeCycle[] => CYCLE_OBJECTIF[objectif] ?? CYCLE_OBJECTIF[3];

/** Prochaine étape après les blocs déjà faits : fondation d'abord pour un débutant (une seule fois),
    puis le cycle de l'objectif, qui recommence une fois fini. Allègement et maintien ne le font pas avancer. */
export function etapeSuivante(p: ProfilPlan, blocs: Pick<Bloc, "type">[]): { type: TypeBloc; semaines: number } {
  if (!blocs.length && p.niveau === "debutant") return { type: "fondation", semaines: SEMAINES_BLOC.fondation };
  const cycle = cycleDe(p.objectif);
  const e = cycle[blocs.filter((b) => DU_CYCLE.has(b.type)).length % cycle.length];
  return { type: e.type, semaines: e.semaines ?? SEMAINES_BLOC[e.type] };
}

/** Durée d'un bloc choisi par la personne : allègement 1 semaine, maintien borné, sinon la durée par défaut. */
export function semainesDe(type: TypeBloc, voulu?: number): number {
  if (type === "maintien" && voulu) return Math.min(SEMAINES_MAINTIEN[1], Math.max(SEMAINES_MAINTIEN[0], Math.round(voulu)));
  return SEMAINES_BLOC[type];
}

/** Semaine du bloc en cours (1, 2…), comptée en jours depuis le jour de début ; au-delà de `semaines`, le bloc est fini. */
export const semaineDuBloc = (b: Pick<Bloc, "debut">, maintenant: number) =>
  Math.max(1, Math.floor(ecartJours(jourDe(b.debut), jourDe(maintenant)) / 7) + 1);

/** Le bloc est-il arrivé au bout (ou clos par un bilan) ? */
export const blocFini = (b: Pick<Bloc, "debut" | "semaines" | "fin">, maintenant: number) =>
  !!b.fin || semaineDuBloc(b, maintenant) > b.semaines;

/** Exercices principaux du bloc (stables pendant tout le bloc). */
export const principauxDuBloc = (b: Pick<Bloc, "seances">) =>
  [...new Set(b.seances.flatMap((s) => s.ex.filter((l) => l.role === "principal" || l.role === "lourd").map((l) => l.id)))];

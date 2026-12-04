/* Soin & mobilité : la durée d'une routine, la routine lancée (retrouvée dans Mes séances ou ajoutée)
   et les zones à soigner d'après les gênes déclarées et la douleur du jour. Logique pure, reprise par
   l'appli mobile (mobile/lib/logique/soin.dart). */
import { EX } from "@/lib/data/exercices";
import { routineDe, SOIN_DE_BLESSURE, type RoutineSoin, type ZoneSoin } from "@/lib/data/soin";
import { zonesActives } from "./forme";
import type { Etat, Reponses } from "./types";

/** Durée d'une routine en minutes : séries × (effort + repos), plus le temps de s'installer. */
export function minutesRoutine(r: RoutineSoin) {
  const sec = r.ex.reduce((t, e) => {
    const effort = (EX[e.id]?.ch === "temps" ? e.r : e.r * 3) * (EX[e.id]?.cote ? 2 : 1), repos = (parseInt(e.p) || 0) * (/min/.test(e.p) ? 60 : 1);
    return t + e.s * (effort + repos) + 20;
  }, 0);
  return Math.max(5, Math.round(sec / 60));
}

/** La routine d'une zone dans Mes séances (groupe Soin) : retrouvée si elle y est déjà, sinon ajoutée.
    Change E et renvoie l'index de la séance. */
export function lancerRoutine(E: Pick<Etat, "SEANCES">, z: ZoneSoin): number {
  const i = E.SEANCES.findIndex((s) => s.soin === z);
  if (i >= 0) return i;
  const r = routineDe(z);
  E.SEANCES.push({ nom: r.nom, ex: r.ex.map((e) => ({ ...e })), soin: z });
  return E.SEANCES.length - 1;
}

/** Zones de soin à proposer : gênes déclarées et douleur du jour. */
export const zonesASoigner = (A: Reponses, t = Date.now()): ZoneSoin[] =>
  [...new Set(zonesActives(A, t).map((i) => SOIN_DE_BLESSURE[i]).filter(Boolean))];

/** Échauffement Soin d'une séance (EchauffementSoin) : pour chaque zone à soigner, sa routine et ses
    trois premiers exercices, à faire en option avant de charger. Vide sans zone sensible. */
export const echauffementSoin = (A: Reponses, t = Date.now()): { z: ZoneSoin; nom: string; ex: string[] }[] =>
  zonesASoigner(A, t).map((z) => ({ z, nom: routineDe(z).nom, ex: routineDe(z).ex.slice(0, 3).map((e) => e.id) }));

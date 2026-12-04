/* Oxa Plan v3, lot 7 : passage v2 → v3 d'un compte qui a un programme v2 en cours.
   Les réponses v2 sont reprises (depuisV2), HIST est conservé tel quel et sert au calibrage du premier bloc,
   PLAN, wk et FINI ne bougent pas. */
import { describe, expect, it } from "vitest";
import { construireBloc } from "@/lib/logic/plan3";
import { aPlanV2SansV3, creerProg, depuisV2, passerEnV3 } from "@/lib/logic/plan3/questionnaire";
import { exercicesFaits, type LigneHist } from "@/lib/logic/historique";
import type { Etat, PlanIA, Reponses } from "@/lib/logic/types";
import { versEtat } from "@/lib/store";

const A2: Reponses = {
  objectif: 1, regularite: 2, socle: 1, axe: 0, materiel: 1, blessure: [1], sexe: 0, prio: [0],
  exclus: ["Bras"], profil: { "Âge": 35, Taille: 180, Poids: 80 },
};
const H: LigneHist[] = [
  { d: "2026-11-24", s: "3|0", nom: "Haut A", vol: 3200, ser: 14, ex: { dc: [80, 6, 1, 0, 4] as never, rw: [70, 8, 1, 0, 3] as never } },
  { d: "2026-11-26", s: "3|1", nom: "Bas A", vol: 4100, ser: 12, ex: { sq: [100, 5, 1, 0, 4] as never } },
];
const T0 = Date.UTC(2026, 11, 7, 8);

function compteV2(): Etat {
  const E = versEtat(null);
  E.A = structuredClone(A2);
  E.HIST = structuredClone(H);
  E.PLAN = { plan: { titre: "Force", intro: "", choix: [] }, seances: [] } as unknown as PlanIA;
  E.wk = 3;
  E.FINI = true;
  return E;
}

describe("passage v2 → v3", () => {
  it("un compte v2 en cours se voit proposer le passage ; un compte sans plan ou déjà en v3, non", () => {
    const E = compteV2();
    expect(aPlanV2SansV3(E)).toBe(true);
    expect(aPlanV2SansV3(versEtat(null))).toBe(false);
    E.PROG = creerProg({ ...depuisV2(E.A), anciennete: 1 }, E.HIST || [], T0);
    expect(aPlanV2SansV3(E)).toBe(false);
  });

  it("le questionnaire v3 reprend les réponses v2, au premier écran", () => {
    const E = compteV2();
    const q = passerEnV3(E);
    expect(q).toEqual({ ...depuisV2(A2), etape: 0 });
    expect(E.A.q3).toBe(q);
    expect(q).toMatchObject({ objectif: 1, regularite: 2, materiel: 1, blessure: [1], sexe: 0, exclus: ["Bras"], age: 35 });
    expect(q.jours).toHaveLength(3);
  });

  it("un questionnaire v3 commencé est repris tel quel", () => {
    const E = compteV2();
    E.A.q3 = { objectif: 0, etape: 4 };
    expect(passerEnV3(E)).toEqual({ objectif: 0, etape: 4 });
  });

  it("HIST, PLAN, wk et FINI restent intacts, et HIST calibre le premier bloc", () => {
    const E = compteV2();
    const avant = structuredClone({ HIST: E.HIST, PLAN: E.PLAN, wk: E.wk, FINI: E.FINI });
    const q = { ...passerEnV3(E), anciennete: 1 };
    E.PROG = creerProg(q, E.HIST || [], T0);
    expect({ HIST: E.HIST, PLAN: E.PLAN, wk: E.wk, FINI: E.FINI }).toEqual(avant);
    const P = E.PROG;
    expect(P.blocs[0]).toEqual(construireBloc(P.profil, { n: 1, debut: T0, jours: P.jours, duree: P.duree, habitudes: exercicesFaits(H).map((x) => x.id) }));
    expect(exercicesFaits(H).map((x) => x.id).sort()).toEqual(["dc", "rw", "sq"]);
    expect(versEtat(JSON.parse(JSON.stringify(E))).HIST).toEqual(H);
  });
});

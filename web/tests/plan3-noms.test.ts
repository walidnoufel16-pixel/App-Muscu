/* Oxa Plan v3 : le nom d'une séance dit les groupes travaillés en premier (plus de « Full body A »). */
import { describe, expect, it } from "vitest";
import { creerProg, depuisV2, type ReponsesV3 } from "@/lib/logic/plan3/questionnaire";
import { groupesSeance, nomSeanceV3 } from "@/lib/logic/plan3/libelles";

const T0 = Date.UTC(2026, 11, 7, 8);
const base: ReponsesV3 = { ...depuisV2({}), objectif: 0, regularite: 3, anciennete: 2, materiel: 0, blessure: [], sport: [], sexe: 0, age: 30, jours: [0, 2, 4], duree: 60 };
const noms = (q: ReponsesV3) => { const S = creerProg(q, [], T0).blocs[0].seances; return S.map((s) => nomSeanceV3(s, S)); };

describe("noms des séances v3", () => {
  it("jambes exclues : aucun groupe des jambes dans les noms", () => {
    const N = noms({ ...base, exclus: ["Quadriceps", "Fessiers et ischio-jambiers", "Mollets"] });
    for (const n of N) expect(n).not.toMatch(/Full body|Quadriceps|Ischios|Fessiers|Mollets/);
    expect(new Set(N).size).toBe(N.length);
  });
  it("sans exclusion : des noms par groupes, distincts dans la semaine", () => {
    for (const jours of [[0, 2, 4], [0, 1, 3, 4], [0, 1, 2, 3, 4, 5]]) {
      const N = noms({ ...base, jours, duree: 75 });
        expect(new Set(N).size).toBe(N.length);
      for (const n of N) expect(n).not.toMatch(/Full body/);
    }
  });
  it("trois groupes au plus, le gainage seulement s'il n'y a rien d'autre", () => {
    const s = { type: "full" as const, lettre: "A", ex: [
      { muscle: "abdos" as const, role: "gainage" as const }, { muscle: "pec" as const, role: "complement" as const },
      { muscle: "quadri" as const, role: "principal" as const }, { muscle: "dorsal" as const, role: "principal" as const }, { muscle: "biceps" as const, role: "isolation" as const },
    ] };
    expect(groupesSeance(s)).toEqual(["Pecs", "Dos", "Quadriceps"]);
    expect(groupesSeance({ ...s, ex: [s.ex[0]] })).toEqual(["Abdos"]);
  });
});

/* Oxa Plan v3, lot 1 : pondération exercice → muscles et budget temps (lib/logic/plan3).
   Les fixtures JSON (tests/fixtures/plan3/) servent aussi au futur portage Flutter.
   Pour les régénérer après un changement voulu : MAJ_FIXTURES=1 npx vitest run tests/plan3-muscles-temps.test.ts */
import { describe, expect, it } from "vitest";
import { existsSync, readFileSync, writeFileSync } from "node:fs";
import { join } from "node:path";
import { EX } from "@/lib/data/exercices";
import { compteVolume, MUSCLES, poidsMuscles, principaux, seriesEffectives, type Muscle } from "@/lib/logic/plan3/muscles";
import { executionSerie, roleTemps, supersetPossible, tempsExercice, tempsSeance, tempsSuperset, tientDans, type ElementSeance, type ExTemps } from "@/lib/logic/plan3/temps";

const DIR = join(__dirname, "fixtures/plan3");
function fixture(nom: string, valeur: unknown) {
  const f = join(DIR, nom);
  if (process.env.MAJ_FIXTURES || !existsSync(f)) writeFileSync(f, JSON.stringify(valeur, null, 1) + "\n");
  expect(valeur).toEqual(JSON.parse(readFileSync(f, "utf8")));
}

const IDS = Object.keys(EX).filter((id) => !EX[id].horsIA);
const MUSCU = IDS.filter(compteVolume);

describe("plan3 · muscles", () => {
  it("chaque exercice de musculation (non horsIA) a au moins un muscle principal", () => {
    expect(MUSCU.length).toBeGreaterThan(200);
    for (const id of MUSCU) expect(principaux(id), id).not.toHaveLength(0);
  });
  it("cardio, mobilité, soin et rotations de la coiffe ne comptent pas", () => {
    for (const id of ["ram", "velo", "hip", "tho", "rintel", "rot", "elrot"]) expect(poidsMuscles(id), id).toEqual({});
  });
  it("seulement des poids 1 ou 0,5, sur des muscles connus", () => {
    for (const id of MUSCU) for (const [k, w] of Object.entries(poidsMuscles(id))) {
      expect(MUSCLES, id).toContain(k);
      expect([1, 0.5], id).toContain(w);
    }
  });
  it("développé couché : pectoraux 1, triceps 0,5, deltoïdes antérieurs 0,5", () => {
    expect(poidsMuscles("dc")).toEqual({ pec: 1, triceps: 0.5, deltAnt: 0.5 });
  });
  it("squat : quadriceps 1, fessiers 0,5", () => {
    expect(poidsMuscles("sq")).toEqual({ quadri: 1, fessiers: 0.5 });
  });
  it("tractions : dos largeur 1, biceps et dos épaisseur 0,5", () => {
    expect(poidsMuscles("tr")).toEqual({ dorsal: 1, biceps: 0.5, dosEp: 0.5 });
  });
  it("soulevé de terre : fessiers et ischios principaux, lombaires en secondaire", () => {
    expect(principaux("sdt").sort()).toEqual(["fessiers", "ischio"]);
    expect(poidsMuscles("sdt").lombaires).toBe(0.5);
  });
  it("autres cas connus", () => {
    expect(poidsMuscles("rw")).toEqual({ dosEp: 1, biceps: 0.5, dorsal: 0.5, deltPost: 0.5 });
    expect(poidsMuscles("dm")).toEqual({ deltAnt: 1, triceps: 0.5, deltLat: 0.5 });
    expect(poidsMuscles("rm")).toEqual({ ischio: 1, fessiers: 0.5, lombaires: 0.5 });
    expect(poidsMuscles("ht")).toEqual({ fessiers: 1, ischio: 0.5 });
    expect(poidsMuscles("el")).toEqual({ deltLat: 1, trapezes: 0.5 });
    expect(poidsMuscles("fp")).toEqual({ deltPost: 1, dosEp: 0.5 });
    expect(poidsMuscles("lc")).toEqual({ ischio: 1 });
    expect(principaux("elf")).toEqual(["deltAnt"]);
    expect(principaux("tir")).toEqual(["deltLat"]);
    expect(principaux("abd")).toEqual(["fessiers"]);
  });
  it("séries effectives : pondération, RIR > 4 et séries nulles ignorés", () => {
    expect(seriesEffectives([
      { id: "dc", series: 4, rir: 2 },
      { id: "dm", series: 3 },
      { id: "tri", series: 3, rir: 5 },
      { id: "ram", series: 2 },
      { id: "sq", series: 0 },
    ])).toEqual({ pec: 4, triceps: 3.5, deltAnt: 5, deltLat: 1.5 });
  });
  it("table complète figée (fixture)", () => {
    fixture("muscles.json", Object.fromEntries(IDS.map((id) => [id, Object.fromEntries(
      (Object.entries(poidsMuscles(id)) as [Muscle, number][]).sort(([a], [b]) => MUSCLES.indexOf(a) - MUSCLES.indexOf(b)))])));
  });
});

const ex = (id: string, series: number, lourd = false): ExTemps => ({ id, series, role: roleTemps(id, lourd) });

describe("plan3 · temps", () => {
  it("rôles : base → principal (lourd en force), complément, isolation, gainage", () => {
    expect(roleTemps("dc")).toBe("principal");
    expect(roleTemps("dc", true)).toBe("lourd");
    expect(roleTemps("rw")).toBe("complement");
    expect(roleTemps("el")).toBe("isolation");
    expect(roleTemps("gai")).toBe("gainage");
  });
  it("exercice : séries × (exécution + repos) + 1 min de changement", () => {
    expect(tempsExercice(ex("dc", 4))).toBe(4 * (40 + 135) + 60);
    expect(tempsExercice(ex("dc", 4, true))).toBe(4 * (60 + 180) + 60);
    expect(tempsExercice(ex("el", 3))).toBe(3 * (40 + 60) + 60);
  });
  it("exercice tenu : la durée de la tenue remplace l'exécution", () => {
    expect(executionSerie("gai", "gainage", 45)).toBe(45);
    expect(executionSerie("dc", "principal", 8)).toBe(40);
  });
  it("superset : repos commun = le plus long, séries en trop faites seules, plus court que l'un après l'autre", () => {
    const a = ex("curlh", 3), b = ex("tri", 4);
    expect(tempsSuperset(a, b)).toBe(3 * (40 + 40 + 60) + 1 * (40 + 60) + 120);
    expect(tempsSuperset(a, b)).toBeLessThan(tempsExercice(a) + tempsExercice(b));
  });
  it("superset : pas de muscle principal commun, jamais un principal lourd", () => {
    expect(supersetPossible(ex("curlh", 3), ex("tri", 3))).toBe(true);
    expect(supersetPossible(ex("tr", 3), ex("dc", 3))).toBe(true);
    expect(supersetPossible(ex("dc", 3), ex("dh", 3))).toBe(false);
    expect(supersetPossible(ex("dc", 3, true), ex("tr", 3))).toBe(false);
    expect(supersetPossible(ex("ram", 3), ex("tr", 3))).toBe(false);
  });
  it("séance : échauffement ajouté seulement s'il y a un principal ; tolérance ±5 min", () => {
    const iso = tempsSeance([ex("el", 3)]);
    expect(iso).toBe(tempsExercice(ex("el", 3)));
    expect(tempsSeance([ex("dc", 3)])).toBe(tempsExercice(ex("dc", 3)) + 360);
    expect(tientDans(65 * 60, 60)).toBe(true);
    expect(tientDans(65 * 60 + 1, 60)).toBe(false);
  });
  it("séances types figées (fixture)", () => {
    const seances: Record<string, ElementSeance[]> = {
      "haut-45": [ex("dc", 3), ex("tr", 3), ex("dmh", 3), [ex("curlh", 3), ex("tri", 3)]],
      "bas-60": [ex("sq", 4), ex("rm", 3), ex("fe", 3), ex("lc", 3), ex("mol", 3), ex("gai", 3)],
      "force-75": [ex("sq", 5, true), ex("dc", 5, true), ex("rw", 4), ex("el", 3), [ex("curlh", 2), ex("tri", 2)]],
    };
    fixture("temps.json", Object.fromEntries(Object.entries(seances).map(([k, s]) => [k, { elements: s, secondes: tempsSeance(s) }])));
  });
});

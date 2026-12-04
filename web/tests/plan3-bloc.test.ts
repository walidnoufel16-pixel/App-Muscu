/* Oxa Plan v3, lot 2 : découpage, sélection, dosage → construireBloc (lib/logic/plan3).
   Tests d'invariants sur une grille de profils, puis cas précis et fixtures JSON (tests/fixtures/plan3/),
   rejouées plus tard par le portage Flutter. Régénérer après un changement voulu :
   MAJ_FIXTURES=1 npx vitest run tests/plan3-bloc.test.ts */
import { describe, expect, it } from "vitest";
import { existsSync, readFileSync, writeFileSync } from "node:fs";
import { join } from "node:path";
import { EX } from "@/lib/data/exercices";
import { PLAFOND_SEANCE, CIBLES_HEBDO, TOLERANCE_DUREE, DUREES_SEANCE, type Niveau } from "@/lib/logic/plan3/constantes";
import { chevauchement, decoupage, MUSCLES_SEANCE, typesSemaine } from "@/lib/logic/plan3/decoupage";
import { ciblesDe, dose, estAllegement, repsDe, rirDe } from "@/lib/logic/plan3/dosage";
import { construireBloc, dureeSeance, elements, semaineDe, typeDepart, volume, volumeSemaine, type ProfilPlan } from "@/lib/logic/plan3";
import { MUSCLES, principaux } from "@/lib/logic/plan3/muscles";
import { filtreProfil, musclesDe, pool } from "@/lib/logic/plan3/selection";
import { supersetPossible } from "@/lib/logic/plan3/temps";
import type { Bloc } from "@/lib/logic/plan3/types";

const DIR = join(__dirname, "fixtures/plan3");
function fixture(nom: string, valeur: unknown) {
  const f = join(DIR, nom);
  if (process.env.MAJ_FIXTURES || !existsSync(f)) writeFileSync(f, JSON.stringify(valeur, null, 1) + "\n");
  expect(valeur).toEqual(JSON.parse(readFileSync(f, "utf8")));
}

const profil = (o: Partial<ProfilPlan> = {}): ProfilPlan => ({
  objectif: 0, niveau: "intermediaire", materiel: 0, acc: [], barre: true, blessures: [], exclus: [], prio: [], ...o,
});
const JOURS: Record<number, number[]> = { 2: [0, 3], 3: [0, 2, 4], 4: [0, 1, 3, 4], 5: [0, 1, 2, 3, 4], 6: [0, 1, 2, 3, 4, 5] };
const NIVEAUX: Niveau[] = ["debutant", "intermediaire", "confirme"];

/** Tous les invariants d'un bloc ; renvoie la liste des écarts (vide si tout va bien). */
function ecarts(p: ProfilPlan, b: Bloc, duree: number, nbJours: number): string[] {
  const e: string[] = [];
  const ok = filtreProfil(p), exclus = new Set(musclesDe(p.exclus));
  const fondation = b.type === "fondation" || p.niveau === "debutant";
  const cap = fondation ? PLAFOND_SEANCE.debutant : PLAFOND_SEANCE.autre;
  const plafond = CIBLES_HEBDO[b.type === "fondation" ? "debutant" : p.niveau].plafond;
  if (b.seances.length !== nbJours) e.push(`séances ${b.seances.length}`);
  for (const s of b.seances) {
    const nom = s.type + s.lettre;
    if (!s.ex.length) e.push(`${nom} vide`);
    if (new Set(s.ex.map((l) => l.id)).size !== s.ex.length) e.push(`${nom} doublon`);
    for (const l of s.ex) {
      if (!ok(l.id)) e.push(`${nom} ${l.id} hors profil`); // matériel, préférences, blessures, exclusions
      if (principaux(l.id).some((m) => exclus.has(m))) e.push(`${nom} ${l.id} groupe exclu`);
      if (l.series < 1) e.push(`${nom} ${l.id} séries`);
    }
    if (dureeSeance(s.ex) > (duree + TOLERANCE_DUREE) * 60) e.push(`${nom} ${Math.round(dureeSeance(s.ex) / 60)} min`);
    const v = volume(s.ex);
    for (const m of MUSCLES) if ((v[m] ?? 0) > cap) e.push(`${nom} ${m} ${v[m]} > ${cap}`);
    for (const el of elements(s.ex)) if (Array.isArray(el) && !supersetPossible(el[0], el[1])) e.push(`${nom} superset ${el[0].id}+${el[1].id}`);
    if (b.type === "force" && p.niveau !== "debutant" && !s.ex.some((l) => l.role === "lourd")) e.push(`${nom} sans principal lourd`);
  }
  const sem = volumeSemaine(b.seances);
  for (const m of MUSCLES) {
    if ((sem[m] ?? 0) > plafond) e.push(`${m} ${sem[m]} > plafond ${plafond}`);
    const [min] = b.cibles[m];
    if (min > 0 && (sem[m] ?? 0) < min && !b.alerte?.muscles.includes(m) && !b.sansExercice?.includes(m)) e.push(`${m} sous la cible sans message`);
  }
  if (b.alerte && !(b.alerte.minutes >= 5)) e.push("alerte sans minutes");
  for (const m of exclus) if (b.cibles[m][1] !== 0) e.push(`${m} exclu avec une cible`);
  return e;
}

describe("plan3 · grille de profils", () => {
  it("matériel, blessures, exclusions, durée ±5 min, plafonds, volume ou message", () => {
    const fautes: string[] = [];
    let n = 0, alertes = 0;
    for (const objectif of [0, 1, 2, 3])
      for (const niveau of NIVEAUX)
        for (const materiel of [0, 1, 2, 3])
          for (const blessures of [[], [0], [1, 2]])
            for (const exclus of [[], ["Bras"], ["Quadriceps", "Pectoraux"]])
              for (const jours of [2, 3, 4, 5, 6])
                for (const duree of DUREES_SEANCE) {
                  const p = profil({ objectif, niveau, materiel, blessures, exclus, prio: exclus.length ? ["Dos"] : [] });
                  const b = construireBloc(p, { n: 1, debut: 0, jours: JOURS[jours], duree });
                  n++;
                  if (b.alerte) alertes++;
                  for (const f of ecarts(p, b, duree, jours)) fautes.push(`${JSON.stringify({ objectif, niveau, materiel, blessures, exclus, jours, duree })} : ${f}`);
                }
    expect(fautes.length, fautes.slice(0, 15).join("\n")).toBe(0);
    expect(n).toBe(4 * 3 * 4 * 3 * 3 * 5 * 5);
    expect(alertes).toBeLessThan(n); // le message ne sort pas pour tout le monde
  }, 120_000);

  it("déterminisme : même profil et même numéro de bloc → même bloc ; autre numéro → autre tirage", () => {
    for (const niveau of NIVEAUX)
      for (const jours of [2, 3, 4, 5, 6]) {
        const p = profil({ niveau, prio: ["Pectoraux"] }), o = { n: 3, debut: 0, jours: JOURS[jours], duree: 60 };
        expect(construireBloc(p, o)).toEqual(construireBloc(structuredClone(p), { ...o, jours: [...o.jours].reverse() }));
      }
    const ids = (b: Bloc) => b.seances.flatMap((s) => s.ex.map((l) => l.id)).join();
    const p = profil({ niveau: "confirme" }), o = { debut: 0, jours: JOURS[4], duree: 75 };
    const tirages = new Set([1, 2, 3, 4, 5].map((n) => ids(construireBloc(p, { ...o, n }))));
    expect(tirages.size).toBeGreaterThan(1);
  });

  it("préférences de matériel respectées (pectoraux aux haltères seulement)", () => {
    const p = profil({ prefs: { Pectoraux: [2] } });
    const b = construireBloc(p, { n: 1, debut: 0, jours: JOURS[4], duree: 75 });
    const pecs = b.seances.flatMap((s) => s.ex).filter((l) => EX[l.id].pat === "ph");
    expect(pecs.length).toBeGreaterThan(0);
    for (const l of pecs) expect(EX[l.id].eq, l.id).toBe(2);
  });
});

describe("plan3 · découpage", () => {
  it("selon les jours et la durée", () => {
    expect(typesSemaine(2, 60, "intermediaire")).toEqual(["full", "full"]);
    expect(typesSemaine(3, 60, "intermediaire")).toEqual(["full", "full", "full"]);
    expect(typesSemaine(3, 75, "intermediaire")).toEqual(["haut", "bas", "full"]);
    expect(typesSemaine(4, 45, "debutant")).toEqual(["haut", "bas", "haut", "bas"]);
    expect(typesSemaine(5, 60, "confirme")).toEqual(["haut", "bas", "push", "pull", "jambes"]);
    expect(typesSemaine(6, 60, "intermediaire")).toEqual(["push", "pull", "jambes", "push", "pull", "jambes"]);
  });
  it("chaque muscle principal au moins 2 fois par semaine dès 3 séances", () => {
    for (const n of [3, 4, 5, 6]) for (const niveau of NIVEAUX) for (const d of [45, 90]) {
      const t = typesSemaine(n, d, niveau);
      for (const m of MUSCLES_SEANCE.full) expect(t.filter((x) => MUSCLES_SEANCE[x].includes(m)).length, `${n} ${niveau} ${m}`).toBeGreaterThanOrEqual(2);
    }
  });
  it("espacement : pas le même muscle principal deux jours de suite quand c'est évitable", () => {
    // haut / bas / full du lundi au mercredi : le full body ne tombe pas entre deux
    const d = decoupage([0, 1, 2], 75, "intermediaire");
    expect(d.map((x) => x.type)).not.toEqual(["haut", "full", "bas"]);
    expect(chevauchement([0, 1, 2], d.map((x) => x.type))).toBeLessThanOrEqual(chevauchement([0, 1, 2], ["haut", "bas", "full"]));
    // 4 jours de suite : haut, bas, haut, bas
    expect(decoupage([0, 1, 2, 3], 60, "intermediaire").map((x) => x.type)).toEqual(["haut", "bas", "haut", "bas"]);
    expect(decoupage([3, 0, 1, 4], 60, "intermediaire").map((x) => x.jour + x.type + x.lettre)).toEqual(["0hautA", "1basA", "3hautB", "4basB"]);
  });
});

describe("plan3 · dosage", () => {
  it("cibles : départ par niveau, prioritaires, exclus, tronc, plus de 50 ans, sport, maintien", () => {
    expect(ciblesDe(profil(), "hypertrophie").pec).toEqual([10, 14]);
    expect(ciblesDe(profil({ niveau: "confirme" }), "hypertrophie").pec).toEqual([12, 18]);
    expect(ciblesDe(profil({ niveau: "confirme" }), "fondation").pec).toEqual([6, 10]);
    expect(ciblesDe(profil({ prio: ["Pectoraux"] }), "hypertrophie").pec).toEqual([12, 18]);
    expect(ciblesDe(profil({ prio: ["Dos"], exclus: ["Bras"] }), "hypertrophie").dorsal).toEqual([14, 18]); // plafond
    expect(ciblesDe(profil({ exclus: ["Bras"] }), "hypertrophie").biceps).toEqual([0, 0]);
    expect(ciblesDe(profil(), "hypertrophie").abdos).toEqual([5, 7]);
    expect(ciblesDe(profil(), "hypertrophie").adducteurs).toEqual([0, 0]);
    expect(ciblesDe(profil({ age: 60 }), "hypertrophie").pec).toEqual([9, 13]);
    expect(ciblesDe(profil({ sports: [1] }), "hypertrophie").quadri).toEqual([6, 10]); // course : jambes 2
    expect(ciblesDe(profil(), "maintien").pec).toEqual([5, 7]);
  });
  it("RIR et allègement selon le bloc et la semaine", () => {
    expect([1, 2, 3, 4, 5].map((s) => rirDe("hypertrophie", 5, s))).toEqual([3, 2, 2, 1, 4]);
    expect([1, 2, 3, 4].map((s) => rirDe("fondation", 4, s))).toEqual([3, 3, 3, 3]);
    expect(estAllegement("force", 5, 5)).toBe(true);
    expect(estAllegement("fondation", 4, 4)).toBe(false);
  });
  it("répétitions selon l'objectif, le rôle et la semaine (force : elles baissent)", () => {
    expect(repsDe("dc", "principal", 0, "hypertrophie", 1)).toEqual([6, 10]);
    expect(repsDe("el", "isolation", 0, "hypertrophie", 1)).toEqual([10, 15]);
    expect(repsDe("dc", "principal", 0, "fondation", 1)).toEqual([8, 12]);
    expect(repsDe("sq", "lourd", 1, "force", 1)).toEqual([5, 6]);
    expect(repsDe("sq", "lourd", 1, "force", 4)).toEqual([3, 5]);
    expect(repsDe("gai", "gainage", 0, "hypertrophie", 1)).toEqual([30, 45]);
  });
  it("semaine d'allègement : −40 % de séries, RIR 4", () => {
    const d = dose({ id: "dc", muscle: "pec", role: "principal", series: 5 }, profil(), "hypertrophie", 5, 5);
    expect(d).toEqual({ series: 3, reps: [6, 10], rir: 4, repos: 135, tenu: false });
  });
});

describe("plan3 · construireBloc", () => {
  it("bloc de départ selon le profil", () => {
    expect(typeDepart(profil({ niveau: "debutant", objectif: 1 }))).toBe("fondation");
    expect(typeDepart(profil({ objectif: 1 }))).toBe("force");
    expect(typeDepart(profil())).toBe("hypertrophie");
    const b = construireBloc(profil({ objectif: 1 }), { n: 1, debut: 5, jours: JOURS[3], duree: 75 });
    expect([b.type, b.semaines, b.debut]).toEqual(["force", 5, 5]);
  });
  it("assez de temps → cible atteinte sans message (salle, 6 × 90 min, confirmé)", () => {
    const p = profil({ niveau: "confirme" });
    const b = construireBloc(p, { n: 1, debut: 0, jours: JOURS[6], duree: 90 });
    expect(b.alerte).toBeUndefined();
    const sem = volumeSemaine(b.seances);
    for (const m of MUSCLES) expect(sem[m] ?? 0, m).toBeGreaterThanOrEqual(b.cibles[m][0]);
  });
  it("pas assez de temps → message (2 × 30 min)", () => {
    const b = construireBloc(profil(), { n: 1, debut: 0, jours: JOURS[2], duree: 30 });
    expect(b.alerte?.jourEnPlus).toBe(true);
    expect(b.alerte!.minutes).toBeGreaterThanOrEqual(5);
  });
  it("le temps manque : supersets plutôt que de dépasser", () => {
    const b = construireBloc(profil(), { n: 1, debut: 0, jours: JOURS[3], duree: 45 });
    expect(b.seances.some((s) => s.ex.some((l) => l.sup))).toBe(true);
  });
  it("aucun exercice possible pour un muscle : signalé à part (poids du corps, deltoïdes latéraux)", () => {
    const b = construireBloc(profil({ materiel: 3, barre: false, niveau: "debutant" }), { n: 1, debut: 0, jours: JOURS[3], duree: 60 });
    expect(b.sansExercice).toContain("deltLat");
    expect(pool(profil({ materiel: 3, barre: false })).length).toBeGreaterThan(10);
  });
  it("exercices déjà faits préférés, exercices qui stagnent changés", () => {
    const p = profil(), o = { n: 1, debut: 0, jours: JOURS[4], duree: 60 };
    const avant = construireBloc(p, o).seances[0].ex[0].id;
    expect(construireBloc(p, { ...o, eviter: [avant] }).seances[0].ex[0].id).not.toBe(avant);
    const habitude = construireBloc(p, { ...o, habitudes: ["dh"] });
    expect(habitude.seances.some((s) => s.ex.some((l) => l.id === "dh"))).toBe(true);
  });
});

describe("plan3 · semaineDe", () => {
  const p = profil({ prio: ["Pectoraux"] }), o = { n: 1, debut: 0, jours: JOURS[3], duree: 90 };
  const b = construireBloc(p, o);
  const series = (S: ReturnType<typeof semaineDe>) => S.flatMap((s) => s.ex.map((l) => l.dose.series));
  it("semaine 1 = squelette ; allègement en dernière semaine", () => {
    expect(series(semaineDe(b, p, 90, 1))).toEqual(b.seances.flatMap((s) => s.ex.map((l) => l.series)));
    const s5 = semaineDe(b, p, 90, 5);
    expect(s5.every((s) => s.ex.every((l) => l.dose.rir === 4))).toBe(true);
    expect(series(s5).reduce((a, x) => a + x, 0)).toBeLessThan(series(semaineDe(b, p, 90, 1)).reduce((a, x) => a + x, 0));
  });
  it("hypertrophie : le volume du muscle prioritaire monte d'une semaine à l'autre, dans la durée", () => {
    const pec = (w: number) => volume(semaineDe(b, p, 90, w).flatMap((s) => s.ex.map((l) => ({ id: l.id, series: l.dose.series })))).pec ?? 0;
    expect(pec(3)).toBeGreaterThanOrEqual(pec(2));
    expect(pec(4)).toBeGreaterThanOrEqual(pec(1));
    for (const w of [1, 2, 3, 4]) for (const s of semaineDe(b, p, 90, w))
      expect(dureeSeance(s.ex, s.ex.map((l) => l.dose.series))).toBeLessThanOrEqual(95 * 60);
  });
});

describe("plan3 · fixtures", () => {
  const cas: Record<string, [ProfilPlan, { jours: number[]; duree: number }]> = {
    "salle-muscle-4x60": [profil({ prio: ["Pectoraux"] }), { jours: JOURS[4], duree: 60 }],
    "debutant-halteres-3x45": [profil({ niveau: "debutant", materiel: 2, blessures: [1] }), { jours: JOURS[3], duree: 45 }],
    "force-homegym-3x75": [profil({ objectif: 1, niveau: "confirme", materiel: 1, exclus: ["Bras"] }), { jours: JOURS[3], duree: 75 }],
    "affiner-pdc-5x30": [profil({ objectif: 2, materiel: 3, acc: ["el"] }), { jours: JOURS[5], duree: 30 }],
  };
  for (const [nom, [p, o]] of Object.entries(cas))
    it(nom, () => fixture(`bloc-${nom}.json`, { profil: p, options: o, bloc: construireBloc(p, { n: 1, debut: 0, ...o }) }));
});

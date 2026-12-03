/* La référence des tests Flutter de l'onglet Repas (mobile/test/repas_site.json) : ce que la logique du
   site calcule pour des comptes et des préférences fixés. Les tests Dart (mobile/test/repas_test.dart)
   vérifient que l'appli calcule la même chose. Ce test échoue si la référence n'est plus à jour : la
   régénérer avec ECRIRE_REFERENCE=1 npx vitest run tests/repas-mobile.test.ts, puis reporter le
   changement de logique dans mobile/lib/logique/. */
import { afterAll, beforeAll, describe, expect, it, vi } from "vitest";
import fs from "node:fs";
import path from "node:path";
import { ALIM } from "@/lib/data/aliments";
import { RECETTES } from "@/lib/data/recettes";
import {
  allergenesDe, autreRecette, avecCeQueJai, besoins, bilanProteines, chercherAliments, CRENEAUX, glucManquants, listeCourses, macros, mains, nouvelAliment, planSemaine,
  portion, prefsDe, protManquantes, quantite, R, recettesPour, regimeDe, semaineParDefaut, suggestions, texteCourses, type Besoins,
} from "@/lib/logic/repas";
import { ajuster, coutRecette, coutsParJour, echanges, estimer, estimerSemaine, euros, petitBudget } from "@/lib/logic/budget";
import { assietteDe, PLATS, protParAssiette } from "@/lib/logic/assiette";
import type { CreneauRepas, Etat, PrefsRepas, Reponses, SemaineRepas } from "@/lib/logic/types";

/* heure de référence en UTC, quel que soit le fuseau de la machine (comme la CI) */
process.env.TZ = "UTC";
const FICHIER = path.join(__dirname, "../../mobile/test/repas_site.json");
const MAINTENANT = "2026-11-20T12:00:00Z";
const etat = (A: Reponses, x: Partial<Etat> = {}): Etat => ({ A, LOG: {}, SWAP: {}, SWAPP: {}, PLAN: null, SEANCES: [], wk: 0, day: 0, FINI: true, HIST: [], ...x }) as Etat;

function reference() {
  const ts = Date.parse(MAINTENANT);
  const ETATS: Record<string, Etat> = {
    homme: etat({ objectif: 0, sexe: 0, profil: { "Âge": 28, Taille: 180, Poids: 80 } }),
    femme: etat({ objectif: 2, sexe: 1, profil: { "Âge": 32, Taille: 165, Poids: 60 } }),
    actif: etat(
      { objectif: 2, sexe: 0, objHebdo: 4, duree: 60, profil: { "Âge": 41, Taille: 175, Poids: 92 }, poids: [["2026-11-01", 93], ["2026-11-06", 92.9], ["2026-11-12", 93], ["2026-11-19", 92.8]] },
      {
        HIST: [{ d: "2026-11-20", s: "L|0", nom: "Haut", ts: ts - 3600e3, min: 70 }, { d: "2026-11-17", s: "L|1", nom: "Bas", ts: ts - 3 * 864e5 }] as Etat["HIST"],
        CARDIO: [{ nom: "Vélo", f: "endurance", m: "velo", min: 75, effort: 1, ts: ts - 7200e3 }] as Etat["CARDIO"],
        SORTIES: [{ d: "2026-11-20", km: 10, sec: 3000 }, { d: "2026-11-15", km: 5, sec: 1700 }] as Etat["SORTIES"],
      },
    ),
    prise: etat({ objectif: 0, sexe: 1, profil: { "Âge": 55, Taille: 160, Poids: 58 }, poids: [["2026-11-01", 58], ["2026-11-06", 58], ["2026-11-12", 57.9], ["2026-11-19", 58]] }),
    ado: etat({ objectif: 2, sexe: 0, profil: { "Âge": 16, Taille: 170, Poids: 55 } }),
    fixe: etat({ protObj: 150, profil: { Taille: 190, Poids: 120 } }),
  };
  const bes = (b: Besoins) => ({ ...b });
  const B: Record<string, Besoins> = { h: besoins(ETATS.homme, true), f: besoins(ETATS.femme, false), a: besoins(ETATS.actif, true) };
  const PREFS: Record<string, PrefsRepas> = {
    defaut: prefsDe({}),
    vege: { ...prefsDe({}), regime: 2 },
    vegan15: { ...prefsDe({}), regime: 3, temps: 0 },
    casher: { ...prefsDe({}), culte: 2, allergies: ["g"] },
    halalMicro: { ...prefsDe({}), culte: 1, mat: ["micro"], exclus: ["brocoli", "thon"] },
    pesc30: { ...prefsDe({}), regime: 1, temps: 1, allergies: ["l"] },
  };
  const SEM: Record<string, SemaineRepas> = {
    defaut: semaineParDefaut(),
    complete: { ...semaineParDefaut(), jours: 7, creneaux: ["matin", "dejeuner", "diner", "collation"] },
    choix: { ...semaineParDefaut(), jours: 4, graine: 3, creneaux: ["dejeuner", "diner"], choix: { "1|diner": "burger-maison", "2|dejeuner": "poulet-riz-brocoli" } },
  };
  const cases = (p: PrefsRepas, S: SemaineRepas) => planSemaine(p, S).map((k) => [k.jour, k.c, k.r.id, k.reste]);
  const liste = (l: ReturnType<typeof listeCourses>) => l.map((r) => ({ k: r.k, n: r.n, l: r.l.map((x) => [x.id, x.g, x.texte]) }));
  const est = (e: ReturnType<typeof estimer>) => ({ total: e.total, bas: e.bas, haut: e.haut, libres: e.libres, rayons: e.rayons.map((r) => [r.k, r.total]), lignes: e.lignes });
  const pc = { ...PREFS.defaut, pers: 2, stock: ["riz", "oeuf", "pates"], prix: { poulet: 9.5, skyr: 3 } };
  const S7 = SEM.complete;
  const planPc = planSemaine(pc, S7);
  const budget = Math.round(estimerSemaine(PREFS.defaut, S7, B.h).total * 0.85);
  return {
    maintenant: MAINTENANT,
    etats: Object.fromEntries(Object.entries(ETATS).map(([k, e]) => [k, { A: e.A, HIST: e.HIST, CARDIO: e.CARDIO ?? [], SORTIES: e.SORTIES ?? [] }])),
    besoins: Object.fromEntries(Object.entries(ETATS).flatMap(([k, e]) => [[`${k}|1`, bes(besoins(e, true))], [`${k}|0`, bes(besoins(e, false))]])),
    recettes: Object.fromEntries(RECETTES.map((r) => [r.id, {
      macros: macros(r), macros15: macros(r, 1.5), regime: regimeDe(r), allergenes: allergenesDe(r), cout: coutRecette(r), cout2: coutRecette(r, 2, { poulet: 9.5 }),
      portions: Object.fromEntries(["h", "f", "a"].flatMap((b) => CRENEAUX.map((c) => [`${b}|${c}`, [portion(r, B[b], c), protManquantes(r, B[b], c), glucManquants(r, B[b], c)]]))),
    }])),
    portionDefaut: Object.fromEntries(RECETTES.map((r) => [r.id, portion(r, B.h)])),
    mains: Object.fromEntries(CRENEAUX.map((c) => [c, mains(B.f, c)])),
    recettesPour: Object.fromEntries(Object.entries(PREFS).map(([k, p]) => [k, recettesPour(p).map((r) => r.id)])),
    quantites: Object.fromEntries(Object.keys(ALIM).flatMap((id) => [3, 37, 150, 1234].flatMap((g) => [[`${id}|${g}`, quantite(id, g)], [`${id}|${g}|1`, quantite(id, g, true)]]))),
    suggestions: Object.fromEntries(Object.entries(PREFS).flatMap(([k, p]) => ["2026-10-27", "2026-11-20"].flatMap((j) => [true, false].map((s) => {
      const x = suggestions(p, j, s, s ? { dejeuner: 1, collation: 3 } : {});
      return [`${k}|${j}|${s ? 1 : 0}`, Object.fromEntries(Object.entries(x).map(([c, r]) => [c, r!.id]))];
    })))),
    avecCeQueJai: {
      a: avecCeQueJai(PREFS.defaut, ["poulet", "riz", "brocoli", "ail"]).map((c) => [c.r.id, c.ont, c.total, c.manque]),
      b: avecCeQueJai(PREFS.vege, ["oeuf", "lait", "avoine", "banane", "tomate", "pates"]).map((c) => [c.r.id, c.ont, c.total, c.manque]),
    },
    chercher: Object.fromEntries(["broc", "amande", "lait", "œuf", "pate", "riz", "  thon ", "x"].map((q) => [q, chercherAliments(q)])),
    nouvelAliment: [nouvelAliment("Lait d'amande", "lait", "🥛"), nouvelAliment("  Crème de marrons à l'ancienne !! ", "epi", "🫙"), nouvelAliment("Lait d'amande", "lait", "🥛", [nouvelAliment("Lait d'amande", "lait", "🥛")])],
    semaines: Object.fromEntries(Object.entries(PREFS).flatMap(([k, p]) => Object.entries(SEM).map(([s, S]) => [`${k}|${s}`, cases(p, S)]))),
    autres: planSemaine(PREFS.vege, SEM.complete).map((k) => autreRecette(PREFS.vege, planSemaine(PREFS.vege, SEM.complete), k).id),
    courses: {
      h: liste(listeCourses(planSemaine(PREFS.defaut, S7), B.h, 1, [])),
      pc: liste(listeCourses(planPc, B.f, 2, pc.stock)),
      choix: liste(listeCourses(planSemaine(PREFS.defaut, SEM.choix), B.a, 1, ["oignon"])),
    },
    texteCourses: texteCourses(listeCourses(planSemaine(PREFS.defaut, SEM.choix), B.a, 1, []), ["poulet", "art:1"], [{ id: "art:1", n: "Papier", q: "", e: "🧻" }, { id: "art:2", n: "Café", q: "1 paquet", e: "☕", prix: 4.2 }]),
    estimations: {
      caisse: est(estimer(listeCourses(planSemaine(PREFS.defaut, S7), B.h, 1, []), [], true)),
      conso: est(estimer(listeCourses(planSemaine(PREFS.defaut, S7), B.h, 1, []), [], false)),
      perso: est(estimer(listeCourses(planPc, B.f, 2, pc.stock), [{ id: "art:1", n: "Papier cuisson", q: "", e: "🧻", prix: 2.5 }], true, pc.prix)),
      semaine: est(estimerSemaine({ ...pc, conso: true }, S7, B.f)),
    },
    coutsParJour: { h: coutsParJour(planSemaine(PREFS.defaut, S7), B.h, 1, 7), pc: coutsParJour(planPc, B.f, 2, 7, pc.stock, pc.prix) },
    echanges: echanges(PREFS.defaut, S7, B.h, 5).map((e) => [e.k.jour, e.k.c, e.k.r.id, e.vers.id, e.gain]),
    ajuster: { budget, choix: ajuster({ ...PREFS.defaut, budget }, S7, B.h).choix },
    petitBudget: RECETTES.filter((r) => petitBudget(r)).map((r) => r.id),
    petitBudgetPerso: RECETTES.filter((r) => petitBudget(r, { skyr: 12, poulet: 4 })).map((r) => r.id),
    euros: Object.fromEntries([0, 0.3, 1.8, 1.005, 9.999, 19.994, 20, 42.5, 1234.4].map((x) => [String(x), euros(x)])),
    assiettes: Object.fromEntries(PLATS().map((r) => {
      const a = assietteDe(r);
      return [r.id, { ...a, prot: protParAssiette(r, a) }];
    })),
    bilan: [
      bilanProteines([{ r: R["poulet-riz-brocoli"], c: "dejeuner" }, { r: R["chili-con-carne"], c: "diner" }], B.h),
      bilanProteines(planSemaine(PREFS.defaut, S7).map((k) => ({ r: k.r, c: k.c as CreneauRepas })), B.f, 7),
    ],
  };
}

describe("référence des tests Flutter de l'onglet Repas", () => {
  beforeAll(() => { vi.useFakeTimers({ toFake: ["Date"] }); vi.setSystemTime(new Date(MAINTENANT)); });
  afterAll(() => vi.useRealTimers());
  it("mobile/test/repas_site.json est à jour", () => {
    const ref = JSON.parse(JSON.stringify(reference()));
    if (process.env.ECRIRE_REFERENCE) fs.writeFileSync(FICHIER, JSON.stringify(ref) + "\n");
    expect(JSON.parse(fs.readFileSync(FICHIER, "utf8"))).toEqual(ref);
  });
});

/* Oxa Plan v3, lot 4 : questionnaire v3 → ProfilPlan → Etat.PROG, et fusion de PROG entre appareils.
   Correspondance : chaque information envoyée à `generer` (v2) a son équivalent dans le programme v3. */
import { describe, expect, it } from "vitest";
import { accDeclares, sportsChoisis } from "@/lib/logic/core";
import { fusionner, fusionnerProg } from "@/lib/logic/fusion";
import type { LigneHist } from "@/lib/logic/historique";
import { payload, prioNoms } from "@/lib/logic/questionnaire";
import type { Reponses } from "@/lib/logic/types";
import { JOURS_DEFAUT, NIVEAU_QUESTIONNAIRE } from "@/lib/logic/plan3/constantes";
import { construireBloc } from "@/lib/logic/plan3";
import {
  complet, CORRESPONDANCE_V2, creerProg, depuisV2, ECRANS_V3, ecranRepondu, niveauDe, profilDe, type ReponsesV3,
} from "@/lib/logic/plan3/questionnaire";
import type { Bloc, Prog } from "@/lib/logic/plan3/types";
import { versEtat } from "@/lib/store";

/* un compte v2 qui a répondu à tout */
const A2: Reponses = {
  objectif: 0, regularite: 3, socle: 2, axe: 1, materiel: 0, acc: [0, 1], barre: true, trx: true, sansPostes: ["presse"],
  sport: [0, 1, 7], sportFreq: { 1: 2, 7: 0 }, blessure: [0, 2], sexe: 1, prio: [0, 2], actuel: 1,
  prefs: { Pectoraux: [1, 2], Dos: [] }, exclus: ["Bras"], profil: { "Âge": 41, Taille: 168, Poids: 60 }, charges: { dc: 50 },
};
const T0 = Date.UTC(2026, 11, 7, 8);

const lire = (o: unknown, chemin: string) => chemin.split(".").reduce<unknown>((x, k) => (x as Record<string, unknown>)?.[k], o);

describe("questionnaire v3 : correspondance des informations v2", () => {
  const q = { ...depuisV2(A2), anciennete: 3 };
  const P = creerProg(q, [], T0);

  it("chaque clé envoyée à generer a son équivalent v3 ou une raison de disparaître", () => {
    const cles = new Set([...Object.keys(payload(A2, true)), "langue", "charges"]);
    for (const k of cles) expect(CORRESPONDANCE_V2[k], k).toBeDefined();
  });
  it("chaque équivalent est rempli dans le programme", () => {
    for (const [k, c] of Object.entries(CORRESPONDANCE_V2)) if ("v3" in c) expect(lire(P, c.v3), k).toBeDefined();
  });
  it("les valeurs passent sans perte", () => {
    const p = P.profil;
    expect(p.objectif).toBe(A2.objectif);
    expect(p.materiel).toBe(A2.materiel);
    expect(p.sexe).toBe(A2.sexe);
    expect(p.acc).toEqual([...accDeclares(A2), "trx"]);
    expect(p.barre).toBe(true);
    expect(p.sansPostes).toEqual(["presse"]);
    expect(p.blessures).toEqual(A2.blessure);
    expect(p.exclus).toEqual(A2.exclus);
    expect(p.prio).toEqual(prioNoms(A2));
    expect(p.prefs).toEqual({ Pectoraux: [1, 2] });
    expect(p.sports).toEqual(sportsChoisis(A2));
    expect(p.sportFreq).toEqual({ 1: 2, 7: 0 });
    expect(p.age).toBe(41);
    expect(p.niveau).toBe("confirme");
    expect(P.jours).toHaveLength(2 + A2.socle!);
    expect(P.duree).toBe(60);
  });
  it("taille, poids, axe, « en ce moment » et charges ne passent pas", () => {
    const s = JSON.stringify(P.profil);
    for (const x of ["168", "Taille", "Poids", "axe", "actuel", "charges"]) expect(s).not.toContain(x);
  });
});

describe("questionnaire v3 : pré-remplissage et écrans", () => {
  it("socle → nombre de jours, durée 60 par défaut", () => {
    for (const socle of [0, 1, 2]) expect(depuisV2({ socle }).jours).toEqual(JOURS_DEFAUT[2 + socle]);
    expect(depuisV2({}).duree).toBe(60);
  });
  it("un nouveau compte n'a que la durée", () => expect(depuisV2({})).toEqual({ duree: 60 }));
  it("« aucun » des réponses v2 (dernière option) n'est pas repris comme une valeur", () => {
    const q = depuisV2({ blessure: [4], acc: [2], sport: [0] });
    expect(q.blessure).toEqual([]);
    expect(q.acc).toEqual([]);
    expect(q.sport).toEqual([]);
  });
  it("un compte v2 complet n'a plus que l'ancienneté à donner", () => {
    const q = depuisV2(A2);
    expect(ECRANS_V3.filter((e) => !ecranRepondu(q, e))).toEqual(["niveau"]);
    expect(complet({ ...q, anciennete: 0 })).toBe(true);
  });
  it("écrans : bornes des jours, durées, sports sans fréquence, âge", () => {
    const q: ReponsesV3 = { ...depuisV2(A2), anciennete: 1 };
    expect(ecranRepondu({ ...q, jours: [0] }, "dispo")).toBe(false);
    expect(ecranRepondu({ ...q, jours: [0, 1, 2, 3, 4, 5, 6] }, "dispo")).toBe(false);
    expect(ecranRepondu({ ...q, duree: 50 }, "dispo")).toBe(false);
    expect(ecranRepondu({ ...q, sport: [3], sportFreq: {} }, "contraintes")).toBe(false);
    expect(ecranRepondu({ ...q, blessure: undefined }, "contraintes")).toBe(false);
    expect(ecranRepondu({ ...q, age: 8 }, "toi")).toBe(false);
    expect(ecranRepondu({}, "affiner")).toBe(true);
  });
  it("niveau : la reprise reste débutant, l'ancienneté départage", () => {
    for (let a = 0; a < 4; a++) expect(niveauDe(0, a)).toBe("debutant");
    expect(niveauDe(3, 0)).toBe("debutant");
    expect(niveauDe(2, 2)).toBe("intermediaire");
    expect(niveauDe(3, 3)).toBe("confirme");
    expect(NIVEAU_QUESTIONNAIRE.flat()).toHaveLength(16);
  });
  it("un groupe prioritaire écarté ensuite n'est plus prioritaire", () => {
    const p = profilDe({ ...depuisV2(A2), exclus: ["Fessiers et ischio-jambiers"], prio: [0] });
    expect(p.prio).toEqual([]);
  });
});

describe("création de Etat.PROG", () => {
  const H: LigneHist[] = [{ d: "2026-11-30", s: "L|0", nom: "Haut", vol: 1, ser: 3, ex: { dc: [60, 8, 1, 0, 3] as never } }];
  const q: ReponsesV3 = { ...depuisV2(A2), anciennete: 2, jours: [4, 0, 2], duree: 45 };
  it("premier bloc : n° 1, raison « depart », jours triés, construit comme construireBloc", () => {
    const P = creerProg(q, H, T0);
    expect(P).toMatchObject({ v: 3, cree: T0, jours: [0, 2, 4], duree: 45 });
    expect(P.blocs).toHaveLength(1);
    expect(P.blocs[0]).toMatchObject({ n: 1, raison: "depart", debut: T0 });
    expect(P.blocs[0]).toEqual(construireBloc(P.profil, { n: 1, debut: T0, jours: [0, 2, 4], duree: 45, habitudes: ["dc"] }));
    expect(P.blocs[0].seances.map((s) => s.jour)).toEqual([0, 2, 4]);
  });
  it("déterministe", () => expect(creerProg(q, H, T0)).toEqual(creerProg(q, H, T0)));
  it("survit à la sauvegarde (versEtat) ; absent, il n'apparaît pas", () => {
    const P = creerProg(q, H, T0);
    expect(versEtat({ PROG: P }).PROG).toEqual(P);
    expect("PROG" in versEtat({})).toBe(false);
    expect("PROG" in versEtat({ PROG: { v: 2 } as never })).toBe(false);
  });
});

describe("fusion de Etat.PROG entre deux appareils", () => {
  const P = creerProg({ ...depuisV2(A2), anciennete: 2 }, [], T0);
  const b1 = P.blocs[0];
  const fini: Bloc = { ...b1, fin: { quand: T0 + 30 * 864e5, bilan: { progres: [], volume: { prevu: {}, realise: {} }, assiduite: { faites: 10, prevues: 12 }, stagnants: [], fatigue: false } } };
  const b2 = (debut: number): Bloc => ({ ...b1, n: 2, debut, raison: "suite" });

  it("un seul côté : il est gardé", () => {
    expect(fusionnerProg(P, undefined)).toBe(P);
    expect(fusionnerProg(undefined, P)).toBe(P);
    expect(fusionner({ ts: 1, PROG: P }, { ts: 2 }).PROG).toEqual(P);
    expect("PROG" in fusionner({ ts: 1 }, { ts: 2 })).toBe(false);
  });
  it("programme recréé : le plus récent remplace l'ancien", () => {
    const neuf: Prog = { ...P, cree: T0 + 1000, duree: 30 };
    expect(fusionnerProg(neuf, P)).toBe(neuf);
    expect(fusionner({ ts: 5, PROG: neuf }, { ts: 9, PROG: P }).PROG).toBe(neuf);
  });
  it("bloc par bloc : un bloc terminé et un nouveau bloc sur l'autre appareil se réunissent", () => {
    const iphone: Prog = { ...P, blocs: [fini, b2(T0 + 30 * 864e5)] };
    const ipad: Prog = { ...P, duree: 75, blocs: [b1] };
    const f = fusionner({ ts: 10, PROG: iphone }, { ts: 20, PROG: ipad }).PROG!;
    expect(f.blocs.map((b) => b.n)).toEqual([1, 2]);
    expect(f.blocs[0].fin).toBeDefined();
    expect(f.duree).toBe(75); // réglages : la sauvegarde la plus récente
  });
  it("même numéro de bloc des deux côtés : le plus récent gagne", () => {
    const tot = b2(T0 + 30 * 864e5), tard = b2(T0 + 31 * 864e5);
    expect(fusionnerProg({ ...P, blocs: [b1, tard] }, { ...P, blocs: [b1, tot] })!.blocs[1]).toBe(tard);
    expect(fusionnerProg({ ...P, blocs: [b1, tot] }, { ...P, blocs: [b1, tard] })!.blocs[1]).toBe(tard);
    // à égalité : la sauvegarde récente
    const autre = { ...tot, raison: "choix" as const };
    expect(fusionnerProg({ ...P, blocs: [tot] }, { ...P, blocs: [autre] })!.blocs[0]).toBe(autre);
  });
  it("symétrique quand les blocs diffèrent", () => {
    const x: Prog = { ...P, blocs: [fini, b2(T0 + 30 * 864e5)] }, y: Prog = { ...P, blocs: [b1] };
    expect(fusionnerProg(x, y)!.blocs).toEqual(fusionnerProg(y, x)!.blocs);
  });
});

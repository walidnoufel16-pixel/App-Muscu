/* Oxa Plan v3, lot 6 : textes par l'IA (lib/logic/plan3/textes.ts). Le résumé envoyé ne contient aucun
   chiffre personnel ; les modèles s'affichent tout de suite ; un échec de l'IA ne bloque rien. */
import { describe, expect, it, vi } from "vitest";
import { construireBloc, type ProfilPlan, type Prog } from "@/lib/logic/plan3";
import { continuer } from "@/lib/logic/plan3/programme";
import { avecTextes, demanderTextes, lireTextes, resumeBloc, signatureResume, textesAffiches, textesModeles, type TextesBloc } from "@/lib/logic/plan3/textes";
import { butBloc, nomBloc, texteRaison } from "@/lib/logic/plan3/libelles";
import { fusionnerProg } from "@/lib/logic/fusion";
import { PAT2GRP } from "@/lib/data/referentiels";
import type { LigneHist } from "@/lib/logic/historique";

const DEBUT = new Date(2026, 0, 5, 8).getTime();
const AGE = 47, POIDS = 83.5, CHARGE = 142.5;
const profil: ProfilPlan = {
  objectif: 0, niveau: "intermediaire", materiel: 0, acc: ["kb"], barre: true, blessures: [2, 0], exclus: ["Bras"], prio: ["Pectoraux", "Dos"],
  age: AGE, sexe: 1, sports: [3], sportFreq: { 3: 2 }, prefs: { Pectoraux: [1] },
};
function prog(): Prog {
  return { v: 3, cree: DEBUT, profil, jours: [0, 2, 4], duree: 60, blocs: [construireBloc(profil, { n: 1, debut: DEBUT, jours: [0, 2, 4], duree: 60 })] };
}
const ia = (sig: string): TextesBloc => ({
  sig, titre: "Bâtir la base", intro: "Trois séances complètes.",
  choix: [{ titre: "Full body", texte: "Chaque muscle deux fois." }, { titre: "60 min", texte: "Le temps qu'il faut." }, { titre: "Pecs et dos", texte: "Tes priorités." }],
  pourquoi: "Ton premier bloc.",
});

describe("plan3 · textes IA : le résumé envoyé", () => {
  const P = prog(), r = resumeBloc(P, P.blocs[0], "fr");

  it("ne contient aucun chiffre personnel (âge, poids, charges) ni sexe ou sport", () => {
    const s = JSON.stringify(r);
    for (const k of ["age", "sexe", "poids", "charge", "kg", "sports", "sportFreq", "prefs", "acc", "barre", "ex", "cibles", "debut"]) expect(s).not.toContain(`"${k}"`);
    for (const n of [AGE, POIDS, CHARGE]) expect(s).not.toContain(String(n));
    expect(Object.keys(r).sort()).toEqual(["blessures", "decoupage", "duree", "exclus", "jours", "langue", "materiel", "niveau", "objectif", "prio", "raison", "semaines", "type"]);
  });

  it("l'historique (charges soulevées) n'entre pas dans le résumé, même au bloc suivant", () => {
    const s = P.blocs[0].seances[0];
    const H: LigneHist[] = [{ d: "2026-01-05", s: "v3|1|1|0", nom: "", vol: 1, ser: 3, ts: DEBUT, ex: Object.fromEntries(s.ex.map((l) => [l.id, [CHARGE, 0, CHARGE / 1.27, 8, 3]])) }];
    const Q = continuer(P, H, DEBUT + 9 * 7 * 864e5);
    const r2 = resumeBloc(Q, Q.blocs[1], "en");
    const t = JSON.stringify(r2);
    expect(t).not.toContain(String(CHARGE));
    expect(t).not.toContain(String(AGE));
    expect(r2.avant).toBe(Q.blocs[0].type);
    // seuls des petits entiers de structure : objectif, matériel, semaines, séances, minutes, zones
    const nombres = (t.match(/-?\d+(?:\.\d+)?/g) ?? []).map(Number);
    expect(nombres.every((n) => Number.isInteger(n) && n >= 0 && n <= 180)).toBe(true);
  });

  it("groupes connus du serveur ; signature stable, sensible à la langue", () => {
    for (const g of [...r.prio, ...r.exclus]) expect(Object.values(PAT2GRP)).toContain(g);
    expect(signatureResume(resumeBloc(P, P.blocs[0], "fr"))).toBe(signatureResume(r));
    expect(signatureResume(resumeBloc(P, P.blocs[0], "en"))).not.toBe(signatureResume(r));
  });
});

describe("plan3 · textes IA : affichage", () => {
  const P = prog(), b = P.blocs[0], sig = signatureResume(resumeBloc(P, b, "fr"));

  it("sans réponse de l'IA, les modèles s'affichent tout de suite", () => {
    const t = textesAffiches(P, b, sig);
    expect(t).toEqual({ titre: nomBloc(b.type), intro: butBloc(b.type), choix: [], pourquoi: texteRaison(b.raison), ia: false });
    expect(textesModeles(b).titre).toBe(nomBloc(b.type));
  });

  it("les textes de l'IA remplacent les modèles, seulement pour le même résumé", () => {
    const Q = avecTextes(P, b.n, ia(sig));
    expect(textesAffiches(Q, b, sig)).toMatchObject({ titre: "Bâtir la base", ia: true });
    expect(textesAffiches(Q, b, "autre").ia).toBe(false);
    // la suite du programme garde les textes (continuer recopie le programme)
    expect(continuer(Q, [], DEBUT + 9 * 7 * 864e5).textes?.["1"]?.titre).toBe("Bâtir la base");
  });

  it("fusion multi-appareils : les textes des deux sauvegardes sont réunis", () => {
    const a = avecTextes(P, 1, ia("a")), c = avecTextes(P, 2, ia("c"));
    const f = fusionnerProg(a, c)!;
    expect(Object.keys(f.textes ?? {}).sort()).toEqual(["1", "2"]);
    expect(fusionnerProg(P, P)!.textes).toBeUndefined();
  });

  it("réponse vérifiée : trois choix, textes bornés, sans balise", () => {
    expect(lireTextes({ ...ia(""), choix: [] }, "s")).toBeNull();
    expect(lireTextes(null, "s")).toBeNull();
    const l = lireTextes({ ...ia(""), titre: "<b>Bloc</b>" }, "s")!;
    expect(l.titre).toBe("bBloc/b");
    expect(l.sig).toBe("s");
  });
});

describe("plan3 · textes IA : un échec ne bloque rien", () => {
  const P = prog(), r = resumeBloc(P, P.blocs[0], "fr");
  const repOk = (j: unknown) => Promise.resolve(new Response(JSON.stringify(j), { status: 200 }));

  it("réponse valide : textes rangés avec la signature du résumé", async () => {
    const appel = vi.fn(() => repOk({ textes: ia("") }));
    const t = await demanderTextes(r, appel);
    expect(t?.sig).toBe(signatureResume(r));
    expect(appel).toHaveBeenCalledTimes(1);
    expect(appel.mock.calls[0]).toBeDefined();
  });

  it("réseau coupé, refus, quota, réponse illisible : null, sans lever ni réessayer", async () => {
    for (const appel of [
      () => Promise.reject(new Error("hors ligne")),
      () => Promise.resolve(new Response("{}", { status: 502 })),
      () => Promise.resolve(new Response("{}", { status: 429 })),
      () => Promise.resolve(new Response("pas du json", { status: 200 })),
      () => repOk({ textes: { titre: "x" } }),
    ]) {
      const f = vi.fn(appel);
      await expect(demanderTextes(r, f)).resolves.toBeNull();
      expect(f).toHaveBeenCalledTimes(1);
    }
  });

  it("serveur muet : abandon au bout du délai", async () => {
    vi.useFakeTimers();
    let signal: AbortSignal | undefined;
    const p = demanderTextes(r, (_c, s) => { signal = s; return new Promise<Response>(() => {}); }, 30000);
    await vi.advanceTimersByTimeAsync(30000);
    await expect(p).resolves.toBeNull();
    expect(signal?.aborted).toBe(true);
    vi.useRealTimers();
  });
});

/* Oxa Plan v3, lot 5 : ce que font les écrans (lib/logic/plan3/programme.ts) et la clé des séances v3
   dans le journal (lib/logic/cle-seance.ts). */
import { describe, expect, it } from "vitest";
import { jourDe, type LigneHist } from "@/lib/logic/historique";
import { seanceDeCle } from "@/lib/logic/cle-seance";
import { etapeSuivante, SEMAINE_MS } from "@/lib/logic/plan3/blocs";
import { construireBloc, type ProfilPlan, type Prog } from "@/lib/logic/plan3";
import { cleSeance } from "@/lib/logic/plan3/seance-jour";
import { changerDispo, clesExercices, continuer, faitesSemaine, seanceV3, vueProgramme } from "@/lib/logic/plan3/programme";
import { texteRepos } from "@/lib/logic/plan3/libelles";
import { secondesDe } from "@/lib/logic/core";

const profil = (o: Partial<ProfilPlan> = {}): ProfilPlan => ({
  objectif: 0, niveau: "intermediaire", materiel: 0, acc: [], barre: true, blessures: [], exclus: [], prio: [], ...o,
});
const JOUR = 864e5;
/** Lundi 5 janvier 2026, 8 h. */
const DEBUT = new Date(2026, 0, 5, 8).getTime();

function prog(o: Partial<ProfilPlan> = {}, jours = [0, 2, 4], duree = 60): Prog {
  const p = profil(o);
  return { v: 3, cree: DEBUT, profil: p, jours, duree, blocs: [construireBloc(p, { n: 1, debut: DEBUT, jours, duree })] };
}
/** Une séance faite : ligne d'historique avec un 1RM pour chaque exercice. */
const faite = (P: Prog, semaine: number, i: number, ts: number, rm = 100): LigneHist => {
  const s = P.blocs.at(-1)!.seances[i];
  return { d: jourDe(ts), s: cleSeance(P.blocs.at(-1)!.n, semaine, i), nom: "", vol: 1, ser: 3, ts, ex: Object.fromEntries(s.ex.map((l) => [l.id, [rm, 0, rm / 1.27, 8, 3]])) };
};

describe("plan3 · clé des séances dans le journal", () => {
  it("v3 : quatre morceaux ; plan v2 et séances libres inchangés", () => {
    expect(seanceDeCle("v3|2|3|1|4")).toBe("v3|2|3|1");
    expect(seanceDeCle("v3|2|3|1|4")).toBe(cleSeance(2, 3, 1));
    expect(seanceDeCle("3|1|4")).toBe("3|1");
    expect(seanceDeCle("L|0|2")).toBe("L|0");
    expect(seanceDeCle("L|0|a2")).toBe("L|0");
    expect(clesExercices(1, 2, 0, 2)).toEqual(["v3|1|2|0|0", "v3|1|2|0|1"]);
  });
  it("le repos s'écrit comme le lit le minuteur", () => {
    for (const s of [45, 60, 90, 135, 150, 180]) expect(secondesDe(texteRepos(s))).toBe(s);
  });
});

describe("plan3 · écran du programme", () => {
  it("semaine en cours, séance du jour, séances faites", () => {
    const P = prog();
    let v = vueProgramme(P, [], DEBUT);
    expect(v.semaine).toBe(1);
    expect(v.fini).toBe(false);
    expect(v.seances).toHaveLength(3);
    expect(v.jour?.index).toBe(0);
    const H = [faite(P, 1, 0, DEBUT + 3600e3)];
    v = vueProgramme(P, H, DEBUT + 2 * JOUR);
    expect([...v.faites]).toEqual([0]);
    expect(v.jour?.index).toBe(1);
    expect(faitesSemaine(P.blocs[0], 2, H).size).toBe(0);
  });

  it("une séance commencée ne change pas pendant qu'on la fait, et garde sa version courte", () => {
    const P = prog();
    const avant = seanceV3(P, [], DEBUT, 1, 0, 30)!;
    const pendant = seanceV3(P, [faite(P, 1, 0, DEBUT + 600e3)], DEBUT + 1200e3, 1, 0, 30)!;
    expect(pendant.seance.ex.map((l) => l.id)).toEqual(avant.seance.ex.map((l) => l.id));
    expect(avant.courte?.minutes).toBe(30);
    // les principaux restent
    const pr = (s: typeof avant) => s.seance.ex.filter((l) => l.role === "principal" || l.role === "lourd").length;
    expect(pr(avant)).toBeGreaterThan(0);
    expect(avant.seance.ex.length).toBeLessThanOrEqual(seanceV3(P, [], DEBUT, 1, 0)!.seance.ex.length);
    // une autre semaine que la semaine en cours : rien
    expect(seanceV3(P, [], DEBUT, 2, 0)).toBeNull();
  });

  it("fin de bloc : bilan figé, bloc suivant avec ses réglages changés", () => {
    const P = prog();
    const b = P.blocs[0], fin = DEBUT + b.semaines * SEMAINE_MS + JOUR;
    const H: LigneHist[] = [];
    for (let w = 1; w <= b.semaines; w++) b.seances.forEach((s, i) => H.push(faite(P, w, i, DEBUT + (w - 1) * SEMAINE_MS + s.jour * JOUR, 100 + w * 3)));
    expect(vueProgramme(P, H, fin).fini).toBe(true);
    const Q = continuer(P, H, fin, { changements: { jours: [0, 1, 3, 4], duree: 45, objectif: 1 } });
    expect(Q.blocs).toHaveLength(2);
    expect(Q.blocs[0].fin?.bilan.assiduite.faites).toBe(b.semaines * 3);
    expect(Q.blocs[0].fin?.bilan.progres.length).toBeGreaterThan(0);
    expect(Q.jours).toEqual([0, 1, 3, 4]);
    expect(Q.duree).toBe(45);
    expect(Q.profil.objectif).toBe(1);
    expect(Q.blocs[1]).toMatchObject({ n: 2, debut: fin, type: etapeSuivante(Q.profil, P.blocs).type });
    expect(Q.blocs[1].seances).toHaveLength(4);
    expect(vueProgramme(Q, H, fin).fini).toBe(false);
    // déterministe
    expect(continuer(P, H, fin, { changements: { jours: [0, 1, 3, 4], duree: 45, objectif: 1 } })).toEqual(Q);
  });

  it("allègement anticipé accepté : le bloc en cours se clôt, une semaine d'allègement suit", () => {
    const P = prog(), t = DEBUT + 2 * SEMAINE_MS;
    const Q = continuer(P, [], t, { choix: { type: "allegement" } });
    expect(Q.blocs[0].fin?.quand).toBe(t);
    expect(Q.blocs[1]).toMatchObject({ type: "allegement", semaines: 1 });
  });

  it("moins de jours en cours de bloc : même type, les semaines qui restaient, mêmes principaux si possible", () => {
    const P = prog({}, [0, 2, 4]), b = P.blocs[0], t = DEBUT + 2 * SEMAINE_MS;
    const Q = changerDispo(P, [], t, { jours: [0, 3] });
    expect(Q.jours).toEqual([0, 3]);
    expect(Q.blocs[1]).toMatchObject({ n: 2, type: b.type, semaines: b.semaines - 2, raison: "choix", debut: t });
    expect(Q.blocs[1].seances).toHaveLength(2);
    expect(Q.blocs[0].fin).toBeDefined();
    // les semaines d'avant ne comptent pas contre les nouveaux jours
    const H = [faite(P, 1, 0, DEBUT), faite(P, 2, 0, DEBUT + 7 * JOUR)];
    expect(vueProgramme(Q, H, t + 3 * JOUR).propositions.some((d) => d.k === "assiduite")).toBe(false);
    const pr = (x: typeof b) => new Set(x.seances.flatMap((s) => s.ex.filter((l) => l.role === "principal" || l.role === "lourd").map((l) => l.id)));
    const avant = pr(b), apres = [...pr(Q.blocs[1])];
    expect(apres.filter((id) => avant.has(id)).length).toBeGreaterThan(0);
    const R = changerDispo(P, [], t, { duree: 45 });
    expect(R.duree).toBe(45);
    expect(R.jours).toEqual([0, 2, 4]);
  });

  it("pause de plus de 10 jours : reprise proposée et séance allégée", () => {
    const P = prog(), H = [faite(P, 1, 0, DEBUT + 3600e3)];
    const t = DEBUT + 15 * JOUR;
    const v = vueProgramme(P, H, t);
    expect(v.propositions[0]).toEqual({ k: "reprise" });
    expect(v.jour?.reprise).toBe(true);
  });
});

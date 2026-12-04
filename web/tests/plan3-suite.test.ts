/* Oxa Plan v3, lot 3 : blocs (enchaînement), ajustement (signaux → décisions), séance du jour
   (lib/logic/plan3). Historiques simulés, puis fixtures JSON (tests/fixtures/plan3/), rejouées plus tard
   par le portage Flutter. Régénérer après un changement voulu :
   MAJ_FIXTURES=1 npx vitest run tests/plan3-suite.test.ts */
import { describe, expect, it } from "vitest";
import { existsSync, readFileSync, writeFileSync } from "node:fs";
import { join } from "node:path";
import { jourDe, type LigneHist, type PerfEx } from "@/lib/logic/historique";
import { assiduite, decisions, enBaisse, seancesDures, signaux, stagne } from "@/lib/logic/plan3/ajustement";
import { blocFini, etapeSuivante, principauxDuBloc, SEMAINE_MS, semaineDuBloc } from "@/lib/logic/plan3/blocs";
import { DUREES_SEANCE, SEMAINES_BLOC } from "@/lib/logic/plan3/constantes";
import { bilanBloc, blocSuivant, construireBloc, dureeSeance, typeDepart, type Bloc, type ProfilPlan, type Prog } from "@/lib/logic/plan3";
import { musclesDe } from "@/lib/logic/plan3/selection";
import { cleSeance, seanceDuJour } from "@/lib/logic/plan3/seance-jour";
import { tientDans } from "@/lib/logic/plan3/temps";

const DIR = join(__dirname, "fixtures/plan3");
function fixture(nom: string, valeur: unknown) {
  const f = join(DIR, nom);
  if (process.env.MAJ_FIXTURES || !existsSync(f)) writeFileSync(f, JSON.stringify(valeur, null, 1) + "\n");
  expect(valeur).toEqual(JSON.parse(readFileSync(f, "utf8")));
}

const profil = (o: Partial<ProfilPlan> = {}): ProfilPlan => ({
  objectif: 0, niveau: "intermediaire", materiel: 0, acc: [], barre: true, blessures: [], exclus: [], prio: [], ...o,
});
const JOUR = 864e5;
/** Lundi 5 janvier 2026, 8 h (heure locale). */
const DEBUT = new Date(2026, 0, 5, 8).getTime();
const JOURS = [0, 2, 4];

/** Historique simulé d'un bloc : chaque séance de chaque semaine faite (sauf `sauter`), les principaux
    avec un 1RM donné par `rm(id, k)` (k : rang de la séance pour cet exercice) et un ressenti. */
function histo(b: Bloc, o: { semaines: number; rm: (id: string, k: number) => number; sauter?: (w: number, i: number) => boolean; dur?: (w: number) => boolean }): LigneHist[] {
  const H: LigneHist[] = [], vus: Record<string, number> = {};
  for (let w = 1; w <= o.semaines; w++)
    b.seances.forEach((s, i) => {
      if (o.sauter?.(w, i)) return;
      const ts = b.debut + (w - 1) * SEMAINE_MS + s.jour * JOUR + 3600e3;
      const ex: Record<string, PerfEx> = {};
      for (const l of s.ex) {
        const k = (vus[l.id] = (vus[l.id] ?? -1) + 1);
        const rm = l.role === "principal" || l.role === "lourd" ? o.rm(l.id, k) : 0;
        ex[l.id] = [rm, 1000, rm ? Math.round(rm / 1.27) : 0, 8, l.series];
      }
      H.push({
        d: jourDe(ts), s: cleSeance(b.n, w, i), nom: s.type, vol: 0, ser: 0, ts, ex,
        det: s.ex.map((l) => ({ id: l.id, s: [], f: o.dur?.(w) ? 2 : 1 })),
      });
    });
  return H;
}
const ligne = (d: string, ex: Record<string, number>, f?: number): LigneHist =>
  ({ d, s: "L|0", nom: "", vol: 0, ser: 0, ex: Object.fromEntries(Object.entries(ex).map(([id, rm]) => [id, [rm, 0, 0, 0, 3]])), det: f === undefined ? undefined : [{ id: "x", s: [], f }] });

/* ---------------- blocs ---------------- */

describe("plan3 · enchaînement des blocs", () => {
  it("par objectif : fondation pour un débutant, puis le cycle de l'objectif, qui recommence", () => {
    const r: Record<string, string[]> = {};
    for (const objectif of [0, 1, 2, 3])
      for (const niveau of ["debutant", "intermediaire"] as const) {
        const p = profil({ objectif, niveau }), blocs: Pick<Bloc, "type">[] = [], suite: string[] = [];
        for (let k = 0; k < 7; k++) { const e = etapeSuivante(p, blocs); blocs.push({ type: e.type }); suite.push(`${e.type}:${e.semaines}`); }
        r[`${objectif}-${niveau}`] = suite;
        expect(suite[0].split(":")[0]).toBe(typeDepart(p));
        if (niveau === "debutant") expect(suite.slice(1).some((x) => x.startsWith("fondation"))).toBe(false);
      }
    expect(r["0-intermediaire"].slice(0, 4)).toEqual(["hypertrophie:5", "hypertrophie:5", "force:4", "hypertrophie:5"]);
    expect(r["0-debutant"].slice(0, 3)).toEqual(["fondation:4", "hypertrophie:5", "hypertrophie:5"]);
    expect(r["1-intermediaire"][0]).toBe("force:5");
    fixture("enchainement.json", r);
  });

  it("allègement et maintien ne font pas avancer le cycle", () => {
    const p = profil();
    expect(etapeSuivante(p, [{ type: "hypertrophie" }, { type: "allegement" }, { type: "maintien" }]).type).toBe("hypertrophie");
    expect(etapeSuivante(p, [{ type: "hypertrophie" }, { type: "hypertrophie" }, { type: "allegement" }]).type).toBe("force");
  });

  it("semaine du bloc et fin", () => {
    const b = { debut: DEBUT, semaines: 5 };
    expect(semaineDuBloc(b, DEBUT)).toBe(1);
    expect(semaineDuBloc(b, DEBUT + 6 * JOUR)).toBe(1);
    expect(semaineDuBloc(b, DEBUT + 7 * JOUR)).toBe(2);
    expect(blocFini(b, DEBUT + 34 * JOUR)).toBe(false);
    expect(blocFini(b, DEBUT + 35 * JOUR)).toBe(true);
  });
});

/* ---------------- signaux ---------------- */

describe("plan3 · signaux", () => {
  const jours = (n: number) => Array.from({ length: n }, (_, i) => jourDe(DEBUT + i * 2 * JOUR));
  it("stagnation : 3 séances sans dépasser les précédentes", () => {
    const d = jours(6);
    const plat = [100, 102, 104, 104, 103, 104].map((rm, i) => ligne(d[i], { dc: rm }));
    const monte = [100, 102, 104, 104, 103, 106].map((rm, i) => ligne(d[i], { dc: rm }));
    expect(stagne(plat, "dc")).toBe(true);
    expect(stagne(monte, "dc")).toBe(false);
    expect(stagne(plat.slice(0, 3), "dc")).toBe(false); // pas assez de séances
  });

  it("fatigue : baisse de plus de 5 % sur 2 séances, ou 2 séances « dur » d'affilée", () => {
    const d = jours(5);
    expect(enBaisse([100, 102, 104, 98, 97].map((rm, i) => ligne(d[i], { dc: rm })), "dc")).toBe(true);
    expect(enBaisse([100, 102, 104, 98, 100].map((rm, i) => ligne(d[i], { dc: rm })), "dc")).toBe(false);
    expect(seancesDures([ligne(d[0], {}, 1), ligne(d[1], {}, 2), ligne(d[2], {}, 2)])).toBe(true);
    expect(seancesDures([ligne(d[0], {}, 2), ligne(d[1], {}, 2), ligne(d[2], {}, 1)])).toBe(false);
  });

  it("assiduité sur 2 semaines et pause", () => {
    const maintenant = DEBUT + 21 * JOUR; // lundi de la 4e semaine
    const tout = Array.from({ length: 21 }, (_, i) => jourDe(DEBUT + i * JOUR)).filter((_, i) => JOURS.includes(i % 7));
    const H = tout.map((d) => ligne(d, {}));
    expect(assiduite(H, JOURS, DEBUT, maintenant)).toEqual({ faites: 6, prevues: 6, part: 1 });
    const moitie = H.filter((_, i) => i % 2 === 0);
    expect(assiduite(moitie, JOURS, DEBUT, maintenant).part).toBeLessThan(0.7);
    // programme commencé il y a moins de 2 semaines : pas encore de jugement
    expect(assiduite(H, JOURS, DEBUT + 14 * JOUR, maintenant).part).toBeNull();
    const s = signaux({ H: moitie, principaux: [], jours: JOURS, depuis: DEBUT, maintenant });
    expect(decisions(s, { jours: JOURS, duree: 60 })).toEqual([{ k: "assiduite", jours: 2, duree: 45 }]);
    const pause = signaux({ H, principaux: [], jours: JOURS, depuis: DEBUT, maintenant: maintenant + 12 * JOUR });
    expect(pause.pause).toBe(true);
    expect(decisions(pause, { jours: JOURS, duree: 60 })[0]).toEqual({ k: "reprise" });
  });
});

/* ---------------- fin de bloc et bloc suivant ---------------- */

describe("plan3 · bilan et bloc suivant", () => {
  const p = profil({ prio: ["Dos"] });
  const b1 = construireBloc(p, { n: 1, debut: DEBUT, jours: JOURS, duree: 60 });
  const prog: Prog = { v: 3, cree: DEBUT, profil: p, jours: JOURS, duree: 60, blocs: [b1] };
  const fin = DEBUT + b1.semaines * SEMAINE_MS;
  const P = principauxDuBloc(b1);

  it("progrès et assiduité → cibles des prioritaires en hausse", () => {
    const H = histo(b1, { semaines: b1.semaines, rm: (_, k) => 80 + 2 * k });
    const bilan = bilanBloc(b1, p, 60, H, fin);
    expect(bilan.assiduite).toEqual({ faites: 15, prevues: 15 });
    expect(bilan.progres.length).toBe(P.length);
    expect(bilan.progres.every((x) => x.pct > 0)).toBe(true);
    expect(bilan.stagnants).toEqual([]);
    expect(bilan.fatigue).toBe(false);
    for (const m of ["pec", "dorsal", "quadri"] as const) expect(bilan.volume.realise[m]).toBeGreaterThan(0);
    const b2 = blocSuivant(prog, H, fin);
    expect(b2).toMatchObject({ n: 2, type: "hypertrophie", raison: "progres", evol: 2, debut: fin });
    for (const m of musclesDe(p.prio)) expect(b2.cibles[m][0]).toBeGreaterThan(b1.cibles[m][0]);
    expect(b2.cibles.pec).toEqual(b1.cibles.pec);
    fixture("bilan-progres.json", bilan);
  });

  it("stagnation → le principal qui stagne change au bloc suivant", () => {
    const X = P[0];
    const H = histo(b1, { semaines: b1.semaines, rm: (id, k) => (id === X ? 100 : 80 + 2 * k) });
    expect(bilanBloc(b1, p, 60, H, fin).stagnants).toEqual([X]);
    const b2 = blocSuivant(prog, H, fin);
    expect(b2.raison).toBe("stagnation");
    expect(principauxDuBloc(b2)).not.toContain(X);
    expect(b2.seances.flatMap((s) => s.ex.map((l) => l.id))).not.toContain(X);
  });

  it("fatigue simulée → allègement anticipé proposé, puis accepté", () => {
    const mi = DEBUT + 3 * SEMAINE_MS; // fin de la 3e semaine
    const H = histo(b1, { semaines: 3, rm: (_, k) => (k < 1 ? 80 : 70), dur: (w) => w === 3 });
    const s = signaux({ H, principaux: P, jours: JOURS, depuis: DEBUT, maintenant: mi });
    expect(s.fatigue).toBe(true);
    expect(s.dures).toBe(true);
    expect(s.enBaisse.length).toBeGreaterThan(0);
    expect(decisions(s, { jours: JOURS, duree: 60 })).toContainEqual({ k: "allegement" });
    const all = blocSuivant(prog, H, mi, { type: "allegement" });
    expect(all).toMatchObject({ type: "allegement", semaines: 1, raison: "fatigue", n: 2 });
    // sans l'accepter, le bloc suivant retire des séries partout
    const b2 = blocSuivant(prog, H, mi);
    expect(b2.raison).toBe("fatigue");
    expect(b2.cibles.pec[1]).toBe(b1.cibles.pec[1] - 2);
    // après l'allègement, le cycle reprend là où il en était
    expect(blocSuivant({ ...prog, blocs: [b1, all] }, H, mi + SEMAINE_MS).type).toBe("hypertrophie");
  });

  it("pause de plus de 10 jours → bloc de reprise allégé", () => {
    const H = histo(b1, { semaines: 2, rm: (_, k) => 80 + k });
    const b2 = blocSuivant(prog, H, DEBUT + 4 * SEMAINE_MS);
    expect(b2).toMatchObject({ type: "allegement", semaines: 1, raison: "pause" });
  });

  it("maintien choisi : durée bornée, cibles réduites", () => {
    const b2 = blocSuivant(prog, [], fin, { type: "maintien", semaines: 20 });
    expect(b2).toMatchObject({ type: "maintien", semaines: 12, raison: "choix" });
    expect(b2.cibles.pec[1]).toBeLessThan(b1.cibles.pec[1]);
  });

  it("déterministe", () => {
    const H = histo(b1, { semaines: b1.semaines, rm: (_, k) => 80 + 2 * k });
    expect(blocSuivant(prog, H, fin)).toEqual(blocSuivant(structuredClone(prog), structuredClone(H), fin));
  });
});

/* ---------------- séance du jour ---------------- */

describe("plan3 · séance du jour", () => {
  const p = profil();
  const b = construireBloc(p, { n: 1, debut: DEBUT, jours: JOURS, duree: 75 });

  it("la première séance de la semaine pas encore faite ; une séance ratée ne décale pas tout", () => {
    expect(seanceDuJour(b, p, 75, [], DEBUT)).toMatchObject({ semaine: 1, index: 0, prevue: true });
    // lundi raté : mercredi, la séance A est toujours proposée (pas prévue ce jour-là)
    expect(seanceDuJour(b, p, 75, [], DEBUT + 2 * JOUR)).toMatchObject({ index: 0, prevue: false });
    const H = histo(b, { semaines: 1, rm: () => 80, sauter: (_, i) => i === 1 });
    expect(seanceDuJour(b, p, 75, H, DEBUT + 6 * JOUR)?.index).toBe(1);
    expect(seanceDuJour(b, p, 75, histo(b, { semaines: 1, rm: () => 80 }), DEBUT + 6 * JOUR)).toBeNull();
    expect(seanceDuJour(b, p, 75, [], DEBUT + b.semaines * SEMAINE_MS)).toBeNull();
  });

  it("« j'ai moins de temps » : la séance tient dans le temps et garde ses principaux", () => {
    for (const duree of [60, 75, 90])
      for (const [k, P] of [profil(), profil({ objectif: 1 }), profil({ niveau: "debutant", materiel: 2 }), profil({ niveau: "confirme", prio: ["Bras"] })].entries())
        for (const jours of [[0, 3], JOURS, [0, 1, 3, 4], [0, 1, 2, 3, 4, 5]]) {
          const B = construireBloc(P, { n: 1, debut: DEBUT, jours, duree });
          for (let i = 0; i < B.seances.length; i++) {
            const H = histo(B, { semaines: 1, rm: () => 80, sauter: (_, j) => j >= i }).filter((l) => l.d < jourDe(DEBUT + 7 * JOUR));
            const maintenant = DEBUT + 6 * JOUR;
            for (const minutes of DUREES_SEANCE.filter((m) => m < duree)) {
              const sj = seanceDuJour(B, P, duree, H, maintenant, minutes)!;
              const nom = `${k} ${duree} ${jours.length}j séance ${i} → ${minutes} min`;
              expect(sj.index, nom).toBe(i);
              expect(tientDans(dureeSeance(sj.seance.ex), minutes), nom).toBe(true);
              const avant = B.seances[i].ex.filter((l) => l.role === "principal" || l.role === "lourd").map((l) => l.id);
              expect(sj.seance.ex.map((l) => l.id), nom).toEqual(expect.arrayContaining(avant));
              expect(sj.courte?.retires.every((id) => !avant.includes(id)), nom).toBe(true);
            }
          }
        }
  });

  it("coupe d'abord l'accessoire le moins utile pour le volume de la semaine", () => {
    const sj = seanceDuJour(b, p, 75, [], DEBUT, 30)!;
    fixture("seance-jour-30.json", { bloc: b.seances[0].ex.map((l) => [l.id, l.role, l.series]), courte: sj });
  });

  it("reprise après une pause : dosée en allègement", () => {
    const H = histo(b, { semaines: 1, rm: () => 80 });
    const sj = seanceDuJour(b, p, 75, H, DEBUT + 3 * SEMAINE_MS)!;
    expect(sj.reprise).toBe(true);
    expect(sj.seance.ex.every((l) => l.dose.rir === 4)).toBe(true);
    expect(sj.seance.ex[0].dose.series).toBeLessThan(b.seances[0].ex[0].series);
  });

  it("semaine d'allègement du bloc : séries réduites, pas de double réduction", () => {
    const w = b.semaines, t = DEBUT + (w - 1) * SEMAINE_MS;
    const sj = seanceDuJour(b, p, 75, histo(b, { semaines: w - 1, rm: () => 80 }), t)!;
    expect(sj.semaine).toBe(w);
    expect(sj.reprise).toBeUndefined();
    expect(sj.seance.ex[0].dose.series).toBe(Math.max(1, Math.round(b.seances[0].ex[0].series * 0.6)));
    expect(SEMAINES_BLOC.hypertrophie).toBe(w);
  });
});

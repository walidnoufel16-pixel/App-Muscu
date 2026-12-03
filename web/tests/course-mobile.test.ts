/* La référence des tests Flutter d'Oxa Run (mobile/test/course_site.json) : ce que la logique du site
   (lib/logic/course.ts, poserPlan d'agenda.ts) calcule pour les allures, les plans semaine par semaine,
   l'adaptation, la modification d'un plan, la forme du moment et l'agenda. Le test Dart
   (mobile/test/course_test.dart) vérifie que l'appli calcule la même chose. Ce test échoue si la référence
   n'est plus à jour : la régénérer avec ECRIRE_REFERENCE=1 npx vitest run tests/course-mobile.test.ts, puis
   reporter le changement de logique dans mobile/lib/logique/course.dart. */
import { describe, expect, it } from "vitest";
import fs from "node:fs";
import path from "node:path";
import {
  adapter, allures, ATELIERS, avertissement, calendrier, chronoPrevu, chronoTxt, consigneAtelier, datesDuPlan, decalerCle, estimation, genererPlan, joursAvantCourse,
  minutesSemaine, modifierPlan, objectifChrono, plageFacile, allureTxt, reprendre, riegel, seancesRenfo, seancesRenfoHyrox, semaineDe, tempsAteliers, tempsPrevu, vdot,
  vdotActuel, vdotDe, type ObjectifCourse, type PlanCourse, type SemaineCourse, type Sortie,
} from "@/lib/logic/course";
import { dureeTotale } from "@/lib/logic/cardio";
import { poserPlan, type Prevu } from "@/lib/logic/agenda";

process.env.TZ = "UTC";
const FICHIER = path.join(__dirname, "../../mobile/test/course_site.json");
const AUJ = "2026-10-05";

const plan = (x: Partial<PlanCourse> = {}): PlanCourse => {
  const c = calendrier(x.obj ?? "semi", x.date ?? "2027-03-07", AUJ);
  return { obj: "semi", date: "2027-03-07", debut: c.debut, jours: 4, renfo: 1, ref: { km: 10, sec: 50 * 60 }, pauses: [], ajust: {}, cree: AUJ, ...x };
};
const copie = <T,>(x: T): T => JSON.parse(JSON.stringify(x));
/* les phases d'une séance, en entier pour quelques plans, résumées pour les autres (la référence reste légère) :
   leur nombre, leur durée totale, les deux premières et la dernière */
const resumer = (S: SemaineCourse[], entier: boolean) => entier ? S : S.map((W) => ({ ...W, seances: W.seances.map((x) => !x.phases ? x : {
  ...x, phases: { n: x.phases.length, total: dureeTotale(x.phases), debut: x.phases.slice(0, 2), fin: x.phases.at(-1) },
}) }));

function reference() {
  const OBJ: ObjectifCourse[] = ["10k", "semi", "marathon", "hyrox"];
  const V = [20, 30, 34.5, 38, 43.6, 50, 62.3, 80];
  const perfs: [number, number][] = [[5, 1197], [5, 1800], [10, 3000], [10, 2400], [21.0975, 6180], [42.195, 14400], [3, 900]];

  /* plans : les cas du préparateur (4 objectifs × 3 sorties avec chrono ou 5 sorties en débutant), puis des réglages particuliers */
  const plans: PlanCourse[] = [];
  for (const obj of OBJ) for (const [jours, ref] of [[3, { km: 21.0975, sec: 103 * 60 }], [5, null]] as const) plans.push(plan({ obj, jours, ref, date: "2027-05-02" }));
  plans.push(
    plan(),
    plan({ jours: 4, renfo: 2 }),
    plan({ obj: "marathon", date: "2027-04-11", ref: null }),
    plan({ obj: "marathon", date: "2027-04-11", ref: { km: 10, sec: 60 * 60 } }),
    plan({ obj: "marathon", date: "2027-01-03", ref: { km: 10, sec: 45 * 60 } }), // moins de 14 semaines
    plan({ obj: "10k", date: "2027-02-14", marche: true, ref: null }),
    plan({ obj: "semi", date: "2027-03-07", marche: true, ref: null, jours: 5, renfo: 2 }),
    plan({ obj: "hyrox", date: "2027-01-10", cat: "h", salle: true }),
    plan({ obj: "hyrox", date: "2027-01-10", cat: "f", salle: false, renfo: 2, jours: 5 }),
    plan({ obj: "hyrox", date: "2026-12-20", cat: "f", salle: true, ref: null, jours: 3 }),
    plan({ ajust: { 3: 0.8, 4: 0.9, 9: 0.6 } }),
    plan({ obj: "10k", date: "2026-11-01", ref: { km: 5, sec: 22 * 60 } }), // préparation courte
    plan({ obj: "10k", date: "2026-10-11" }), // une seule semaine
    plan({ jsem: [0, 2, 4, 5], jours: 4 }),
    plan({ jsem: [6, 1, 6], jours: 3, obj: "10k", date: "2027-01-31" }),
  );

  /* plans dont les phases sont gardées en entier : semi, course-marche, Hyrox sans machines */
  const ENTIERS = [8, 13, 16];

  /* adaptation et reprise, enchaînées sur un même plan */
  const pa = plan(), N = genererPlan(pa).length;
  const adaptations = [
    [3, { rpe: 9 }], [3, { rpe: 6, douleur: true }], [5, { rpe: 6 }], [6, { rpe: 9, douleur: false }], [6, { rpe: 10 }], [7, { rpe: 4, douleur: true }],
  ].map(([k, s]) => adapter(pa, k as number, s as Pick<Sortie, "rpe" | "douleur">));
  const reprises: { pauses: PlanCourse["pauses"]; auj: string; msg: string; ajust: PlanCourse["ajust"] }[] = [];
  for (const [de, a] of [["2026-11-02", "2026-11-12"], ["2026-11-02", "2026-11-04"], ["2026-11-02", "2026-11-09"], ["2026-11-02", "2026-11-23"], ["2027-01-20", "2027-02-20"], ["2026-12-01", "2026-12-05"]]) {
    const p = plan();
    p.pauses.push({ de: "2026-10-12", a: "2026-10-14" }, { de });
    const msg = reprendre(p, a, N);
    reprises.push({ pauses: p.pauses, auj: a, msg, ajust: p.ajust });
  }
  const sansPause = plan();
  reprises.push({ pauses: sansPause.pauses, auj: "2026-11-12", msg: reprendre(sansPause, "2026-11-12", N), ajust: sansPause.ajust });

  /* modification d'un plan en cours */
  const h = plan({ obj: "hyrox", date: "2027-01-10", cat: "h", salle: true, pauses: [{ de: "2026-11-20", a: "2026-11-25" }], ajust: { 0: 0.9, 3: 0.8 }, marche: true });
  const c2 = calendrier("hyrox", "2027-01-24", AUJ), c3 = calendrier("semi", "2027-02-07", AUJ);
  const modifs = [
    modifierPlan(copie(h), { obj: "hyrox", date: h.date, debut: h.debut, jours: 3, renfo: 2, ref: h.ref, cat: "f", salle: false }),
    modifierPlan(copie(h), { obj: "hyrox", date: "2027-01-24", debut: c2.debut, jours: h.jours, renfo: h.renfo, ref: h.ref, marche: false, jsem: [1, 3, 6, 5] }),
    modifierPlan(copie(h), { obj: "10k", date: h.date, debut: h.debut, jours: 4, renfo: 1, ref: null, cat: "h", salle: true, marche: true }),
    modifierPlan(copie(plan()), { obj: "semi", date: "2027-02-07", debut: c3.debut, jours: 5, renfo: 0, ref: { km: 5, sec: 1300 } }),
  ];
  const cles = [["2|1", 0], ["2|1", 2], ["0|0", -1], ["3|4", -3], ["5|2", -2], [undefined, 3], ["", 2]].map(([c, d]) => [c ?? null, d, decalerCle(c as string | undefined, d as number) ?? null]);

  /* forme du moment et chrono estimé */
  const sorties: Sortie[][] = [
    [],
    [{ d: "2027-01-18", km: 5, sec: 21 * 60, rpe: 9, s: "3|0" }],
    [{ d: "2027-01-18", km: 5, sec: 15 * 60, rpe: 9 }],
    [{ d: "2027-01-18", km: 10, sec: 70 * 60, rpe: 8 }],
    [{ d: "2027-01-18", km: 8, sec: 35 * 60, rpe: 4 }],
    [{ d: "2026-11-01", km: 12, sec: 12 * 300, rpe: 7 }, { d: "2027-01-10", km: 6, sec: 6 * 280, rpe: 7 }, { d: "2027-01-25", km: 10, sec: 2500, rpe: 9 }],
    [{ d: "2027-01-19", km: 21.1, sec: 6000, rpe: 9, course: true }, { d: "2027-01-12", km: 4.9, sec: 1000, rpe: 10 }, { d: "2027-01-12", km: 7, sec: 0, rpe: 10 }],
  ];
  const formes = [plan({ ref: { km: 21.0975, sec: 103 * 60 } }), plan({ ref: null }), plan({ obj: "hyrox", ref: { km: 10, sec: 3000 } }), plan({ obj: "marathon", ref: { km: 42.195, sec: 4 * 3600 } })]
    .map((p) => ({ p, r: sorties.map((S) => ({ V: vdotActuel(p, S, "2027-01-20"), est: estimation(p, S, "2027-01-20") })) }));

  /* agenda : le plan posé, à partir d'un agenda qui a déjà des prévus (dont une sortie placée à la main et une du plan) */
  const pp = plan({ jsem: [1, 3, 5, 6] });
  const D = datesDuPlan(pp);
  const E = {
    COURSE: pp,
    SORTIES: [{ d: "2026-10-13", km: 8, sec: 2800, rpe: 5, s: `${D[3].cle}` }] as Sortie[],
    AGENDA: [
      { id: "a", d: "2026-10-20", nom: "Jambes", quoi: { t: "libre", i: 0 } },
      { id: "b", d: "2026-10-01", nom: "Footing", quoi: { t: "course", cle: "0|1" }, plan: true },
      { id: "c", d: "2026-11-03", nom: "Footing", quoi: { t: "course", cle: "9|9" }, plan: true },
      { id: "d", d: "2026-10-22", nom: "Sortie longue", quoi: { t: "course", cle: D[5].cle } },
    ] as Prevu[],
  };
  poserPlan(E, "2026-10-14");
  const vide = { COURSE: null, SORTIES: [], AGENDA: [{ id: "c", d: "2026-11-03", nom: "Footing", quoi: { t: "course", cle: "9|9" }, plan: true }] as Prevu[] };
  poserPlan(vide, "2026-10-14");

  /* renfo selon le matériel */
  const sansRien = (id: string) => ["fepc", "jsq", "burpsl", "gai", "sqpc", "pont", "ra", "fsaut", "mol1", "pont1", "nord", "plat"].includes(id);

  return {
    auj: AUJ,
    vdot: perfs.map(([km, sec]) => [km, sec, vdot(km, sec)]),
    allures: V.map((v) => ({
      V: v, A: allures(v), t: [5, 10, 21.0975, 42.195].map((km) => tempsPrevu(v, km)), chrono: OBJ.map((o) => chronoPrevu(o, v)), ateliers: tempsAteliers(v),
      textes: [allureTxt(allures(v).seuil), allureTxt(359.6), plageFacile(allures(v)), chronoTxt(chronoPrevu("marathon", v)), chronoTxt(tempsPrevu(v, 5))],
    })),
    riegel: perfs.map(([km, sec]) => [riegel(km, sec, 10), riegel(km, sec, 42.195)]),
    calendrier: OBJ.flatMap((o) => ["2026-10-05", "2026-10-11", "2026-10-19", "2026-12-24", "2027-03-07", "2027-09-30", "2026-09-30"].map((d) => ({ o, d, c: calendrier(o, d, AUJ) }))),
    avertissement: OBJ.flatMap((o) => [null, { km: 5, sec: 1500 }, { km: 10, sec: 3600 }].flatMap((r) => [1, 5, 8, 12, 15, 20].map((n) => avertissement(o, r, n) ?? null))),
    ateliers: ATELIERS.flatMap((a) => [0.5, 0.75, 1].flatMap((part) => [{ cat: "h" as const, salle: true }, { cat: "f" as const, salle: true }, { cat: "h" as const, salle: false }, {}].map((q) => consigneAtelier(a, part, q)))),
    plans: plans.map((p, i) => {
      const S = genererPlan(p);
      return { p, S: resumer(S, ENTIERS.includes(i)), minutes: S.map(minutesSemaine), dates: datesDuPlan(p, S), objectif: objectifChrono(p, S.length), V: vdotDe(p), semaine: ["2026-09-01", AUJ, "2026-12-01", "2027-06-01"].map((j) => semaineDe(p, j, S.length)), J: joursAvantCourse(p, AUJ) };
    }),
    rapide: resumer(genererPlan(plan(), 55.5), false),
    adaptations: { msgs: adaptations.map((m) => m ?? null), ajust: pa.ajust },
    reprises,
    modifs: { avant: h, resultats: modifs },
    cles,
    sorties,
    formes,
    agenda: { plan: pp, sorties: E.SORTIES, apres: E.AGENDA.map(({ id, ...x }) => ({ ...x, id: ["a", "b", "c", "d"].includes(id) ? id : null })), vide: vide.AGENDA },
    renfo: { tout: seancesRenfo(() => true), rien: seancesRenfo(sansRien), hyroxTout: seancesRenfoHyrox(() => true), hyroxRien: seancesRenfoHyrox(sansRien) },
  };
}

describe("référence des tests Flutter d'Oxa Run", () => {
  it("mobile/test/course_site.json est à jour", () => {
    const ref = JSON.parse(JSON.stringify(reference()));
    if (process.env.ECRIRE_REFERENCE) fs.writeFileSync(FICHIER, JSON.stringify(ref) + "\n");
    expect(JSON.parse(fs.readFileSync(FICHIER, "utf8"))).toEqual(ref);
  });
});

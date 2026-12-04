/* Oxa Plan v3, lot 5 : parcours complet derrière l'interrupteur `repere.oxaplan3`.
   Questionnaire → programme (bloc, semaine, séance du jour) → « j'ai moins de temps » → séance (une série
   validée : HIST.s = v3|bloc|semaine|séance) → proposition d'allègement → bilan de bloc → bloc suivant avec
   d'autres jours. Sans l'interrupteur, l'écran v2 est inchangé.
   URL=http://localhost:3000 pour un serveur lancé (next dev), sinon le build statique (out/).
   CAPTURES=dossier pour garder des captures (390 px). */
import { chromium } from "@playwright/test";
import { servir } from "./serveur.mjs";
const U = process.env.URL || (servir(new URL("../../out/", import.meta.url).pathname, 8834), "http://localhost:8834");
const CAP = process.env.CAPTURES;
const JOUR = 864e5;
const base = {
  A: { objectif: 0, regularite: 2, materiel: 0, acc: [], blessure: [], prio: [], miseEnRoute: true },
  SWAP: {}, SWAPP: {}, PLAN: null, FINI: false, wk: 0, day: 0, ts: Date.now(), SEANCES: [], LOG: {}, HIST: [],
};
const b = await chromium.launch({ executablePath: "/opt/pw-browsers/chromium" });
const ok = (c, m) => { console.log(c ? "OK  " : "ÉCHEC", m); if (!c) process.exitCode = 1; };
const errs = [];
async function contexte(etat, v3 = true) {
  const ctx = await b.newContext({ locale: "fr-FR", viewport: { width: 390, height: 844 }, deviceScaleFactor: 2, serviceWorkers: "block" });
  await ctx.addInitScript(([s, v3]) => {
    if (!sessionStorage.vu) {
      localStorage.setItem("palier.state.v1", JSON.stringify(s)); localStorage.setItem("palier.pseudo.v1", "Walid");
      for (const k of ["repere.visite", "repere.visite.seance", "repere.visite.creer", "repere.programme"]) localStorage.setItem(k, "1");
      if (v3) localStorage.setItem("repere.oxaplan3", "1");
      sessionStorage.vu = 1;
    }
  }, [etat, v3]);
  await ctx.route(/supabase\.co/, (r) => r.abort());
  const pg = await ctx.newPage();
  pg.on("pageerror", (x) => errs.push(x.message));
  return [ctx, pg];
}
const cap = async (pg, nom, plein) => { if (CAP) { await pg.waitForTimeout(700); await pg.screenshot({ path: `${CAP}/${nom}.png`, fullPage: !!plein }); } };
const lire = (pg) => pg.evaluate(() => JSON.parse(localStorage.getItem("palier.state.v1")));
const bouton = (pg, nom) => pg.getByRole("button", { name: nom }).first();
const jourDe = (ts) => { const d = new Date(ts), z = (n) => String(n).padStart(2, "0"); return `${d.getFullYear()}-${z(d.getMonth() + 1)}-${z(d.getDate())}`; };

/* 1. questionnaire → programme → moins de temps → séance */
let E;
{
  const [ctx, pg] = await contexte(base);
  await pg.goto(U + "/questionnaire/");
  await bouton(pg, /Prendre du muscle/).click(); await bouton(pg, "Continuer").click();
  for (const j of ["Lun", "Mer", "Ven"]) await bouton(pg, j).click();
  await bouton(pg, "Continuer").click();
  await bouton(pg, /Une à deux fois par semaine/).click(); await bouton(pg, "De 6 mois à 2 ans").click(); await bouton(pg, "Continuer").click();
  await bouton(pg, /Salle complète/).click(); await bouton(pg, "Continuer").click();
  await bouton(pg, "Rien à signaler").click(); await bouton(pg, "Aucun").click(); await bouton(pg, "Continuer").click();
  await bouton(pg, /Un homme/).click(); await bouton(pg, "Continuer").click();
  await bouton(pg, "Créer mon programme").click();
  await pg.waitForURL(/\/entrainement\/programme/, { timeout: 15000 });
  await pg.getByText("Oxa Plan · bloc 1").waitFor({ timeout: 15000 });
  ok(true, "fin du questionnaire → écran du programme");
  ok(await pg.getByText(/Semaine 1 sur \d/).count() > 0, "bloc et semaine affichés");
  await cap(pg, "01-programme");
  await bouton(pg, "30 min").click();
  await pg.getByText(/Les principaux restent/).waitFor();
  ok(true, "« j'ai moins de temps » : version 30 min");
  await cap(pg, "02-moins-de-temps");
  await bouton(pg, "Commencer").click();
  await pg.waitForURL(/v3=1\.1\.0&m=30/, { timeout: 15000 });
  await pg.getByText("Version 30 min : les principaux restent.").waitFor({ timeout: 15000 });
  ok(true, "séance v3 ouverte, raccourcie");
  await cap(pg, "03-seance");
  await bouton(pg, "Valider").click();
  await pg.waitForTimeout(1200);
  E = await lire(pg);
  ok((E.HIST || []).some((l) => l.s === "v3|1|1|0"), "HIST.s = v3|1|1|0 après une série validée");
  ok(Object.keys(E.LOG).some((k) => k.startsWith("v3|1|1|0|")), "journal sous v3|1|1|0|…");
  ok(!!E.A.q3 && E.PROG?.blocs?.length === 1, "réponses v3 et programme gardés");
  await pg.goto(U + "/entrainement/programme/");
  await pg.getByText("Oxa Plan · bloc 1").waitFor();
  await ctx.close();
}

const P = E.PROG, b1 = P.blocs[0];
/* sans badges notés : l'historique simulé ne déclenche pas la fenêtre des succès (motivation.tsx) */
const A = { ...E.A }; delete A.badges;
const decale = (ms) => ({ ...P, cree: P.cree - ms, blocs: [{ ...b1, debut: b1.debut - ms }] });
const ligne = (s, ts, rm, f) => ({
  d: jourDe(ts), s, nom: "", vol: 1000, ser: 9, ts,
  ex: Object.fromEntries(b1.seances[+s.split("|")[3]].ex.map((l) => [l.id, [rm, 1000, Math.round(rm / 1.27), 8, l.series]])),
  det: b1.seances[+s.split("|")[3]].ex.map((l) => ({ id: l.id, s: [[60, 8]], f })),
});

/* 2. proposition : deux séances « dur » d'affilée → allègement proposé, jamais imposé */
{
  const t = Date.now(), H = [ligne("v3|1|1|0", t - 6 * JOUR, 100, 2), ligne("v3|1|1|1", t - 4 * JOUR, 100, 2)];
  const [ctx, pg] = await contexte({ ...base, A, PROG: decale(8 * JOUR), HIST: H });
  await pg.goto(U + "/entrainement/programme/");
  await pg.getByText("Une semaine plus légère ?").waitFor({ timeout: 15000 });
  ok(true, "allègement anticipé proposé");
  await cap(pg, "04-proposition");
  await bouton(pg, "Pas maintenant").click();
  await pg.waitForTimeout(400);
  ok(await pg.getByText("Une semaine plus légère ?").count() === 0, "« Pas maintenant » l'écarte");
  ok((await lire(pg)).PROG.blocs.length === 1, "rien n'est appliqué d'office");
  await ctx.close();
}

/* 3. bilan de bloc → bloc suivant, avec d'autres jours */
{
  const sem = b1.semaines, recul = (sem * 7 + 1) * JOUR, debut = b1.debut - recul, H = [];
  for (let w = 1; w <= sem; w++) b1.seances.forEach((s, i) => H.push(ligne(`v3|1|${w}|${i}`, debut + (w - 1) * 7 * JOUR + i * 2 * JOUR + 3600e3, 80 + w * 3, 1)));
  const [ctx, pg] = await contexte({ ...base, A, PROG: decale(recul), HIST: H });
  await pg.goto(U + "/entrainement/programme/");
  await pg.getByText("Ton bilan").first().waitFor({ timeout: 15000 });
  ok(await pg.getByText(`${H.length}/${H.length}`).count() > 0, "assiduité du bloc");
  ok(await pg.getByText("Tes mouvements principaux").count() > 0, "progrès par principal");
  await cap(pg, "05-bilan");
  await bouton(pg, /Jours et durée/).click();
  await bouton(pg, "Jeu").click();
  await pg.getByText("Avant de continuer").scrollIntoViewIfNeeded();
  await cap(pg, "06-bilan-reglages");
  await bouton(pg, /Commencer le bloc 2/).click();
  await pg.getByText("Oxa Plan · bloc 2").waitFor({ timeout: 15000 });
  const F = await lire(pg);
  ok(F.PROG.blocs.length === 2 && !!F.PROG.blocs[0].fin?.bilan, "bloc 1 clos avec son bilan, bloc 2 en cours");
  ok(F.PROG.jours.join() === "0,2,3,4" && F.PROG.blocs[1].seances.length === 4, "nouveaux jours appliqués");
  ok(F.A.q3.jours.join() === "0,2,3,4", "réponses du questionnaire mises à jour");
  ok(await pg.getByText("Un rythme plus facile à tenir ?").count() === 0, "pas de proposition d'assiduité au début du nouveau bloc");
  await cap(pg, "07-bloc-suivant");
  await ctx.close();
}

/* 4. sans l'interrupteur : la v2, inchangée */
{
  const [ctx, pg] = await contexte({ ...base, A, PROG: P }, false);
  await pg.goto(U + "/entrainement/programme/");
  await pg.getByText("Une douzaine de questions suffisent pour le construire.", { exact: false }).waitFor({ timeout: 15000 });
  ok(await pg.getByText("Oxa Plan · bloc 1").count() === 0, "sans interrupteur : écran v2");
  await ctx.close();
}

ok(!errs.length, "aucune erreur de page" + (errs.length ? " : " + errs.join(" | ") : ""));
await b.close();
process.exit();

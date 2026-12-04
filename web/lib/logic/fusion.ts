/* Fusion de deux sauvegardes du même compte (deux appareils). Ce qui a été FAIT ne se perd
   jamais : l'historique des séances, le journal des séries, le cardio, les sorties de course,
   et les tests sont réunis des deux côtés. Les réglages et les séances
   enregistrées (qui se modifient plutôt qu'ils ne s'ajoutent) viennent de la sauvegarde la
   plus récente. */
import type { Etat, Journal } from "./types";
import type { Bloc, Prog } from "./plan3/types";
import { ECART_SEANCE, jourDe } from "./historique";
import { seanceDeCle } from "./cle-seance";

type Sauvegarde = Partial<Etat> & { ts?: number };

/* réunit deux listes ; à clé égale, `garder` choisit (par défaut : la version récente) */
function reunir<T>(a: T[] = [], b: T[] = [], cle: (x: T) => string, garder: (x: T, y: T) => T = (_x, y) => y): T[] {
  const m = new Map<string, T>();
  for (const x of a) m.set(cle(x), x);
  for (const y of b) { const k = cle(y), x = m.get(k); m.set(k, x ? garder(x, y) : y); }
  return [...m.values()];
}

/* une série validée vaut plus qu'une série prévue ; à égalité, la plus récente */
const valides = (j: Journal) => (j.series || []).filter((s) => s.ok).length;
const meilleurJournal = (x: Journal, y: Journal) => (valides(y) !== valides(x) ? (valides(y) > valides(x) ? y : x) : (y.ts || 0) >= (x.ts || 0) ? y : x);

/* Séances retirées : « jour|séance » → moment du retrait (ancien format sans moment : pour toujours). */
function tombes(R: string[]) {
  const m = new Map<string, number>();
  for (const r of R) {
    if (r.startsWith("c|")) continue;
    const [k, t] = r.split("@"), q = t ? +t : Infinity;
    m.set(k, Math.max(m.get(k) ?? 0, q));
  }
  return m;
}

/* moment le plus récent connu d'un bloc : son début, ou sa fin s'il est terminé */
const recenceBloc = (b: Bloc) => Math.max(b.debut || 0, b.fin?.quand || 0);

/** Oxa Plan v3 (`Etat.PROG`) : un programme recréé (questionnaire refait) remplace l'ancien ; sinon les
    réglages viennent de la sauvegarde récente et les blocs sont réunis par numéro : à numéro égal, le
    bloc le plus récent gagne (début, ou fin s'il est terminé), à égalité celui de la sauvegarde récente. */
export function fusionnerProg(vieux?: Prog, recent?: Prog): Prog | undefined {
  if (!vieux || !recent) return recent ?? vieux;
  if (vieux.cree !== recent.cree) return vieux.cree > recent.cree ? vieux : recent;
  const blocs = reunir(vieux.blocs, recent.blocs, (b) => String(b.n), (x, y) => (recenceBloc(x) > recenceBloc(y) ? x : y));
  /* textes IA : réunis par bloc ; à numéro égal, ceux de la sauvegarde récente */
  const textes = vieux.textes || recent.textes ? { ...vieux.textes, ...recent.textes } : undefined;
  return { ...recent, blocs: blocs.sort((x, y) => x.n - y.n), ...(textes ? { textes } : {}) };
}

/** La sauvegarde fusionnée ; `ts` est celui de la plus récente des deux. */
export function fusionner(a: Sauvegarde, b: Sauvegarde): Sauvegarde {
  const [vieux, recent] = (a.ts || 0) <= (b.ts || 0) ? [a, b] : [b, a];
  /* une séance retirée (ou arrêtée) ne revient pas par l'autre appareil ; refaite après, elle reste.
     On écarte avant de réunir : une ancienne version plus fournie ne doit pas évincer la nouvelle. */
  const T = tombes([...(vieux.RETIRES || []), ...(recent.RETIRES || [])]);
  const retiree = (d: string, s: string, ts = 0) => { const t = T.get(`${d}|${s}`); return t != null && ts <= t; };
  const vivant = ([k, j]: [string, Journal]) => {
    const s = seanceDeCle(k), ts = j?.ts || 0;
    return !ts || !(retiree(jourDe(ts), s, ts) || retiree(jourDe(ts - ECART_SEANCE), s, ts));
  };
  const LOG: Record<string, Journal> = Object.fromEntries(Object.entries(vieux.LOG || {}).filter(vivant));
  for (const [k, j] of Object.entries(recent.LOG || {}).filter(vivant)) LOG[k] = LOG[k] ? meilleurJournal(LOG[k], j) : j;
  const histVivant = (H: Etat["HIST"] = []) => H.filter((l) => !retiree(l.d, l.s, l.ts));
  const A = { ...(vieux.A || {}), ...(recent.A || {}) };
  const tests = reunir(vieux.A?.testsStreet, recent.A?.testsStreet, (t) => t.d);
  if (tests.length) A.testsStreet = tests.sort((x, y) => x.d.localeCompare(y.d)).slice(-12);
  /* une séance retirée de l'historique sur un appareil ne revient pas par l'autre */
  const PROG = fusionnerProg(vieux.PROG, recent.PROG);
  const retires = [...new Set([...(vieux.RETIRES || []), ...(recent.RETIRES || [])])].slice(-300), R = new Set(retires);
  return {
    ...vieux, ...recent, A, LOG,
    ...(PROG ? { PROG } : {}),
    RETIRES: retires,
    /* une séance du même jour : la ligne la plus fournie (plus de séries) */
    HIST: reunir(histVivant(vieux.HIST), histVivant(recent.HIST), (l) => `${l.d}|${l.s}`, (x, y) => ((y.ser || 0) >= (x.ser || 0) ? y : x)).sort((x, y) => x.d.localeCompare(y.d)),
    CARDIO: reunir(vieux.CARDIO, recent.CARDIO, (c) => String(c.ts)).filter((c) => !R.has(`c|${c.ts}`)).sort((x, y) => x.ts - y.ts),
    SORTIES: reunir(vieux.SORTIES, recent.SORTIES, (s) => `${s.d}|${s.s ?? ""}|${s.km}|${s.sec}`).sort((x, y) => x.d.localeCompare(y.d)),
    ts: Math.max(a.ts || 0, b.ts || 0),
  };
}

/** Reconnexion à un compte existant sur un appareil où l'on s'entraînait sans y être connecté :
 *  le compte garde ses réglages (profil, programme, séances enregistrées), mais tout ce qui a été
 *  fait sur l'appareil s'y ajoute, ainsi que les séances créées sur l'appareil absentes du compte.
 *  Avant : la sauvegarde du compte remplaçait l'appareil, et ses séances étaient perdues. */
export function recuperer(compte: Sauvegarde, appareil: Sauvegarde): Sauvegarde {
  /* l'appareil passe pour le plus ancien : à clé égale, c'est le compte qui l'emporte */
  const f = fusionner({ ...appareil, ts: 0 }, compte);
  const libre = (s: NonNullable<Etat["SEANCES"]>[number]) => `${s.nom}|${(s.ex || []).map((e) => e.id).join(",")}`;
  return {
    ...f,
    SEANCES: reunir(compte.SEANCES, appareil.SEANCES, libre, (x) => x),
    ...(compte.SEANCES_CARDIO || appareil.SEANCES_CARDIO ? { SEANCES_CARDIO: reunir(compte.SEANCES_CARDIO, appareil.SEANCES_CARDIO, (s) => JSON.stringify(s), (x) => x) } : {}),
    ts: Math.max(compte.ts || 0, appareil.ts || 0),
  };
}

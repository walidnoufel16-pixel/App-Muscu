/* Oxa Plan v3 — API publique du moteur (docs/oxa-plan-v3/plan.md §2 et §4).
   construireBloc : découpage → créneaux → sélection → budget temps → volume.
   semaineDe : le dosage d'une semaine du bloc, calculé à la volée.
   Fonctions pures et déterministes : le hasard vient d'une graine tirée du profil et du numéro de bloc. */
import { EX } from "@/lib/data/exercices";
import { hasardDe } from "@/lib/logic/assistant";
import { SECONDES_SERIE_AJOUTEE, SEMAINES_BLOC, SERIES_MIN, TENUE, type TypeBloc } from "./constantes";
import { decoupage, MUSCLES_SEANCE } from "./decoupage";
import { ciblesDe, dose, estAllegement, plafondHebdo, plafondSeance, seriesDepart, seriesMax, type Dose } from "./dosage";
import { MUSCLES, MUSCLES_COMPLEMENT, PETITS_MUSCLES, poidsMuscles, principaux, seriesEffectives, type Muscle } from "./muscles";
import { choisir, creneaux, muscleFaisable, musclesDe, pool, type ContexteSelection } from "./selection";
import { executionSerie, supersetPossible, tempsSeance, tientDans, type ElementSeance, type ExTemps } from "./temps";
import type { Bloc, LigneSquelette, ProfilPlan, SquelettePlan } from "./types";

export type { Bloc, LigneSquelette, ProfilPlan, SquelettePlan } from "./types";

export type OptionsBloc = {
  /** Numéro du bloc (sert de graine). */
  n: number;
  /** Horodatage du début du bloc. */
  debut: number;
  /** Jours d'entraînement (0 = lundi) et durée d'une séance en minutes. */
  jours: number[];
  duree: number;
  /** Type de bloc ; par défaut celui du départ (typeDepart). */
  type?: TypeBloc;
  /** Exercices déjà faits (HIST) : préférés, pour une base stable. */
  habitudes?: string[];
  /** Exercices à changer (principaux qui stagnent). */
  eviter?: string[];
};

/** Premier bloc d'un profil : fondation pour un débutant, force pour l'objectif force, sinon hypertrophie. */
export const typeDepart = (p: ProfilPlan): TypeBloc =>
  p.niveau === "debutant" ? "fondation" : p.objectif === 1 ? "force" : "hypertrophie";

/* ---------------- temps et volume d'un squelette ---------------- */

const exTemps = (l: LigneSquelette, series = l.series): ExTemps => ({
  id: l.id, series, role: l.role,
  ...(EX[l.id]?.ch === "temps" ? { execution: executionSerie(l.id, l.role, TENUE[1]) } : {}),
});

/** Éléments chronométrables d'une séance (les supersets en paires). */
export function elements(ex: LigneSquelette[], series?: number[]): ElementSeance[] {
  const r: ElementSeance[] = [];
  for (let i = 0; i < ex.length; i++) {
    const a = exTemps(ex[i], series?.[i]);
    if (ex[i].sup && ex[i + 1]) { r.push([a, exTemps(ex[i + 1], series?.[i + 1])]); i++; } else r.push(a);
  }
  return r;
}

/** Durée d'une séance du squelette, en secondes. */
export const dureeSeance = (ex: LigneSquelette[], series?: number[]) => tempsSeance(elements(ex, series));

/** Séries effectives par muscle d'une liste d'exercices. */
export const volume = (ex: { id: string; series: number }[]) => seriesEffectives(ex.map((l) => ({ id: l.id, series: l.series })));

/** Séries effectives par muscle sur la semaine du squelette. */
export const volumeSemaine = (s: SquelettePlan[]) => volume(s.flatMap((x) => x.ex));

const estPrincipal = (l: LigneSquelette) => l.role === "principal" || l.role === "lourd";

/* ---------------- budget temps : raccourcir une séance ---------------- */

/* Une étape qui raccourcit la séance ; vrai si elle a changé quelque chose. */
function etapesRaccourcir(ex: LigneSquelette[], debutant: boolean): (() => boolean)[] {
  const libres = () => ex.map((l, i) => ({ l, i })).filter(({ i }) => !ex[i].sup && !(i > 0 && ex[i - 1].sup));
  /* superset : deux exercices sans muscle principal commun ; le second vient juste après le premier */
  const superset = (ok: (l: LigneSquelette) => boolean) => () => {
    const L = libres();
    for (let a = L.length - 1; a >= 0; a--)
      for (let b = a - 1; b >= 0; b--) {
        const x = L[b], y = L[a];
        if (!ok(x.l) || !ok(y.l) || !supersetPossible(exTemps(x.l), exTemps(y.l))) continue;
        ex.splice(y.i, 1);
        ex.splice(x.i + 1, 0, y.l);
        x.l.sup = 1;
        return true;
      }
    return false;
  };
  const moinsUne = (ok: (l: LigneSquelette) => boolean) => () => {
    for (let i = ex.length - 1; i >= 0; i--) if (ok(ex[i]) && ex[i].series > SERIES_MIN) { ex[i].series--; return true; }
    return false;
  };
  const retirer = (ok: (l: LigneSquelette) => boolean) => () => {
    for (let i = ex.length - 1; i >= 0; i--) {
      if (!ok(ex[i]) || (estPrincipal(ex[i]) && ex.filter(estPrincipal).length <= 1)) continue;
      if (i > 0 && ex[i - 1].sup) delete ex[i - 1].sup;
      delete ex[i].sup;
      ex.splice(i, 1);
      return true;
    }
    return false;
  };
  const accessoire = (l: LigneSquelette) => !estPrincipal(l);
  return [
    superset(accessoire),
    moinsUne(accessoire),
    retirer(accessoire),
    // un principal (pas lourd) peut se faire en superset avec un tirage ou une poussée, sauf pour un débutant
    ...(debutant ? [] : [superset((l) => l.role !== "lourd")]),
    moinsUne(estPrincipal),
    retirer(estPrincipal),
  ];
}

/** Forme un superset d'accessoires dans la séance, si deux s'y prêtent (vrai si fait). */
export const supersetAccessoires = (ex: LigneSquelette[]) => etapesRaccourcir(ex, true)[0]();

/** Raccourcit une séance jusqu'à la durée (tolérance comprise) : supersets, moins de séries,
    accessoires retirés, puis les principaux en dernier. */
export function raccourcir(ex: LigneSquelette[], duree: number, debutant: boolean) {
  const etapes = etapesRaccourcir(ex, debutant);
  while (!tientDans(dureeSeance(ex), duree)) if (!etapes.some((f) => f())) break;
}

/* ---------------- volume : plafonds puis remplissage ---------------- */

type Regles = { cibles: Record<Muscle, [number, number]>; plafond: number; cap: number; duree: number; max: (l: LigneSquelette) => number };

/* Retire des séries là où un plafond (séance ou semaine) est dépassé. */
function reduireExces(S: SquelettePlan[], R: Regles) {
  for (let garde = 0; garde < 500; garde++) {
    const sem = volumeSemaine(S);
    let cible: { s?: SquelettePlan; m: Muscle } | undefined;
    for (const s of S) { const v = volume(s.ex); const m = MUSCLES.find((k) => (v[k] ?? 0) > R.cap); if (m) { cible = { s, m }; break; } }
    if (!cible) { const m = MUSCLES.find((k) => (sem[k] ?? 0) > R.plafond); if (m) cible = { m }; }
    if (!cible) return;
    const { m } = cible, ou = cible.s ? [cible.s] : S;
    // la ligne la plus chargée sur ce muscle, accessoires d'abord, la dernière à égalité
    const l = ou.flatMap((s) => s.ex.map((x) => ({ s, x }))).filter(({ x }) => (poidsMuscles(x.id)[m] ?? 0) > 0)
      .sort((a, b) => Number(estPrincipal(a.x)) - Number(estPrincipal(b.x)) || b.x.series - a.x.series)[0];
    if (!l) return;
    const dernierPrincipal = estPrincipal(l.x) && l.s.ex.filter(estPrincipal).length <= 1;
    if (l.x.series > SERIES_MIN || (dernierPrincipal && l.x.series > 1)) l.x.series--;
    else { const i = l.s.ex.indexOf(l.x); if (i > 0 && l.s.ex[i - 1].sup) delete l.s.ex[i - 1].sup; l.s.ex.splice(i, 1); }
  }
}

/* Ajoute des séries, une à une, au muscle le plus loin de sa cible, tant que la durée et les plafonds le permettent. */
function remplir(S: SquelettePlan[], R: Regles, ajouter: (S: SquelettePlan[]) => boolean) {
  for (let garde = 0; garde < 1000; garde++) {
    const sem = volumeSemaine(S);
    let best: { x: LigneSquelette; note: number } | undefined;
    S.forEach((s, si) => {
      const vs = volume(s.ex);
      s.ex.forEach((x, xi) => {
        if (x.series >= R.max(x)) return;
        const [a, b] = R.cibles[x.muscle], v = sem[x.muscle] ?? 0;
        if (v + (poidsMuscles(x.id)[x.muscle] ?? 0) > b) return;
        for (const [k, w] of Object.entries(poidsMuscles(x.id)) as [Muscle, number][])
          if ((vs[k] ?? 0) + w > R.cap || (sem[k] ?? 0) + w > R.plafond) return;
        // le plus en retard sur son minimum, puis sur son maximum ; les principaux d'abord ; l'ordre ensuite
        const note = (a - v) * 100 + (b - v) * 10 + (estPrincipal(x) ? 5 : 0) - si * 0.01 - xi * 0.0001;
        if (best && note <= best.note) return;
        x.series++;
        const ok = tientDans(dureeSeance(s.ex), R.duree);
        x.series--;
        if (ok) best = { x, note };
      });
    });
    if (!best) {
      // plus de place : les accessoires en supersets libèrent du temps pour le volume qui manque
      if (S.some((s) => supersetAccessoires(s.ex))) continue;
      // exercices déjà au maximum de séries, mais du temps reste : un exercice de plus pour le muscle en retard
      if (ajouter(S)) continue;
      return;
    }
    best.x.series++;
  }
}

/* ---------------- construction du bloc ---------------- */

/** Construit un bloc : séances de la semaine, exercices figés, séries de départ, cibles de volume,
    et ce qui manque si la durée ne suffit pas pour la cible. */
export function construireBloc(p: ProfilPlan, o: OptionsBloc): Bloc {
  const type = o.type ?? typeDepart(p);
  const rnd = hasardDe(JSON.stringify([p, [...o.jours].sort(), o.duree, o.n, type]));
  const ids = pool(p);
  const ctx: ContexteSelection = {
    profil: p, ids, rnd, force: type === "force",
    habitudes: new Set(o.habitudes || []), eviter: new Set(o.eviter || []),
  };
  const cibles = ciblesDe(p, type);
  const debutant = p.niveau === "debutant" || type === "fondation";
  const R: Regles = {
    cibles, plafond: plafondHebdo(p, type), cap: plafondSeance(p, type), duree: o.duree,
    max: (l) => seriesMax(l.role, p, type),
  };

  /* 1. découpage et sélection */
  const dansBloc = new Set<string>();
  const S: SquelettePlan[] = decoupage(o.jours, o.duree, p.niveau).map(({ jour, type: t, lettre }) => {
    const pris = new Set<string>(), ex: LigneSquelette[] = [];
    // groupes exclus : leurs créneaux sautent ; s'il ne reste aucun principal, le premier complément en devient un
    const crs = creneaux(t, lettre.charCodeAt(0) - 65).filter((cr) => cibles[cr.m][1] > 0).map((cr) => ({ ...cr }));
    if (!crs.some((cr) => cr.r === "b")) { const c = crs.find((cr) => cr.r === "c"); if (c) c.r = "b"; }
    for (const cr of crs) {
      const id = choisir(cr, ctx, pris, dansBloc);
      if (!id) continue;
      pris.add(id);
      const role = cr.r === "b" ? (type === "force" && !debutant ? "lourd" : "principal") : cr.r === "c" ? "complement" : cr.r === "i" ? "isolation" : "gainage";
      ex.push({ id, muscle: cr.m, role, series: seriesDepart(role) });
    }
    ex.forEach((l) => dansBloc.add(l.id));
    return { jour, type: t, lettre, ex };
  });

  /* 2. budget temps, plafonds, puis remplissage jusqu'à la durée */
  for (const s of S) raccourcir(s.ex, o.duree, debutant);
  reduireExces(S, R);
  /* un exercice d'isolation (ou un complément) en plus pour un muscle sous son minimum, dans une séance
     qui le travaille et où il reste le temps de deux séries */
  const ajouter = (S: SquelettePlan[]) => {
    const sem = volumeSemaine(S);
    for (const m of MUSCLES_CIBLES) {
      if ((sem[m] ?? 0) >= cibles[m][0]) continue;
      for (const s of S) {
        if (!MUSCLES_SEANCE[s.type].includes(m) && !["abdos", "lombaires"].includes(m)) continue;
        const pris = new Set(s.ex.map((l) => l.id));
        const r = ["abdos", "lombaires"].includes(m) ? "g" : PETITS_MUSCLES.has(m) ? "i" : "c";
        const id = choisir({ m, r }, ctx, pris, dansBloc);
        if (!id) continue;
        const role = r === "g" ? "gainage" : r === "i" ? "isolation" : "complement";
        const l: LigneSquelette = { id, muscle: m, role, series: SERIES_MIN };
        const vs = volume([...s.ex, l]), sem2 = volume([...S.flatMap((x) => x.ex), l]);
        if (MUSCLES.some((k) => (vs[k] ?? 0) > R.cap || (sem2[k] ?? 0) > R.plafond)) continue;
        if (!tientDans(dureeSeance([...s.ex, l]), o.duree)) continue;
        // avant le gainage (et hors d'un superset)
        let k = s.ex.findIndex((x, i) => x.role === "gainage" && !(i > 0 && s.ex[i - 1].sup));
        if (k < 0) k = s.ex.length;
        s.ex.splice(k, 0, l);
        dansBloc.add(id);
        return true;
      }
    }
    return false;
  };
  remplir(S, R, ajouter);

  /* 3. ce qui manque */
  const sem = volumeSemaine(S);
  const sansExercice = MUSCLES.filter((m) => cibles[m][0] > 0 && !muscleFaisable(ids, m));
  const enRetard = MUSCLES.filter((m) => cibles[m][0] > 0 && !sansExercice.includes(m) && (sem[m] ?? 0) < cibles[m][0]);
  const bloc: Bloc = { n: o.n, type, debut: o.debut, semaines: SEMAINES_BLOC[type], seances: S, cibles, raison: "depart" };
  if (enRetard.length && S.length) {
    const manque = enRetard.reduce((a, m) => a + cibles[m][0] - (sem[m] ?? 0), 0);
    bloc.alerte = {
      muscles: enRetard,
      minutes: Math.max(5, Math.ceil((manque * SECONDES_SERIE_AJOUTEE) / 60 / S.length / 5) * 5),
      jourEnPlus: S.length < 6,
    };
  }
  if (sansExercice.length) bloc.sansExercice = sansExercice;
  return bloc;
}

/* ---------------- une semaine du bloc ---------------- */

export type LigneSemaine = LigneSquelette & { dose: Dose };
export type SeanceSemaine = Omit<SquelettePlan, "ex"> & { ex: LigneSemaine[] };

/** Séances d'une semaine (1, 2…) du bloc, avec le dosage. Bloc hypertrophie : +1 série par muscle
    prioritaire et par semaine, là où la durée et les plafonds le permettent ; allègement en dernière semaine. */
export function semaineDe(bloc: Bloc, p: ProfilPlan, duree: number, semaine: number): SeanceSemaine[] {
  const S: SquelettePlan[] = bloc.seances.map((s) => ({ ...s, ex: s.ex.map((l) => ({ ...l })) }));
  if (bloc.type === "hypertrophie" && !estAllegement(bloc.type, bloc.semaines, semaine) && semaine > 1) {
    const cap = plafondSeance(p, bloc.type), plafond = plafondHebdo(p, bloc.type);
    for (const m of musclesDe(p.prio)) {
      for (let k = 0; k < semaine - 1; k++) {
        const sem = volumeSemaine(S);
        const l = S.flatMap((s) => s.ex.map((x) => ({ s, x })))
          .filter(({ s, x }) => x.role !== "lourd" && principaux(x.id).includes(m) && x.series < seriesMax(x.role, p, bloc.type)
            && Object.entries(poidsMuscles(x.id)).every(([q, w]) => (volume(s.ex)[q as Muscle] ?? 0) + w! <= cap && (sem[q as Muscle] ?? 0) + w! <= plafond)
            && (x.series++, tientDans(dureeSeance(s.ex), duree) ? (x.series--, true) : (x.series--, false)))
          .sort((a, b) => a.x.series - b.x.series)[0];
        if (!l) break;
        l.x.series++;
      }
    }
  }
  return S.map((s) => ({ ...s, ex: s.ex.map((l) => ({ ...l, dose: dose(l, p, bloc.type, bloc.semaines, semaine) })) }));
}

/** Muscles suivis ayant une cible (hors compléments). */
export const MUSCLES_CIBLES = MUSCLES.filter((m) => !MUSCLES_COMPLEMENT.has(m));

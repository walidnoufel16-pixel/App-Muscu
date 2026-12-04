/* Oxa Plan v3 — libellés affichés (types de bloc et de séance, raisons d'un bloc, muscles).
   Les textes écrits par l'IA viendront au lot 6 ; ceux-ci restent le repli. */
import { tr } from "@/lib/i18n";
import type { RoleTemps, TypeBloc } from "./constantes";
import type { Muscle } from "./muscles";
import type { Raison, TypeSeance } from "./types";

export const nomBloc = (t: TypeBloc) =>
  ({ fondation: tr("Fondation"), hypertrophie: tr("Hypertrophie"), force: tr("Force"), maintien: tr("Maintien"), allegement: tr("Allègement") })[t];

/** Ce que fait le bloc, en une phrase. */
export const butBloc = (t: TypeBloc) =>
  ({
    fondation: tr("Apprendre les mouvements et poser les bases, sans forcer."),
    hypertrophie: tr("Le volume monte de semaine en semaine pour faire grossir le muscle."),
    force: tr("Moins de répétitions, des charges qui montent."),
    maintien: tr("Moins de séries, la même intensité : tu gardes tes acquis."),
    allegement: tr("Moins de séries et plus de marge pour récupérer."),
  })[t];

export const nomTypeSeance = (t: TypeSeance) =>
  ({ full: tr("Full body"), haut: tr("Haut du corps"), bas: tr("Bas du corps"), push: tr("Poussée"), pull: tr("Tirage"), jambes: tr("Jambes") })[t];

/* Groupe affiché dans le nom d'une séance, par muscle du créneau. */
const GROUPE_NOM: Record<Muscle, string> = {
  pec: "Pecs", dorsal: "Dos", dosEp: "Dos", deltAnt: "Épaules", deltLat: "Épaules", deltPost: "Épaules", biceps: "Biceps",
  triceps: "Triceps", quadri: "Quadriceps", ischio: "Ischios", fessiers: "Fessiers", mollets: "Mollets", abdos: "Abdos",
  lombaires: "Lombaires", adducteurs: "Adducteurs", avantBras: "Avant-bras", trapezes: "Trapèzes",
};
/* Ordre d'affichage, du haut vers le bas du corps : les mêmes groupes donnent toujours le même nom. */
const ORDRE = [...new Set(Object.values(GROUPE_NOM))];
const RANG: Record<RoleTemps, number> = { lourd: 0, principal: 0, complement: 1, isolation: 2, gainage: 3 };

type SeanceNommee = { type: TypeSeance; lettre: string; ex: { muscle: Muscle; role: RoleTemps }[] };

/** Les trois groupes travaillés en premier, principaux d'abord (le gainage seulement s'il n'y a rien d'autre),
    rangés du haut vers le bas du corps. */
export function groupesSeance(s: SeanceNommee): string[] {
  const ex = s.ex.map((l, i) => ({ l, i })).sort((a, b) => RANG[a.l.role] - RANG[b.l.role] || a.i - b.i).map((x) => x.l);
  const hors = ex.filter((l) => l.role !== "gainage");
  const g = [...new Set((hors.length ? hors : ex).map((l) => GROUPE_NOM[l.muscle]))].slice(0, 3);
  return g.sort((x, y) => ORDRE.indexOf(x) - ORDRE.indexOf(y));
}

const nomBase = (s: SeanceNommee) => {
  const g = groupesSeance(s);
  return g.length ? g.map((x) => tr(x)).join(" · ") : nomTypeSeance(s.type);
};

/** « Pecs · Dos · Épaules » : les groupes travaillés en premier. Avec les séances de la semaine, une lettre
    (A, B…) départage deux séances qui ont le même nom. */
export function nomSeanceV3(s: SeanceNommee, semaine?: SeanceNommee[]): string {
  const b = nomBase(s);
  const memes = (semaine || []).filter((x) => nomBase(x) === b);
  if (memes.length < 2) return b;
  const k = memes.findIndex((x) => x.lettre === s.lettre && x.type === s.type);
  return `${b} ${String.fromCharCode(65 + Math.max(0, k))}`;
}

/** Pourquoi ce bloc (§5, affiché au bilan et en tête du programme). */
export const texteRaison = (r: Raison) =>
  ({
    depart: tr("Ton premier bloc, construit d'après tes réponses."),
    suite: tr("La suite logique de ton objectif."),
    progres: tr("Tu progresses et tu récupères bien : une série de plus sur tes muscles prioritaires."),
    stagnation: tr("Certains mouvements principaux ne progressaient plus : ils changent."),
    fatigue: tr("Des signes de fatigue : on lève le pied pour mieux repartir."),
    pause: tr("Après une pause, une semaine pour reprendre en douceur."),
    choix: tr("Le bloc que tu as choisi."),
  })[r];

export const JOURS_COURTS = () => [tr("Lun"), tr("Mar"), tr("Mer"), tr("Jeu"), tr("Ven"), tr("Sam"), tr("Dim")];
export const JOURS_LONGS = () => [tr("Lundi"), tr("Mardi"), tr("Mercredi"), tr("Jeudi"), tr("Vendredi"), tr("Samedi"), tr("Dimanche")];

export const nomMuscle = (m: Muscle): string =>
  ({
    pec: tr("Pectoraux"), dorsal: tr("Dos (largeur)"), dosEp: tr("Dos (épaisseur)"), deltAnt: tr("Deltoïdes antérieurs"),
    deltLat: tr("Deltoïdes latéraux"), deltPost: tr("Deltoïdes postérieurs"), biceps: tr("Biceps"), triceps: tr("Triceps"),
    quadri: tr("Quadriceps"), ischio: tr("Ischio-jambiers"), fessiers: tr("Fessiers"), mollets: tr("Mollets"),
    abdos: tr("Abdominaux"), lombaires: tr("Lombaires"), adducteurs: tr("Adducteurs"), avantBras: tr("Avant-bras"), trapezes: tr("Trapèzes"),
  } satisfies Record<Muscle, string>)[m];

/** Repos en texte, au format lu par secondesDe : « 60 s », « 90 s », « 2 min 15 », « 3 min ». */
export const texteRepos = (s: number) => (s < 120 ? `${s} s` : `${Math.floor(s / 60)} min${s % 60 ? ` ${s % 60}` : ""}`);

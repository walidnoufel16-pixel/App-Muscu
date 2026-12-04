/* Oxa Plan v3 — libellés affichés (types de bloc et de séance, raisons d'un bloc, muscles).
   Les textes écrits par l'IA viendront au lot 6 ; ceux-ci restent le repli. */
import { tr } from "@/lib/i18n";
import type { TypeBloc } from "./constantes";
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

/** « Full body A », « Haut du corps B ». */
export const nomSeanceV3 = (s: { type: TypeSeance; lettre: string }) => `${nomTypeSeance(s.type)} ${s.lettre}`;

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

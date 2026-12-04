/* Oxa Plan v3 — types du moteur (docs/oxa-plan-v3/plan.md §2). */
import type { Niveau, RoleTemps, TypeBloc } from "./constantes";
import type { Muscle } from "./muscles";
import type { TextesBloc } from "./textes";

/** Réponses utiles au moteur (copie figée au démarrage du bloc). Le questionnaire v3 (lot 4) la remplit. */
export type ProfilPlan = {
  /** 0 prendre du muscle, 1 force, 2 s'affiner, 3 forme (comme `Reponses.objectif`). */
  objectif: number;
  niveau: Niveau;
  /** Échelle de matériel : 0 salle complète, 1 home gym, 2 haltères, 3 poids du corps. */
  materiel: number;
  /** Matériel en plus : "kb", "el", "trx". */
  acc: string[];
  /** Barre de traction. */
  barre: boolean;
  /** Machines absentes de la salle (lib/data/salle.ts). */
  sansPostes?: string[];
  /** Zones à ménager (index de BLESN : épaules, bas du dos, genoux, coudes ou poignets). */
  blessures: number[];
  /** Groupes exclus et prioritaires (noms de PAT2GRP : « Pectoraux », « Dos »…). */
  exclus: string[];
  prio: string[];
  /** Préférences de matériel par groupe (comme `Reponses.prefs`). */
  prefs?: Record<string, number[]>;
  age?: number;
  /** Sports pratiqués (index de SPORTS). */
  sports?: number[];
  /** Fréquence de chaque sport (index de SPORTS → 0 une fois, 1 deux fois, 2 trois fois ou plus par semaine). */
  sportFreq?: Record<number, number>;
  /** 0 homme, 1 femme, 2 non précisé (comme `Reponses.sexe`) : ordre des groupes, textes. */
  sexe?: number;
};

export type TypeSeance = "full" | "haut" | "bas" | "push" | "pull" | "jambes";

/** Un exercice du squelette d'une séance. Les séries sont celles de la semaine 1 hors progression ;
    répétitions, RIR et charges se calculent à la volée (dosage.ts). */
export type LigneSquelette = {
  id: string;
  /** Muscle du créneau que l'exercice remplit. */
  muscle: Muscle;
  role: RoleTemps;
  series: number;
  /** Enchaîné en superset avec l'exercice suivant. */
  sup?: 1;
};

export type SquelettePlan = {
  /** Jour de la semaine (0 = lundi). */
  jour: number;
  type: TypeSeance;
  /** A, B, C… quand le même type revient dans la semaine. */
  lettre: string;
  ex: LigneSquelette[];
};

/** Ce qui manque pour atteindre la cible de volume, affiché à l'écran plutôt que de dépasser la durée. */
export type AlerteVolume = {
  /** Muscles sous leur cible faute de temps. */
  muscles: Muscle[];
  /** Minutes de plus par séance qu'il faudrait (arrondi à 5). */
  minutes: number;
  /** Un jour de plus suffirait aussi (ou à la place, si la durée n'est pas la limite). */
  jourEnPlus: boolean;
};

/** Progrès d'un exercice principal sur le bloc (1RM estimé, ou répétitions au poids du corps). */
export type ProgresPrincipal = { id: string; avant: number; apres: number; /** part gagnée (0,05 = +5 %) */ pct: number };

/** Bilan de fin de bloc (docs/oxa-plan-v3/plan.md §5). */
export type BilanBloc = {
  /** Progrès par principal fait au moins deux fois pendant le bloc. */
  progres: ProgresPrincipal[];
  /** Séries effectives par muscle sur tout le bloc : prévues et réalisées. */
  volume: { prevu: Partial<Record<Muscle, number>>; realise: Partial<Record<Muscle, number>> };
  /** Séances faites et prévues (sur les semaines écoulées). */
  assiduite: { faites: number; prevues: number };
  /** Principaux qui stagnent (changés au bloc suivant). */
  stagnants: string[];
  fatigue: boolean;
};

/** Pourquoi ce bloc (le texte est écrit à l'écran ou par l'IA) :
    depart (premier bloc), suite (enchaînement de l'objectif), progres (séries en plus aux prioritaires),
    stagnation (principaux changés), fatigue (allègement ou séries en moins), pause (reprise après une pause),
    choix (type choisi par la personne). */
export type Raison = "depart" | "suite" | "progres" | "stagnation" | "fatigue" | "pause" | "choix";

export type Bloc = {
  n: number;
  type: TypeBloc;
  debut: number;
  semaines: number;
  seances: SquelettePlan[];
  /** Séries effectives par semaine visées, par muscle. */
  cibles: Record<Muscle, [number, number]>;
  raison: Raison;
  /** Séries ajoutées aux muscles prioritaires d'un bloc à l'autre (cumul, §3.7). */
  evol?: number;
  /** Pas assez de temps pour la cible. */
  alerte?: AlerteVolume;
  /** Muscles qu'aucun exercice disponible ne travaille (matériel, blessures, exclusions). */
  sansExercice?: Muscle[];
  fin?: { quand: number; bilan: BilanBloc };
};

/** Programme v3 : `Etat.PROG` (lib/logic/types.ts), créé par le questionnaire v3 (plan3/questionnaire.ts). */
export type Prog = {
  v: 3;
  cree: number;
  profil: ProfilPlan;
  /** Jours d'entraînement (0 = lundi). */
  jours: number[];
  /** Minutes par séance. */
  duree: number;
  /** Historique des blocs, le dernier est en cours. */
  blocs: Bloc[];
  /** Textes écrits par l'IA, par numéro de bloc (facultatif : les modèles s'affichent sinon, plan3/textes.ts). */
  textes?: Record<string, TextesBloc>;
};

/* Oxa Plan v3 — valeurs chiffrées du moteur, au même endroit pour pouvoir les ajuster
   (docs/oxa-plan-v3/plan.md §3 et §4.3). Ce sont des points de départ, pas des vérités :
   chaque valeur est commentée avec ce qu'elle règle. Aucune logique ici. */

/* ---------------- §3 Volume : séries effectives pondérées ---------------- */

/** Une série compte comme « effective » jusqu'à ce nombre de répétitions de la réserve (RIR). */
export const RIR_EFFECTIF_MAX = 4;

/** Poids d'une série pour les muscles principaux d'un exercice, puis pour ses muscles secondaires. */
export const POIDS_PRINCIPAL = 1;
export const POIDS_SECONDAIRE = 0.5;

/** Plafond de séries effectives par muscle dans une même séance (au-delà : répartir sur une autre). */
export const PLAFOND_SEANCE = { debutant: 6, autre: 8 } as const;

/** Viser chaque muscle ce nombre de fois par semaine, dès MIN_SEANCES_FREQUENCE séances. */
export const FREQUENCE_CIBLE = 2;
export const MIN_SEANCES_FREQUENCE = 3;

export type Niveau = "debutant" | "intermediaire" | "confirme";

/** Séries effectives par semaine et par grand muscle : fourchette de départ et plafond.
    « debutant » couvre aussi la reprise. */
export const CIBLES_HEBDO: Record<Niveau, { depart: [number, number]; plafond: number }> = {
  debutant: { depart: [6, 10], plafond: 12 },
  intermediaire: { depart: [10, 14], plafond: 18 },
  confirme: { depart: [12, 18], plafond: 22 },
};

/** Séries ajoutées à un muscle prioritaire (fourchette, plafond respecté). */
export const BONUS_PRIORITAIRE: [number, number] = [2, 4];

/** Plus de 50 ans : volume réduit de 10 à 20 % (et récupération plus longue). */
export const AGE_SENIOR = 50;
export const REDUCTION_SENIOR: [number, number] = [0.1, 0.2];

/** Objectif force : séries lourdes (3–6 répétitions, RIR 1–3), par semaine et par mouvement principal. */
export const SERIES_LOURDES = { reps: [3, 6] as [number, number], rir: [1, 3] as [number, number], parSemaine: [6, 12] as [number, number] };

/** D'un bloc à l'autre : séries ajoutées à un muscle prioritaire si la personne progresse et récupère,
    séries retirées sur signaux de fatigue. */
export const EVOLUTION_BLOC = { progres: [1, 2] as [number, number], fatigue: -2 };

/* ---------------- §4.3 Budget temps ---------------- */

/** Rôle d'un exercice pour le temps : le repos et l'exécution en dépendent. */
export type RoleTemps = "lourd" | "principal" | "complement" | "isolation" | "gainage";

/** Durée d'exécution d'une série, en secondes (60 s pour un principal lourd). */
export const EXECUTION: Record<RoleTemps, number> = { lourd: 60, principal: 40, complement: 40, isolation: 40, gainage: 40 };

/** Repos après une série, en secondes. Principal : 2 min – 2 min 30, on prend le milieu. */
export const REPOS: Record<RoleTemps, number> = { lourd: 180, principal: 135, complement: 90, isolation: 60, gainage: 60 };

/** Échauffement du premier exercice principal de la séance, en secondes. */
export const ECHAUFFEMENT = 6 * 60;

/** Changement d'exercice (installation, réglage), en secondes, par exercice. */
export const CHANGEMENT = 60;

/** Tolérance autour de la durée choisie, en minutes. */
export const TOLERANCE_DUREE = 5;

/** Durées de séance proposées, en minutes. */
export const DUREES_SEANCE = [30, 45, 60, 75, 90] as const;

/* ---------------- §4.4 et §5 Dosage et blocs ---------------- */

export type TypeBloc = "fondation" | "hypertrophie" | "force" | "maintien" | "allegement";

/** Durée prévue d'un bloc en semaines, semaine d'allègement comprise quand il y en a une. */
export const SEMAINES_BLOC: Record<TypeBloc, number> = { fondation: 4, hypertrophie: 5, force: 5, maintien: 4, allegement: 1 };

/** Blocs qui finissent par une semaine d'allègement (la dernière). */
export const AVEC_ALLEGEMENT: ReadonlySet<TypeBloc> = new Set<TypeBloc>(["hypertrophie", "force"]);

/** Semaine d'allègement : part des séries retirées (−40 %) et RIR visé. */
export const ALLEGEMENT = { retire: 0.4, rir: 4 };

/** Maintien : part du volume de départ gardée (⅓ à ½), intensité gardée. */
export const PART_MAINTIEN = 0.5;

/** RIR visé semaine par semaine (hors allègement) ; la dernière valeur sert au-delà. */
export const RIR_SEMAINE: Record<Exclude<TypeBloc, "allegement">, number[]> = {
  fondation: [3, 3, 3, 3],
  hypertrophie: [3, 2, 2, 1],
  force: [2, 2, 1, 1],
  maintien: [2],
};

/** Répétitions selon l'objectif (0 muscle, 1 force, 2 s'affiner, 3 forme) : [principaux, accessoires].
    Repris de REPS_OBJ (supabase/functions/generer). */
export const REPS_OBJ: [number, number][][] = [
  [[6, 10], [10, 15]],
  [[3, 6], [6, 10]],
  [[8, 12], [12, 15]],
  [[8, 12], [10, 15]],
];
/** Bloc fondation : des répétitions moyennes sur les principaux, pour apprendre le geste. */
export const REPS_FONDATION: [number, number] = [8, 12];
/** Bloc force : répétitions des principaux semaine après semaine (elles baissent, la charge monte). */
export const REPS_FORCE: [number, number][] = [[5, 6], [4, 6], [4, 5], [3, 5]];
/** Gainage tenu, en secondes ; gainage en répétitions. */
export const TENUE: [number, number] = [30, 45];
export const REPS_GAINAGE: [number, number] = [10, 15];

/** Séries d'un exercice à la construction (avant le remplissage jusqu'à la durée). */
export const SERIES_DEPART: Record<RoleTemps, number> = { lourd: 3, principal: 3, complement: 2, isolation: 2, gainage: 2 };
/** Séries au plus par exercice et par séance. */
export const SERIES_MAX: Record<"debutant" | "autre", Record<RoleTemps, number>> = {
  debutant: { lourd: 4, principal: 4, complement: 3, isolation: 3, gainage: 3 },
  autre: { lourd: 5, principal: 5, complement: 4, isolation: 4, gainage: 3 },
};
/** Séries au moins quand il faut raccourcir la séance. */
export const SERIES_MIN = 2;

/** Abdominaux et lombaires : part de la cible des grands muscles (le gainage et les mouvements lourds
    les font déjà travailler). */
export const PART_TRONC = 0.5;

/** Sport à côté (trait jambes, épaules, tirage de SPORTS) : séries retirées par niveau du trait. */
export const RETRAIT_SPORT = 2;

/** Message « pas assez de temps » : temps moyen d'une série à ajouter, en secondes. */
export const SECONDES_SERIE_AJOUTEE = 130;

/* ---------------- §5 Enchaînement des blocs ---------------- */

/** Une étape du cycle : type de bloc et, au besoin, une durée plus courte que SEMAINES_BLOC. */
export type EtapeCycle = { type: Exclude<TypeBloc, "allegement" | "maintien" | "fondation">; semaines?: number };

/** Enchaînement par objectif (0 muscle, 1 force, 2 s'affiner, 3 forme), après la fondation éventuelle ;
    le cycle recommence au début une fois fini. « Force courte » : 4 semaines, allègement compris. */
export const CYCLE_OBJECTIF: EtapeCycle[][] = [
  [{ type: "hypertrophie" }, { type: "hypertrophie" }, { type: "force", semaines: 4 }],
  [{ type: "force" }, { type: "hypertrophie", semaines: 4 }],
  [{ type: "hypertrophie" }, { type: "hypertrophie" }, { type: "force", semaines: 4 }],
  [{ type: "hypertrophie" }, { type: "force", semaines: 4 }],
];

/** Durée d'un bloc de maintien choisi par la personne, en semaines (au moins 1, au plus). */
export const SEMAINES_MAINTIEN: [number, number] = [1, 12];

/* ---------------- §5 Signaux (ajustement continu) ---------------- */

/** Stagnation : 1RM estimé d'un principal sans progrès sur ce nombre de séances
    (comparé aux séances juste avant) → ce principal change au bloc suivant. */
export const STAGNATION_SEANCES = 3;

/** Fatigue : performance en baisse de plus de cette part, sur FATIGUE_SEANCES séances d'affilée… */
export const FATIGUE_BAISSE = 0.05;
export const FATIGUE_SEANCES = 2;
/** …ou ce nombre de séances notées « dur » d'affilée (la moitié des exercices au moins jugés trop durs). */
export const SEANCES_DURES = 2;

/** Séances de référence avant celles qu'on juge (stagnation, baisse de performance). */
export const SEANCES_REFERENCE = 3;

/** Assiduité : en dessous de cette part de séances faites sur ASSIDUITE_SEMAINES semaines,
    proposer moins de jours ou une durée plus courte. */
export const ASSIDUITE_MIN = 0.7;
export const ASSIDUITE_SEMAINES = 2;

/** Pause : plus de ce nombre de jours sans séance → semaine de reprise allégée. */
export const PAUSE_JOURS = 10;

/** Au moins ce nombre de jours d'entraînement quand on propose d'en retirer un. */
export const JOURS_MIN = 2;

/** Bilan : un principal « progresse » si son 1RM estimé monte d'au moins cette part sur le bloc. */
export const PROGRES_MIN = 0.02;
/** Le bloc suivant ajoute des séries aux prioritaires si l'assiduité du bloc atteint ce niveau. */
export const ASSIDUITE_PROGRES = 0.8;

/* ---------------- §6 Questionnaire ---------------- */

/** Niveau selon la régularité des 6 derniers mois (ligne : 0 pas du tout, 1 par périodes, 2 une à deux
    fois par semaine, 3 trois fois ou plus) et l'ancienneté (colonne : 0 moins de 6 mois, 1 de 6 mois à
    2 ans, 2 de 2 à 5 ans, 3 plus de 5 ans). Une reprise reste « debutant » quelle que soit l'ancienneté. */
export const NIVEAU_QUESTIONNAIRE: Niveau[][] = [
  ["debutant", "debutant", "debutant", "debutant"],
  ["debutant", "debutant", "intermediaire", "intermediaire"],
  ["debutant", "intermediaire", "intermediaire", "intermediaire"],
  ["debutant", "intermediaire", "confirme", "confirme"],
];

/** Nombre de jours d'entraînement au plus (le découpage couvre JOURS_MIN à 6). */
export const JOURS_MAX = 6;

/** Jours proposés par défaut selon le nombre de séances (0 = lundi), bien espacés. */
export const JOURS_DEFAUT: Record<number, number[]> = { 2: [0, 3], 3: [0, 2, 4], 4: [0, 1, 3, 4], 5: [0, 1, 2, 4, 5], 6: [0, 1, 2, 3, 4, 5] };

/** Durée proposée quand rien ne la dit (compte existant, nouveau compte). */
export const DUREE_DEFAUT = 60;

/** Âge proposé par défaut, et bornes acceptées. */
export const AGE_DEFAUT = 30;
export const AGE_MIN = 14;
export const AGE_MAX = 90;

/* État de l'app : format IDENTIQUE à l'ancienne version (localStorage et
   table Supabase), pour que les données existantes s'ouvrent telles quelles. */

export type Serie = {
  v: number; // charge (kg), répétitions (aucune), secondes (temps) ou mètres (dist)
  reps: number;
  ok?: boolean;
  touche?: boolean; // modifiée à la main : on ne la recopie plus
  lest?: number; // lest facultatif (kg)
  tlest?: boolean; // lest saisi à la main
};

export type Journal = {
  done: boolean;
  v?: number;
  reps?: number;
  nb?: number;
  feel: number | null; // 0 facile · 1 juste · 2 trop dur
  ex: string; // exercice réellement fait
  ts: number;
  why?: string;
  series: Serie[];
  memo?: Serie[];
  plie?: boolean;
  lest?: boolean;
};

export type ExIA = { id: string; series: number; reps: number; repos: string; role: number };
export type SeanceIA = { titre: string; focus?: string; exercices: ExIA[] };
export type PlanIA = {
  plan?: { titre?: string; intro?: string; choix?: { titre: string; texte: string }[] };
  seances?: SeanceIA[];
  bonus?: SeanceIA;
  notes?: { refus?: string[]; volume?: Record<string, number>; cible?: number[]; faibles?: string[] };
  [k: string]: unknown;
};

/* o : position d'origine pendant une modification dans le composeur (jamais enregistrée). */
/* ro : place de l'exercice dans une séance construite par Oxa (b base, c complément, i isolation,
   g gainage), affichée en étiquette pour expliquer l'ordre */
/* k : muscle de la case du gabarit où l'exercice a été choisi (composeur seulement, jamais enregistré) */
/* sup : superset, l'exercice s'enchaîne sans repos avec le suivant (le repos vient après le second) */
/** Une autre activité (sp : id dans lib/data/activites.ts ; int : 0 tranquille, 1 normale, 2 à fond ; m : muscles sollicités). */
export type Activite = { id: string; d: string; sp: string; min: number; int: 0 | 1 | 2; m: string[] };
export type Connu = "tiktok" | "insta" | "ami" | "yt" | "google" | "autre" | "passe";
export type ExLibre = { id: string; s: number; r: number; p: string; o?: number; ro?: RoleEx; k?: string; sup?: 1 };
export type RoleEx = "b" | "c" | "i" | "g";
export type SeanceLibre = {
  nom: string;
  ex: ExLibre[];
  code?: string;
  obj?: number;
  colObj?: number;
  gen?: { m: string[]; d: number; obj: number };
  /* construite par Oxa et programmée ou lancée sans que l'utilisateur ait choisi de la garder : hors de
     « Mes séances » (elle reste jouable depuis l'agenda) jusqu'à « Garder dans Mes séances » */
  auto?: boolean;
  /* avis refusés au choix des muscles (« Non merci ») : le composeur ne les repropose pas */
  avisIgnores?: string[];
  /* Blocs cardio d'une séance combinée, placés librement entre les exercices. */
  blocs?: BlocCardio[];
  /* Routine « Soin & mobilité » : zone concernée. */
  soin?: string;
  /* Séance d'un programme street workout : niveau et lettre (« debutant-A »). */
  street?: string;
};

/** Bloc cardio : `apres` = nombre d'exercices de musculation placés avant lui. */
export type BlocCardio = { id: string; apres: number; f: FormatCardio; m: Machine; n: Niveau; r: Reglages };

/* Réponses au questionnaire. */
export type Reponses = {
  objectif?: number;
  regularite?: number;
  socle?: number;
  axe?: number;
  sport?: number[];
  sportFreq?: Record<number, number>;
  materiel?: number;
  acc?: number[];
  /* barre de traction (Profil) ; absente = selon le matériel */
  barre?: boolean;
  /* sangles de suspension (Profil) */
  trx?: boolean;
  /* machines et postes absents de la salle (lib/data/salle.ts) */
  sansPostes?: string[];
  blessure?: number[];
  sexe?: number;
  prio?: number[];
  prefs?: Record<string, number[]>;
  exclus?: string[];
  /** Dernier rappel choisi en programmant une séance (proposé par défaut la fois suivante). */
  rappelAgenda?: { veille: boolean; h: number } | null;
  /** « Exercice par exercice » sans les cases guidées (un coach, ou qui préfère la page blanche) ; Profil le rétablit. */
  sansCases?: boolean;
  /** Entraînements de « Plus d'entraînements » épinglés sur l'accueil. */
  epingles?: ("street" | "course" | "soin" | "cardio" | "defis")[];
  /** Zones que « Ma recommandation du jour » ne propose plus (lib/logic/recommandation.ts). */
  recoSans?: ("pec" | "dos" | "epa" | "bras" | "abd" | "qua" | "isc" | "mol" | "jambes")[];
  /* accueil : séance faite juste avant d'installer Oxa (jour, muscles), pour la récupération */
  avant?: { d: string; m: string[] };
  /* accueil (profil sportif + 48 h) terminé */
  accueil?: boolean;
  /* accueil refermé avec « Plus tard » : il ne s'ouvre plus tout seul (carte « Complète ton profil sportif ») */
  accueilPasse?: boolean;
  /* « Comment as-tu connu Oxa ? » (accueil, quand aucun lien ?src= ne l'a dit) : « passe » si sautée ;
     connuTxt, le détail facultatif de « Autre » */
  connu?: Connu;
  connuTxt?: string;
  /** « Oxa te propose » masqué sur l'accueil : pour un jour (sa date) ou tout le temps (Profil le réactive). */
  recoMasquee?: string;
  recoOff?: boolean;
  actuel?: number;
  /** Mode de l'app (lib/logic/mode.ts) : « suivi » (on note ses séances) ou « guide » ; absent = guidé. */
  mode?: "suivi" | "guide";
  /** Compte arrivé après le verrou du mode Guidé : Suivi seulement, sauf si l'admin ouvre le Guidé (lib/fonctionnalites.ts). */
  suiviSeul?: boolean;
  /** Carte « Passer en mode Suivi » de l'accueil refermée (comptes d'avant le réglage). */
  carteSuivi?: boolean;
  /** Langue choisie dans Profil (suit le compte sur un autre appareil). */
  langue?: "fr" | "en";
  profil?: Record<string, number>;
  /** Partie Repas : préférences, aliments en stock, réglages (lib/logic/repas.ts). */
  repas?: PrefsRepas;
  /** Partie Repas : semaine de repas planifiée et cases cochées de la liste de courses. */
  semaine?: SemaineRepas;
  /** Produits trouvés (scan ou recherche) pour le suivi des protéines, du plus récent au plus ancien. */
  /* tests d'entrée du street workout (tractions, pompes, dips, squats max), du plus ancien au plus récent */
  testsStreet?: { d: string; tr: number; po: number; di: number; sq: number }[];
  /** Questionnaire Oxa Plan v3 en cours (pré-rempli depuis les réponses v2) : sert aussi à le reprendre. */
  q3?: ReponsesV3;
  [k: string]: unknown;
};

/* Partie Repas. Régime : 0 omnivore · 1 pescétarien · 2 végétarien · 3 vegan.
   Allergies : marques des aliments (l lactose, g gluten, o œuf, c fruits à coque, r arachide, p poisson, s soja, e sésame, u moutarde, y céleri).
   Temps : 0 ≤ 15 min · 1 ≤ 30 min · 2 sans limite. */
export type PrefsRepas = {
  fait?: boolean;
  regime: number;
  /* 0 aucun · 1 halal · 2 casher */
  culte?: number;
  allergies: string[];
  exclus: string[];
  temps: number;
  mat: string[];
  kcal?: boolean;
  stock?: string[];
  pers?: number;
  /* aliments ajoutés par l'utilisateur (id « perso:… ») */
  perso?: AlimentPerso[];
  /* budget courses de la semaine, en euros (facultatif) */
  budget?: number;
  /* prix au kilo corrigés par l'utilisateur (« chez moi, le skyr coûte… ») */
  prix?: Record<string, number>;
  /* estimation de la liste : ce qu'on paie en caisse (emballages entiers, par défaut) ou ce que la semaine consomme */
  conso?: boolean;
};
export type AlimentPerso = { id: string; n: string; ray: string; e: string };
/* article libre de la liste de courses (« papier cuisson », « 2 avocats ») */
export type ArticleLibre = { id: string; n: string; q: string; e: string; prix?: number };
export type CreneauRepas = "matin" | "dejeuner" | "diner" | "collation";
export type SemaineRepas = {
  jours: number;
  creneaux: CreneauRepas[];
  graine: number;
  /* recette choisie à la main pour une case « jour|créneau » */
  choix: Record<string, string>;
  coches: string[];
  articles?: ArticleLibre[];
};

export type Etat = {
  A: Reponses;
  LOG: Record<string, Journal>;
  SWAP: Record<string, string>;
  SWAPP: Record<string, string>;
  PLAN: PlanIA | null;
  SEANCES: SeanceLibre[];
  wk: number;
  day: number;
  FINI: boolean;
  /* Cardio : séances enregistrées et historique des séances faites (champs facultatifs, ajoutés après coup). */
  SEANCES_CARDIO?: SeanceCardio[];
  CARDIO?: HistoCardio[];
  /* Historique durable des séances de musculation (lib/logic/historique.ts). */
  HIST?: LigneHist[];
  /* Préparation course à pied (lib/logic/course.ts) : le plan en cours et les sorties notées. */
  COURSE?: PlanCourse | null;
  SORTIES?: Sortie[];
  /* « Mon agenda » : séances programmées, avec leur rappel (lib/logic/agenda.ts). */
  AGENDA?: Prevu[];
  /** Autres activités déclarées dans l'agenda (foot, padel, vélo…) : leurs muscles récupèrent. */
  ACTIVITES?: Activite[];
  /* Séances retirées de l'historique (« jour|séance@quand », ancien format « jour|séance », ou
     « c|ts » pour un cardio) : gardées pour qu'un autre appareil ne les fasse pas revenir à la
     synchronisation. Une séance refaite après son retrait (le même jour) reste. */
  RETIRES?: string[];
  /** Oxa Plan v3 (docs/oxa-plan-v3/plan.md §2), derrière l'interrupteur `repere.oxaplan3` :
      programme en blocs, créé par le questionnaire v3. Absent pour la v2 (PLAN, wk, FINI). */
  PROG?: Prog;
};

export type HistoCardio = { nom: string; f: FormatCardio; m: Machine; min: number; effort: number; ts: number; ref?: string; run?: boolean };

import type { FormatCardio, Machine, Niveau, Reglages, SeanceCardio } from "./cardio";
import type { LigneHist } from "./historique";
import type { PlanCourse, Sortie } from "./course";
import type { Prevu } from "./agenda";
import type { Prog } from "./plan3/types";
import type { ReponsesV3 } from "./plan3/questionnaire";

/* Séance de la semaine telle qu'affichée (plan IA converti, ou socle par défaut). */
export type SeanceSemaine = {
  t: string;
  f?: string;
  dur?: string;
  sp?: [number, string];
  sport?: number;
  b?: number;
  x?: [string, number, number, string, number][];
  sportOnly?: 1;
};

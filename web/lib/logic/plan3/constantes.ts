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

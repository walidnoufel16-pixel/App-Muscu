/* Oxa Plan v3 — ce que font les écrans du programme (lot 5) : où en est le bloc, la séance à faire,
   les propositions issues des signaux, la fin d'un bloc et le passage au suivant, le changement de jours
   ou de durée en cours de route. Logique pure : le temps vient de l'appelant, l'écran écrit le résultat
   dans Etat.PROG. Les propositions ne sont jamais appliquées d'office (sauf la reprise après une pause,
   qui ne fait qu'alléger la séance du jour : seanceDuJour). */
import { exercicesFaits, type LigneHist } from "@/lib/logic/historique";
import { decisions, signaux, type Decision } from "./ajustement";
import { blocFini, principauxDuBloc, semaineDuBloc } from "./blocs";
import { bilanBloc, blocSuivant, construireBloc, semaineDe, type ChoixSuivant, type SeanceSemaine } from "./index";
import { profilDe, type ReponsesV3 } from "./questionnaire";
import { cleSeance, seanceDuJour, type SeanceJour } from "./seance-jour";
import type { BilanBloc, Bloc, Prog } from "./types";

/** Le bloc en cours (le dernier). */
export const blocEnCours = (P: Prog): Bloc => P.blocs[P.blocs.length - 1];

/** Séances faites d'une semaine du bloc (rangs dans la semaine). */
export function faitesSemaine(bloc: Bloc, semaine: number, H: LigneHist[]): Set<number> {
  const pre = `v3|${bloc.n}|${semaine}|`;
  return new Set(H.filter((l) => l.s.startsWith(pre)).map((l) => Number(l.s.slice(pre.length))));
}

export type Vue = {
  bloc: Bloc;
  /** Semaine du bloc (bornée à sa durée). */
  semaine: number;
  /** Le bloc est arrivé au bout : place au bilan. */
  fini: boolean;
  /** Séances dosées de la semaine en cours. */
  seances: SeanceSemaine[];
  faites: Set<number>;
  /** Séance proposée aujourd'hui (null : semaine faite). */
  jour: SeanceJour | null;
  propositions: Decision[];
};

/** Tout ce qu'affiche l'écran du programme. */
export function vueProgramme(P: Prog, H: LigneHist[], maintenant: number): Vue {
  const bloc = blocEnCours(P), fini = blocFini(bloc, maintenant);
  const semaine = Math.min(semaineDuBloc(bloc, maintenant), bloc.semaines);
  /* depuis le début du bloc : ses jours à lui (un changement de jours ne juge pas les semaines d'avant) */
  const sig = signaux({ H, principaux: principauxDuBloc(bloc), jours: P.jours, depuis: bloc.debut, maintenant });
  return {
    bloc, semaine, fini,
    seances: semaineDe(bloc, P.profil, P.duree, semaine),
    faites: faitesSemaine(bloc, semaine, H),
    jour: fini ? null : seanceDuJour(bloc, P.profil, P.duree, H, maintenant),
    propositions: fini ? [] : decisions(sig, P),
  };
}

/** Une séance précise de la semaine en cours, telle qu'on la fait : raccourcie à `minutes` s'il le faut,
    allégée après une pause. Ses propres lignes d'historique sont écartées : la séance ne change pas pendant
    qu'on la fait (elle compterait sinon comme faite, et la pause comme finie). */
export function seanceV3(P: Prog, H: LigneHist[], maintenant: number, semaine: number, index: number, minutes?: number): SeanceJour | null {
  const bloc = blocEnCours(P);
  const autres = H.filter((l) => l.s !== cleSeance(bloc.n, semaine, index));
  const s = seanceDuJour(bloc, P.profil, P.duree, autres, maintenant, minutes, index);
  return s && s.semaine === semaine ? s : null;
}

/** Clés du journal (LOG) des exercices d'une séance : « v3|bloc|semaine|séance|exercice ». */
export const clesExercices = (n: number, semaine: number, index: number, nb: number) =>
  Array.from({ length: nb }, (_, j) => `${cleSeance(n, semaine, index)}|${j}`);

/** Bilan du bloc en cours, tel qu'il sera figé à sa clôture. */
export const bilanEnCours = (P: Prog, H: LigneHist[], maintenant: number): BilanBloc =>
  bilanBloc(blocEnCours(P), P.profil, P.duree, H, maintenant);

/** Ce que la personne peut changer au bilan avant de continuer. */
export type Changements = { jours?: number[]; duree?: number; objectif?: number };

/** Réponses du questionnaire mises à jour avec les changements (jours, durée, objectif). */
export function avecChangements(q: ReponsesV3, c: Changements): ReponsesV3 {
  const r = { ...q };
  if (c.jours) r.jours = [...new Set(c.jours)].sort((a, b) => a - b);
  if (c.duree) r.duree = c.duree;
  if (c.objectif !== undefined) r.objectif = c.objectif;
  return r;
}

/* Le programme avec ses nouveaux jours, sa durée et son profil (objectif changé), blocs inchangés. */
function reglages(P: Prog, q: ReponsesV3 | undefined, c: Changements): Prog {
  const r: Prog = { ...P, blocs: [...P.blocs] };
  if (c.jours) r.jours = [...new Set(c.jours)].sort((a, b) => a - b);
  if (c.duree) r.duree = c.duree;
  if (c.objectif !== undefined && c.objectif !== P.profil.objectif)
    r.profil = q ? profilDe(avecChangements(q, c)) : { ...P.profil, objectif: c.objectif };
  return r;
}

/* Le bloc en cours, clos maintenant avec son bilan. */
function clos(P: Prog, H: LigneHist[], maintenant: number): Bloc {
  const b = blocEnCours(P);
  return b.fin ? b : { ...b, fin: { quand: maintenant, bilan: bilanBloc(b, P.profil, P.duree, H, maintenant) } };
}

/** Fin de bloc (ou allègement anticipé accepté) : le bloc en cours est clos avec son bilan, puis le bloc
    suivant démarre, avec les jours, la durée et l'objectif éventuellement changés. */
export function continuer(P: Prog, H: LigneHist[], maintenant: number, o: { choix?: ChoixSuivant; changements?: Changements; q?: ReponsesV3 } = {}): Prog {
  const avant = reglages(P, o.q, o.changements ?? {});
  // le bilan se calcule avec les réglages du bloc qui finit
  avant.blocs[avant.blocs.length - 1] = clos(P, H, maintenant);
  const b = blocSuivant(avant, H, maintenant, o.choix);
  return { ...avant, blocs: [...avant.blocs, b] };
}

/** Changer de jours ou de durée en cours de bloc (proposition d'assiduité, ou réglage) : le bloc en cours
    est clos et un bloc du même type reprend pour les semaines qui restaient, construit pour les nouveaux
    réglages. Les exercices déjà faits sont préférés : les principaux ne changent pas sans raison. */
export function changerDispo(P: Prog, H: LigneHist[], maintenant: number, c: { jours?: number[]; duree?: number }): Prog {
  const b = blocEnCours(P), avant = reglages(P, undefined, c);
  const reste = Math.max(1, b.semaines - Math.min(semaineDuBloc(b, maintenant), b.semaines) + 1);
  const nouveau = construireBloc(avant.profil, {
    n: b.n + 1, debut: maintenant, jours: avant.jours, duree: avant.duree, type: b.type, semaines: reste, raison: "choix",
    habitudes: [...principauxDuBloc(b), ...exercicesFaits(H).map((x) => x.id)],
    ajust: { prio: b.evol ?? 0 },
  });
  if (b.evol) nouveau.evol = b.evol;
  avant.blocs[avant.blocs.length - 1] = clos(P, H, maintenant);
  return { ...avant, blocs: [...avant.blocs, nouveau] };
}

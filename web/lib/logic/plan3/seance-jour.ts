/* Oxa Plan v3 — séance du jour et version courte « j'ai moins de temps » (docs/oxa-plan-v3/plan.md §5).
   Une séance ratée ne décale pas tout : la première séance de la semaine pas encore faite est proposée.
   La version courte garde les principaux et coupe d'abord les accessoires les moins utiles pour le volume
   de la semaine (ou les passe en supersets). Logique pure : le temps vient de l'appelant. */
import type { LigneHist } from "@/lib/logic/historique";
import { jourDe } from "@/lib/logic/historique";
import { jourSemaine, joursSansSeance } from "./ajustement";
import { semaineDuBloc } from "./blocs";
import { PAUSE_JOURS, SERIES_MIN } from "./constantes";
import { dose, estAllegement, seriesDepart } from "./dosage";
import { dureeSeance, raccourcir, semaineDe, supersetAccessoires, volume, type SeanceSemaine } from "./index";
import { tientDans } from "./temps";
import type { Bloc, LigneSquelette, ProfilPlan } from "./types";

/** Clé d'une séance du plan v3 dans HIST (`LigneHist.s`) : bloc, semaine, rang dans la semaine. */
export const cleSeance = (n: number, semaine: number, i: number) => `v3|${n}|${semaine}|${i}`;

const estPrincipal = (l: LigneSquelette) => l.role === "principal" || l.role === "lourd";

export type SeanceJour = {
  semaine: number;
  /** Rang de la séance dans la semaine (0, 1…). */
  index: number;
  /** Aujourd'hui est son jour prévu (sinon c'est une séance en retard ou en avance). */
  prevue: boolean;
  seance: SeanceSemaine;
  /** Reprise après une pause : dosée comme une semaine d'allègement. */
  reprise?: true;
  /** Version raccourcie : durée visée et exercices retirés. */
  courte?: { minutes: number; retires: string[] };
};

/** Raccourcit une séance à `minutes` en gardant les principaux : supersets d'accessoires, accessoires dont le
    muscle reste dans sa cible sans eux, séries en moins puis accessoires retirés (les moins utiles d'abord :
    leur muscle est le plus au-dessus de son minimum de la semaine), les principaux ramenés à leurs séries de
    départ avant de couper les derniers accessoires, enfin les principaux eux-mêmes (raccourcir).
    Renvoie les exercices retirés. */
export function raccourcirJour(ex: LigneSquelette[], minutes: number, debutant: boolean, surplus: (l: LigneSquelette) => number): string[] {
  const retires: string[] = [];
  // les accessoires, du moins utile au plus utile (le dernier de la séance d'abord à égalité)
  const ordre = () => ex.map((l, i) => ({ l, i })).filter(({ l }) => !estPrincipal(l))
    .sort((a, b) => surplus(b.l) - surplus(a.l) || b.i - a.i);
  const retirer = (i: number) => {
    if (i > 0 && ex[i - 1].sup) delete ex[i - 1].sup;
    retires.push(ex[i].id);
    ex.splice(i, 1);
    return true;
  };
  const etapes = [
    () => supersetAccessoires(ex),
    () => { const x = ordre().find(({ l }) => surplus(l) >= 0); return !!x && retirer(x.i); },
    () => { const x = ordre().find(({ l }) => l.series > SERIES_MIN); return !!x && (x.l.series--, true); },
    // les principaux redescendent à leurs séries de départ (le plus chargé d'abord) avant de couper les derniers accessoires
    () => {
      const x = ex.filter((l) => estPrincipal(l) && l.series > seriesDepart(l.role)).sort((a, b) => b.series - a.series)[0];
      return !!x && (x.series--, true);
    },
    () => { const x = ordre()[0]; return !!x && retirer(x.i); },
  ];
  while (!tientDans(dureeSeance(ex), minutes)) if (!etapes.some((f) => f())) break;
  const avant = new Set(ex.map((l) => l.id));
  raccourcir(ex, minutes, debutant);
  for (const id of avant) if (!ex.some((l) => l.id === id)) retires.push(id);
  return retires;
}

/** Séance du jour : la première de la semaine du bloc pas encore faite (null si la semaine est faite
    ou le bloc fini). `minutes` : temps disponible aujourd'hui, s'il est plus court que la durée prévue.
    `choisie` : une séance précise de la semaine (celle qu'on est en train de faire), faite ou non. */
export function seanceDuJour(
  bloc: Bloc, p: ProfilPlan, duree: number, H: LigneHist[], maintenant: number, minutes?: number, choisie?: number,
): SeanceJour | null {
  const semaine = semaineDuBloc(bloc, maintenant);
  if (semaine > bloc.semaines || bloc.fin) return null;
  const S = semaineDe(bloc, p, duree, semaine);
  const faites = new Set(H.filter((l) => l.s.startsWith(cleSeance(bloc.n, semaine, 0).slice(0, -1))).map((l) => Number(l.s.split("|")[3])));
  const index = choisie ?? S.findIndex((_, i) => !faites.has(i));
  if (index < 0 || !S[index]) return null;
  const s = S[index];

  // pause de plus de PAUSE_JOURS jours (le bloc avait commencé avant) : reprise allégée
  const sans = joursSansSeance(H, maintenant);
  const reprise = (maintenant - bloc.debut) / 864e5 > PAUSE_JOURS && (sans === null || sans > PAUSE_JOURS)
    && !estAllegement(bloc.type, bloc.semaines, semaine);

  const ex: LigneSquelette[] = s.ex.map(({ dose: d, ...l }) => ({ ...l, series: d.series }));
  let courte: SeanceJour["courte"];
  if (minutes && minutes < duree) {
    const debutant = p.niveau === "debutant" || bloc.type === "fondation";
    // volume de la semaine sans cette séance : ce que l'accessoire apporte au-delà du minimum de son muscle
    const autres = volume(S.filter((_, i) => i !== index).flatMap((x) => x.ex.map((l) => ({ id: l.id, series: l.dose.series }))));
    const surplus = (l: LigneSquelette) => {
      const m = l.muscle, reste = volume(ex.filter((x) => x !== l));
      return (autres[m] ?? 0) + (reste[m] ?? 0) - bloc.cibles[m][0];
    };
    courte = { minutes, retires: raccourcirJour(ex, minutes, debutant, surplus) };
  }
  // les séries viennent déjà de la semaine (allègement compris) : le dosage reprend la fourchette et le RIR
  const ligne = (l: LigneSquelette) => {
    const d = reprise ? dose(l, p, "allegement", 1, 1) : dose(l, p, bloc.type, bloc.semaines, semaine, l.series);
    return { ...l, dose: reprise ? d : { ...d, series: l.series } };
  };
  return {
    semaine, index, prevue: s.jour === jourSemaine(jourDe(maintenant)),
    seance: { ...s, ex: ex.map(ligne) },
    ...(reprise ? { reprise: true as const } : {}),
    ...(courte ? { courte } : {}),
  };
}

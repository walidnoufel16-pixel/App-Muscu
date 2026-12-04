"use client";

import { tr } from "@/lib/i18n";
import { useRouter } from "next/navigation";
import { FirstAidKitIcon, PlayIcon } from "@phosphor-icons/react";
import { EX } from "@/lib/data/exercices";
import { AVERTISSEMENT_SOIN, routineDe, ZONES_SOIN, type RoutineSoin, type ZoneSoin } from "@/lib/data/soin";
import { echauffementSoin, lancerRoutine, minutesRoutine, zonesASoigner } from "@/lib/logic/soin";
import { useRepere } from "@/lib/store";
import { AVANT } from "@/lib/nav";
import { LigneExercice } from "./ligne-exercice";
import { Vignette } from "./exercice-carte";

export { minutesRoutine } from "@/lib/logic/soin";

/** Lance une routine : retrouvée dans Mes séances si elle y est déjà, sinon ajoutée (groupe Soin), puis ouverte. */
export function useLancerRoutine() {
  const router = useRouter();
  const muter = useRepere((s) => s.muter);
  return (z: ZoneSoin) => {
    let i = useRepere.getState().etat.SEANCES.findIndex((s) => s.soin === z);
    if (i < 0) muter((E) => { i = lancerRoutine(E, z); });
    router.push(`/entrainement/seance?l=${i}`, AVANT);
  };
}

/** Carte d'une routine : nom, durée, aperçu des exercices, bouton pour démarrer. */
export function CarteRoutine({ r, titre, compacte }: { r: RoutineSoin; titre?: string; compacte?: boolean }) {
  const lancer = useLancerRoutine();
  return (
    <button onClick={() => lancer(r.z)} className="flex w-full items-center gap-3 rounded-[20px] border border-border/80 bg-card p-3 text-left active:scale-[0.99]">
      <span className="flex -space-x-3">
        {r.ex.slice(0, compacte ? 2 : 3).map((e) => <Vignette key={e.id} id={e.id} className="size-11 rounded-[12px] ring-2 ring-card" />)}
      </span>
      <span className="min-w-0 flex-1">
        <span className="line-clamp-2 text-[16px] leading-tight font-semibold tracking-[-0.01em]">{titre ?? r.nom}</span>
        <span className="mt-0.5 block truncate text-[12.5px] text-muted-foreground">{tr("{n} exercices · environ {m} min", { n: r.ex.length, m: minutesRoutine(r) })}</span>
      </span>
      <span className="grid size-9 shrink-0 place-items-center rounded-full bg-plate text-plate-foreground" aria-hidden><PlayIcon className="size-4" weight="fill" /></span>
    </button>
  );
}

/** Rubrique « Soin & mobilité » de la bibliothèque : la zone choisie (un onglet par zone), routine en tête. */
export function VueSoin({ onFiche, zone }: { onFiche: (id: string) => void; zone: ZoneSoin }) {
  const nom = ZONES_SOIN.find(([z]) => z === zone)?.[1] ?? "";
  return (
    <section aria-label={nom} className="flex flex-col gap-2">
      <CarteRoutine r={routineDe(zone)} titre={tr("Routine · {nom}", { nom: routineDe(zone).nom })} />
      <div className="flex flex-col gap-1.5">
        {Object.keys(EX).filter((o) => EX[o].soin === zone).map((o) => <LigneExercice key={o} id={o} onOuvrir={() => onFiche(o)} />)}
      </div>
      <p className="mt-2 px-1 text-[12.5px] leading-relaxed text-muted-foreground">{tr(AVERTISSEMENT_SOIN)}</p>
    </section>
  );
}

/** Zones de soin à proposer : gênes déclarées et douleur du jour. */
export function useZonesASoigner(): ZoneSoin[] {
  const A = useRepere((s) => s.etat.A);
  return zonesASoigner(A);
}

/** Échauffement de la séance : la routine de la zone sensible, en option (logique : echauffementSoin). */
export function EchauffementSoin({ onFiche }: { onFiche: (id: string) => void }) {
  const A = useRepere((s) => s.etat.A);
  const zones = echauffementSoin(A);
  if (!zones.length) return null;
  return (
    <div className="rounded-[22px] bg-plate-soft p-3.5">
      <p className="flex items-center gap-1.5 text-[14px] font-semibold text-plate-ink"><FirstAidKitIcon className="size-4" weight="fill" />{tr("En option, pour ta zone sensible")}</p>
      <p className="mt-1 text-[12.5px] text-muted-foreground">{tr("Deux ou trois de ces exercices avant de charger, en douceur.")}</p>
      {zones.map((z) => (
        <div key={z.z} className="mt-2.5">
          <div className="mb-1.5 px-1 text-[12.5px] font-medium">{z.nom}</div>
          <div className="flex flex-col gap-1.5">
            {z.ex.map((id) => <LigneExercice key={id} id={id} onOuvrir={() => onFiche(id)} />)}
          </div>
        </div>
      ))}
    </div>
  );
}

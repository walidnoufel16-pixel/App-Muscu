"use client";

/* Entraînement, recentré sur la musculation (option A validée le 14 novembre 2026) : la semaine en
   anneaux, la séance du jour en grand, les protéines du jour, « À venir » (et l'écran Agenda), les
   entraînements épinglés, puis Mes séances et « Plus d'entraînements » (street, course, soin, cardio, défis).
   Programmer : toucher un jour de la semaine ou « Programmer » dans « À venir ». Oxa Plan ne
   s'ouvre que par sa rubrique. */
import { CarteConnu } from "@/components/repere/carte-connu";
import { AvatarProfil } from "@/components/repere/avatar-profil";
import { loc, tr } from "@/lib/i18n";
import { useMemo, useState } from "react";
import { EnTete } from "@/components/repere/en-tete";
import { Reprise } from "@/components/repere/motivation";
import { FeuillesAgenda, type Feuille } from "@/components/repere/agenda";
import { AVenir, CarteDuJour, SemaineAnneaux } from "@/components/repere/accueil-entrainement";
import { Mosaique } from "@/components/repere/rubriques";
import { CarteBlog, EntreesAccueil, LigneAutre, useEpingles } from "@/components/repere/plus-entrainements";
import { useProgramme } from "@/components/repere/programme-vues";
import { jourDe } from "@/lib/logic/historique";
import { useRepere } from "@/lib/store";
import { usePremiereVisite } from "@/lib/entree";
import { cn } from "@/lib/utils";
import { useOxaPlan3, useProgrammeActif } from "@/lib/fonctionnalites";
import { vueProgramme } from "@/lib/logic/plan3/programme";
import { LigneRecuperation } from "@/components/repere/recuperation";
import { AccueilSuivi, CarteModeSuivi } from "@/components/repere/accueil-suivi";
import { enSuivi } from "@/lib/logic/mode";

export default function PageEntrainement() {
  const etat = useRepere((s) => s.etat);
  const premiere = usePremiereVisite();
  const [auj] = useState(() => jourDe(Date.now()));
  const [f, setF] = useState<Feuille | null>(null);
  /* programme sur 8 semaines : ouvert compte par compte, accessible par sa rubrique seulement */
  const prog = useProgrammeActif();
  const { plan, wk, socle, faites } = useProgramme();
  const enProgramme = prog && plan;
  /* nouvel utilisateur : ni séance faite ni séance programmée, pas de semaine à montrer */
  const debutant = !etat.HIST?.length && !etat.CARDIO?.length && !etat.SORTIES?.length && !etat.AGENDA?.length;

  const epingles = useEpingles();
  /* Oxa Plan v3 (interrupteur) : le bloc et la semaine en cours */
  const v3 = useOxaPlan3();
  const vue3 = useMemo(() => (v3 && etat.PROG ? vueProgramme(etat.PROG, etat.HIST || [], Date.parse(auj + "T12:00")) : null), [v3, etat.PROG, etat.HIST, auj]);
  const detail = vue3
    ? { programme: vue3.fini ? tr("Bloc {n} terminé · ton bilan", { n: vue3.bloc.n }) : tr("Bloc {n} · semaine {a} sur {b} · {c}/{d}", { n: vue3.bloc.n, a: vue3.semaine, b: vue3.bloc.semaines, c: vue3.faites.size, d: vue3.seances.length }) }
    : !vue3 && enProgramme && !etat.FINI ? { programme: tr("Semaine {a} sur 8 · {b}/{c}", { a: wk + 1, b: faites, c: socle.length }) } : {};
  const date = new Date(auj + "T12:00").toLocaleDateString(loc(), { weekday: "long", day: "numeric", month: "long" });
  const pseudo = useRepere((s) => s.pseudo);

  /* mode Suivi (docs/produit/mode-suivi) : la semaine, Mes séances, la récupération, puis Plus d'entraînements */
  if (enSuivi(etat))
    return (
      <>
        <EnTete surtitre={date} titre={pseudo && pseudo !== "toi" ? tr("Salut {p} 👋", { p: pseudo }) : tr("Mes séances")} actions={<AvatarProfil />} />
        <div className={cn("flex flex-col gap-3 px-4", premiere && "entree")}>
          <AccueilSuivi auj={auj} setF={setF} />
          {/* comme en Guidé : les entraînements épinglés, Mes séances et Plus d'entraînements (street, course, soin…) */}
          <section className="mt-2 flex flex-col gap-2">
            {epingles.map((a) => <LigneAutre key={a} a={a} />)}
            <EntreesAccueil />
          </section>
          {/* « Comment as-tu connu Oxa ? » une fois une séance faite : avant, elle retardait la première */}
          {!!etat.HIST?.length && <CarteConnu />}
        </div>
        <FeuillesAgenda f={f} setF={setF} auj={auj} />
      </>
    );

  return (
    <>
      <EnTete
        surtitre={debutant ? tr("Bienvenue") : date}
        titre={tr("Entraînement")}
        actions={<AvatarProfil />}
      />
      <div className={cn("flex flex-col gap-3 px-4", premiere && "entree")}>
        {!debutant && <SemaineAnneaux auj={auj} setF={setF} />}
        {!debutant && <LigneRecuperation auj={auj} />}
        <CarteModeSuivi />
        <CarteDuJour auj={auj} setF={setF} />
        <Reprise />
        {/* « Comment as-tu connu Oxa ? » pour qui n'y a jamais répondu (une seule fois) */}
        <CarteConnu />
        <div className="mt-2"><AVenir auj={auj} setF={setF} /></div>
        <section className="mt-2 flex flex-col gap-2">
          {debutant && <h2 className="titre mb-0.5 px-1 text-[20px]">{tr("Par où commencer")}</h2>}
          {prog && <Mosaique rubriques={["programme"]} detail={detail} />}
          {epingles.map((a) => <LigneAutre key={a} a={a} />)}
          <EntreesAccueil />
        </section>
        <CarteBlog />
      </div>
      <FeuillesAgenda f={f} setF={setF} auj={auj} />
    </>
  );
}

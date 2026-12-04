"use client";

/* Une séance, en plein écran : la même pour le plan (semaine et séance en cours
   dans l'état) et pour une séance libre (?l=index). La barre d'onglets s'efface. */
import { pluriel, tr } from "@/lib/i18n";
import { Fragment, Suspense, useEffect, useMemo, useState, ViewTransition } from "react";
import { useRouter, useSearchParams } from "next/navigation";
import { BookmarkSimpleIcon, BowlFoodIcon, ChartLineUpIcon, CheckIcon, FlameIcon, HeartbeatIcon, InfoIcon, PencilSimpleIcon, PlayIcon, PlusIcon } from "@phosphor-icons/react";
import { FeuilleAjout } from "@/components/repere/ajout-exercice";
import { Button } from "@/components/ui/button";
import { Drawer, DrawerContent, DrawerDescription, DrawerTitle } from "@/components/ui/drawer";
import { EnTete } from "@/components/repere/en-tete";
import { Retour } from "@/components/repere/retour";
import { ExerciceCarte, Vignette } from "@/components/repere/exercice-carte";
import { enSuivi } from "@/lib/logic/mode";
import { FormeDuJour } from "@/components/repere/forme";
import { FicheExercice, type FicheOuverte } from "@/components/repere/fiche-exercice";
import { Collation, Echauffement, Remplacer } from "@/components/repere/seance-vues";
import { BandeauDemo, finDemoEnQuittant, VisiteSeance } from "@/components/repere/visites";
import { BarreSerie, TableauSeries } from "@/components/repere/tableau-series";
import { avecSupersets, CadreSuperset, partenaire } from "@/components/repere/superset";
import { CarteSport } from "@/components/repere/carte-sport";
import { EX } from "@/lib/data/exercices";
import { AXES } from "@/lib/data/referentiels";
import {
  alternativesDe, avecSalle, baseRPE, ctxLibre, maxAuDessus, maxHist, propositionLibre, type Ctx, exoFiltre, selDeclare, ctxPlan, journalActif, variationDe, kLibre, curId, nb, espacementDe, key, musclesDe, nomPat, noRPE, okDe, rirTxt, rpeOf, sportsChoisis, titreSeance, week,
} from "@/lib/logic/core";
import { exPourRole, objCollation } from "@/lib/logic/assistant";
import { estPoly } from "@/lib/logic/roles";
import * as act from "@/lib/logic/actions";
import type { BlocCardio, ExLibre, Journal, RoleEx } from "@/lib/logic/types";
import { seanceV3 } from "@/lib/logic/plan3/programme";
import { cleSeance } from "@/lib/logic/plan3/seance-jour";
import { nomSeanceV3, texteRepos } from "@/lib/logic/plan3/libelles";
import { minutesGardees } from "@/components/repere/programme-v3";
import type { Route } from "next";
import { dureeTotale as dureeSeance, minutesBloc, sections, type Element } from "@/lib/logic/combinee";
import { TitrePartie } from "@/components/repere/parties";
import { FORMATS, MACHINES } from "@/lib/logic/cardio";
import { ICONE_FORMAT } from "@/components/repere/reglages-cardio";
import { useRepere } from "@/lib/store";
import { AVANT, parOnglet } from "@/lib/nav";
import { useBrouillon } from "@/lib/brouillon";
import { tactile } from "@/lib/repos";
import { toast } from "sonner";
import { enchainer } from "@/lib/enchainement";
import { ajouterAuSuivi } from "@/lib/suivi";
import { confirmer } from "@/components/repere/confirmer";
import { BoutonArreter } from "@/components/repere/seance-en-cours";
import { usePremiereVisite } from "@/lib/entree";
import { cn } from "@/lib/utils";

type Partie = 0 | 1 | 2;

/* Échauffement ou collation, dans une feuille par-dessus la séance. */
function PartieEnFeuille({ ouvert, onClose, titre, children }: { ouvert: boolean; onClose: () => void; titre: string; children: React.ReactNode }) {
  return (
    <Drawer open={ouvert} onOpenChange={(o) => !o && onClose()}>
      <DrawerContent className="max-h-[90dvh]">
        <div className="overflow-y-auto overscroll-contain pt-2 pb-[max(env(safe-area-inset-bottom),20px)]">
          <DrawerTitle className="mb-3 px-5 text-[22px] font-bold">{titre}</DrawerTitle>
          <DrawerDescription className="sr-only">{titre}</DrawerDescription>
          {children}
        </div>
      </DrawerContent>
    </Drawer>
  );
}

/* Habillage commun : retour, titre, avancement, accès à l'échauffement et à la collation. */
function Cadre({
  surtitre, titre, actions, faits, total, setSect, children, entete,
}: {
  surtitre: React.ReactNode; titre: string; actions?: React.ReactNode; faits: number; total: number;
  sect: Partie; setSect: (p: Partie) => void; children: React.ReactNode; entete?: React.ReactNode;
}) {
  return (
    <>
      <EnTete surtitre={surtitre} titre={titre} gauche={<Retour repli="/entrainement" />} actions={actions} aside={total > 0 && <Anneau faits={faits} total={total} />}>
        {entete}
      </EnTete>
      <div className="px-4 pb-3">
        {/* la séance d'abord ; l'échauffement et la collation s'ouvrent en feuille, sans quitter les exercices */}
        <div className="flex gap-2">
          <button onClick={() => { tactile(5); setSect(0); }} className="flex h-10 items-center gap-1.5 rounded-full border border-border/80 bg-card px-3.5 text-[14px] font-semibold active:scale-[.97]">
            <FlameIcon className="size-4 text-plate-ink" weight="fill" />{tr("Échauffement")}
          </button>
          <button onClick={() => { tactile(5); setSect(2); }} className="flex h-10 items-center gap-1.5 rounded-full border border-border/80 bg-card px-3.5 text-[14px] font-semibold active:scale-[.97]">
            <BowlFoodIcon className="size-4 text-plate-ink" weight="fill" />{tr("Collation")}
          </button>
        </div>
      </div>
      {children}
    </>
  );
}

/* Avancement de la séance : un anneau « 1/7 », « faits » dessous. */
function Anneau({ faits, total }: { faits: number; total: number }) {
  const R = 22, C = 2 * Math.PI * R;
  return (
    <div className="flex shrink-0 flex-col items-center" role="img" aria-label={tr("{faits} exercice{a} terminé{a1} sur {total}", { faits, a: pluriel(faits) ? "s" : "", a1: pluriel(faits) ? "s" : "", total })}>
      <svg viewBox="0 0 52 52" className="size-[52px] -rotate-90" aria-hidden>
        <circle cx="26" cy="26" r={R} fill="none" strokeWidth="5" className="stroke-border" />
        <circle cx="26" cy="26" r={R} fill="none" strokeWidth="5" strokeLinecap="round" className="stroke-plate transition-[stroke-dashoffset] duration-500 ease-out" strokeDasharray={C} strokeDashoffset={C * (1 - faits / total)} />
      </svg>
      <span className="num -mt-[37px] mb-[17px] text-[18px] font-bold">{faits}/{total}</span>
      <span className="text-[11px] font-semibold text-muted-foreground">{tr("faits")}</span>
    </div>
  );
}

function Muscles({ ids }: { ids: string[] }) {
  return (
    <div className="mt-3 flex flex-wrap gap-1.5">
      {musclesDe(ids).map((m) => <span key={m} className="rounded-full bg-card px-2.5 py-1 text-[12.5px] font-medium">{m}</span>)}
    </div>
  );
}

/* Ce qu'annonce la carte : les mêmes répétitions que la première ligne du tableau (tant que rien
   n'est noté), et la charge proposée, pour ne pas avoir à déplier chaque exercice. */
function prescription(x: { ch: string; cote?: unknown }, series: number | string, reps: number | string, kg?: number) {
  if (x.ch === "temps") return `${series} × ${reps}s${x.cote ? tr(" / côté") : ""}`;
  if (x.ch === "dist") return `${series} × ${reps}m`;
  return `${series} × ${reps}${x.cote ? tr(" / côté") : ""}${x.ch === "kg" && kg && +kg > 0 ? ` · ${nb(+kg)} kg` : ""}`;
}

/* ---------------- séance du plan ---------------- */
function SeancePlan() {
  const router = useRouter();
  const etat = useRepere((s) => s.etat);
  const muter = useRepere((s) => s.muter);
  const premiere = usePremiereVisite();
  const [sect, setSect] = useState<Partie>(1);
  /* undefined : pas encore de choix, l'exercice en cours s'ouvre tout seul (aussi au retour après une mise en veille) */
  const [ouvertChoisi, setOuvert] = useState<string | null | undefined>(undefined);
  const [fiche, setFiche] = useState<FicheOuverte | null>(null);
  const [remp, setRemp] = useState<number | null>(null);
  const [reperes, setReperes] = useState(false);
  const W = useMemo(() => week(etat), [etat]);
  const { wk } = etat;
  const day = etat.day < W.length ? etat.day : 0;
  const S = W[day];
  if (!S) return <Introuvable />;

  const ids = (S.x || []).map((e, i) => curId(etat, wk, day, i, e[0], W));
  const cles = (S.x || []).map((_, j) => key(wk, day, j));
  const faits = cles.filter((k) => etat.LOG[k]?.done).length;
  const ouvert = ouvertChoisi === undefined ? (cles.find((k) => !etat.LOG[k]?.done) ?? null) : ouvertChoisi;

  const ouvrirFiche = (i: number) => {
    const e = S.x![i], id = ids[i], alts = alternativesDe(etat.A, id);
    setFiche({
      id, idx: i, pres: [e[1], e[2], e[3]], libelle: e[4] ? "principal" : "accessoire",
      rpe: noRPE(id) ? undefined : rpeOf(etat.A, wk, id, e[4]),
      onRemplacer: alts.length > 1 && !etat.LOG[key(wk, day, i)]?.done ? () => { setFiche(null); setRemp(i); } : undefined,
    });
  };
  const rempIdx = remp ?? 0, rempOrig = S.x?.[rempIdx]?.[0];
  const rempCur = remp != null && rempOrig ? curId(etat, wk, day, rempIdx, rempOrig, W) : undefined;
  const kRemp = key(wk, day, rempIdx), permRemp = day + "|" + rempIdx;
  const nom = S.b ? tr("Bonus") : S.sportOnly ? tr("Ton sport") : tr("Séance {a}", { a: day + 1 });

  return (
    <Cadre
      surtitre={<>{nom}{" "}{tr("· semaine")}{" "}{wk + 1} · <span className="num text-[13px]">{tr("RPE")}{" "}{baseRPE(wk)}</span></>}
      titre={S.sportOnly ? tr("Ton sport") : titreSeance(S.t)}
      faits={faits} total={S.sportOnly ? 0 : cles.length}
      sect={sect} setSect={setSect}
      actions={<Button variant="ghost" size="icon" aria-label={tr("Repères de placement")} onClick={() => setReperes(true)}><InfoIcon className="size-5" /></Button>}
      entete={!S.sportOnly && <Muscles ids={ids} />}
    >
      {S.sportOnly ? (
        <CarteSport />
      ) : (
        <>
          <PartieEnFeuille ouvert={sect === 0} onClose={() => setSect(1)} titre={tr("Échauffement")}>
            <Echauffement ids={ids} bonus={!!S.b} onFiche={(id) => { setSect(1); setFiche({ id, idx: -1, pres: [1, 10, "—"], libelle: tr("échauffement") }); }} />
          </PartieEnFeuille>
          <PartieEnFeuille ouvert={sect === 2} onClose={() => setSect(1)} titre={tr("Collation")}>
            <Collation obj={etat.A.objectif ?? 0} />
          </PartieEnFeuille>
          {(
            <div className={cn("flex flex-col gap-2.5 px-4", premiere && "entree")}>
              <FormeDuJour cles={cles} />
              {(S.x || []).map((e, i) => {
                const c = ctxPlan(etat, i, W)!, x = EX[c.id], k = c.k, L: Journal | undefined = journalActif(etat.LOG[k]);
                const r = noRPE(c.id) ? 0 : rpeOf(etat.A, wk, c.id, e[4]);
                const prescr = prescription(x, e[1], L ? e[2] : (c.base?.reps || e[2]), L ? undefined : c.base?.v);
                const badge = etat.SWAP[k] ? "aujourd'hui" : etat.SWAPP[day + "|" + i] ? tr("remplacé") : undefined;
                const fini = () => enchainer({ k, cles, titre: titreSeance(S.t), setOuvert });
                return (
                  <ExerciceCarte
                    key={k} ancre={k}
                    num={i + 1} id={c.id} prescr={prescr} repos={e[3]} rpe={r} role={e[4]} badge={badge} variation={L ? 0 : variationDe(c)}
                    L={L} n={e[1]} ouvert={ouvert === k}
                    onToggle={() => { tactile(5); setOuvert(ouvert === k ? null : k); }}
                    onFiche={() => ouvrirFiche(i)}
                    onRemplacer={L?.done ? undefined : () => setRemp(i)}
                    onTout={() => { tactile(12); muter((E) => act.toutCocher(E, c)); if (!L?.done && useRepere.getState().etat.LOG[k]?.done) { if (r) setOuvert(k); else fini(); } }}
                  >
                    <TableauSeries c={c} rpe={r} onReplier={() => setOuvert(null)} onFini={fini} garder={() => setOuvert(k)} />
                  </ExerciceCarte>
                );
              })}
              <p className="px-2 pt-1 text-center text-[12.5px] leading-relaxed text-muted-foreground">
                {tr("Effort visé")}{" "}<b className="font-semibold text-foreground">{tr("RPE")}{" "}{baseRPE(wk)}</b> : {rirTxt(baseRPE(wk))}{" "}{tr("à la fin de chaque série.")}
              </p>
              {faits < cles.length && <div className="mt-2 mb-28"><BoutonArreter s={`${wk}|${day}`} nom={titreSeance(S.t)} onArretee={() => { parOnglet(); router.replace("/entrainement"); }} /></div>}
            </div>
          )}
        </>
      )}

      {/* mode séance : la série à faire, validée d'un toucher en bas de l'écran */}
      {!S.sportOnly && ouvert && (() => {
        const i = cles.indexOf(ouvert), c = i >= 0 ? ctxPlan(etat, i, W) : null;
        const rb = c ? (noRPE(c.id) ? 0 : rpeOf(etat.A, wk, c.id, S.x?.[i]?.[4] ?? 0)) : 0;
        return <BarreSerie c={c ?? null} rpe={rb} garder={() => setOuvert(ouvert)} onFini={() => enchainer({ k: ouvert, cles, titre: titreSeance(S.t), setOuvert })} />;
      })()}
      <FicheExercice fiche={fiche} onClose={() => setFiche(null)} />
      {rempOrig && (
        <Remplacer
          ouvert={remp != null}
          onClose={() => setRemp(null)}
          titre={rempCur ? EX[rempCur].n : ""}
          sousTitre={rempCur ? tr("Remplacer · {a}", { a: nomPat(EX[rempCur].pat) }) : ""}
          liste={rempCur ? alternativesDe(etat.A, rempCur) : []}
          courant={rempCur}
          actions={(o) => (
            <>
              <Button variant="soft" onClick={() => { muter((E) => act.swap(E, rempIdx, o, rempOrig, "jour")); setRemp(null); }}>{tr("Pour aujourd'hui")}</Button>
              <Button onClick={() => { muter((E) => act.swap(E, rempIdx, o, rempOrig, "tjs")); setRemp(null); }}>{tr("Pour toujours")}</Button>
            </>
          )}
          pied={
            etat.SWAP[kRemp] || etat.SWAPP[permRemp] ? (
              <Button variant="ghost" className="mt-2 w-full" onClick={() => { muter((E) => act.swap(E, rempIdx, rempOrig, rempOrig, "reset")); setRemp(null); }}>{tr("Revenir à {a}", { a: EX[rempOrig].n.toLowerCase() })}</Button>
            ) : null
          }
        />
      )}
      <Drawer open={reperes} onOpenChange={setReperes}>
        <DrawerContent>
          <div className="px-5 pb-[max(env(safe-area-inset-bottom),24px)]">
            <DrawerTitle className="mt-2 text-[22px] font-bold">{tr("Repères de placement")}</DrawerTitle>
            <DrawerDescription className="sr-only">{tr("Quand placer cette séance dans ta semaine")}</DrawerDescription>
            <div className="mt-4 flex flex-col gap-3">
              <Repere titre={tr("Quand la placer")} texte={espacementDe(W, day)[1]} />
              {S.b ? <Repere titre={tr("Séance bonus")} texte={tr("Axée sur {a}. Elle ajoute du volume, mais aucune règle de progression n'en dépend. La sauter ne décale rien.", { a: (AXES[etat.A.axe ?? 0] || "").toLowerCase() })} /> : null}
              {S.sport === 1 && sportsChoisis(etat.A).length ? <Repere titre={tr("Tes sports")} texte={tr("Séance la plus lourde sur les jambes. Garde au moins un jour plein entre elle et ta pratique.")} /> : null}
            </div>
          </div>
        </DrawerContent>
      </Drawer>
    </Cadre>
  );
}

function Repere({ titre, texte }: { titre: string; texte: string }) {
  if (!texte) return null;
  return (
    <div className="rounded-2xl bg-muted/70 p-3.5">
      <div className="text-[14px] font-semibold">{titre}</div>
      <p className="mt-1 text-[14px] leading-relaxed text-muted-foreground">{texte}</p>
    </div>
  );
}

/* ---------------- séance libre ---------------- */
function SeanceLibre({ i }: { i: number }) {
  const router = useRouter();
  const { etat, muter } = useRepere();
  const suivi = enSuivi(etat);
  const setLibre = useBrouillon((s) => s.setLibre);
  const premiere = usePremiereVisite();
  const [sect, setSect] = useState<Partie>(1);
  /* undefined : pas encore de choix, l'exercice en cours s'ouvre tout seul (aussi au retour après une mise en veille) */
  const [ouvertChoisi, setOuvert] = useState<string | null | undefined>(undefined);
  const [fiche, setFiche] = useState<FicheOuverte | null>(null);
  const [ajout, setAjout] = useState(false);
  /* « Remplacer » en séance libre : l'indice de l'exercice à remplacer */
  const [remp, setRemp] = useState<number | null>(null);
  const [maintenant] = useState(() => Date.now());
  const S = etat.SEANCES[i];
  if (!S) return <Introuvable />;

  const cles = S.ex.map((_, m) => ctxLibre(etat, i, m)?.k).filter((q): q is string => !!q);
  const ouvert = ouvertChoisi === undefined ? (cles.find((k, m) => !(etat.LOG[k]?.ex === S.ex[m]?.id && etat.LOG[k]?.done)) ?? null) : ouvertChoisi;
  /* un bloc cardio est fait s'il a été joué aujourd'hui */
  const blocFait = (id: string) => (etat.CARDIO || []).some((h) => h.ref === id && new Date(h.ts).toDateString() === new Date(maintenant).toDateString());
  const blocs = S.blocs || [];
  const faits = S.ex.filter((e, m) => etat.LOG[kLibre(i, m)]?.ex === e.id && etat.LOG[kLibre(i, m)]?.done).length + blocs.filter((b) => blocFait(b.id)).length;
  /* « Ajouter à mon suivi » : dès qu'une série est validée ; les exercices pas finis sont signalés */
  const entamee = S.ex.some((_, m) => { const L = etat.LOG[kLibre(i, m)]; return !!L && (L.series || []).some((x) => okDe(L, x)); });
  const suivre = async () => {
    const restants = S.ex.filter((e, m) => !(etat.LOG[kLibre(i, m)]?.ex === e.id && etat.LOG[kLibre(i, m)]?.done)).length;
    if (restants && !(await confirmer({ titre: tr("Ajouter à mon suivi ?"), texte: tr(pluriel(restants) ? "{n} exercices ne sont pas terminés : seules les séries validées comptent." : "{n} exercice n'est pas terminé : seules les séries validées comptent.", { n: restants }), ok: tr("Ajouter") }))) return;
    tactile(12);
    ajouterAuSuivi(i);
    /* la séance finie ne reste pas dans la pile : Progrès s'ouvre comme depuis son onglet */
    parOnglet(); router.replace("/progres");
  };
  /* chaque exercice garde sa position d'origine : ses séries le suivront (reattacherJournaux) */
  const modifier = () => { setLibre({ ...structuredClone(S), ex: S.ex.map((e, o) => ({ ...e, o })), idx: i }); router.push("/entrainement/composer", AVANT); };
  /* ajout en cours de séance : à la fin, ouvert tout de suite (les clés des exercices existants ne bougent pas) */
  const ajouterExo = (id: string) => {
    const j = S.ex.length;
    tactile(8);
    muter((E) => { E.SEANCES[i].ex.push(exPourRole(id, E.SEANCES[i].obj ?? E.A.objectif ?? 0, E.A.regularite)); });
    setOuvert(kLibre(i, j));
    setTimeout(() => document.getElementById("ex-" + kLibre(i, j))?.scrollIntoView({ behavior: "smooth", block: "start" }), 450);
  };

  /* superset : une série validée ouvre l'autre exercice (s'il lui reste des séries) ; après le
     premier, le repos court s'appelle « Enchaîne · … » */
  const enchainement = (j: number) => {
    const p = partenaire(S.ex, j);
    if (p < 0) return {};
    return {
      enchaine: S.ex[j].sup ? EX[S.ex[p].id]?.n : undefined,
      onValide: () => {
        const k = kLibre(i, p), L = useRepere.getState().etat.LOG[k];
        if (L?.ex === S.ex[p].id && L.done) return;
        setOuvert(k);
        /* sous l'en-tête collant : le haut de la carte reste visible */
        setTimeout(() => { const el = document.getElementById("ex-" + k); if (el) window.scrollTo({ top: el.getBoundingClientRect().top + window.scrollY - 76, behavior: "smooth" }); }, 350);
      },
    };
  };

  /* Carte d'un élément de la séance : bloc cardio ou exercice avec son tableau de séries. */
  const carteSeance = (el: Element) => {
    if (el.t === "bloc") return <BlocSeance key={el.b.id} b={el.b} fait={blocFait(el.b.id)} onLancer={() => router.push(`/entrainement/cardio?l=${i}&b=${el.b.id}` as Route, AVANT)} />;
    const e = el.e, j = el.i;
    const c = ctxLibre(etat, i, j);
    if (!c) return null;
    /* un journal laissé là par un autre exercice n'est pas le sien */
    /* mode Suivi : ni effort visé ni « C'était comment ? » */
    const x = EX[e.id], L = etat.LOG[c.k]?.ex === e.id ? journalActif(etat.LOG[c.k]) : undefined, r = suivi || noRPE(e.id) ? 0 : 8;
    const fini = () => enchainer({ k: c.k, cles, titre: S.nom, setOuvert });
    const prescr = prescription(x, e.s, L ? e.r : (c.base?.reps || e.r), L || c.vide ? undefined : c.base?.v);
    return (
      <ExerciceCarte
        key={c.k} ancre={c.k}
        num={j + 1} id={e.id} prescr={prescr} repos={e.p} rpe={r} ro={e.ro} variation={L ? 0 : variationDe(c)} L={L} n={e.s} ouvert={ouvert === c.k}
        onToggle={() => { tactile(5); setOuvert(ouvert === c.k ? null : c.k); }}
        onFiche={() => setFiche({ id: e.id, idx: -1, pres: [e.s, e.r, e.p], libelle: tr("séance libre"), rpe: r || undefined })}
        /* remplaçable tant qu'aucune série n'est validée (les séries notées restent à leur exercice) */
        onRemplacer={L && (L.done || L.series?.some((x) => x.ok)) ? undefined : () => { tactile(5); setRemp(j); }}
        onTout={() => { tactile(12); muter((E) => act.toutCocher(E, c)); if (!L?.done && useRepere.getState().etat.LOG[c.k]?.done) { if (r) setOuvert(c.k); else fini(); } }}
      >
        <TableauSeries c={c} rpe={r} onReplier={() => setOuvert(null)} onFini={fini} garder={() => setOuvert(c.k)} {...enchainement(j)} />
      </ExerciceCarte>
    );
  };
  const parts = sections(S);

  return (
    <Cadre
      surtitre={tr("{a} · {length}\u00a0exercice{a1}{a2} · environ\u00a0{a3}\u00a0min", { a: blocs.length ? tr("Séance combinée") : tr("Ma séance"), length: S.ex.length, a1: pluriel(S.ex.length) ? "s" : "", a2: blocs.length ? tr(" + {length} cardio", { length: blocs.length }) : "", a3: dureeSeance(S) })}
      titre={S.nom}
      faits={faits} total={cles.length + blocs.length}
      sect={sect} setSect={setSect}
      actions={<>
        {/* séance d'Oxa pas encore gardée : un geste pour la mettre dans « Mes séances » */}
        {S.auto && <Button variant="ghost" size="sm" className="text-[15px] text-plate-ink" onClick={() => { tactile(8); muter((E) => { delete E.SEANCES[i].auto; }); toast.success(tr("Gardée dans Mes séances")); }}><BookmarkSimpleIcon className="size-4" />{tr("Garder")}</Button>}
        <Button variant="ghost" size="sm" className="text-[15px] text-plate-ink" onClick={modifier}><PencilSimpleIcon className="size-4" />{tr("Modifier")}</Button>
      </>}
      entete={
        <>
          <ViewTransition name={`vignettes-${i}`} share="morph" default="none">
            <span className="mt-3 flex -space-x-4">
              {S.ex.slice(0, 3).map((e) => EX[e.id] && <Vignette key={e.id} id={e.id} className="size-16 rounded-[16px] ring-[3px] ring-background" />)}
            </span>
          </ViewTransition>
          <Muscles ids={S.ex.map((e) => e.id)} />
        </>
      }
    >
      <PartieEnFeuille ouvert={sect === 0} onClose={() => setSect(1)} titre={tr("Échauffement")}>
        <Echauffement ids={S.ex.map((e) => e.id)} avecSoin={!S.soin} onFiche={(id) => { setSect(1); setFiche({ id, idx: -1, pres: [1, 10, "—"], libelle: tr("échauffement") }); }} />
      </PartieEnFeuille>
      <PartieEnFeuille ouvert={sect === 2} onClose={() => setSect(1)} titre={tr("Collation")}>
        <Collation obj={objCollation(etat.A, S)} onChanger={(o) => muter((E) => { E.SEANCES[i].colObj = o; })} />
      </PartieEnFeuille>
      {(
        <div className={cn("flex flex-col gap-2.5 px-4", premiere && "entree")}>
          {!suivi && <FormeDuJour cles={cles} />}
          {parts.map((sec) => (
            /* titre de partie (soin & mobilité, musculation, cardio) quand la séance en a plusieurs ;
               les deux exercices d'un superset dans un même cadre */
            <Fragment key={"p" + sec.debut}>
              {parts.length > 1 && <TitrePartie p={sec.p} />}
              {avecSupersets(sec.el, carteSeance, (a, enfants) => <CadreSuperset key={"ss" + a.i}>{enfants}</CadreSuperset>)}
            </Fragment>
          ))}
          <button onClick={() => { tactile(6); setAjout(true); }} className="flex items-center justify-center gap-2 rounded-[18px] border border-dashed border-plate/60 py-3 text-[14.5px] font-semibold text-plate-ink active:scale-[.99]">
            <PlusIcon className="size-4" weight="bold" />{tr("Ajouter un exercice")}
          </button>
          {!suivi && <p className="px-2 pt-1 text-center text-[12.5px] text-muted-foreground">
            {tr("Effort visé")}{" "}<b className="font-semibold text-foreground">{tr("RPE 8")}</b> : {rirTxt(8)}{" "}{tr("à la fin de chaque série.")}
          </p>}
          {!entamee && <div className="h-24" aria-hidden />}
          {entamee && (
            <section className="mt-2 mb-28 rounded-[22px] bg-card p-4 text-center" aria-label={tr("Ajouter à mon suivi")}>
              <Button variant="plate" size="lg" className="w-full rounded-2xl" onClick={suivre}><ChartLineUpIcon weight="bold" />{tr("Ajouter à mon suivi")}</Button>
              <p className="mt-2 text-[12.5px] text-muted-foreground">{tr("Elle s'enregistre dans Progrès et repart à zéro pour la prochaine fois.")}</p>
              <div className="mt-2 border-t border-border/70 pt-1"><BoutonArreter s={`L|${i}`} nom={S.nom} onArretee={() => { parOnglet(); router.replace("/entrainement"); }} /></div>
            </section>
          )}
        </div>
      )}
      <FeuilleAjout
        une ouvert={ajout} onClose={() => setAjout(false)} onAjouter={ajouterExo} pris={(o) => S.ex.some((e) => e.id === o)}
        onFiche={(id) => setFiche({ id, idx: -1, pres: [3, 10, tr("90 s")], libelle: tr("bibliothèque") })}
      />
      {/* mode séance : la série à faire, validée d'un toucher en bas de l'écran */}
      {ouvert && (() => {
        const m = S.ex.findIndex((_, j) => ctxLibre(etat, i, j)?.k === ouvert), c = m >= 0 ? ctxLibre(etat, i, m) : null;
        const ss = m >= 0 && partenaire(S.ex, m) >= 0 ? tr("Superset · {l}", { l: S.ex[m].sup ? "A" : "B" }) : undefined;
        return <BarreSerie c={c ?? null} rpe={c && !suivi && !noRPE(c.id) ? 8 : 0} garder={() => setOuvert(ouvert)} etiquette={ss} {...(m >= 0 ? enchainement(m) : {})} onFini={() => enchainer({ k: ouvert, cles, titre: S.nom, setOuvert })} />;
      })()}
      <FicheExercice fiche={fiche} onClose={() => setFiche(null)} />
      {(() => {
        const cur = remp != null ? S.ex[remp]?.id : undefined;
        const sel = avecSalle(selDeclare(etat.A), etat.A), dans = new Set(S.ex.map((e) => e.id));
        const liste = cur ? [cur, ...Object.keys(EX).filter((o) => !dans.has(o) && EX[o].pat === EX[cur].pat && exoFiltre(o, sel))] : [];
        return (
          <Remplacer
            ouvert={!!cur} onClose={() => setRemp(null)}
            titre={cur ? EX[cur].n : ""} sousTitre={cur ? tr("Remplacer · {a}", { a: nomPat(EX[cur].pat) }) : ""}
            liste={liste} courant={cur}
            onChoisir={(o) => {
              const j = remp!;
              muter((E) => {
                const e = E.SEANCES[i]?.ex[j];
                if (!e) return;
                const x = EX[o], old = EX[e.id];
                if (x.ch !== old.ch) e.r = x.ch === "temps" ? 45 : x.ch === "dist" ? 250 : 10;
                /* l'étiquette (base, isolation…) ne suit que si le nouvel exercice joue le même rôle */
                if (e.ro && (e.ro === "g" ? x.pat !== old.pat : estPoly(o) !== estPoly(e.id))) delete e.ro;
                e.id = o;
              });
              toast(tr("Remplacé : {n}", { n: EX[o].n }));
              setRemp(null);
            }}
          />
        );
      })()}
    </Cadre>
  );
}

/* ---------------- séance Oxa Plan v3 ----------------
   Une séance de la semaine du bloc (?v3=bloc.semaine.séance, &m=minutes pour la version courte). Journal :
   « v3|bloc|semaine|séance|exercice », l'exercice repéré par sa place dans le squelette du bloc (stable même
   raccourcie) ; l'historique la range sous cleSeance (lib/logic/cle-seance.ts). Charges : double progression
   dans la fourchette (propositionLibre). */
const RO_V3: Record<string, RoleEx> = { lourd: "b", principal: "b", complement: "c", isolation: "i", gainage: "g" };
function SeanceV3({ n, semaine, index, minutes }: { n: number; semaine: number; index: number; minutes?: number }) {
  const router = useRouter();
  const { etat, muter } = useRepere();
  const premiere = usePremiereVisite();
  const [sect, setSect] = useState<Partie>(1);
  const [ouvertChoisi, setOuvert] = useState<string | null | undefined>(undefined);
  const [fiche, setFiche] = useState<FicheOuverte | null>(null);
  const [maintenant] = useState(() => Date.now());
  const P = etat.PROG, bloc = P?.blocs[P.blocs.length - 1];
  const sj = useMemo(() => (P && bloc?.n === n ? seanceV3(P, etat.HIST || [], maintenant, semaine, index, minutes) : null), [P, bloc, n, etat.HIST, maintenant, semaine, index, minutes]);
  if (!P || !bloc || !sj) return <Introuvable />;
  const S = sj.seance, cle = cleSeance(n, semaine, index), nom = nomSeanceV3(bloc.seances[index] ?? S, bloc.seances), rir = S.ex[0]?.dose.rir ?? 2;
  const ordre = bloc.seances[index].ex.map((l) => l.id);
  const cles = S.ex.map((l) => `${cle}|${ordre.indexOf(l.id)}`);
  const ex: ExLibre[] = S.ex.map((l) => ({
    id: l.id, s: l.dose.series, r: Math.round((l.dose.reps[0] + l.dose.reps[1]) / 2), p: texteRepos(l.dose.repos), ro: RO_V3[l.role], ...(l.sup ? { sup: 1 as const } : {}),
  }));
  const ctx = (j: number): Ctx | null => {
    const e = ex[j], k = cles[j], p = e && propositionLibre(etat, e, { obj: P.profil.objectif, k });
    if (!p) return null;
    const c: Ctx = { k, id: e.id, n: e.s, base: p.base, why: p.why, repos: e.p, prev: p.prev };
    const max = maxAuDessus(e.id, maxHist(etat, e.id, k), p.prev);
    return max ? { ...c, max } : c;
  };
  const rpeDe = (id: string) => (noRPE(id) ? 0 : 10 - rir);
  const faits = cles.filter((k, j) => etat.LOG[k]?.ex === ex[j].id && etat.LOG[k]?.done).length;
  const ouvert = ouvertChoisi === undefined ? (cles.find((k, j) => !(etat.LOG[k]?.ex === ex[j].id && etat.LOG[k]?.done)) ?? null) : ouvertChoisi;
  const fin = (k: string) => enchainer({ k, cles, titre: nom, setOuvert });
  const enchainement = (j: number) => {
    const p = partenaire(ex, j);
    if (p < 0) return {};
    return {
      enchaine: ex[j].sup ? EX[ex[p].id]?.n : undefined,
      onValide: () => {
        const k = cles[p], L = useRepere.getState().etat.LOG[k];
        if (L?.ex === ex[p].id && L.done) return;
        setOuvert(k);
        setTimeout(() => { const el = document.getElementById("ex-" + k); if (el) window.scrollTo({ top: el.getBoundingClientRect().top + window.scrollY - 76, behavior: "smooth" }); }, 350);
      },
    };
  };
  const carte = (el: Element) => {
    if (el.t !== "ex") return null;
    const j = el.i, e = ex[j], l = S.ex[j], c = ctx(j);
    if (!c) return null;
    const x = EX[e.id], L = etat.LOG[c.k]?.ex === e.id ? journalActif(etat.LOG[c.k]) : undefined, r = rpeDe(e.id);
    const reps = l.dose.reps[0] === l.dose.reps[1] ? l.dose.reps[0] : `${l.dose.reps[0]}–${l.dose.reps[1]}`;
    return (
      <ExerciceCarte
        key={c.k} ancre={c.k}
        num={j + 1} id={e.id} prescr={prescription(x, e.s, reps, L ? undefined : c.base?.v)} repos={e.p} rpe={r} ro={e.ro} variation={L ? 0 : variationDe(c)} L={L} n={e.s} ouvert={ouvert === c.k}
        onToggle={() => { tactile(5); setOuvert(ouvert === c.k ? null : c.k); }}
        onFiche={() => setFiche({ id: e.id, idx: -1, pres: [e.s, e.r, e.p], libelle: tr("Oxa Plan"), rpe: r || undefined })}
        onTout={() => { tactile(12); muter((E) => act.toutCocher(E, c)); if (!L?.done && useRepere.getState().etat.LOG[c.k]?.done) { if (r) setOuvert(c.k); else fin(c.k); } }}
      >
        <TableauSeries c={c} rpe={r} onReplier={() => setOuvert(null)} onFini={() => fin(c.k)} garder={() => setOuvert(c.k)} {...enchainement(j)} />
      </ExerciceCarte>
    );
  };
  return (
    <Cadre
      surtitre={<>{tr("Bloc {n} · semaine {s}", { n, s: semaine })} · <span className="num text-[13px]">{tr("RIR {r}", { r: rir })}</span></>}
      titre={nom} faits={faits} total={cles.length} sect={sect} setSect={setSect}
      entete={<Muscles ids={ex.map((e) => e.id)} />}
    >
      <PartieEnFeuille ouvert={sect === 0} onClose={() => setSect(1)} titre={tr("Échauffement")}>
        <Echauffement ids={ex.map((e) => e.id)} onFiche={(id) => { setSect(1); setFiche({ id, idx: -1, pres: [1, 10, "—"], libelle: tr("échauffement") }); }} />
      </PartieEnFeuille>
      <PartieEnFeuille ouvert={sect === 2} onClose={() => setSect(1)} titre={tr("Collation")}>
        <Collation obj={P.profil.objectif} />
      </PartieEnFeuille>
      <div className={cn("flex flex-col gap-2.5 px-4", premiere && "entree")}>
        {(sj.courte || sj.reprise) && (
          <p className="rounded-2xl bg-plate-soft px-4 py-3 text-[14px] leading-relaxed">
            {sj.reprise ? tr("Reprise après une pause : moins de séries et plus de marge cette semaine.") : tr("Version {m} min : les principaux restent.", { m: sj.courte!.minutes })}
          </p>
        )}
        <FormeDuJour cles={cles} />
        {avecSupersets(ex.map((e, i) => ({ t: "ex" as const, e, i })), carte, (a, enfants) => <CadreSuperset key={"ss" + a.i}>{enfants}</CadreSuperset>)}
        <p className="px-2 pt-1 text-center text-[12.5px] leading-relaxed text-muted-foreground">
          {tr("Effort visé")}{" "}<b className="font-semibold text-foreground">{tr("RIR {r}", { r: rir })}</b> : {rirTxt(10 - rir)}{" "}{tr("à la fin de chaque série.")}{" "}
          {tr("Dans la fourchette, ajoute des répétitions, puis de la charge.")}
        </p>
        {faits < cles.length && <div className="mt-2 mb-28"><BoutonArreter s={cle} nom={nom} onArretee={() => router.replace("/entrainement/programme")} /></div>}
      </div>
      {ouvert && (() => {
        const m = cles.indexOf(ouvert), c = m >= 0 ? ctx(m) : null;
        const ss = m >= 0 && partenaire(ex, m) >= 0 ? tr("Superset · {l}", { l: ex[m].sup ? "A" : "B" }) : undefined;
        return <BarreSerie c={c} rpe={c ? rpeDe(c.id) : 0} garder={() => setOuvert(ouvert)} etiquette={ss} {...(m >= 0 ? enchainement(m) : {})} onFini={() => fin(ouvert)} />;
      })()}
      <FicheExercice fiche={fiche} onClose={() => setFiche(null)} />
    </Cadre>
  );
}

function Introuvable() {
  return (
    <>
      <EnTete titre={tr("Séance introuvable")} gauche={<Retour repli="/entrainement" />} />
      <p className="px-5 text-[15px] text-muted-foreground">{tr("Cette séance n'existe plus sur ce téléphone.")}</p>
    </>
  );
}

function Seance() {
  const q = useSearchParams(), l = q.get("l"), v3 = q.get("v3")?.split(".").map(Number), demo = q.get("demo") === "1" && !!useRepere.getState().avantDemo;
  const router = useRouter();
  /* démonstration (Visites guidées › Ta séance) : en quittant la page, l'état d'avant revient */
  useEffect(() => (demo ? finDemoEnQuittant(() => location.pathname.includes("/entrainement/seance") && location.search.includes("demo=1")) : undefined), [demo]);
  return (
    <>
      {demo && <BandeauDemo onQuitter={() => router.replace("/entrainement" as Route)} />}
      {v3?.length === 3 && v3.every(Number.isInteger)
        ? <SeanceV3 n={v3[0]} semaine={v3[1]} index={v3[2]} minutes={Number(q.get("m")) || minutesGardees(cleSeance(v3[0], v3[1], v3[2]))} />
        : l != null ? <SeanceLibre i={Number(l)} /> : <SeancePlan />}
      <VisiteSeance force={demo} />
    </>
  );
}

export default function PageSeance() {
  return (
    <Suspense>
      <Seance />
    </Suspense>
  );
}

/* Bloc cardio dans une séance combinée : il se lance dans le minuteur cardio. */
function BlocSeance({ b, fait, onLancer }: { b: BlocCardio; fait: boolean; onLancer: () => void }) {
  const I = ICONE_FORMAT[b.f];
  return (
    <div className={cn("flex items-center gap-3.5 rounded-[20px] border p-3", fait ? "border-plate/60 bg-card" : "border-plate/40 bg-plate-soft")}>
      <span className="grid size-14 shrink-0 place-items-center rounded-[14px] bg-plate text-plate-foreground"><I className="size-7" weight="fill" /></span>
      <span className="flex min-w-0 flex-1 flex-col gap-0.5">
        <span className="flex items-center gap-1.5 text-[11px] font-semibold tracking-[0.1em] text-plate-ink uppercase"><HeartbeatIcon className="size-3.5" weight="fill" />{tr("Bloc cardio")}</span>
        <span className="truncate text-[16px] font-semibold tracking-[-0.01em]">{FORMATS[b.f].nom}</span>
        <span className="truncate text-[12.5px] text-muted-foreground">{tr("{nom} · {a} min{a1}", { nom: MACHINES[b.m].nom, a: minutesBloc(b), a1: fait ? tr(" · fait aujourd'hui") : "" })}</span>
      </span>
      {fait ? (
        <span className="grid size-9 place-items-center rounded-full bg-plate text-plate-foreground" aria-label={tr("Fait aujourd'hui")}><CheckIcon className="size-4" weight="bold" /></span>
      ) : (
        <Button variant="plate" size="sm" className="rounded-full px-4" onClick={onLancer}><PlayIcon weight="fill" />{tr("Lancer")}</Button>
      )}
    </div>
  );
}

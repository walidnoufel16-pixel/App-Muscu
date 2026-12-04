"use client";

/* Oxa Plan v3 (docs/oxa-plan-v3/plan.md §5, lot 5) : le bloc en cours, la séance du jour (avec « j'ai moins
   de temps »), la semaine, les propositions issues des signaux (jamais imposées), puis le bilan du bloc et
   le bloc suivant, où l'on peut changer ses jours, sa durée et son objectif. Affiché par
   app/entrainement/programme quand l'interrupteur `repere.oxaplan3` est allumé. La logique :
   lib/logic/plan3/programme.ts. */
import { useMemo, useState, useSyncExternalStore } from "react";
import { useRouter } from "next/navigation";
import type { Route } from "next";
import { ArrowRightIcon, CaretDownIcon, CheckIcon, ClockIcon, LightningIcon, PlayIcon, SlidersHorizontalIcon, XIcon } from "@phosphor-icons/react";
import { Button } from "@/components/ui/button";
import { Drawer, DrawerContent, DrawerDescription, DrawerTitle } from "@/components/ui/drawer";
import { EnTete } from "@/components/repere/en-tete";
import { Retour } from "@/components/repere/retour";
import { confirmer } from "@/components/repere/confirmer";
import { EcranDispo, EcranObjectif, type Maj } from "@/components/repere/questionnaire-v3";
import { tp, tr } from "@/lib/i18n";
import { EX } from "@/lib/data/exercices";
import { nb } from "@/lib/logic/core";
import { jourEnCours } from "@/lib/logic/historique";
import { DUREES_SEANCE } from "@/lib/logic/plan3/constantes";
import { MUSCLES_CIBLES, semaineDe, type LigneSemaine, type SeanceSemaine } from "@/lib/logic/plan3";
import { JOURS_COURTS, JOURS_LONGS, nomBloc, nomMuscle, nomSeanceV3 } from "@/lib/logic/plan3/libelles";
import { useTextesBloc } from "@/lib/textes-plan";
import { avecChangements, bilanEnCours, changerDispo, continuer, faitesSemaine, seanceV3, vueProgramme, type Changements } from "@/lib/logic/plan3/programme";
import { depuisV2, passerEnV3, type ReponsesV3 } from "@/lib/logic/plan3/questionnaire";
import { cleSeance } from "@/lib/logic/plan3/seance-jour";
import type { Decision } from "@/lib/logic/plan3/ajustement";
import type { Prog } from "@/lib/logic/plan3/types";
import { AVANT } from "@/lib/nav";
import { tactile } from "@/lib/repos";
import { useRepere } from "@/lib/store";
import { cn } from "@/lib/utils";

/* ---------------- petites mémoires de l'appareil ---------------- */

/* Propositions écartées (« Pas maintenant ») : une par type, bloc et semaine. */
const CLE_IGNOREES = "repere.oxaplan3.ignorees";
const lireIgnorees = (): string[] => { try { return JSON.parse(localStorage.getItem(CLE_IGNOREES) || "[]"); } catch { return []; } };
const abonner = (f: () => void) => { window.addEventListener("storage", f); return () => window.removeEventListener("storage", f); };
let cache = "", cacheVal: string[] = [];
const ignorees = () => { const s = (() => { try { return localStorage.getItem(CLE_IGNOREES) || ""; } catch { return ""; } })(); if (s !== cache) { cache = s; cacheVal = lireIgnorees(); } return cacheVal; };
function ignorer(k: string) {
  try { localStorage.setItem(CLE_IGNOREES, JSON.stringify([...lireIgnorees(), k].slice(-40))); window.dispatchEvent(new StorageEvent("storage")); } catch {}
}

/* Temps choisi pour une séance (« j'ai moins de temps ») : gardé pour la reprendre telle quelle. */
const CLE_MINUTES = "repere.oxaplan3.minutes";
export function minutesGardees(cle: string): number | undefined {
  try { const v = JSON.parse(localStorage.getItem(CLE_MINUTES) || "null"); return v?.cle === cle ? v.m : undefined; } catch { return undefined; }
}
const garderMinutes = (cle: string, m?: number) => { try { localStorage.setItem(CLE_MINUTES, JSON.stringify(m ? { cle, m } : null)); } catch {} };

/** Lien vers une séance du programme, raccourcie ou non. */
export const lienSeanceV3 = (n: number, semaine: number, i: number, m?: number) =>
  `/entrainement/seance?v3=${n}.${semaine}.${i}${m ? `&m=${m}` : ""}` as Route;

/* ---------------- briques ---------------- */

function Carte({ children, className }: { children: React.ReactNode; className?: string }) {
  return <section className={cn("rounded-[22px] bg-card p-4", className)}>{children}</section>;
}
function Titre({ children }: { children: React.ReactNode }) {
  return <h2 className="titre mt-3 mb-1 px-1 text-[20px]">{children}</h2>;
}
const fourchette = (d: LigneSemaine["dose"]) => (d.reps[0] === d.reps[1] ? `${d.reps[0]}` : `${d.reps[0]}–${d.reps[1]}`) + (d.tenu ? " s" : "");
const dosage = (l: LigneSemaine) => `${l.dose.series} × ${fourchette(l.dose)}`;

/** Les exercices d'une séance, avec leur dosage ; les supersets réunis. */
function ListeExercices({ ex }: { ex: LigneSemaine[] }) {
  return (
    <ol className="mt-2 flex flex-col">
      {ex.map((l, i) => {
        const dansSup = !!l.sup || (i > 0 && !!ex[i - 1].sup);
        return (
          <li key={l.id + i} className={cn("flex items-center gap-2 py-1.5 text-[14.5px]", dansSup && "border-l-2 border-plate pl-2")}>
            <span className="min-w-0 flex-1 truncate">{EX[l.id]?.n ?? l.id}</span>
            {(l.role === "principal" || l.role === "lourd") && <span className="rounded-full bg-plate-soft px-2 py-0.5 text-[11px] font-semibold text-plate-ink">{tr("principal")}</span>}
            <span className="num shrink-0 text-[13.5px] text-muted-foreground">{dosage(l)}</span>
          </li>
        );
      })}
    </ol>
  );
}

/* ---------------- réglages : jours, durée (et objectif au bilan) ---------------- */

function useBrouillon(P: Prog, A: Parameters<typeof depuisV2>[0] & { q3?: ReponsesV3 }) {
  const base = useMemo<ReponsesV3>(() => ({ ...(A.q3 ?? depuisV2(A)), jours: [...P.jours], duree: P.duree, objectif: P.profil.objectif }), [A, P]);
  const [q, setQ] = useState<ReponsesV3>(base);
  const majQ: Maj = (fn) => setQ((x) => { const c = structuredClone(x); fn(c); return c; });
  const changements = (): Changements => ({
    ...(q.jours && q.jours.join() !== P.jours.join() ? { jours: q.jours } : {}),
    ...(q.duree && q.duree !== P.duree ? { duree: q.duree } : {}),
    ...(q.objectif !== undefined && q.objectif !== P.profil.objectif ? { objectif: q.objectif } : {}),
  });
  return { q, majQ, changements };
}

/** Feuille « Mes jours et ma durée » : en cours de bloc, le bloc repart pour les semaines qui restaient. */
function FeuilleDispo({ ouvert, onClose, depart }: { ouvert: boolean; onClose: () => void; depart?: { jours?: number[]; duree?: number } }) {
  const { etat, muter } = useRepere();
  const P = etat.PROG!;
  const [q, setQ] = useState<ReponsesV3>(() => ({ jours: depart?.jours ?? [...P.jours], duree: depart?.duree ?? P.duree }));
  const majQ: Maj = (fn) => setQ((x) => { const c = structuredClone(x); fn(c); return c; });
  const ok = (q.jours?.length ?? 0) >= 2 && !!q.duree;
  const change = ok && (q.jours!.join() !== P.jours.join() || q.duree !== P.duree);
  const valider = () => {
    tactile(12);
    muter((E) => {
      if (!E.PROG) return;
      E.PROG = changerDispo(E.PROG, E.HIST || [], Date.now(), { jours: q.jours, duree: q.duree });
      E.A.q3 = avecChangements(E.A.q3 ?? depuisV2(E.A), { jours: q.jours, duree: q.duree });
    });
    onClose();
  };
  return (
    <Drawer open={ouvert} onOpenChange={(o) => !o && onClose()}>
      <DrawerContent className="max-h-[92dvh]">
        <div className="overflow-y-auto overscroll-contain px-5 pt-2 pb-[max(env(safe-area-inset-bottom),20px)]">
          <DrawerTitle className="mb-1 text-[22px] font-bold">{tr("Mes jours et ma durée")}</DrawerTitle>
          <DrawerDescription className="mb-4 text-[14px] leading-relaxed text-muted-foreground">
            {tr("Ton bloc se reconstruit pour les semaines qui restent. Tes exercices principaux restent les mêmes quand c'est possible.")}
          </DrawerDescription>
          <div className="flex flex-col gap-6"><EcranDispo q={q} majQ={majQ} /></div>
          <Button variant="plate" size="xl" className="mt-6 w-full" disabled={!change} onClick={valider}>{tr("Appliquer")}</Button>
        </div>
      </DrawerContent>
    </Drawer>
  );
}

/* ---------------- propositions (§5) ---------------- */

function Proposition({ d, P, semaine, onDispo }: { d: Decision; P: Prog; semaine: number; onDispo: (x: { jours?: number[]; duree?: number }) => void }) {
  const muter = useRepere((s) => s.muter);
  const n = P.blocs[P.blocs.length - 1].n, cle = `${d.k}|${n}|${semaine}`;
  const pasMaintenant = <Button variant="ghost" size="sm" onClick={() => { tactile(6); ignorer(cle); }}>{tr("Pas maintenant")}</Button>;
  const cadre = (icone: React.ReactNode, titre: string, texte: string, actions?: React.ReactNode) => (
    <Carte className="border border-plate/50 bg-plate-soft/50">
      <div className="flex items-start gap-3">
        <span className="grid size-9 shrink-0 place-items-center rounded-full bg-plate text-plate-foreground">{icone}</span>
        <div className="min-w-0 flex-1">
          <div className="text-[16px] font-semibold">{titre}</div>
          <p className="mt-0.5 text-[14px] leading-relaxed text-muted-foreground">{texte}</p>
        </div>
      </div>
      {actions && <div className="mt-3 flex flex-wrap justify-end gap-2">{actions}</div>}
    </Carte>
  );
  if (d.k === "reprise")
    return cadre(<PlayIcon className="size-4" weight="fill" />, tr("Reprise en douceur"), tr("Plus de 10 jours sans séance : tes séances de cette semaine sont allégées pour reprendre sans te blesser."));
  if (d.k === "allegement")
    return cadre(<LightningIcon className="size-4" weight="fill" />, tr("Une semaine plus légère ?"),
      tr("Tes performances baissent ou tes séances te paraissent dures. Une semaine d'allègement maintenant t'aiderait à repartir plus fort."),
      <>{pasMaintenant}<Button variant="plate" size="sm" onClick={async () => {
        if (!(await confirmer({ titre: tr("Alléger maintenant ?"), texte: tr("Ton bloc s'arrête ici avec son bilan, et une semaine d'allègement commence."), ok: tr("Alléger") }))) return;
        tactile(12);
        muter((E) => { if (E.PROG) E.PROG = continuer(E.PROG, E.HIST || [], Date.now(), { choix: { type: "allegement" } }); });
      }}>{tr("Alléger maintenant")}</Button></>);
  if (d.k === "assiduite")
    return cadre(<ClockIcon className="size-4" weight="bold" />, tr("Un rythme plus facile à tenir ?"),
      tr("Tu as fait moins de séances que prévu ces deux dernières semaines. Mieux vaut un programme plus court que tu fais vraiment."),
      <>
        {pasMaintenant}
        {d.duree && <Button variant="soft" size="sm" onClick={() => onDispo({ duree: d.duree })}>{tr("Séances de {d} min", { d: d.duree })}</Button>}
        {d.jours && <Button variant="plate" size="sm" onClick={() => onDispo({ jours: P.jours.slice(0, d.jours) })}>{tp(d.jours, "{n} jour", "{n} jours")}</Button>}
      </>);
  return cadre(<ArrowRightIcon className="size-4" weight="bold" />, tr("Des mouvements à changer"),
    tr("{e} ne progresse plus. Il changera au prochain bloc pour relancer tes progrès.", { e: d.ids.map((id) => EX[id]?.n ?? id).join(", ") }),
    pasMaintenant);
}

/* ---------------- séance du jour ---------------- */

function SeanceDuJour({ P, semaine, index }: { P: Prog; semaine: number; index: number }) {
  const router = useRouter();
  const etat = useRepere((s) => s.etat);
  const [maintenant] = useState(() => Date.now());
  const n = P.blocs[P.blocs.length - 1].n, cle = cleSeance(n, semaine, index);
  const [m, setM] = useState<number | undefined>(() => minutesGardees(cle));
  const s = useMemo(() => seanceV3(P, etat.HIST || [], maintenant, semaine, index, m), [P, etat.HIST, maintenant, semaine, index, m]);
  const enCours = !!jourEnCours(etat, cle);
  if (!s) return null;
  const courtes = DUREES_SEANCE.filter((d) => d < P.duree);
  const S = s.seance;
  return (
    <Carte className="bg-foreground text-background">
      <div className="text-[12px] font-bold tracking-[0.08em] uppercase opacity-70">
        {enCours ? tr("Séance en cours") : s.prevue ? tr("Aujourd'hui") : tr("Prochaine séance · prévue {j}", { j: JOURS_LONGS()[S.jour].toLowerCase() })}
      </div>
      <div className="mt-1 text-[24px] leading-tight font-bold tracking-[-0.02em]">{nomSeanceV3(S)}</div>
      <div className="mt-1 text-[14px] opacity-75">
        {tp(S.ex.length, "{n} exercice", "{n} exercices")} · {tr("environ {d} min", { d: m ?? P.duree })} · {tr("RIR {r}", { r: S.ex[0]?.dose.rir ?? 2 })}
      </div>
      {s.reprise && <p className="mt-2 text-[13.5px] opacity-85">{tr("Version reprise : moins de séries, plus de marge.")}</p>}
      {!enCours && courtes.length > 0 && (
        <div className="mt-4">
          <div className="text-[13px] font-semibold opacity-80">{tr("J'ai moins de temps")}</div>
          <div className="mt-2 flex flex-wrap gap-1.5">
            {courtes.map((d) => (
              <button key={d} aria-pressed={m === d} onClick={() => { tactile(6); const v = m === d ? undefined : d; setM(v); garderMinutes(cle, v); }}
                className={cn("h-9 rounded-full border px-3.5 text-[14px] font-semibold", m === d ? "border-plate bg-plate text-plate-foreground" : "border-background/30")}>
                {tr("{d} min", { d })}
              </button>
            ))}
          </div>
          {s.courte && (
            <p className="mt-2 text-[13.5px] leading-relaxed opacity-85">
              {s.courte.retires.length
                ? tr("Les principaux restent. Retirés : {e}.", { e: [...new Set(s.courte.retires)].map((id) => EX[id]?.n ?? id).join(", ") })
                : tr("Les principaux restent ; des accessoires passent en superset ou perdent une série.")}
            </p>
          )}
        </div>
      )}
      <Button variant="plate" size="xl" className="mt-4 w-full" onClick={() => { tactile(10); router.push(lienSeanceV3(n, semaine, index, m), AVANT); }}>
        <PlayIcon weight="fill" />{enCours ? tr("Reprendre") : tr("Commencer")}
      </Button>
      <details className="mt-3 group">
        <summary className="flex cursor-pointer list-none items-center gap-1 text-[13.5px] font-semibold opacity-80">
          {tr("Voir les exercices")}<CaretDownIcon className="size-3.5 transition-transform group-open:rotate-180" weight="bold" />
        </summary>
        <div className="[&_li]:border-background/15 opacity-90"><ListeExercices ex={S.ex} /></div>
      </details>
    </Carte>
  );
}

/* ---------------- passage v2 → v3 (lot 7) ----------------
   Compte ouvert à la v3 qui suit encore un programme v2 : une seule porte, en tête de l'écran du programme
   (le même en mode Suivi et Guidé). Le questionnaire v3 s'ouvre pré-rempli d'après les réponses v2 ; le
   programme v2 et l'historique restent intacts jusqu'à la fin du questionnaire. */
export function CartePasserV3() {
  const router = useRouter();
  const muter = useRepere((s) => s.muter);
  const passer = () => { tactile(10); muter((E) => { passerEnV3(E); }); router.push("/questionnaire", AVANT); };
  return (
    <section aria-label={tr("Nouvel Oxa Plan")} className="mb-4 rounded-[20px] border-2 border-plate/70 bg-card p-4">
      <span className="inline-block rounded-full bg-plate px-2.5 py-1 text-[11px] font-extrabold tracking-[0.04em] text-plate-foreground uppercase">{tr("Nouveau")}</span>
      <h2 className="mt-2 text-[17px] leading-tight font-bold">{tr("Le nouvel Oxa Plan est prêt pour toi")}</h2>
      <p className="mt-1 text-[13.5px] leading-snug text-muted-foreground">{tr("Des blocs qui s'ajustent à tes séances, à tes jours et à ton temps. Tes réponses sont reprises et ton historique est gardé : il sert à régler ton premier bloc.")}</p>
      <Button variant="plate" size="xl" className="mt-3 w-full" onClick={passer}>{tr("Passer au nouvel Oxa Plan")}<ArrowRightIcon className="size-4" weight="bold" /></Button>
    </section>
  );
}

/* ---------------- écran du programme ---------------- */

export function ProgrammeV3() {
  const router = useRouter();
  const etat = useRepere((s) => s.etat);
  const P = etat.PROG;
  if (!P) return (
    <>
      <EnTete surtitre={tr("Oxa Plan")} titre={tr("Programme")} gauche={<Retour repli="/entrainement" />} />
      <div className="flex flex-col gap-3 px-5">
        <p className="text-[15px] leading-relaxed text-muted-foreground">{tr("Tu n'as pas encore de programme. Sept questions suffisent pour le construire.")}</p>
        <Button variant="plate" size="xl" onClick={() => router.push("/questionnaire", AVANT)}>{tr("Construire mon programme")}</Button>
      </div>
    </>
  );
  return <Programme P={P} />;
}

function Programme({ P }: { P: Prog }) {
  const H = useRepere((s) => s.etat.HIST);
  const [maintenant] = useState(() => Date.now());
  const v = useMemo(() => vueProgramme(P, H || [], maintenant), [P, H, maintenant]);
  const ign = useSyncExternalStore(abonner, ignorees, () => [] as string[]);
  const [dispo, setDispo] = useState<{ jours?: number[]; duree?: number } | null>(null);
  const [semaineVue, setSemaineVue] = useState<number | null>(null);
  /* textes modèles tout de suite, ceux de l'IA quand ils arrivent (lot 6) */
  const tx = useTextesBloc(P, v.fini ? undefined : v.bloc);
  if (v.fini || !tx) return <BilanV3 P={P} />;
  const { bloc, semaine } = v, sv = semaineVue ?? semaine;
  const seances: SeanceSemaine[] = sv === semaine ? v.seances : semaineDe(bloc, P.profil, P.duree, sv);
  const faites = sv === semaine ? v.faites : faitesSemaine(bloc, sv, H || []);
  const props = v.propositions.filter((d) => !ign.includes(`${d.k}|${bloc.n}|${semaine}`));
  return (
    <>
      <EnTete surtitre={tr("Oxa Plan · bloc {n}", { n: bloc.n })} titre={tx.titre} gauche={<Retour repli="/entrainement" />}
        actions={<Button variant="ghost" size="icon" aria-label={tr("Mes jours et ma durée")} onClick={() => setDispo({})}><SlidersHorizontalIcon className="size-5" /></Button>}>
        <p className="mt-1 text-[14.5px] leading-relaxed text-muted-foreground">{tx.intro} {tx.ia || bloc.raison !== "depart" ? tx.pourquoi : ""}</p>
        <div className="mt-3 flex items-center gap-2">
          <div className="flex flex-1 gap-1" aria-hidden>
            {Array.from({ length: bloc.semaines }, (_, k) => <span key={k} className={cn("h-1.5 flex-1 rounded-full", k + 1 < semaine ? "bg-foreground" : k + 1 === semaine ? "bg-plate" : "bg-muted")} />)}
          </div>
          <span className="num shrink-0 text-[13px] font-semibold text-muted-foreground">{tr("Semaine {a} sur {b}", { a: semaine, b: bloc.semaines })}</span>
        </div>
      </EnTete>
      <div className="flex flex-col gap-3 px-4 pb-10">
        {props.map((d) => <Proposition key={d.k} d={d} P={P} semaine={semaine} onDispo={setDispo} />)}
        {v.jour
          ? <SeanceDuJour key={`${v.jour.semaine}.${v.jour.index}`} P={P} semaine={v.jour.semaine} index={v.jour.index} />
          : <Carte><div className="flex items-center gap-2 text-[16px] font-semibold"><CheckIcon className="size-5 text-plate-ink" weight="bold" />{tr("Semaine terminée")}</div>
              <p className="mt-1 text-[14px] text-muted-foreground">{semaine < bloc.semaines ? tr("La semaine {n} commence lundi. Récupère bien.", { n: semaine + 1 }) : tr("Ton bloc se termine : le bilan arrive lundi.")}</p></Carte>}

        <Titre>{tr("La semaine")}</Titre>
        <div className="flex gap-1.5 overflow-x-auto px-1 pb-1">
          {Array.from({ length: bloc.semaines }, (_, k) => k + 1).map((w) => (
            <button key={w} aria-pressed={w === sv} onClick={() => { tactile(5); setSemaineVue(w); }}
              className={cn("h-9 shrink-0 rounded-full border px-3.5 text-[13.5px] font-semibold", w === sv ? "border-foreground bg-foreground text-background" : "border-border bg-card", w < semaine && w !== sv && "text-muted-foreground")}>
              {tr("S{n}", { n: w })}{w === bloc.semaines && bloc.type !== "allegement" && bloc.type !== "maintien" && bloc.type !== "fondation" ? " · " + tr("allègement") : ""}
            </button>
          ))}
        </div>
        {seances.map((s, i) => (
          <SeanceDeLaSemaine key={i} s={s} fait={faites.has(i)} jouable={sv === semaine && !faites.has(i) && v.jour?.index !== i ? lienSeanceV3(bloc.n, sv, i) : undefined} />
        ))}

        {(bloc.alerte || bloc.sansExercice) && (
          <Carte className="bg-muted/60">
            {bloc.alerte && <p className="text-[14px] leading-relaxed">
              {tr("Pour atteindre ton objectif de volume ({m}), il faudrait {d} min de plus par séance{j}.", {
                m: bloc.alerte.muscles.map(nomMuscle).join(", ").toLowerCase(), d: bloc.alerte.minutes, j: bloc.alerte.jourEnPlus ? tr(" ou un jour de plus") : "",
              })}
            </p>}
            {bloc.sansExercice && <p className={cn("text-[14px] leading-relaxed text-muted-foreground", bloc.alerte && "mt-2")}>
              {tr("Aucun exercice possible avec ton matériel et tes contraintes pour : {m}.", { m: bloc.sansExercice.map(nomMuscle).join(", ").toLowerCase() })}
            </p>}
          </Carte>
        )}
        {tx.choix.length > 0 && (
          <Carte>
            <div className="text-[16px] font-semibold">{tr("Les choix de ce bloc")}</div>
            <ul className="mt-2 flex flex-col gap-2.5">
              {tx.choix.map((c, i) => (
                <li key={i} className="text-[14px] leading-relaxed"><span className="font-semibold">{c.titre}</span> <span className="text-muted-foreground">{c.texte}</span></li>
              ))}
            </ul>
          </Carte>
        )}
        <p className="px-2 pt-1 text-center text-[12.5px] leading-relaxed text-muted-foreground">
          {tr("RIR : répétitions gardées en réserve à la fin de chaque série. Dans la fourchette, ajoute des répétitions, puis de la charge.")}
        </p>
      </div>
      <FeuilleDispo key={JSON.stringify(dispo)} ouvert={!!dispo} onClose={() => setDispo(null)} depart={dispo ?? undefined} />
    </>
  );
}

function SeanceDeLaSemaine({ s, fait, jouable }: { s: SeanceSemaine; fait: boolean; jouable?: Route }) {
  const router = useRouter();
  const [ouvert, setOuvert] = useState(false);
  return (
    <Carte className="py-3">
      <button onClick={() => { tactile(5); setOuvert(!ouvert); }} aria-expanded={ouvert} className="flex w-full items-center gap-3 text-left">
        <span className={cn("grid size-10 shrink-0 place-items-center rounded-full text-[13px] font-bold", fait ? "bg-plate text-plate-foreground" : "bg-muted")}>
          {fait ? <CheckIcon className="size-4" weight="bold" /> : JOURS_COURTS()[s.jour]}
        </span>
        <span className="min-w-0 flex-1">
          <span className="block truncate text-[16px] font-semibold">{nomSeanceV3(s)}</span>
          <span className="block text-[13px] text-muted-foreground">{JOURS_LONGS()[s.jour]} · {tp(s.ex.length, "{n} exercice", "{n} exercices")}{fait ? " · " + tr("faite") : ""}</span>
        </span>
        <CaretDownIcon className={cn("size-4 text-muted-foreground transition-transform", ouvert && "rotate-180")} weight="bold" />
      </button>
      {ouvert && (
        <>
          <ListeExercices ex={s.ex} />
          {jouable && <Button variant="soft" className="mt-2 w-full" onClick={() => router.push(jouable, AVANT)}>{tr("Faire cette séance")}</Button>}
        </>
      )}
    </Carte>
  );
}

/* ---------------- bilan de bloc et bloc suivant ---------------- */

function BilanV3({ P }: { P: Prog }) {
  const { etat, muter } = useRepere();
  const [maintenant] = useState(() => Date.now());
  const H = useMemo(() => etat.HIST || [], [etat.HIST]);
  const bilan = useMemo(() => bilanEnCours(P, H, maintenant), [P, H, maintenant]);
  const { q, majQ, changements } = useBrouillon(P, etat.A);
  const [alleger, setAlleger] = useState(bilan.fatigue);
  const [regler, setRegler] = useState<null | "dispo" | "objectif">(null);
  const c = changements(), choix = alleger ? { type: "allegement" as const } : undefined;
  const okDispo = (q.jours?.length ?? 0) >= 2, sigC = JSON.stringify(c), q3 = etat.A.q3;
  /* aperçu du bloc suivant avec les réglages choisis (recalculé seulement quand ils changent) */
  const suite = useMemo(() => (okDispo
    ? continuer(P, H, maintenant, { choix: alleger ? { type: "allegement" } : undefined, changements: JSON.parse(sigC) as Changements, q: q3 })
    : null), [P, H, maintenant, alleger, sigC, okDispo, q3]);
  const bloc = P.blocs[P.blocs.length - 1], prochain = suite?.blocs[suite.blocs.length - 1];
  /* « pourquoi ce bloc » : texte de l'IA pour l'aperçu, demandé une fois les réglages posés ; rangé sous le
     numéro du bloc suivant, il resservira tel quel si les réglages ne changent plus */
  const txSuite = useTextesBloc(suite ?? P, prochain, { attente: 1500 });
  const { faites, prevues } = bilan.assiduite;
  const valider = () => {
    tactile(14);
    muter((E) => {
      if (!E.PROG) return;
      E.PROG = continuer(E.PROG, E.HIST || [], Date.now(), { choix, changements: c, q: E.A.q3 });
      if (Object.keys(c).length) E.A.q3 = avecChangements(E.A.q3 ?? depuisV2(E.A), c);
    });
    window.scrollTo({ top: 0 });
  };
  const muscles = MUSCLES_CIBLES.filter((m) => (bilan.volume.prevu[m] ?? 0) > 0);
  return (
    <>
      <EnTete surtitre={tr("Bloc {n} · {t} · terminé", { n: bloc.n, t: nomBloc(bloc.type) })} titre={tr("Ton bilan")} gauche={<Retour repli="/entrainement" />} />
      <div className="flex flex-col gap-3 px-4 pb-10">
        <div className="grid grid-cols-2 gap-2">
          <Carte className="text-center"><div className="num text-[30px] font-bold">{faites}<span className="text-[18px] text-muted-foreground">/{prevues}</span></div><div className="text-[13px] text-muted-foreground">{tr("séances faites")}</div></Carte>
          <Carte className="text-center"><div className="num text-[30px] font-bold">{bilan.progres.filter((x) => x.pct > 0).length}<span className="text-[18px] text-muted-foreground">/{bilan.progres.length}</span></div><div className="text-[13px] text-muted-foreground">{tr("mouvements en progrès")}</div></Carte>
        </div>

        {bilan.progres.length > 0 && (
          <Carte>
            <div className="text-[16px] font-semibold">{tr("Tes mouvements principaux")}</div>
            <ul className="mt-2 flex flex-col">
              {bilan.progres.map((x) => (
                <li key={x.id} className="flex items-center gap-2 py-1.5 text-[14.5px]">
                  <span className="min-w-0 flex-1 truncate">{EX[x.id]?.n ?? x.id}</span>
                  <span className="num text-[13px] text-muted-foreground">{nb(Math.round(x.avant))} → {nb(Math.round(x.apres))}{EX[x.id]?.ch === "kg" ? " kg" : ""}</span>
                  <span className={cn("num w-14 text-right text-[13.5px] font-semibold", x.pct > 0 ? "text-plate-ink" : "text-muted-foreground")}>{x.pct > 0 ? "+" : ""}{Math.round(x.pct * 100)} %</span>
                </li>
              ))}
            </ul>
            <p className="mt-1 text-[12.5px] text-muted-foreground">{tr("Charge maximale estimée sur une répétition, du début à la fin du bloc.")}</p>
          </Carte>
        )}

        {muscles.length > 0 && (
          <Carte>
            <div className="text-[16px] font-semibold">{tr("Volume réalisé")}</div>
            <p className="text-[12.5px] text-muted-foreground">{tr("Séries effectives sur le bloc, faites sur prévues.")}</p>
            <ul className="mt-2 flex flex-col gap-1.5">
              {muscles.map((m) => {
                const p = bilan.volume.prevu[m] ?? 0, r = bilan.volume.realise[m] ?? 0;
                return (
                  <li key={m} className="text-[13.5px]">
                    <div className="flex justify-between"><span>{nomMuscle(m)}</span><span className="num text-muted-foreground">{nb(r)} / {nb(p)}</span></div>
                    <div className="mt-0.5 h-1.5 rounded-full bg-muted"><div className="h-full rounded-full bg-plate" style={{ width: `${Math.min(100, (r / p) * 100)}%` }} /></div>
                  </li>
                );
              })}
            </ul>
          </Carte>
        )}

        {(bilan.stagnants.length > 0 || bilan.fatigue) && (
          <Carte className="bg-muted/60 text-[14px] leading-relaxed">
            {bilan.stagnants.length > 0 && <p>{tr("Sans progrès ces dernières séances : {e}. Ils changent au prochain bloc.", { e: bilan.stagnants.map((id) => EX[id]?.n ?? id).join(", ") })}</p>}
            {bilan.fatigue && <p className={cn(bilan.stagnants.length > 0 && "mt-2")}>{tr("Des signes de fatigue en fin de bloc : les séries baissent un peu au prochain.")}</p>}
          </Carte>
        )}

        <Titre>{tr("La suite")}</Titre>
        {prochain && (
          <Carte className="bg-foreground text-background">
            <div className="text-[12px] font-bold tracking-[0.08em] uppercase opacity-70">{tr("Bloc {n}", { n: prochain.n })} · {tp(prochain.semaines, "{n} semaine", "{n} semaines")}</div>
            <div className="mt-1 text-[24px] font-bold tracking-[-0.02em]">{txSuite?.titre ?? nomBloc(prochain.type)}</div>
            <p className="mt-1 text-[14px] leading-relaxed opacity-80">{txSuite?.pourquoi} {txSuite?.intro}</p>
            <p className="mt-2 text-[13.5px] opacity-75">{prochain.seances.map((s) => `${JOURS_COURTS()[s.jour]} ${nomSeanceV3(s)}`).join(" · ")}</p>
          </Carte>
        )}

        <Carte>
          <div className="text-[16px] font-semibold">{tr("Avant de continuer")}</div>
          <p className="mt-0.5 text-[14px] text-muted-foreground">{tr("Tes jours, ta durée ou ton objectif ont changé ? Ajuste-les ici.")}</p>
          {bilan.fatigue && (
            <label className="mt-3 flex items-center gap-3 text-[15px]">
              <input type="checkbox" checked={alleger} onChange={(e) => setAlleger(e.target.checked)} className="size-5 accent-[var(--plate)]" />
              {tr("Commencer par une semaine d'allègement")}
            </label>
          )}
          <div className="mt-3 flex flex-col gap-2">
            <Reglage ouvert={regler === "dispo"} onToggle={() => setRegler(regler === "dispo" ? null : "dispo")}
              titre={tr("Jours et durée")} valeur={`${(q.jours || []).map((j) => JOURS_COURTS()[j]).join(", ")} · ${tr("{d} min", { d: q.duree ?? P.duree })}`}>
              <EcranDispo q={q} majQ={majQ} />
            </Reglage>
            <Reglage ouvert={regler === "objectif"} onToggle={() => setRegler(regler === "objectif" ? null : "objectif")}
              titre={tr("Objectif")} valeur={[tr("Prendre du muscle"), tr("Gagner en force"), tr("M'affiner et perdre du gras"), tr("Rester en forme")][q.objectif ?? 0]}>
              <EcranObjectif q={q} majQ={majQ} />
            </Reglage>
          </div>
        </Carte>
        <Button variant="plate" size="xl" className="w-full" disabled={!okDispo} onClick={valider}>
          {prochain ? tr("Commencer le bloc {n}", { n: prochain.n }) : tr("Continuer")}
        </Button>
      </div>
    </>
  );
}

function Reglage({ titre, valeur, ouvert, onToggle, children }: { titre: string; valeur: string; ouvert: boolean; onToggle: () => void; children: React.ReactNode }) {
  return (
    <div className="rounded-[18px] bg-muted/60">
      <button onClick={() => { tactile(5); onToggle(); }} aria-expanded={ouvert} className="flex w-full items-center gap-2 px-3.5 py-3 text-left">
        <span className="min-w-0 flex-1">
          <span className="block text-[13px] text-muted-foreground">{titre}</span>
          <span className="block truncate text-[15px] font-semibold">{valeur}</span>
        </span>
        {ouvert ? <XIcon className="size-4" /> : <CaretDownIcon className="size-4" weight="bold" />}
      </button>
      {ouvert && <div className="flex flex-col gap-6 px-3 pb-4">{children}</div>}
    </div>
  );
}

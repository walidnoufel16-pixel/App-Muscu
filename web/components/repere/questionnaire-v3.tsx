"use client";

/* Questionnaire Oxa Plan v3 (docs/oxa-plan-v3/plan.md §6) : 6 écrans + « Affiner » facultatif, pré-rempli.
   Les réponses vivent dans Etat.A.q3 (reprise possible, synchronisées) ; à la fin, Etat.PROG est créé avec
   son premier bloc (lib/logic/plan3/questionnaire.ts). Affiché par app/questionnaire quand l'interrupteur
   `repere.oxaplan3` est allumé. Les écrans du programme v3 viennent au lot 5 : la fin montre un résumé. */
import { useMemo, useState } from "react";
import { useRouter } from "next/navigation";
import { CaretLeftIcon, CheckIcon, MinusIcon, PlusIcon } from "@phosphor-icons/react";
import { Button } from "@/components/ui/button";
import { confirmer } from "@/components/repere/confirmer";
import { Frequences, Preferences } from "@/components/repere/questionnaire-champs";
import { tr } from "@/lib/i18n";
import { ACC, BLESN, SPORTS } from "@/lib/data/referentiels";
import { groupes } from "@/lib/logic/core";
import { AGE_DEFAUT, AGE_MAX, AGE_MIN, DUREES_SEANCE, JOURS_MAX } from "@/lib/logic/plan3/constantes";
import { creerProg, depuisV2, ECRANS_V3, ecranRepondu, type EcranV3, type ReponsesV3 } from "@/lib/logic/plan3/questionnaire";
import type { Reponses } from "@/lib/logic/types";
import { ARRIERE } from "@/lib/nav";
import { tactile } from "@/lib/repos";
import { useRepere } from "@/lib/store";
import { cn } from "@/lib/utils";

const JOURS_COURTS = ["Lun", "Mar", "Mer", "Jeu", "Ven", "Sam", "Dim"];
const TYPES_BLOC: Record<string, string> = {
  fondation: "Fondation", hypertrophie: "Hypertrophie", force: "Force", maintien: "Maintien", allegement: "Allègement",
};
const TYPES_SEANCE: Record<string, string> = { full: "Full body", haut: "Haut du corps", bas: "Bas du corps", push: "Poussée", pull: "Tirage", jambes: "Jambes" };

type Maj = (fn: (q: ReponsesV3) => void) => void;

export function QuestionnaireV3() {
  const router = useRouter();
  const { etat, muter } = useRepere();
  /* pré-rempli depuis les réponses v2 la première fois */
  const q: ReponsesV3 = useMemo(() => etat.A.q3 ?? depuisV2(etat.A), [etat.A]);
  const [i, setI] = useState(() => Math.min(q.etape ?? 0, ECRANS_V3.length - 1));
  const [fin, setFin] = useState(false);
  const e = ECRANS_V3[i];
  const majQ: Maj = (fn) => muter((E) => { const c = E.A.q3 ?? depuisV2(E.A); fn(c); E.A.q3 = c; });
  const aller = (n: number) => { setI(n); majQ((c) => { c.etape = n; }); window.scrollTo({ top: 0 }); };

  const suivant = () => {
    if (i < ECRANS_V3.length - 1) return aller(i + 1);
    muter((E) => { E.PROG = creerProg(E.A.q3 ?? q, E.HIST || [], Date.now()); });
    setFin(true);
  };
  const precedent = async () => {
    if (i > 0) return aller(i - 1);
    if (await confirmer({ titre: tr("Quitter le questionnaire ?"), texte: tr("Tes réponses sont gardées : tu pourras reprendre où tu en étais."), ok: tr("Quitter") }))
      router.replace("/entrainement", ARRIERE);
  };

  if (fin && etat.PROG) return <Resume />;

  const total = ECRANS_V3.length, ok = ecranRepondu(q, e);
  const T: Record<EcranV3, [string, string]> = {
    objectif: [tr("Quel est ton objectif principal ?"), tr("Un seul. C'est ce qui décide du volume et des charges.")],
    dispo: [tr("Quand peux-tu t'entraîner ?"), tr("Choisis tes jours et le temps d'une séance. Le programme se construit pour tenir dans ce temps.")],
    niveau: [tr("Où en es-tu ?"), tr("Une moyenne honnête. C'est ce qui détermine le volume que ton corps encaisse aujourd'hui.")],
    materiel: [tr("À quoi as-tu accès ?"), tr("Détermine aussi les alternatives qu'on te proposera en salle.")],
    contraintes: [tr("Des contraintes à connaître ?"), tr("On retire les mouvements qui te gênent et on tient compte de ce que tes autres sports coûtent déjà à ton corps.")],
    toi: [tr("Et toi ?"), tr("Sert à régler le volume et la récupération. Ni taille ni poids : ils ne changent rien au programme.")],
    affiner: [tr("Affiner (facultatif)"), tr("Déjà rempli d'après tes réponses. Change ce que tu veux, ou passe directement.")],
  };

  return (
    <div className="flex min-h-dvh flex-col">
      <div className="safe-top sticky top-0 z-20 bg-background/90 backdrop-blur-xl">
        <div className="flex h-12 items-center gap-2 px-3">
          <Button variant="ghost" size="icon" aria-label={tr("Question précédente")} onClick={precedent}><CaretLeftIcon className="size-6" /></Button>
          <div className="flex flex-1 items-center gap-1" aria-label={tr("Question {a} sur {total}", { a: i + 1, total })}>
            {ECRANS_V3.map((x, n) => (
              <span key={x} className={cn("h-1.5 flex-1 rounded-full transition-colors duration-300", n < i ? "bg-foreground" : n === i ? "bg-plate" : "bg-muted")} />
            ))}
          </div>
          <span className="num w-12 text-right text-[15px] font-semibold text-muted-foreground">{String(i + 1).padStart(2, "0")}/{total}</span>
        </div>
      </div>

      <div className="flex-1 px-5 pt-4 pb-36">
        <div className="eyebrow">{tr("Question {a}", { a: i + 1 })}</div>
        <h1 className="mt-2 text-[28px] leading-[1.1] font-bold tracking-[-0.02em] text-balance">{T[e][0]}</h1>
        <p className="mt-2 text-[15px] leading-relaxed text-muted-foreground">{T[e][1]}</p>
        <div className="mt-6 flex flex-col gap-6">
          {e === "objectif" && <EcranObjectif q={q} majQ={majQ} />}
          {e === "dispo" && <EcranDispo q={q} majQ={majQ} />}
          {e === "niveau" && <EcranNiveau q={q} majQ={majQ} />}
          {e === "materiel" && <EcranMateriel q={q} majQ={majQ} />}
          {e === "contraintes" && <EcranContraintes q={q} majQ={majQ} />}
          {e === "toi" && <EcranToi q={q} majQ={majQ} />}
          {e === "affiner" && <EcranAffiner q={q} majQ={majQ} />}
        </div>
      </div>

      <div className="fixed inset-x-0 bottom-0 z-20 mx-auto max-w-[480px] bg-gradient-to-t from-background via-background to-transparent px-5 pt-6 pb-[max(env(safe-area-inset-bottom),16px)]">
        <Button variant={i === total - 1 ? "plate" : "default"} size="xl" className="w-full" disabled={!ok} onClick={suivant}>
          {i === total - 1 ? tr("Créer mon programme") : tr("Continuer")}
        </Button>
        {e === "affiner" && <Button variant="ghost" className="mt-1 w-full" onClick={suivant}>{tr("Passer cette étape")}</Button>}
      </div>
    </div>
  );
}

/* ---------------- briques ---------------- */

function Titre({ children }: { children: React.ReactNode }) {
  return <div className="mb-2 px-1 text-[13px] font-semibold tracking-wide text-muted-foreground uppercase">{children}</div>;
}

function Choix({ on, multi, onClick, titre, detail, disabled }: { on: boolean; multi?: boolean; onClick: () => void; titre: string; detail?: string | null; disabled?: boolean }) {
  return (
    <button
      disabled={disabled}
      onClick={() => { tactile(6); onClick(); }}
      aria-pressed={on}
      className={cn("flex items-center gap-3.5 rounded-[18px] border-2 bg-card px-4 py-3.5 text-left transition-[border-color,transform] active:scale-[.99] disabled:opacity-40", on ? "border-foreground" : "border-transparent")}
    >
      <span className={cn("grid size-6 shrink-0 place-items-center border-2 transition-colors", multi ? "rounded-[7px]" : "rounded-full", on ? "border-foreground bg-foreground text-background" : "border-border")}>
        {on && <CheckIcon className="size-3.5" weight="bold" />}
      </span>
      <span>
        <span className="block text-[16px] font-semibold">{titre}</span>
        {detail && <span className="mt-0.5 block text-[13.5px] text-muted-foreground">{detail}</span>}
      </span>
    </button>
  );
}

function Puce({ on, onClick, children, disabled }: { on: boolean; onClick: () => void; children: React.ReactNode; disabled?: boolean }) {
  return (
    <button disabled={disabled} aria-pressed={on} onClick={() => { tactile(6); onClick(); }}
      className={cn("h-10 rounded-full border px-4 text-[14px] font-medium disabled:opacity-40", on ? "border-foreground bg-foreground text-background" : "border-border bg-card")}>
      {children}
    </button>
  );
}

const basculer = (l: number[] | undefined, v: number) => { const s = [...(l || [])]; const j = s.indexOf(v); if (j < 0) s.push(v); else s.splice(j, 1); return s.sort((a, b) => a - b); };

/* ---------------- écrans ---------------- */

function EcranObjectif({ q, majQ }: { q: ReponsesV3; majQ: Maj }) {
  const O: [string, string][] = [
    [tr("Prendre du muscle"), tr("Volume et surcharge progressive")], [tr("Gagner en force"), tr("Charges lourdes, séries courtes")],
    [tr("M'affiner et perdre du gras"), tr("Garder le muscle en déficit")], [tr("Rester en forme"), tr("Entretien, sans forcer")],
  ];
  return <div className="flex flex-col gap-2">{O.map(([t, d], k) => <Choix key={k} on={q.objectif === k} titre={t} detail={d} onClick={() => majQ((c) => { c.objectif = k; })} />)}</div>;
}

function EcranDispo({ q, majQ }: { q: ReponsesV3; majQ: Maj }) {
  const j = q.jours || [];
  return (
    <>
      <section>
        <Titre>{tr("Jours d'entraînement")}</Titre>
        <div className="grid grid-cols-7 gap-1.5">
          {JOURS_COURTS.map((n, k) => {
            const on = j.includes(k);
            return (
              <button key={k} aria-pressed={on} disabled={!on && j.length >= JOURS_MAX} onClick={() => { tactile(6); majQ((c) => { c.jours = basculer(c.jours, k); }); }}
                className={cn("h-12 rounded-2xl border text-[14px] font-semibold disabled:opacity-40", on ? "border-foreground bg-foreground text-background" : "border-border bg-card")}>
                {tr(n)}
              </button>
            );
          })}
        </div>
        <p className="mt-2 px-1 text-[13.5px] text-muted-foreground">
          {j.length < 2 ? tr("Choisis au moins deux jours.") : tr("{n} séances par semaine. Le même muscle n'est jamais travaillé deux jours de suite.", { n: j.length })}
        </p>
      </section>
      <section>
        <Titre>{tr("Durée d'une séance")}</Titre>
        <div className="grid grid-cols-5 gap-1.5">
          {DUREES_SEANCE.map((d) => (
            <button key={d} aria-pressed={q.duree === d} onClick={() => { tactile(6); majQ((c) => { c.duree = d; }); }}
              className={cn("h-14 rounded-2xl border", q.duree === d ? "border-foreground bg-foreground text-background" : "border-border bg-card")}>
              <span className="num block text-[18px] font-bold">{d}</span><span className="block text-[11px]">{tr("min")}</span>
            </button>
          ))}
        </div>
        <p className="mt-2 px-1 text-[13.5px] text-muted-foreground">{tr("Échauffement et repos compris. Un jour où tu as moins de temps, la séance se raccourcit.")}</p>
      </section>
    </>
  );
}

function EcranNiveau({ q, majQ }: { q: ReponsesV3; majQ: Maj }) {
  const R: [string, string | null][] = [
    [tr("Pas du tout ou presque"), tr("Reprise complète")], [tr("Par périodes"), tr("Quelques séances par mois")],
    [tr("Une à deux fois par semaine"), null], [tr("Trois fois par semaine ou plus"), null],
  ];
  const A = [tr("Moins de 6 mois"), tr("De 6 mois à 2 ans"), tr("De 2 à 5 ans"), tr("Plus de 5 ans")];
  return (
    <>
      <section>
        <Titre>{tr("Ces 6 derniers mois")}</Titre>
        <div className="flex flex-col gap-2">{R.map(([t, d], k) => <Choix key={k} on={q.regularite === k} titre={t} detail={d} onClick={() => majQ((c) => { c.regularite = k; })} />)}</div>
      </section>
      <section>
        <Titre>{tr("Tu t'entraînes depuis")}</Titre>
        <div className="grid grid-cols-2 gap-2">{A.map((t, k) => <Puce key={k} on={q.anciennete === k} onClick={() => majQ((c) => { c.anciennete = k; })}>{t}</Puce>)}</div>
      </section>
    </>
  );
}

function EcranMateriel({ q, majQ }: { q: ReponsesV3; majQ: Maj }) {
  const L: [string, string | null][] = [[tr("Salle complète"), tr("Barres, machines, poulies")], [tr("Home gym"), tr("Rack, barre, banc")], [tr("Haltères seuls"), null], [tr("Poids du corps"), null]];
  const barre = q.barre ?? (q.materiel ?? 3) <= 1;
  return (
    <>
      <section>
        <Titre>{tr("Lieu")}</Titre>
        <div className="flex flex-col gap-2">{L.map(([t, d], k) => <Choix key={k} on={q.materiel === k} titre={t} detail={d} onClick={() => majQ((c) => { c.materiel = k; if (c.barre === undefined) c.barre = k <= 1; })} />)}</div>
      </section>
      <section>
        <Titre>{tr("En plus")}</Titre>
        <div className="flex flex-wrap gap-2">
          {ACC.map(([, n], k) => <Puce key={k} on={(q.acc || []).includes(k)} onClick={() => majQ((c) => { c.acc = basculer(c.acc, k); })}>{tr(n)}</Puce>)}
          <Puce on={barre} onClick={() => majQ((c) => { c.barre = !barre; })}>{tr("Barre de traction")}</Puce>
          <Puce on={!!q.trx} onClick={() => majQ((c) => { c.trx = !c.trx; })}>{tr("Sangles de suspension")}</Puce>
        </div>
      </section>
    </>
  );
}

function EcranContraintes({ q, majQ }: { q: ReponsesV3; majQ: Maj }) {
  const b = q.blessure, s = q.sport;
  return (
    <>
      <section>
        <Titre>{tr("Blessures ou gênes")}</Titre>
        <div className="flex flex-wrap gap-2">
          {BLESN.map((n, k) => <Puce key={k} on={(b || []).includes(k)} onClick={() => majQ((c) => { c.blessure = basculer(c.blessure, k); })}>{tr(n)}</Puce>)}
          <Puce on={!!b && !b.length} onClick={() => majQ((c) => { c.blessure = []; })}>{tr("Rien à signaler")}</Puce>
        </div>
      </section>
      <section>
        <Titre>{tr("Autres sports")}</Titre>
        <div className="flex flex-wrap gap-2">
          {SPORTS.map((x, k) => k > 0 && (
            <Puce key={k} on={(s || []).includes(k)} disabled={!(s || []).includes(k) && (s || []).length >= 3}
              onClick={() => majQ((c) => { c.sport = basculer(c.sport, k); c.sportFreq = { ...(c.sportFreq || {}) }; if (c.sport.includes(k)) c.sportFreq[k] ??= 0; else delete c.sportFreq[k]; })}>
              {tr(x.n)}
            </Puce>
          ))}
          <Puce on={!!s && !s.length} onClick={() => majQ((c) => { c.sport = []; c.sportFreq = {}; })}>{tr("Aucun")}</Puce>
        </div>
        {!!s?.length && <div className="mt-3"><Frequences A={q as Reponses} majA={majQ as never} /></div>}
      </section>
    </>
  );
}

function EcranToi({ q, majQ }: { q: ReponsesV3; majQ: Maj }) {
  const S = [tr("Un homme"), tr("Une femme"), tr("Je préfère ne pas répondre")];
  const age = q.age ?? AGE_DEFAUT, fixe = (v: number) => majQ((c) => { c.age = Math.max(AGE_MIN, Math.min(AGE_MAX, Math.round(v))); });
  return (
    <>
      <section>
        <Titre>{tr("Tu es…")}</Titre>
        <div className="flex flex-col gap-2">{S.map((t, k) => <Choix key={k} on={q.sexe === k} titre={t} onClick={() => majQ((c) => { c.sexe = k; if (c.age === undefined) c.age = AGE_DEFAUT; })} />)}</div>
      </section>
      <section>
        <Titre>{tr("Âge")}</Titre>
        <div className="flex items-center justify-between rounded-[18px] bg-card p-3 pl-4">
          <span className="text-[15.5px] font-semibold">{tr("Âge")}</span>
          <div className="flex items-center gap-2">
            <button onClick={() => fixe(age - 1)} aria-label={tr("{l} moins", { l: tr("Âge") })} className="grid size-10 place-items-center rounded-full bg-muted active:scale-90"><MinusIcon className="size-4" /></button>
            <span className="flex w-24 items-baseline justify-center gap-1">
              <input value={age} inputMode="numeric" aria-label={tr("Âge")}
                onChange={(ev) => { const v = parseInt(ev.target.value, 10); if (!isNaN(v)) majQ((c) => { c.age = v; }); }}
                onBlur={() => fixe(age)}
                className="num w-14 bg-transparent text-center text-[28px] font-bold outline-none" />
              <span className="text-[13px] text-muted-foreground">{tr("ans")}</span>
            </span>
            <button onClick={() => fixe(age + 1)} aria-label={tr("{l} plus", { l: tr("Âge") })} className="grid size-10 place-items-center rounded-full bg-muted active:scale-90"><PlusIcon className="size-4" /></button>
          </div>
        </div>
      </section>
    </>
  );
}

function EcranAffiner({ q, majQ }: { q: ReponsesV3; majQ: Maj }) {
  const G = groupes({ sexe: q.sexe } as Reponses), p = q.prio || [];
  return (
    <>
      <section>
        <Titre>{tr("Groupes prioritaires (deux au plus)")}</Titre>
        <div className="flex flex-wrap gap-2">
          {G.map((g, k) => {
            const on = p.includes(k), off = (q.exclus || []).includes(g);
            return <Puce key={g} on={on} disabled={off || (!on && p.length >= 2)} onClick={() => majQ((c) => { c.prio = basculer(c.prio, k); })}>{tr(g)}</Puce>;
          })}
        </div>
      </section>
      <section>
        <Titre>{tr("Préférences d'exercices")}</Titre>
        <Preferences A={q as Reponses} majA={majQ as never} rows={G} noteVolume={false} />
      </section>
    </>
  );
}

/* ---------------- fin : résumé du premier bloc (les écrans du programme arrivent au lot 5) ---------------- */

function Resume() {
  const router = useRouter();
  const P = useRepere((s) => s.etat.PROG)!, b = P.blocs[P.blocs.length - 1];
  return (
    <div className="flex min-h-dvh flex-col px-5 pt-[max(env(safe-area-inset-top),24px)] pb-10">
      <div className="eyebrow">{tr("Oxa Plan")}</div>
      <h1 className="mt-2 text-[30px] leading-[1.08] font-bold tracking-[-0.025em]">{tr("Ton programme est prêt")}</h1>
      <p className="mt-2 text-[15px] leading-relaxed text-muted-foreground">
        {tr("Premier bloc : {t}, {n} semaines. Il s'ajustera ensuite à tes séances.", { t: tr(TYPES_BLOC[b.type]), n: b.semaines })}
      </p>
      <div className="mt-6 flex flex-col gap-2">
        {b.seances.map((s, k) => (
          <div key={k} className="flex items-center justify-between rounded-[18px] bg-card px-4 py-3.5">
            <span className="text-[16px] font-semibold">{tr(TYPES_SEANCE[s.type])} {s.lettre}</span>
            <span className="text-[13.5px] text-muted-foreground">{tr(JOURS_COURTS[s.jour])} · {tr("{n} exercices", { n: s.ex.length })} · {P.duree} {tr("min")}</span>
          </div>
        ))}
      </div>
      {b.alerte && (
        <p className="mt-4 rounded-2xl bg-plate-soft p-4 text-[14px] leading-relaxed">
          {tr("Pour atteindre ton objectif de volume, il faudrait {m} min de plus par séance{j}.", { m: b.alerte.minutes, j: b.alerte.jourEnPlus ? tr(" ou un jour de plus") : "" })}
        </p>
      )}
      <Button size="xl" className="mt-auto w-full" onClick={() => router.replace("/entrainement", ARRIERE)}>{tr("Terminer")}</Button>
    </div>
  );
}

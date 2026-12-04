"use client";

/* Champs du questionnaire partagés par la v2 (app/questionnaire) et la v3 (questionnaire-v3.tsx) :
   fréquence des sports, préférences de matériel et groupes écartés. */
import { pluriel, tr } from "@/lib/i18n";
import { Button } from "@/components/ui/button";
import { dire } from "@/components/repere/confirmer";
import { ACC, MATCATS, SPORTS } from "@/lib/data/referentiels";
import { accDeclares, freqDe, sportsChoisis, sportsTotal } from "@/lib/logic/core";
import { prioNoms } from "@/lib/logic/questionnaire";
import type { Reponses } from "@/lib/logic/types";
import { cn } from "@/lib/utils";

export type Maj = (fn: (a: Reponses) => void) => void;

export function Frequences({ A, majA }: { A: Reponses; majA: Maj }) {
  const F = [tr("1 fois"), tr("2 fois"), tr("3 fois ou plus")];
  return (
    <div className="flex flex-col gap-3">
      {sportsChoisis(A).map((i) => (
        <div key={i} className="rounded-[18px] bg-card p-4">
          <div className="text-[15.5px] font-semibold">{SPORTS[i].n}</div>
          <div className="mt-2.5 grid grid-cols-3 gap-1.5">
            {F.map((f, j) => {
              const on = (A.sportFreq || {})[i] !== undefined && freqDe(A, i) === j;
              return (
                <button key={f} onClick={() => majA((a) => { a.sportFreq = { ...(a.sportFreq || {}), [i]: j }; })}
                  className={cn("h-10 rounded-xl border text-[13.5px] font-medium", on ? "border-foreground bg-foreground text-background" : "border-border")}>{f}</button>
              );
            })}
          </div>
        </div>
      ))}
      <p className="px-1 text-[13.5px] text-muted-foreground">{tr("Soit {a} séance{a1} par semaine en dehors de la musculation.", { a: sportsTotal(A), a1: pluriel(sportsTotal(A)) ? "s" : "" })}</p>
    </div>
  );
}

export function Preferences({ A, majA, rows, onToutConvient, noteVolume = true }: { A: Reponses; majA: Maj; rows: string[]; onToutConvient?: () => void; noteVolume?: boolean }) {
  const C: [number, string][] = MATCATS.filter((c) => c[0] >= (A.materiel ?? 0)).concat(ACC.filter((a) => accDeclares(A).includes(a[0])).map((a) => [a[2], a[1]] as [number, string]));
  const pref = async (g: string, v: number) => {
    if (v === -2) {
      const exclu = (A.exclus || []).includes(g);
      if (!exclu && prioNoms(A).includes(g)) { await dire(tr("Groupe prioritaire"), tr("Tu as déclaré « {g} » comme groupe prioritaire. Reviens en arrière pour le retirer de tes priorités avant de l'écarter du programme.", { g: tr(g) })); return; }
      majA((a) => { a.prefs = a.prefs || {}; a.exclus = a.exclus || []; if (exclu) a.exclus.splice(a.exclus.indexOf(g), 1); else { a.exclus.push(g); a.prefs[g] = []; } });
      return;
    }
    if ((A.exclus || []).includes(g)) return;
    majA((a) => {
      a.prefs = a.prefs || {};
      const arr = a.prefs[g] || [];
      if (v === -1) a.prefs[g] = [];
      else { const j = arr.indexOf(v); if (j < 0) arr.push(v); else arr.splice(j, 1); a.prefs[g] = arr; }
    });
  };
  return (
    <div className="flex flex-col gap-2.5">
      {rows.map((g) => {
        const arr = (A.prefs || {})[g] || [], off = (A.exclus || []).includes(g);
        const Chip = ({ on, onClick, children, danger }: { on: boolean; onClick: () => void; children: React.ReactNode; danger?: boolean }) => (
          <button onClick={onClick} className={cn("h-8 rounded-full border px-3 text-[13px] font-medium", on ? (danger ? "border-destructive bg-destructive text-white" : "border-foreground bg-foreground text-background") : "border-border bg-background")}>{children}</button>
        );
        return (
          <div key={g} className={cn("rounded-[18px] bg-card p-3.5", off && "opacity-70")}>
            <div className="mb-2 flex items-baseline justify-between">
              <span className="text-[15px] font-semibold">{tr(g)}</span>
              <span className="text-[12px] text-muted-foreground">{off ? tr("écarté") : arr.length ? tr("{n} choix", { n: arr.length }) : tr("peu importe")}</span>
            </div>
            <div className="flex flex-wrap gap-1.5">
              <Chip on={!off && !arr.length} onClick={() => pref(g, -1)}>{tr("Peu importe")}</Chip>
              {C.map(([c, n]) => <Chip key={c} on={!off && arr.includes(c)} onClick={() => pref(g, c)}>{n}</Chip>)}
              <Chip danger on={off} onClick={() => pref(g, -2)}>{tr("Ne pas travailler")}</Chip>
            </div>
          </div>
        );
      })}
      {noteVolume && (A.exclus || []).length > 0 && (
        <p className="rounded-2xl bg-plate-soft p-3.5 text-[13.5px] leading-relaxed">{tr("Le volume de {a} sera reporté sur {a1} Aucun groupe ne dépassera vingt séries par semaine.", { a: A.exclus!.map((x) => tr(x)).join(tr(" et ")), a1: prioNoms(A).length ? tr("tes groupes prioritaires : ") + prioNoms(A).map((x) => tr(x)).join(", ") + "." : tr("les autres groupes, à parts égales.") })}</p>
      )}
      <p className="px-1 text-[13px] leading-relaxed text-muted-foreground">{tr("Ces choix pilotent aussi les alternatives proposées en salle quand un appareil est occupé.")}</p>
      {onToutConvient && <Button variant="ghost" onClick={onToutConvient}>{tr("Tout me convient, passe cette étape")}</Button>}
    </div>
  );
}

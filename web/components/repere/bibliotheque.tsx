"use client";

import { tr } from "@/lib/i18n";
import { useMemo } from "react";
import { BarbellIcon, FirstAidKitIcon, MagnifyingGlassIcon } from "@phosphor-icons/react";
import { estSoin, SOIN_DE_ZONE, type ZoneSoin } from "@/lib/data/soin";
import { Input } from "@/components/ui/input";
import { SchemaCorps } from "./schema-corps";
import { LigneExercice } from "./ligne-exercice";
import { EX } from "@/lib/data/exercices";
import { PAT2GRP, PAT2MUSC, PATN, ZONES } from "@/lib/data/referentiels";
import { exoFiltre, nomPat } from "@/lib/logic/core";
import { exosDe, exosZone, patsZone, sansAccent } from "@/lib/logic/assistant";
import { roleDe } from "@/lib/logic/roles";
import { courtRole, nomRole } from "./role-exercice";
import type { RoleEx } from "@/lib/logic/types";
import { cn } from "@/lib/utils";

/* Bibliothèque par le corps : sous le schéma, tous les exercices du matériel coché, par groupe ;
   un toucher réduit la liste à un muscle (la pastille « Tout » élargit au groupe), avec en
   dessous les exercices de soin & mobilité de la zone. */
export function Bibliotheque({
  sel, zone, setZone, pris, onAjouter, onFiche, schema = true,
}: {
  sel: string[]; zone: { z: string; p: string | null } | null; setZone: (z: { z: string; p: string | null } | null) => void;
  pris?: (o: string) => boolean; onAjouter?: (o: string) => void; onFiche: (o: string) => void;
  schema?: boolean; // sans schéma : la zone vient d'ailleurs (onglets de la rubrique Musculation)
}) {
  /* deux catégories : musculation, puis soin & mobilité de la zone touchée */
  const l = (zone ? (zone.p ? exosDe(zone.p, sel) : exosZone(zone.z, sel)) : []).filter((o) => !estSoin(o));
  const soins = zone ? Object.keys(EX).filter((o) => estSoin(o) && (SOIN_DE_ZONE[zone.z] || []).includes(EX[o].soin as ZoneSoin) && exoFiltre(o, sel)) : [];
  const pats = zone ? patsZone(zone.z, sel).filter((p) => exosDe(p, sel).some((o) => !estSoin(o))) : [];
  return (
    <div className="flex flex-col gap-3">
      {schema && <SchemaCorps
        actif={(r) => !!r.z && exosZone(r.z, sel).length > 0}
        choisi={(r) => !!zone && r.z === zone.z && (!zone.p || r.p === zone.p)}
        onToucher={(r) => {
          const cible = r.p && exosDe(r.p, sel).length ? r.p : null;
          if (zone && zone.z === r.z && zone.p === cible) setZone(null);
          else setZone({ z: r.z!, p: cible });
        }}
        legende={tr("Touche un muscle pour filtrer")}
      />}
      {zone ? (
        <div className="flex flex-col gap-5">
          <section aria-label={tr("Musculation")}>
            <div className="mb-2 flex items-baseline justify-between px-1">
              <h3 className="flex items-center gap-2 text-[19px] font-bold"><BarbellIcon className="size-5 text-plate" weight="fill" />{tr("Musculation")}</h3>
              <span className="text-[12.5px] text-muted-foreground">{zone.p ? PATN[zone.p] || nomPat(zone.p) : ZONES[zone.z]} · {l.length}</span>
            </div>
            {pats.length > 1 && (
              <div className="no-scrollbar -mx-4 mb-2 flex gap-1.5 overflow-x-auto px-4">
                <button onClick={() => setZone({ z: zone.z, p: null })} className={cn("h-8 shrink-0 rounded-full border px-3 text-[13px] font-medium", !zone.p ? "border-foreground bg-foreground text-background" : "border-border bg-card")}>
                  {tr("Tout")}
                </button>
                {pats.map((p) => (
                  <button key={p} onClick={() => setZone({ z: zone.z, p })} className={cn("h-8 shrink-0 rounded-full border px-3 text-[13px] font-medium", zone.p === p ? "border-foreground bg-foreground text-background" : "border-border bg-card")}>
                    {nomPat(p)}
                  </button>
                ))}
              </div>
            )}
            <div className="flex flex-col gap-4">
              {parRole(l, zone.p ? PAT2MUSC[zone.p] : undefined).map(({ ro, ids }) => (
                <div key={ro ?? "-"} className="flex flex-col gap-1.5">
                  <TitreRole ro={ro} n={ids.length} />
                  {ids.map((o) => <LigneExercice key={o} id={o} ro={ro} pris={pris?.(o)} onOuvrir={() => onFiche(o)} onAjouter={onAjouter ? () => onAjouter(o) : undefined} />)}
                </div>
              ))}
              {!l.length && <p className="px-1 text-[13.5px] text-muted-foreground">{tr("Aucun exercice avec ce matériel.")}</p>}
            </div>
          </section>
          {soins.length > 0 && (
            <section aria-label={tr("Soin & mobilité")}>
              <div className="mb-2 flex items-baseline justify-between px-1">
                <h3 className="flex items-center gap-2 text-[19px] font-bold"><FirstAidKitIcon className="size-5 text-plate" weight="fill" />{tr("Soin & mobilité")}</h3>
                <span className="text-[12.5px] text-muted-foreground">{soins.length}</span>
              </div>
              <div className="flex flex-col gap-1.5">
                {soins.map((o) => <LigneExercice key={o} id={o} pris={pris?.(o)} onOuvrir={() => onFiche(o)} onAjouter={onAjouter ? () => onAjouter(o) : undefined} />)}
              </div>
            </section>
          )}
        </div>
      ) : (
        <ListeGroupes groupes={groupesDe(sel, "")} pris={pris} onAjouter={onAjouter} onFiche={onFiche} />
      )}
    </div>
  );
}

/* « Base · 3 », et à côté ce que ça veut dire, en une ligne */
export function TitreRole({ ro, n }: { ro?: RoleEx; n: number }) {
  return (
    <h4 className="flex flex-wrap items-baseline gap-x-2 px-1">
      <span className="eyebrow">{ro ? nomRole(ro) : tr("Autres")}{` · ${n}`}</span>
      {ro && <span className="text-[12px] leading-snug text-muted-foreground">{courtRole(ro)}</span>}
    </h4>
  );
}

/* Exercices regroupés par rôle (Base, Complément, Isolation, Gainage, puis les autres), relatif au
   muscle affiché : un exercice de base qui ne le travaille qu'en second y compte comme complément. */
const ORDRE_ROLES: (RoleEx | undefined)[] = ["b", "c", "i", "g", undefined];
export function parRole(l: string[], muscle?: string) {
  return ORDRE_ROLES.map((ro) => ({ ro, ids: l.filter((o) => roleDe(o, muscle) === ro) })).filter((g) => g.ids.length);
}

/* Les exercices du matériel coché dont un mot commence par `q`, par groupe musculaire. */
function groupesDe(sel: string[], q: string, garder?: Set<string>) {
  const f = sansAccent(q.trim()), g: Record<string, string[]> = {};
  Object.keys(EX).filter((o) => exoFiltre(o, sel) && (!garder || garder.has(o))).forEach((o) => {
    if (f && !sansAccent(EX[o].n + " " + EX[o].m).split(/[^a-z0-9]+/).some((m) => m.startsWith(f))) return;
    const k = PAT2GRP[EX[o].pat] || (EX[o].pat === "soin" ? tr("Soin & mobilité") : tr("Cardio et mobilité"));
    (g[k] = g[k] || []).push(o);
  });
  return g;
}

function ListeGroupes({ groupes, pris, onAjouter, onFiche }: { groupes: Record<string, string[]>; pris?: (o: string) => boolean; onAjouter?: (o: string) => void; onFiche: (o: string) => void }) {
  return (
    <div className="flex flex-col gap-4">
      {Object.entries(groupes).map(([g, l]) => (
        <section key={g} aria-label={tr(g)}>
          <div className="mb-1.5 flex items-baseline justify-between px-1">
            <h3 className="eyebrow">{tr(g)}</h3>
            <span className="text-[12.5px] text-muted-foreground">{l.length}</span>
          </div>
          <div className="flex flex-col gap-1.5">
            {l.map((o) => <LigneExercice key={o} id={o} ro={roleDe(o)} pris={pris?.(o)} onOuvrir={() => onFiche(o)} onAjouter={onAjouter ? () => onAjouter(o) : undefined} />)}
          </div>
        </section>
      ))}
    </div>
  );
}

/* `garder` : seulement ces exercices (les muscles touchés sur le corps), avec `filtre` au-dessus
   (le nom des muscles et « Tout afficher »). */
export function ListeRecherche({ sel, q, setQ, pris, onAjouter, onFiche, garder, filtre }: { sel: string[]; q: string; setQ: (s: string) => void; pris?: (o: string) => boolean; onAjouter?: (o: string) => void; onFiche: (o: string) => void; garder?: Set<string>; filtre?: React.ReactNode }) {
  const groupes = useMemo(() => groupesDe(sel, q, garder), [q, sel, garder]);
  return (
    <div className="flex flex-col gap-3">
      {filtre}
      <div className="relative">
        <MagnifyingGlassIcon className="absolute top-1/2 left-3.5 size-4 -translate-y-1/2 text-muted-foreground" />
        <Input value={q} onChange={(e) => setQ(e.target.value)} placeholder={tr("Rechercher un exercice…")} className="h-11 rounded-2xl bg-card pl-10 text-[15px]" />
      </div>
      {Object.keys(groupes).length ? <ListeGroupes groupes={groupes} pris={pris} onAjouter={onAjouter} onFiche={onFiche} />
        : <p className="text-center text-[13.5px] text-muted-foreground">{tr("Aucun exercice ne commence par ça.")}</p>}
    </div>
  );
}

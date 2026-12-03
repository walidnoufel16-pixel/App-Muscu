"use client";

import { pluriel, tr } from "@/lib/i18n";
import { useEffect, useState, ViewTransition } from "react";
import { useRouter } from "next/navigation";
import { BarbellIcon, StackIcon, CaretDownIcon, CaretRightIcon, CheckIcon, DownloadSimpleIcon, ExportIcon, FirstAidKitIcon, PersonSimpleTaiChiIcon, HeartbeatIcon, PlusIcon, SparkleIcon } from "@phosphor-icons/react";
import { toast } from "sonner";
import { Button } from "@/components/ui/button";
import { Drawer, DrawerContent, DrawerDescription, DrawerTitle } from "@/components/ui/drawer";
import { FeuillePartage, type Partage } from "./feuille-partage";
import { Input } from "@/components/ui/input";
import { LigneBalayable } from "@/components/repere/ligne-balayable";
import { Vignette } from "@/components/repere/exercice-carte";
import { confirmer, dire } from "@/components/repere/confirmer";
import { EX } from "@/lib/data/exercices";
import { dispoDeclare, musclesDe } from "@/lib/logic/core";
import * as act from "@/lib/logic/actions";
import { useRepere } from "@/lib/store";
import { AVANT, useMenu } from "@/lib/nav";
import { useBrouillon } from "@/lib/brouillon";
import type { Route } from "next";
import { construireSeance, dureeTotale, FORMATS, MACHINES } from "@/lib/logic/cardio";
import { dureeTotale as dureeSeance, estCombinee } from "@/lib/logic/combinee";
import { ICONE_FORMAT } from "./reglages-cardio";
import { cn } from "@/lib/utils";
import { useSuiviSeul } from "@/lib/fonctionnalites";

/* La consigne « fais glisser pour supprimer » : seulement les premières fois. */
const CLE_ASTUCE = "repere.astuce.balayer";
const vuesAstuce = () => { try { return +(localStorage.getItem(CLE_ASTUCE) || 0); } catch { return 0; } };

/* Séances libres : la liste rangée par groupes (balayer pour supprimer, partager). */
export function MesSeances() {
  const router = useRouter();
  const { etat, muter, partager, partagerCardio } = useRepere();
  const cardio = etat.SEANCES_CARDIO || [];
  /* index des séances libres, rangées en deux groupes : musculation seule, ou avec des blocs cardio */
  /* les séances d'Oxa non gardées (programmées ou lancées sans choisir de les garder) n'y figurent pas */
  const libre = (i: number) => !etat.SEANCES[i].soin && !etat.SEANCES[i].street && !etat.SEANCES[i].auto;
  const muscu = etat.SEANCES.map((_, i) => i).filter((i) => libre(i) && !estCombinee(etat.SEANCES[i]));
  const combinees = etat.SEANCES.map((_, i) => i).filter((i) => libre(i) && estCombinee(etat.SEANCES[i]));
  /* programmes street workout ajoutés depuis Exercices › Street */
  const street = etat.SEANCES.map((_, i) => i).filter((i) => etat.SEANCES[i].street);
  /* routines de soin lancées depuis l'accueil ou la bibliothèque */
  const soins = etat.SEANCES.map((_, i) => i).filter((i) => etat.SEANCES[i].soin);
  const [astuce] = useState(() => vuesAstuce() < 3);
  useEffect(() => { if (astuce) try { localStorage.setItem(CLE_ASTUCE, String(vuesAstuce() + 1)); } catch {} }, [astuce]);
  const [partage, setPartage] = useState<Partage | null>(null);

  const supprimer = async (i: number) => {
    const ok = await confirmer({
      titre: tr("Supprimer « {nom} » ?", { nom: etat.SEANCES[i].nom }),
      texte: tr("Les charges enregistrées sur cette séance seront effacées aussi, y compris dans l'historique des exercices concernés."),
      ok: tr("Supprimer"), danger: true,
    });
    if (ok) muter((E) => act.supprimerSeance(E, i));
  };

  const supprimerCardio = async (i: number) => {
    if (await confirmer({ titre: tr("Supprimer « {nom} » ?", { nom: cardio[i].nom }), texte: tr("Ton historique de cardio est conservé."), ok: tr("Supprimer"), danger: true }))
      muter((E) => { E.SEANCES_CARDIO!.splice(i, 1); });
  };

  const partagerSeance = async (i: number, estCardio = false) => {
    const r = await (estCardio ? partagerCardio(i) : partager(i));
    if (r.erreur || !r.code) { dire(tr("Partage impossible"), r.erreur); return; }
    const av = (r as { avertissement?: string }).avertissement;
    if (av) toast(av);
    setPartage({ nom: estCardio ? cardio[i].nom : etat.SEANCES[i].nom, code: r.code });
  };

  const vide = !etat.SEANCES.some((x) => !x.auto) && !cardio.length;
  /* Ligne d'une séance de musculation ou combinée (index dans SEANCES). */
  const ligneMuscu = (i: number) => {
    const s = etat.SEANCES[i];
    const absents = s.ex.filter((e) => !dispoDeclare(etat.A, e.id)).length;
    return (
      <LigneBalayable key={i + s.nom} label={s.nom} onSupprimer={() => supprimer(i)}>
        <div className="flex items-stretch rounded-[20px] bg-card">
          <button onClick={() => router.push(`/entrainement/seance?l=${i}`, AVANT)} className="flex min-w-0 flex-1 items-center gap-3 p-3 text-left">
            {/* même nom que dans l'en-tête de la séance : les vignettes s'y transforment */}
            <ViewTransition name={`vignettes-${i}`} share="morph" default="none">
              <span className="flex -space-x-3">
                {s.ex.slice(0, 3).map((e) => EX[e.id] && <Vignette key={e.id} id={e.id} className="size-11 rounded-[12px] ring-2 ring-card" />)}
              </span>
            </ViewTransition>
            <span className="min-w-0 flex-1">
              <span className="block truncate text-[16px] font-semibold tracking-[-0.01em]">{s.nom}</span>
              <span className="block truncate text-[12.5px] text-muted-foreground">
                {s.ex.length}{" "}{tr("exercice")}{pluriel(s.ex.length) ? "s" : ""}{s.blocs?.length ? tr(" + {length} cardio", { length: s.blocs.length }) : ""}{" "}{tr("· environ")}{" "}{dureeSeance(s)}{" "}{tr("min ·")}{" "}{musclesDe(s.ex.map((e) => e.id)).slice(0, 3).join(", ")}
              </span>
              {absents > 0 && <span className="block text-[12px] text-destructive">{tr("{absents} hors de ton matériel", { absents })}</span>}
            </span>
          </button>
          <button onClick={() => partagerSeance(i)} aria-label={tr("Partager")} className="grid w-12 place-items-center border-l border-border/70 text-muted-foreground">
            {s.code ? <CheckIcon className="size-5" /> : <ExportIcon className="size-5" />}
          </button>
        </div>
      </LigneBalayable>
    );
  };

  return (
    <section>
      <h2 className="eyebrow mb-2 px-1">{tr("Mes séances")}</h2>
      <div className="flex flex-col gap-2">
        {vide && (
          <div className="rounded-[22px] border border-dashed bg-card/50 p-5 text-center text-[14px] leading-relaxed text-muted-foreground">
            {tr("Aucune séance enregistrée pour l'instant. Crée la première : elle restera disponible ensuite.")}
          </div>
        )}

        {muscu.length > 0 && (
          <Groupe cle="muscu" titre={tr("Musculation")} icone={<BarbellIcon className="size-5" weight="fill" />} noms={muscu.map((i) => etat.SEANCES[i].nom)}>
            {muscu.map((i) => ligneMuscu(i))}
          </Groupe>
        )}

        {combinees.length > 0 && (
          <Groupe cle="combinees" titre={tr("Combinées")} icone={<StackIcon className="size-5" weight="fill" />} noms={combinees.map((i) => etat.SEANCES[i].nom)}>
            {combinees.map((i) => ligneMuscu(i))}
          </Groupe>
        )}

        {street.length > 0 && (
          <Groupe cle="street" titre={tr("Street workout")} icone={<PersonSimpleTaiChiIcon className="size-5" weight="fill" />} noms={street.map((i) => etat.SEANCES[i].nom)}>
            {street.map((i) => ligneMuscu(i))}
          </Groupe>
        )}

        {soins.length > 0 && (
          <Groupe cle="soin" titre={tr("Soin")} icone={<FirstAidKitIcon className="size-5" weight="fill" />} noms={soins.map((i) => etat.SEANCES[i].nom)}>
            {soins.map((i) => ligneMuscu(i))}
          </Groupe>
        )}

        {cardio.length > 0 && (
          <Groupe cle="cardio" titre={tr("Cardio")} icone={<HeartbeatIcon className="size-5" weight="fill" />} noms={cardio.map((c) => c.nom)}>
            {cardio.map((c, i) => {
              const I = ICONE_FORMAT[c.f];
              return (
                <LigneBalayable key={"c" + i + c.nom} label={c.nom} onSupprimer={() => supprimerCardio(i)}>
                  <div className="flex items-stretch rounded-[20px] bg-card">
                    <button onClick={() => router.push(`/entrainement/cardio?s=${i}` as Route, AVANT)} className="flex min-w-0 flex-1 items-center gap-3 p-3 text-left">
                      <span className="grid size-11 shrink-0 place-items-center rounded-[12px] bg-plate-soft text-plate-ink"><I className="size-6" weight="fill" /></span>
                      <span className="min-w-0 flex-1">
                        <span className="block truncate text-[16px] font-semibold tracking-[-0.01em]">{c.nom}</span>
                        <span className="block truncate text-[12.5px] text-muted-foreground">{tr("{nom} · {nom1} · {a} min", { nom: FORMATS[c.f].nom, nom1: MACHINES[c.m].nom, a: Math.round(dureeTotale(construireSeance(c.f, c.m, c.r)) / 60) })}</span>
                      </span>
                    </button>
                    <button onClick={() => partagerSeance(i, true)} aria-label={tr("Partager")} className="grid w-12 place-items-center border-l border-border/70 text-muted-foreground">
                      {c.code ? <CheckIcon className="size-5" /> : <ExportIcon className="size-5" />}
                    </button>
                  </div>
                </LigneBalayable>
              );
            })}
          </Groupe>
        )}
        {!vide && astuce && <p className="px-2 text-center text-[11.5px] text-muted-foreground">{tr("Fais glisser une séance vers la gauche pour la supprimer.")}</p>}

      </div>

      <FeuillePartage partage={partage} onClose={() => setPartage(null)} />

    </section>
  );
}

/* Les trois façons de créer une séance, en tête des séances libres. */
export function CreerSeance() {
  const router = useRouter();
  const sansCases = useRepere((s) => !!s.etat.A.sansCases);
  const suiviSeul = useSuiviSeul();
  const setLibre = useBrouillon((s) => s.setLibre);
  return (
    <>
      <div className="overflow-hidden rounded-[20px] bg-card">
        {!suiviSeul && <Action accent icone={<SparkleIcon className="size-5" weight="fill" />} label={tr("Créer une séance pour moi")} onClick={() => router.push("/entrainement/assistant", AVANT)} />}
        <Action icone={<PlusIcon className="size-5" />} label={tr("Composer exercice par exercice")} onClick={() => { setLibre({ nom: tr("Séance libre"), ex: [], idx: null, guide: !sansCases }); router.push("/entrainement/composer", AVANT); }} />
        <Action icone={<DownloadSimpleIcon className="size-5" />} label={tr("Importer une séance avec un code")} onClick={() => useMenu.setState({ importer: true })} />
      </div>
      <FeuilleImport />
    </>
  );
}

/** Importer une séance avec un code, sous la liste de Mes séances : la seule porte de l'import. */
export function LigneImport() {
  return (
    <>
      <div className="overflow-hidden rounded-[20px] bg-card">
        <Action icone={<DownloadSimpleIcon className="size-5" />} label={tr("Importer une séance avec un code")} onClick={() => useMenu.setState({ importer: true })} />
      </div>
      <FeuilleImport />
    </>
  );
}

/** La feuille « Importer une séance » : s'ouvre seulement depuis Mes séances (CreerSeance, LigneImport),
    par useMenu.importer. */
export function FeuilleImport() {
  const importer = useRepere((s) => s.importer);
  const imp = useMenu((s) => s.importer), setImp = (v: boolean) => useMenu.setState({ importer: v });
  const [code, setCode] = useState("");

  const lancerImport = async () => {
    const r = await importer(code);
    if (r.erreur) { dire(tr("Import impossible"), r.erreur); return; }
    setImp(false); setCode("");
    toast.success(tr("« {nom} » ajoutée à tes séances{a}", { nom: r.nom, a: r.cardio ? " cardio" : "" }));
  };

  return (
    <>
      {/* import : une feuille qui remonte du bas et reste au-dessus du clavier */}
      <Drawer open={imp} onOpenChange={setImp} repositionInputs>
        <DrawerContent>
          <div className="px-5 pt-2 pb-[max(env(safe-area-inset-bottom),20px)]">
            <DrawerTitle className="text-center text-[20px] font-bold">{tr("Importer une séance")}</DrawerTitle>
            <DrawerDescription className="mt-1 text-center text-[13.5px] text-muted-foreground">{tr("Le code que t'a transmis la personne qui partage la séance : cinq caractères.")}</DrawerDescription>
            <Input
              value={code}
              onChange={(e) => setCode(e.target.value.toUpperCase())}
              onKeyDown={(e) => e.key === "Enter" && lancerImport()}
              placeholder="AB12C"
              maxLength={8}
              autoCapitalize="characters"
              autoComplete="off"
              aria-label={tr("Code de la séance")}
              className="num mt-4 h-16 rounded-2xl text-center text-[34px] font-bold tracking-[0.3em]"
            />
            <Button variant="plate" size="xl" className="mt-3 w-full" onClick={lancerImport}>{tr("Importer")}</Button>
          </div>
        </DrawerContent>
      </Drawer>
    </>
  );
}

function Action({ icone, label, onClick, accent }: { icone: React.ReactNode; label: string; onClick: () => void; accent?: boolean }) {
  return (
    <button onClick={onClick} className={cn("flex w-full items-center gap-3.5 border-b border-border/70 px-4 py-3.5 text-left text-[15px] font-medium last:border-b-0 active:bg-muted", accent && "font-semibold text-plate-ink")}>
      <span className={accent ? "text-plate" : "text-muted-foreground"}>{icone}</span>
      <span className="flex-1">{label}</span>
      <CaretRightIcon className="size-4 text-muted-foreground" />
    </button>
  );
}

/* Groupe repliable (Musculation, Cardio). Ouvert par défaut jusqu'à 3 séances ;
   le choix de l'utilisateur est mémorisé sur ce téléphone. */
const CLE_GROUPES = "repere.groupes.v1";
function lireGroupes(): Record<string, boolean> {
  try { return JSON.parse(localStorage.getItem(CLE_GROUPES) || "{}"); } catch { return {}; }
}

function Groupe({ cle, titre, icone, noms, children }: { cle: string; titre: string; icone: React.ReactNode; noms: string[]; children: React.ReactNode }) {
  const [ouvert, setOuvert] = useState(() => lireGroupes()[cle] ?? noms.length <= 3);
  const basculer = () => {
    const o = !ouvert;
    setOuvert(o);
    try { localStorage.setItem(CLE_GROUPES, JSON.stringify({ ...lireGroupes(), [cle]: o })); } catch {}
  };
  return (
    <section className="flex flex-col">
      <button
        onClick={basculer}
        aria-expanded={ouvert}
        className="flex items-center gap-3 rounded-[20px] bg-card px-3.5 py-3 text-left active:scale-[.99]"
      >
        <span className="grid size-9 shrink-0 place-items-center rounded-[11px] bg-plate-soft text-plate-ink">{icone}</span>
        <span className="min-w-0 flex-1">
          <span className="flex items-center gap-2">
            <span className="text-[16px] font-semibold">{titre}</span>
            <span className="num rounded-full bg-muted px-2 text-[13px] font-bold text-muted-foreground">{noms.length}</span>
          </span>
          {!ouvert && <span className="block truncate text-[12.5px] text-muted-foreground">{noms.join(", ")}</span>}
        </span>
        <CaretDownIcon className={cn("size-5 shrink-0 text-muted-foreground transition-transform duration-300", ouvert && "rotate-180")} />
      </button>
      <div className={cn("grid transition-[grid-template-rows] duration-300 ease-out", ouvert ? "grid-rows-[1fr]" : "grid-rows-[0fr]")}>
        <div className="overflow-hidden">
          <div className="flex flex-col gap-2 pt-2 pl-3" inert={!ouvert}>
            {children}
          </div>
        </div>
      </div>
    </section>
  );
}

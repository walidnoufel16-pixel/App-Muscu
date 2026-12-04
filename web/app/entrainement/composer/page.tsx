"use client";

import { pluriel, tr } from "@/lib/i18n";
import { useEffect, useRef, useState } from "react";
import { useRouter } from "next/navigation";
import type { Route } from "next";
import { ArrowDownIcon, ArrowUpIcon, ArrowsClockwiseIcon, ArrowsLeftRightIcon, CalendarDotsIcon, CaretDownIcon, CaretRightIcon, DotsSixVerticalIcon, HeartbeatIcon, InfoIcon, MinusIcon, PlusIcon, PencilSimpleIcon, TrashIcon } from "@phosphor-icons/react";
import { Button } from "@/components/ui/button";
import { Input } from "@/components/ui/input";
import { EnTete } from "@/components/repere/en-tete";
import { Vignette } from "@/components/repere/exercice-carte";
import { EtiquetteRole, Pourquoi, PourquoiRole } from "@/components/repere/role-exercice";
import { FicheExercice, type FicheOuverte } from "@/components/repere/fiche-exercice";
import { Remplacer } from "@/components/repere/seance-vues";
import { FeuilleAjout, PanneauAjout, useEtatAjout } from "@/components/repere/ajout-exercice";
import { MUSCLES_PREMIERE, PremiereSeance } from "@/components/repere/premiere-seance";
import { FiltreMateriel, MaterielRepliable } from "@/components/repere/filtre-materiel";
import { confirmer } from "@/components/repere/confirmer";
import { EX } from "@/lib/data/exercices";
import { OBJS, PAS_REPOS, PAT2MUSC, TYPES } from "@/lib/data/referentiels";
import { exoFiltre, kLibre, musclesDe, nb, nomPat, propositionLibre, selDeclare, avecSalle, variationDe } from "@/lib/logic/core";
import { exPourRole } from "@/lib/logic/assistant";
import { convientA, placer, roleDe } from "@/lib/logic/roles";
import { blocDe, candidatsCase, casesVides, gabaritPour, remplissage, ROLES_BLOCS, suggestion, trierParBloc } from "@/lib/logic/gabarit";
import { avecSupersets, CadreSuperset, EffetObjectif, partenaire } from "@/components/repere/superset";
import { BandeauGabarit, CaseVide, ChoixMuscles, FeuilleCase, nomMuscle, nomMuscles, TitreBloc } from "@/components/repere/gabarit";
import { seancePour } from "@/lib/logic/generer-seance";
import { jourDe } from "@/lib/logic/historique";
import * as act from "@/lib/logic/actions";
import type { BlocCardio, ExLibre } from "@/lib/logic/types";
import { deplacer as deplacerElement, deplacerPartie, dureeTotale as dureeSeance, minutesBloc, nouveauBloc, ranger, sections, type Partie } from "@/lib/logic/combinee";
import { TitrePartie } from "@/components/repere/parties";
import { FORMATS, MACHINES, niveauDe } from "@/lib/logic/cardio";
import { ICONE_FORMAT, ReglagesCardio } from "@/components/repere/reglages-cardio";
import { Drawer, DrawerContent, DrawerDescription, DrawerTitle } from "@/components/ui/drawer";
import { useRepere } from "@/lib/store";
import { ARRIERE, AVANT, remplacement, revenirA } from "@/lib/nav";
import { preparer } from "@/lib/sons";
import { Retour, useRetour } from "@/components/repere/retour";
import { useBrouillon } from "@/lib/brouillon";
import { programmerNouvelle, remplacerLe, type Rappel } from "@/lib/logic/agenda";
import { assurerNotifications, ChoixJour, ChoixRappel, jourCourt, jourLong, maj, texteRappel } from "@/components/repere/agenda";
import { noter } from "@/lib/mesure";
import { BandeauDemo, finDemoEnQuittant, VisiteCreer } from "@/components/repere/visites";
import { decaler } from "@/lib/logic/historique";
import { toast } from "sonner";
import { AvisSeance } from "@/components/repere/avis-seance";
import { enSuivi } from "@/lib/logic/mode";
import { estPoly } from "@/lib/logic/avis-seance";
import { lienRubrique } from "@/components/repere/rubriques";
import { tactile } from "@/lib/repos";
import { cn } from "@/lib/utils";

/* Range le brouillon par parties (soin & mobilité, musculation, cardio), dans leur ordre actuel. */
/* En séance guidée, la musculation se range aussi par bloc (Base, Complément, Isolation, Gainage). */
const rangerLibre = (l: { ex: ExLibre[]; blocs?: BlocCardio[]; gab?: unknown }) => { if (l.gab) trierParBloc(l.ex); const r = ranger(l); l.ex = r.ex; if (l.blocs) l.blocs = r.blocs; };

export default function PageComposer() {
  const router = useRouter();
  const { etat, muter } = useRepere();
  const { libre, majLibre, sel: selB, setSel, setLibre } = useBrouillon();
  /* mode Suivi : la charge proposée comme en Guidé, mais ni avis sur la séance ni objectif à régler */
  const suivi = enSuivi(etat);
  /* la feuille d'ajout part sans matériel coché ; remplacements et « Autre » suivent le matériel coché, sinon celui du Profil */
  const selFeuille = avecSalle(selB ?? [], etat.A);
  const sel = selFeuille.some((t) => !t.startsWith("x:")) ? selFeuille : avecSalle(selDeclare(etat.A), etat.A);
  /* matériel modifiable sur place : il vaut pour Remplacer, « Autre » et la feuille d'ajout */
  const materiel = <MaterielRepliable sel={selB ? selFeuille : sel} declare={selDeclare(etat.A)} onChange={setSel} />;
  const [ouv, setOuv] = useState<string | null>(null);
  const [fiche, setFiche] = useState<FicheOuverte | null>(null);
  const [aujHui] = useState(() => jourDe(Date.now()));
  const [remp, setRemp] = useState<number | null>(null);
  /* mode Suivi, nouvelle séance : le corps (ou la liste) est la page elle-même et y reste ; la séance
     s'ouvre dans la feuille « Aperçu de la séance » (bouton du bas), qu'on referme pour revenir au corps.
     La première séance a son propre écran plein (premiere-seance.tsx). */
  const [pageCorps] = useState(() => { const l = useBrouillon.getState().libre; return enSuivi(useRepere.getState().etat) && !!l && l.idx == null && !l.demo && !l.premiere && !l.gen && !l.guide; });
  const etatAjout = useEtatAjout(useBrouillon.getState().libre?.muscles);
  const [apercu, setApercu] = useState(false);
  /* ailleurs en mode Suivi (nouvelle séance vide) : le corps tout de suite, dans la feuille « Ajouter un exercice » */
  const [ajout, setAjout] = useState(() => { const l = useBrouillon.getState().libre; return !pageCorps && enSuivi(useRepere.getState().etat) && !!l && l.idx == null && !l.ex.length && !l.demo && !l.premiere; });
  const [choix, setChoix] = useState(() => { const l = useBrouillon.getState().libre; return !!l?.premiere && l.idx == null && !l.ex.length && !l.demo; });
  const liste = useRef<HTMLDivElement>(null);
  const [glisse, setGlisse] = useState<string | null>(null);
  const [blocOuvert, setBlocOuvert] = useState<string | null>(null); // id du bloc cardio dont les réglages sont ouverts
  const [caseOuverte, setCaseOuverte] = useState<number | null>(null); // séance guidée : la case en cours de choix
  const [choixM, setChoixM] = useState(false); // séance guidée : muscles en cours de modification
  const [panneau, setPanneau] = useState<null | "jour" | "obj" | "mat" | "nom">(null); // la pastille dépliée
  /* « Plus tard » : le jour et le rappel choisis pour une séance créée pour aujourd'hui */
  const [plusTard, setPlusTard] = useState<{ d: string; rappel: Rappel | null } | null>(null);

  const retour = useRetour("/entrainement");
  const versEntrainement = () => revenirA("/entrainement/rubrique", () => router.replace(lienRubrique("libre"), ARRIERE));
  const part = useRef(false); // on quitte : le brouillon vidé ne doit pas déclencher de redirection
  useEffect(() => { if (!libre && !part.current) router.replace("/entrainement"); }, [libre, router]);
  /* démonstration (Visites guidées › Créer ta séance) : en quittant l'écran, le brouillon de démo
     disparaît et l'état d'avant revient */
  useEffect(() => finDemoEnQuittant(() => location.pathname.includes("/entrainement/composer"), () => {
    if (useBrouillon.getState().libre?.demo) useBrouillon.getState().setLibre(null);
  }), []);
  /* entonnoir : une nouvelle séance a ses premiers exercices (proposés par Oxa ou choisis) — une fois par brouillon */
  const prete = useRef(false);
  const nbEx = libre?.ex.length ?? 0, nouvelle = libre?.idx == null;
  useEffect(() => { if (nbEx > 0 && nouvelle && !prete.current) { prete.current = true; noter("seance_prete"); } }, [nbEx, nouvelle]);
  if (!libre) return null;
  const L = libre;
  const nbMat = TYPES.filter(([t]) => (selB ? selFeuille : sel).includes(t)).length;
  const pastille = (cle: NonNullable<typeof panneau>, contenu: React.ReactNode, actif?: boolean) => (
    <button key={cle} aria-expanded={panneau === cle} onClick={() => { tactile(5); setPanneau(panneau === cle ? null : cle); }}
      className={cn("inline-flex h-10 shrink-0 items-center gap-1.5 rounded-full border px-3.5 text-[14px] font-semibold whitespace-nowrap active:scale-[.98]", actif ? "border-transparent bg-plate-soft text-plate-ink dark:text-plate" : "border-border/80 bg-card")}>
      {contenu}<CaretDownIcon className={cn("size-3 text-muted-foreground transition-transform", panneau === cle && "rotate-180")} weight="bold" />
    </button>
  );

  /* chaque exercice rejoint sa partie (soin & mobilité, musculation, cardio) ; une nouvelle partie se place à la suite */
  const objL = L.obj ?? etat.A.objectif ?? 0;
  const ajouter = (o: string) => { tactile(8); majLibre((l) => { placer(l.ex, exPourRole(o, objL, etat.A.regularite)); rangerLibre(l); }); };

  /* Séance guidée : les cases d'Oxa pour ces muscles et cette durée ; les exercices déjà choisis restent. */
  const gab = L.gab;
  const remplies = gab ? remplissage(L.ex, gab.cases) : [];
  const vides = gab ? remplies.flatMap((j, i) => (j < 0 ? [i] : [])) : [];
  const dureeProfil = typeof etat.A.duree === "number" && [30, 45, 60].includes(etat.A.duree) ? etat.A.duree : 45;
  const preparerCases = (m: string[], d = gab?.d ?? dureeProfil) => {
    majLibre((l) => {
      l.gab = gabaritPour(etat, m, d, objL, sel, l.pour ?? aujHui);
      /* une séance sans nom prend celui de ses muscles (« Épaules · Dos ») */
      if (!l.nom.trim() || l.nom === tr("Séance libre") || l.nom === nomMuscles(l.gab.m) || (gab && [nomMuscles(gab.m), gab.m.map(nomMuscle).join(" · ")].includes(l.nom))) l.nom = nomMuscles(m);
      rangerLibre(l);
    });
    setChoixM(false);
  };
  /* un exercice pour la case i : le rôle de la case s'il y va, sinon son rôle (il rejoint son bloc) */
  const pourCase = (l: { gab?: typeof gab }, i: number, o: string): ExLibre => {
    const c = l.gab!.cases[i];
    return { ...exPourRole(o, objL, etat.A.regularite, convientA(c.ro, o, c.k) ? c.ro : roleDe(o, c.k)), k: c.k };
  };
  const choisirCase = (o: string) => {
    if (caseOuverte == null) return;
    const i = caseOuverte;
    majLibre((l) => { l.ex.push(pourCase(l, i, o)); rangerLibre(l); });
    toast.success(tr("Ajouté : {a}", { a: EX[o]?.n || o }), { duration: 1400 });
    /* la feuille passe à la case vide suivante */
    const l = useBrouillon.getState().libre;
    const reste = l?.gab ? casesVides(l.ex, l.gab.cases) : [];
    setCaseOuverte(reste.find((j) => j > i) ?? reste[0] ?? null);
  };
  const completer = () => {
    tactile(10);
    majLibre((l) => {
      for (const i of casesVides(l.ex, l.gab!.cases)) {
        const o = suggestion(l.gab!, i, sel, (x) => l.ex.some((e) => e.id === x));
        if (o) l.ex.push(pourCase(l, i, o));
      }
      rangerLibre(l);
    });
  };
  const vider = () => {
    tactile(10);
    const avant = L.ex;
    majLibre((l) => { const r = new Set(remplissage(l.ex, l.gab!.cases)); l.ex = l.ex.filter((_, i) => !r.has(i)); });
    toast(tr("Cases vidées"), { action: { label: tr("Annuler"), onClick: () => majLibre((l) => { l.ex = avant; }) } });
  };
  const pris = (o: string) => L.ex.some((e) => e.id === o);
  const regl = (i: number, c: "s" | "r", d: number) => majLibre((l) => { const e = l.ex[i]; e[c] = Math.min(c === "s" ? 6 : 600, Math.max(1, e[c] + d)); });
  const reglRepos = (i: number, d: number) => majLibre((l) => { const e = l.ex[i]; let k = PAS_REPOS.indexOf(e.p); if (k < 0) k = 3; e.p = PAS_REPOS[Math.min(PAS_REPOS.length - 1, Math.max(0, k + d))]; });
  /* un exercice qui quitte sa place quitte son superset : le premier reprend le repos du second */
  const separer = (l: { ex: ExLibre[] }, i: number) => {
    const p = partenaire(l.ex, i);
    if (p < 0) return;
    const a = l.ex[Math.min(i, p)], b = l.ex[Math.max(i, p)];
    delete a.sup; a.p = b.p;
  };
  const deplacer = (i: number, d: number) => majLibre((l) => { const j = i + d; if (j < 0 || j >= l.ex.length) return; separer(l, i); separer(l, j); [l.ex[i], l.ex[j]] = [l.ex[j], l.ex[i]]; rangerLibre(l); });
  const retirer = (i: number) => { setOuv(null); majLibre((l) => { separer(l, i); l.ex.splice(i, 1); }); };
  const cadreSS = (a: { i: number; e: ExLibre }, enfants: React.ReactNode) => <CadreSuperset key={"ss" + a.e.id} onSeparer={() => majLibre((l) => separer(l, a.i))}>{enfants}</CadreSuperset>;

  /* Glisser-déposer à la poignée : on échange avec la voisine dès que le doigt
     passe son milieu. Écoute sur le document : la carte se déplace sous le doigt. */
  const saisir = (ev: React.PointerEvent, id: string) => {
    ev.preventDefault();
    setGlisse(id);
    tactile(10);
    const bouge = (e: PointerEvent) => {
      const cartes = [...(liste.current?.querySelectorAll<HTMLElement>("[data-carte]") || [])];
      const pos = cartes.findIndex((c) => c.dataset.carte === id);
      const partie = (c: HTMLElement) => c.closest<HTMLElement>("[data-partie]")?.dataset.partie;
      for (let j = 0; j < cartes.length; j++) {
        /* on reste dans sa partie */
        if (j === pos || partie(cartes[j]) !== partie(cartes[pos])) continue;
        const r = cartes[j].getBoundingClientRect(), mid = r.top + r.height / 2;
        if ((j < pos && e.clientY < mid) || (j > pos && e.clientY > mid)) {
          useBrouillon.getState().majLibre((l) => { const r = deplacerElement(l, pos, j); l.ex = r.ex; l.blocs = r.blocs; });
          tactile(4);
          break;
        }
      }
    };
    const fin = () => { document.removeEventListener("pointermove", bouge); document.removeEventListener("pointerup", fin); document.removeEventListener("pointercancel", fin); setGlisse(null); };
    document.addEventListener("pointermove", bouge);
    document.addEventListener("pointerup", fin);
    document.addEventListener("pointercancel", fin);
  };

  /* Blocs cardio : ajoutés à la fin, puis déplaçables comme un exercice. */
  const ajouterBloc = () => {
    tactile(8);
    const derniere = etat.CARDIO?.at(-1)?.m;
    const b = nouveauBloc(L.ex.length, "fractionne", derniere && derniere !== "pdc" ? derniere : "tapis", niveauDe(etat.A.regularite));
    majLibre((l) => { (l.blocs ??= []).push(b); rangerLibre(l); });
    setBlocOuvert(b.id);
  };
  const bougerPartie = (p: Partie, sens: -1 | 1) => { tactile(8); majLibre((l) => { const r = deplacerPartie(l, p, sens); l.ex = r.ex; l.blocs = r.blocs; }); };
  const blocActif = L.blocs?.find((b) => b.id === blocOuvert);
  const majBloc = (id: string, c: Partial<BlocCardio>) => majLibre((l) => { const b = l.blocs?.find((x) => x.id === id); if (b) Object.assign(b, c); });
  const retirerBloc = (id: string) => { majLibre((l) => { l.blocs = (l.blocs || []).filter((x) => x.id !== id); }); setBlocOuvert(null); };

  /* cible : « Plus tard », un autre jour (et son rappel) que celui du brouillon */
  /* `jour` (mode Suivi, « Juste aujourd'hui ») : la séance est faite aujourd'hui sans entrer dans « Mes
     séances » (comme une séance d'Oxa pas gardée : jouable depuis la semaine, « Garder » dans la séance) */
  const enregistrer = async (commencer = false, garder = !!L.garder, cible?: { d: string; rappel: Rappel | null }, jour = false) => {
    if (L.demo) { toast(tr("Démonstration"), { description: tr("Rien n'est enregistré : quitte la démonstration pour créer ta séance.") }); return; }
    const pour = cible?.d ?? L.pour ?? (jour ? aujHui : undefined);
    let nom = L.nom.trim() || tr("Séance libre");
    /* une séance construite par Oxa ne va dans « Mes séances » que si on le décide : « Enregistrer »
       (la garder), ou la case « Garder dans Mes séances » ; sinon elle reste jouable depuis l'agenda */
    const auto = jour || (L.idx == null ? !!L.gen && (!!L.pour || commencer) && !garder : !!L.auto && !garder);
    const s = { nom, ex: L.ex.map((e) => { const c = { ...e }; delete c.o; delete c.k; return c; }), ...(L.blocs?.length ? { blocs: L.blocs } : {}), ...(L.obj != null ? { obj: L.obj } : {}), ...(L.colObj != null ? { colObj: L.colObj } : {}), ...(L.gen ? { gen: L.gen } : {}), ...(L.code ? { code: L.code } : {}), ...(L.avisIgnores?.length ? { avisIgnores: L.avisIgnores } : {}), ...(auto ? { auto: true } : {}) };
    /* modifiée depuis « Mon agenda » : la séance elle-même, ou une variante pour ce jour-là seulement */
    const ag = L.agenda;
    /* une séance existante, modifiée avant d'être ajoutée à un jour (aperçu de l'agenda) : même question */
    /* (une séance d'Oxa pas gardée : on la modifie elle-même, une variante n'aurait pas de sens) */
    const variante = (!!ag || !!pour) && L.idx != null && !L.auto && (await confirmer({
      titre: tr("Pour ce jour, ou pour de bon ?"),
      texte: tr("Une variante garde « {nom} » telle qu'elle est et programme la version modifiée ce jour-là.", { nom: etat.SEANCES[L.idx]?.nom ?? nom }),
      ok: tr("Une variante pour ce jour"), non: tr("Modifier ma séance"),
    }));
    if (variante) {
      if (nom === etat.SEANCES[L.idx!]?.nom) nom = tr("{nom} (variante)", { nom });
      s.nom = nom;
      muter((E) => {
        E.SEANCES.push(s);
        if (ag?.id) remplacerLe(E.AGENDA ?? [], ag.id, ag.d, { t: "libre", i: E.SEANCES.length - 1 }, nom);
        else if (pour) programmerNouvelle(E, pour, E.SEANCES.length - 1);
      });
    } else
      /* modification : les séries déjà notées suivent leur exercice */
      muter((E) => {
        if (L.idx != null) { act.reattacherJournaux(E, L.idx, L.ex.map((e) => e.o)); E.SEANCES[L.idx] = s; } else E.SEANCES.push(s);
        /* créée (ou revue dans l'aperçu) pour un jour : programmée ce jour-là */
        if (pour) {
          const p = programmerNouvelle(E, pour, L.idx ?? E.SEANCES.length - 1);
          /* le rappel choisi dans « Plus tard » (un jour à venir seulement) devient le rappel habituel */
          if (cible) { if (cible.rappel && pour > aujHui) p.rappel = cible.rappel; else delete p.rappel; if (pour > aujHui) E.A.rappelAgenda = cible.rappel; }
        }
        /* renommée : la séance programmée porte le nouveau nom */
        const p = ag?.id ? E.AGENDA?.find((x) => x.id === ag.id) : undefined;
        if (p && p.quoi.t === "libre") p.nom = nom;
      });
    part.current = true;
    setLibre(null);
    /* « Enregistrer et commencer » : la séance s'ouvre à la place du composeur */
    if (commencer && L.idx == null && !variante) {
      preparer(); remplacement();
      router.replace(`/entrainement/seance?l=${useRepere.getState().etat.SEANCES.length - 1}` as Route, AVANT);
      return;
    }
    /* pour un jour : retour à Entraînement, où elle apparaît dans la semaine */
    if (pour) {
      const prevu = useRepere.getState().etat.AGENDA?.findLast((p) => p.d === pour && p.quoi.t === "libre");
      toast.success(pour > aujHui ? tr("Programmée : {nom}", { nom }) : tr("Ajoutée à aujourd'hui : {nom}", { nom }), { description: maj(jourLong(pour)) + (pour > aujHui ? " · " + texteRappel(prevu?.rappel) : "") });
      if (pour > aujHui) {
        noter("seance_programmee", { j: Math.round((Date.parse(pour + "T12:00") - Date.parse(aujHui + "T12:00")) / 864e5) });
        if (prevu?.rappel) void assurerNotifications();
      }
      /* retour à Entraînement en dépilant l'assistant : un retour arrière ne ramène pas à une séance déjà créée */
      revenirA("/entrainement", () => router.replace("/entrainement" as Route, ARRIERE));
      return;
    }
    /* modification : retour à la séance ; création : retour à Entraînement, où elle apparaît */
    if (L.idx != null) retour();
    /* mode Suivi : la séance rejoint « Mes séances », sur l'accueil */
    else if (suivi) revenirA("/entrainement", () => router.replace("/entrainement" as Route, ARRIERE));
    else versEntrainement();
  };
  const supprimer = async () => {
    if (L.idx == null) { part.current = true; setLibre(null); retour(); return; }
    if (!(await confirmer({ titre: tr("Supprimer « {nom} » ?", { nom: etat.SEANCES[L.idx]?.nom }), texte: tr("Les charges enregistrées sur cette séance seront effacées aussi."), ok: tr("Supprimer"), danger: true }))) return;
    const i = L.idx;
    muter((E) => act.supprimerSeance(E, i));
    part.current = true;
    setLibre(null);
    versEntrainement();
  };

  const rempCur = remp != null ? L.ex[remp]?.id : undefined;
  const rempListe = rempCur ? [rempCur, ...Object.keys(EX).filter((o) => o !== rempCur && EX[o].pat === EX[rempCur].pat && exoFiltre(o, sel) && !pris(o))] : [];

  /* carte d'un élément : exercice ou bloc cardio */
  const carte = (x: ReturnType<typeof sections>[number]["el"][number]) => x.t === "ex" ? (
                  <CarteCompo
                    key={x.e.id}
                    e={x.e} i={x.i} n={L.ex.length}
                    /* la charge proposée et son pourquoi, comme dans la séance (clé du journal si la séance existe déjà) */
                    prop={(() => {
                      const p = propositionLibre(etat, x.e, { obj: L.obj ?? L.gen?.obj, k: L.idx != null && x.e.o != null ? kLibre(L.idx, x.e.o) : "L|nouvelle|" + x.i });
                      /* mode Suivi : rien de proposé pour un exercice jamais fait */
                      return suivi && !p?.prev ? undefined : p;
                    })()}
                    ouvert={ouv === x.e.id}
                    glisse={glisse === x.e.id}
                    onToggle={() => setOuv(ouv === x.e.id ? null : x.e.id)}
                    onSaisir={(ev) => saisir(ev, x.e.id)}
                    regl={regl} reglRepos={reglRepos} deplacer={deplacer}
                    onFiche={() => setFiche({ id: x.e.id, idx: -1, pres: [x.e.s, x.e.r, x.e.p], libelle: tr("séance libre") })}
                    onRemplacer={() => setRemp(x.i)}
                    onRetirer={() => retirer(x.i)}
                  />
                ) : (
                  <CarteBloc key={x.b.id} b={x.b} glisse={glisse === "bloc-" + x.b.id} onSaisir={(ev) => saisir(ev, "bloc-" + x.b.id)} onOuvrir={() => setBlocOuvert(x.b.id)} />
                );
  /* séance guidée sans exercice de musculation encore : la partie existe quand même, pour les cases */
  const secs = sections(L);
  if (gab && !secs.some((x) => x.p === "muscu")) secs.unshift({ p: "muscu", el: [], debut: 0 });

  /* première séance : on coche ses exercices sur un écran plein ; le nom suit les muscles cochés */
  if (choix) {
    const basculer = (o: string) => majLibre((l) => {
      if (l.ex.some((e) => e.id === o)) l.ex = l.ex.filter((e) => e.id !== o);
      else { placer(l.ex, exPourRole(o, objL, etat.A.regularite)); rangerLibre(l); }
      const m = MUSCLES_PREMIERE.filter((k) => l.ex.some((e) => PAT2MUSC[EX[e.id]?.pat] === k));
      l.nom = m.length ? nomMuscles([...m]) : "";
    });
    return (
      <>
        <PremiereSeance
          sel={selB ? selFeuille : sel} setSel={setSel} muscles={L.muscles ?? []} setMuscles={(m) => majLibre((l) => { l.muscles = m; })}
          pris={pris} basculer={basculer} ajouter={(o) => { if (!pris(o)) basculer(o); }} nb={L.ex.length}
          onFiche={(id) => setFiche({ id, idx: -1, pres: [3, 10, tr("90 s")], libelle: tr("bibliothèque") })}
          onCommencer={() => void enregistrer(true, true)} onDetail={() => setChoix(false)}
        />
        <FicheExercice fiche={fiche} onClose={() => setFiche(null)} />
      </>
    );
  }
  /* « + Exercice » : la feuille d'ajout, ou (le corps en pleine page) retour au corps */
  const ouvrirAjout = () => { if (pageCorps) setApercu(false); else setAjout(true); };
  const seance = (
      <section>
        <div className="eyebrow mb-2 px-1">{tr("Ta séance · {length} exercice{a} {a1} {a2}", { length: L.ex.length, a: pluriel(L.ex.length) ? "s" : "", a1: L.blocs?.length ? tr(" + {length} bloc{a} cardio", { length: L.blocs.length, a: pluriel(L.blocs.length) ? "s" : "" }) : "", a2: L.ex.length ? tr(" · environ {a} min", { a: dureeSeance(L) }) : "" })}</div>
        {/* séance d'Oxa nettement plus courte que la durée choisie : on le dit, et pourquoi */}
        {L.gen && L.ex.length > 0 && dureeSeance(L) <= L.gen.d - 10 && (
          <p className="mb-2 px-1 text-[12.5px] leading-snug text-muted-foreground">
            {(etat.A.regularite ?? 2) <= 1
              ? tr("Environ {a} min au lieu de {b} : à ton niveau, c'est suffisant pour progresser.", { a: dureeSeance(L), b: L.gen.d })
              : tr("Environ {a} min au lieu de {b} : ajoute un exercice, un muscle ou du matériel pour la remplir.", { a: dureeSeance(L), b: L.gen.d })}
          </p>
        )}
        <div ref={liste} className="flex flex-col gap-2">
          {L.ex.length || L.blocs?.length || gab ? secs.map((sec, k, tout) => (
            <div key={sec.p + k} data-partie={sec.p} className="flex flex-col gap-2">
              {tout.length > 1 && (
                <TitrePartie p={sec.p} n={sec.el.length} haut={k > 0 ? () => bougerPartie(sec.p, -1) : undefined} bas={k < tout.length - 1 ? () => bougerPartie(sec.p, 1) : undefined} />
              )}
              {gab && sec.p === "muscu" ? ROLES_BLOCS.map((ro) => {
                /* séance guidée : un bloc par rôle, les exercices choisis puis les cases vides */
                const el = sec.el.filter((x) => x.t === "ex" && blocDe(x.e) === ro), cv = vides.filter((i) => gab.cases[i].ro === ro);
                if (!el.length && !cv.length) return null;
                return (
                  <div key={ro} data-partie={"muscu-" + ro} className="flex flex-col gap-2">
                    <TitreBloc ro={ro} n={el.length + cv.length} />
                    {avecSupersets(el, carte, cadreSS)}
                    {cv.map((i) => <CaseVide key={"case" + i} c={gab.cases[i]} exemples={candidatsCase(gab.cases[i], sel, pris).slice(0, 2)} onClick={() => setCaseOuverte(i)} />)}
                  </div>
                );
              }) : avecSupersets(sec.el, carte, cadreSS)}
            </div>
          )) : L.guide ? null : (
            <button data-visite="creer-ajouter" onClick={() => ouvrirAjout()} className="flex flex-col items-center gap-1.5 rounded-[20px] border border-dashed border-plate/60 bg-card/50 p-6 text-[15px] font-semibold text-plate-ink active:scale-[.99]">
              <PlusIcon className="size-6" weight="bold" />{tr("Ajouter un exercice")}
            </button>
          )}
        </div>
        {/* l'avis d'Oxa : ce qu'un coach changerait (volume, équilibre, ordre, réglages) */}
        {!suivi && <div className="mt-3 empty:hidden"><AvisSeance L={L} sel={sel} /></div>}
        <div className="mt-2 grid grid-cols-2 gap-2">
          <button data-visite="creer-ajouter" onClick={() => { tactile(6); ouvrirAjout(); }} className="flex items-center justify-center gap-2 rounded-[18px] bg-plate py-3 text-[14.5px] font-semibold text-plate-foreground active:scale-[.98]">
            <PlusIcon className="size-4" weight="bold" />{tr("Exercice")}
          </button>
          <button onClick={ajouterBloc} className="flex items-center justify-center gap-2 rounded-[18px] border border-dashed border-plate/60 py-3 text-[14.5px] font-semibold text-plate-ink active:scale-[.98]">
            <PlusIcon className="size-4" weight="bold" />{tr("Bloc cardio")}
          </button>
        </div>
        {suivi && <p className="mt-3 px-1 text-[13px] leading-snug text-muted-foreground">{tr("Séries, répétitions et repos se modifient en un geste. Pendant la séance, Oxa te propose ta charge : tu corriges si tu fais autre chose.")}</p>}
      </section>
  );
  const boutons = (
    <>
      {/* séance d'Oxa : « Mes séances » seulement si on le décide */}
      {/* (« Enregistrer » tout court vaut « garder » : la case n'apparaît qu'avec « Enregistrer pour … » ou
          sur une séance d'Oxa pas encore gardée) */}
      {((L.pour && L.gen && L.idx == null) || (L.idx != null && !!L.auto)) && (
        <label className="mb-2 flex items-center gap-2.5 rounded-2xl bg-card px-3.5 py-2.5 text-[14px] font-medium shadow-sm">
          <input type="checkbox" checked={!!L.garder} onChange={(e) => majLibre((l) => { l.garder = e.target.checked; })} className="size-[18px] accent-[var(--plate)]" />
          {tr("Garder aussi dans Mes séances")}
        </label>
      )}
      {L.pour && L.pour <= aujHui && L.idx == null ? (
        /* pour aujourd'hui : l'ajouter à la journée, ou la commencer tout de suite (elle est ajoutée aussi) */
        <div className="flex gap-2">
          {/* pas à la salle maintenant : la programmer pour plus tard (aujourd'hui ou un autre jour), avec un rappel */}
          <Button variant="outline" size="xl" className="flex-1 bg-background" disabled={!L.ex.length}
            onClick={() => { tactile(6); if (L.demo) { void enregistrer(); return; } setPlusTard({ d: decaler(aujHui, 1), rappel: etat.A.rappelAgenda === undefined ? { veille: true, h: 20 } : etat.A.rappelAgenda }); }}>{tr("Plus tard")}</Button>
          <Button variant="plate" size="xl" className="flex-[1.4]" disabled={!L.ex.length} onClick={() => enregistrer(true)}>{tr("Commencer")}</Button>
        </div>
      ) : L.pour ? (
        <Button variant="plate" size="xl" className="w-full" disabled={!L.ex.length} onClick={() => enregistrer()}>{tr("Programmer pour {j}", { j: jourCourt(L.pour) })}</Button>
      ) : L.idx == null && !L.agenda && suivi ? (
        /* mode Suivi : la garder, la garder et la commencer, ou la faire juste aujourd'hui (hors « Mes séances ») */
        <div className="flex flex-col gap-1.5">
          <div className="flex gap-2">
            <Button variant="outline" size="xl" className="flex-1 bg-background" disabled={!L.ex.length} onClick={() => enregistrer(false, true)}>{tr("Enregistrer")}</Button>
            <Button variant="plate" size="xl" className="flex-[1.4]" disabled={!L.ex.length} onClick={() => enregistrer(true, true)}>{tr("Commencer")}</Button>
          </div>
          <button disabled={!L.ex.length} onClick={() => { tactile(6); void enregistrer(true, false, undefined, true); }}
            className="h-10 rounded-full text-[14.5px] font-semibold text-plate-ink disabled:opacity-40 dark:text-plate">{tr("Juste aujourd'hui, sans l'enregistrer")}</button>
        </div>
      ) : L.idx == null && !L.agenda ? (
        <div className="flex gap-2">
          <Button variant="outline" size="xl" className="flex-1 bg-background" disabled={!L.ex.length} onClick={() => enregistrer(false, true)}>{tr("Enregistrer")}</Button>
          <Button variant="plate" size="xl" className="flex-[1.6]" disabled={!L.ex.length} onClick={() => enregistrer(true)}>{L.gen || L.premiere ? tr("Commencer") : tr("Enregistrer et commencer")}</Button>
        </div>
      ) : (
        <Button variant="plate" size="xl" className="w-full" disabled={!L.ex.length} onClick={() => enregistrer()}>{tr("Enregistrer la séance")}</Button>
      )}
    </>
  );
  const quitterDemo = () => { part.current = true; setLibre(null); router.replace("/entrainement" as Route); };
  return (
    <>
      {L.demo && <BandeauDemo onQuitter={quitterDemo} />}
      {/* la visite « Créer ta séance » ne se lance plus d'elle-même : seulement en démonstration (menu) */}
      {L.demo && <VisiteCreer pret={L.ex.length > 0 && !ajout} force />}
      <EnTete
        surtitre={L.idx != null ? tr("Modifier la séance") : L.premiere ? tr("Ta première séance") : tr("Nouvelle séance")}
        titre={L.premiere ? L.nom || tr("Comme dans ton carnet.") : L.nom || tr("Séance libre")}
        gauche={<Retour repli="/entrainement" />}
        actions={<Button variant="ghost" size="icon" aria-label={tr("Supprimer")} onClick={supprimer}><TrashIcon className="size-5 text-destructive" /></Button>}
      />
      {/* une ligne de pastilles (design v2) : le jour (la séance y sera ajoutée, les boutons du bas
          suivent), l'objectif, le matériel, le nom ; chacune déplie son réglage dessous */}
      <div className="no-scrollbar -mt-1 flex gap-2 overflow-x-auto px-4 pb-1">
        {L.pour && pastille("jour", <><CalendarDotsIcon className="size-4" weight="bold" />{maj(jourCourt(L.pour))}</>, true)}
        {/* mode Suivi : aucun réglage en plus (la charge proposée suit la progression par défaut) */}
        {!suivi && pastille("obj", L.obj != null ? OBJS[L.obj] : tr("Objectif"))}
        {!(choixM || (L.guide && !gab && !L.ex.length && !L.blocs?.length)) && pastille("mat", tr("Matériel · {n}", { n: nbMat }))}
        {pastille("nom", <><PencilSimpleIcon className="size-4" />{tr("Nom")}</>)}
      </div>
      {/* de la place sous le dernier élément : la barre du bas (plus haute avec « Garder aussi dans Mes
          séances ») ne cache rien */}
      <div className={cn("flex flex-col gap-5 px-4 pt-3", (L.pour && L.gen && L.idx == null) || (L.idx != null && !!L.auto) ? "pb-[calc(12rem+env(safe-area-inset-bottom))]" : "pb-[calc(8rem+env(safe-area-inset-bottom))]")}>
        {panneau && (
          <section className="animate-in fade-in-0 -mt-1">
            {panneau === "jour" && L.pour && <ChoixJour valeur={L.pour} auj={aujHui} onChange={(d) => { tactile(6); majLibre((l) => { l.pour = d; }); setPanneau(null); }} />}
            {panneau === "obj" && (
              <>
                <div className="no-scrollbar -mx-4 flex gap-1.5 overflow-x-auto px-4">
                  {OBJS.map((o, i) => (
                    <button key={o} aria-pressed={L.obj === i} onClick={() => majLibre((l) => { l.obj = l.obj === i ? undefined : i; })}
                      className={cn("h-10 shrink-0 rounded-full border px-3.5 text-[14px] font-medium", L.obj === i ? "border-foreground bg-foreground text-background" : "border-border bg-card text-muted-foreground")}>
                      {o}
                    </button>
                  ))}
                </div>
                {/* ce que change l'objectif choisi, replié */}
                <EffetObjectif obj={L.obj} debutant={(etat.A.regularite ?? 2) <= 1} className="mt-2" />
              </>
            )}
            {panneau === "mat" && <FiltreMateriel sel={selB ? selFeuille : sel} declare={selDeclare(etat.A)} onChange={setSel} />}
            {panneau === "nom" && (
              <Input id="nom" autoFocus aria-label={tr("Nom de la séance")} value={L.nom} onChange={(e) => majLibre((l) => { l.nom = e.target.value; })} onKeyDown={(e) => { if (e.key === "Enter") setPanneau(null); }}
                placeholder={tr("Haut du corps, jambes, jour de bras…")} className="h-12 rounded-2xl bg-card text-[17px] font-semibold" />
            )}
          </section>
        )}

        {L.gen && (
          <div className="flex items-center gap-3 rounded-[20px] bg-plate-soft p-3.5">
            <p className="flex-1 text-[13.5px] leading-snug">{tr("Proposition de départ : réordonne, remplace ou ajoute ce que tu veux.")}</p>
            <Button variant="outline" size="sm" className="rounded-full bg-card" onClick={() => { tactile(10); majLibre((l) => { const ex = seancePour(etat, l.gen!.m, l.gen!.d, l.gen!.obj, sel, l.pour ?? jourDe(Date.now()), Math.random); if (ex.length) { l.ex = ex; rangerLibre(l); } }); setOuv(null); }}>
              <ArrowsClockwiseIcon />{tr("Autre")}
            </Button>
          </div>
        )}

        {/* séance guidée : choisir ses muscles, puis les cases à remplir */}
        {(choixM || (L.guide && !gab && !L.ex.length && !L.blocs?.length)) && (
          <ChoixMuscles
            initial={gab?.m ?? []} jour={L.pour ?? aujHui} onPreparer={(m) => preparerCases(m)} materiel={materiel}
            autre={choixM ? { n: tr("Annuler"), f: () => setChoixM(false) } : { n: tr("Sans cases cette fois"), f: () => { majLibre((l) => { l.guide = false; }); setAjout(true); } }}
            jamais={choixM ? undefined : () => { muter((E) => { E.A.sansCases = true; }); majLibre((l) => { l.guide = false; }); toast(tr("Plus de cases proposées"), { description: tr("Tu peux les retrouver dans Profil › Séance exercice par exercice.") }); }}
          />
        )}
        {gab && !choixM && (
          <BandeauGabarit g={gab} vides={vides} onModifier={() => setChoixM(true)} onDuree={(d) => preparerCases(gab.m, d)} onCompleter={completer} onVider={vider} onSans={() => majLibre((l) => { delete l.gab; l.guide = false; })} />
        )}

        {pageCorps ? <div className="flex flex-col gap-3"><PanneauAjout etat={etatAjout} onAjouter={ajouter} pris={pris} sel={suivi && !selB ? sel : selFeuille} onSel={setSel} onFiche={(id) => setFiche({ id, idx: -1, pres: [3, 10, tr("90 s")], libelle: tr("bibliothèque") })} /></div> : seance}
      </div>

      {gab && (
        <FeuilleCase
          g={gab} i={caseOuverte} sel={sel} pris={pris}
          rang={caseOuverte != null ? vides.indexOf(caseOuverte) + 1 : 0} total={vides.length}
          sug={caseOuverte != null ? suggestion(gab, caseOuverte, sel, pris) : undefined}
          onChoisir={choisirCase} onClose={() => setCaseOuverte(null)}
          onFiche={(id) => setFiche({ id, idx: -1, pres: [3, 10, tr("90 s")], libelle: tr("bibliothèque") })}
        />
      )}
      {pageCorps && (
        <Drawer open={apercu} onOpenChange={(o) => !o && setApercu(false)} repositionInputs={false}>
          <DrawerContent className="h-[92dvh] max-h-[92dvh]">
            <div className="flex items-center justify-between gap-3 px-5 pt-2">
              <div className="min-w-0">
                <DrawerTitle className="text-[20px] font-bold">{tr("Aperçu de la séance")}</DrawerTitle>
                <DrawerDescription className="truncate text-[12.5px] text-muted-foreground">{L.nom.trim() || tr("Séance libre")}</DrawerDescription>
              </div>
              <Button variant="outline" className="shrink-0 rounded-full px-4" onClick={() => setApercu(false)}>
                {etatAjout.vue === "liste" ? tr("Retour à la liste") : tr("Retour au corps")}
              </Button>
            </div>
            {/* la liste se réordonne à la poignée : pas de glissé de la feuille par-dessus */}
            <div data-vaul-no-drag className="mt-3 min-h-0 flex-1 overflow-y-auto overscroll-contain px-4 pb-4">{seance}</div>
            <div className="border-t border-border/60 bg-background px-4 pt-3 pb-[max(env(safe-area-inset-bottom),14px)]">{boutons}</div>
          </DrawerContent>
        </Drawer>
      )}
      {!pageCorps && <FeuilleAjout
        /* mode Suivi : le matériel du Profil d'emblée, pour voir les exercices dès qu'on touche un muscle */
        ouvert={ajout} onClose={() => setAjout(false)} onAjouter={ajouter} pris={pris} sel={suivi && !selB ? sel : selFeuille} onSel={setSel} muscles={L.muscles}
        onFiche={(id) => setFiche({ id, idx: -1, pres: [3, 10, tr("90 s")], libelle: tr("bibliothèque") })}
      />}
      {/* fond opaque sous les boutons : désactivés (semi-transparents), ils ne laissent pas voir la liste derrière */}
      <div data-visite="creer-lancer" className="fixed inset-x-0 bottom-0 z-30 mx-auto max-w-[480px] bg-background px-4 pt-3 pb-[max(env(safe-area-inset-bottom),14px)] shadow-[0_-10px_14px_-6px_var(--background)]">
        {pageCorps ? (
          <Button variant="plate" size="xl" className="w-full" onClick={() => { tactile(6); setApercu(true); }}>
            {tr("Obtenir un aperçu de la séance")}{L.ex.length + (L.blocs?.length ?? 0) ? ` (${L.ex.length + (L.blocs?.length ?? 0)})` : ""}
          </Button>
        ) : boutons}
      </div>

      <FicheExercice fiche={fiche} onClose={() => setFiche(null)} />
      <Drawer open={!!plusTard} onOpenChange={(o) => !o && setPlusTard(null)}>
        <DrawerContent className="max-h-[92dvh]">
          {plusTard && (
            <div className="overflow-y-auto overscroll-contain px-4 pb-[max(env(safe-area-inset-bottom),20px)]">
              <DrawerTitle className="mt-2 px-1 text-[22px] font-bold">{tr("Quand vas-tu la faire ?")}</DrawerTitle>
              <DrawerDescription className="mt-1 mb-3 px-1 text-[13.5px] text-muted-foreground">{tr("Elle t'attendra ce jour-là dans Entraînement, et Oxa te le rappellera.")}</DrawerDescription>
              <ChoixJour valeur={plusTard.d} auj={aujHui} onChange={(d) => { tactile(6); setPlusTard({ ...plusTard, d }); }} />
              {plusTard.d > aujHui && <ChoixRappel valeur={plusTard.rappel} jour={plusTard.d} onChange={(rappel) => { tactile(4); setPlusTard({ ...plusTard, rappel }); }} />}
              <Button variant="plate" size="xl" className="mt-5 w-full" onClick={() => { const c = plusTard; setPlusTard(null); void enregistrer(false, !!L.garder, c); }}>
                {plusTard.d > aujHui ? tr("Programmer pour {j}", { j: jourCourt(plusTard.d) }) : tr("Ajouter à aujourd'hui")}
              </Button>
            </div>
          )}
        </DrawerContent>
      </Drawer>
      <Drawer open={!!blocActif} onOpenChange={(o) => !o && setBlocOuvert(null)}>
        <DrawerContent className="max-h-[92dvh]">
          {blocActif && (
            <div className="overflow-y-auto overscroll-contain px-4 pb-[max(env(safe-area-inset-bottom),20px)]">
              <DrawerTitle className="mt-2 px-1 text-[22px] font-bold">{tr("Bloc cardio")}</DrawerTitle>
              <DrawerDescription className="mt-1 mb-4 px-1 text-[13.5px] text-muted-foreground">{tr("Il se place où tu veux dans la séance : fais-le glisser par sa poignée.")}</DrawerDescription>
              <ReglagesCardio choix={blocActif} onChange={(c) => majBloc(blocActif.id, c)} />
              <div className="mt-5 grid grid-cols-2 gap-2">
                <Button variant="soft" size="lg" className="rounded-xl text-destructive" onClick={() => retirerBloc(blocActif.id)}><TrashIcon />{tr("Retirer")}</Button>
                <Button variant="plate" size="lg" className="rounded-xl" onClick={() => setBlocOuvert(null)}>{tr("OK")}</Button>
              </div>
            </div>
          )}
        </DrawerContent>
      </Drawer>
      <Remplacer
        ouvert={remp != null && !!rempCur}
        onClose={() => setRemp(null)}
        titre={rempCur ? EX[rempCur].n : ""}
        sousTitre={rempCur ? tr("Remplacer · {a}", { a: nomPat(EX[rempCur].pat) }) : ""}
        liste={rempListe}
        courant={rempCur}
        entete={<div className="mb-3">{materiel}</div>}
        onChoisir={(o) => {
          majLibre((l) => {
            const e = l.ex[remp!], x = EX[o], old = EX[e.id];
            if (x.ch !== old.ch) e.r = x.ch === "temps" ? 45 : x.ch === "dist" ? 250 : 10;
            /* l'étiquette (base, isolation…) ne suit que si le nouvel exercice joue le même rôle */
            if (e.ro && (e.ro === "g" ? x.pat !== old.pat : estPoly(o) !== estPoly(e.id))) delete e.ro;
            e.id = o;
            delete e.o; // un autre exercice : il ne reprend pas les séries du précédent
            rangerLibre(l);
          });
          setOuv(o);
          setRemp(null);
        }}
      />
    </>
  );
}

function CarteCompo({
  e, i, n, prop, ouvert, glisse, onToggle, onSaisir, regl, reglRepos, deplacer, onFiche, onRemplacer, onRetirer,
}: {
  e: ExLibre; i: number; n: number; ouvert: boolean; glisse: boolean;
  prop?: ReturnType<typeof propositionLibre>;
  onToggle: () => void; onSaisir: (ev: React.PointerEvent) => void;
  regl: (i: number, c: "s" | "r", d: number) => void; reglRepos: (i: number, d: number) => void; deplacer: (i: number, d: number) => void;
  onFiche: () => void; onRemplacer: () => void; onRetirer: () => void;
}) {
  const x = EX[e.id], mus = musclesDe([e.id]), pas = x.ch === "temps" ? 5 : x.ch === "dist" ? 50 : 1;
  const [vuRole, setVuRole] = useState(false);
  const prescr = x.ch === "temps" ? `${e.s} × ${e.r}s${x.cote ? tr(" / côté") : ""}` : x.ch === "dist" ? `${e.s} × ${e.r}m` : `${e.s} × ${e.r}${x.cote ? tr(" / côté") : ""}`;
  const kg = x.ch === "kg" && prop ? prop.base.v : null, variation = kg != null ? variationDe({ id: e.id, base: prop!.base, prev: prop!.prev }) : 0;
  return (
    <div data-carte={e.id} data-visite={i === 0 ? "creer-exercice" : undefined} className={cn("overflow-hidden rounded-[20px] border bg-card transition-shadow", glisse ? "z-10 border-plate shadow-[0_14px_34px_-14px_rgba(0,0,0,.45)]" : "border-border/80")}>
      <div className="flex items-center">
        <button onPointerDown={onSaisir} aria-label={tr("Glisser pour déplacer")} className="grid h-16 w-8 shrink-0 cursor-grab touch-none place-items-center text-muted-foreground/70 active:cursor-grabbing">
          <DotsSixVerticalIcon className="size-5" />
        </button>
        {/* toucher la photo ouvre la fiche de l'exercice, sans déplier la carte */}
        <button onClick={onFiche} aria-label={tr("Fiche de {n}", { n: x.n })} className="shrink-0 py-3 active:scale-95">
          <Vignette id={e.id} num={i + 1} />
        </button>
        <button onClick={onToggle} aria-expanded={ouvert} className="flex min-w-0 flex-1 items-center gap-3 py-3 pr-3 pl-3 text-left">
          <span className="flex min-w-0 flex-1 flex-col gap-0.5">
            {/* le nom en entier (deux lignes au plus) ; l'étiquette passe sur la ligne des muscles */}
            <span className="line-clamp-2 text-[16px] leading-tight font-semibold tracking-[-0.01em]">{x.n}</span>
            {(mus.length > 0 || e.ro) && (
              <span className="flex min-w-0 items-center gap-1.5 text-[12.5px] text-muted-foreground">
                {mus.length > 0 && <span className="min-w-0 truncate">{mus.join(" · ")}</span>}
                <EtiquetteRole ro={e.ro} ouvert={vuRole} onToggle={() => setVuRole(!vuRole)} />
              </span>
            )}
            <span className="num text-[15px] font-semibold text-foreground/80">
              {prescr}{kg != null && <> · <span className="text-foreground">{tr("{v} kg", { v: nb(kg) })}</span></>}
              {variation > 0 && <span className="ml-1.5 inline-flex items-center gap-0.5 font-sans text-[12.5px] font-semibold text-plate-ink dark:text-plate"><ArrowUpIcon className="size-3" weight="bold" />{tr("{v} kg", { v: nb(variation) })}</span>}
              {variation < 0 && <span className="ml-1.5 inline-flex items-center gap-0.5 font-sans text-[12.5px] font-semibold text-muted-foreground"><ArrowDownIcon className="size-3" weight="bold" />{tr("allégé")}</span>}
              {" "}<span className="font-sans text-[12.5px] font-normal text-muted-foreground">{tr("· repos {p}", { p: e.p })}</span>
            </span>
          </span>
          <CaretDownIcon className={cn("size-5 shrink-0 text-muted-foreground transition-transform", ouvert && "rotate-180")} />
        </button>
      </div>
      {vuRole && <PourquoiRole ro={e.ro} onFermer={() => setVuRole(false)} className="mx-3 mb-3 -mt-1" />}
      {ouvert && (
        <div className="animate-in fade-in-0 duration-150">
          {prop?.why && (
            <Pourquoi titre={kg != null ? tr("Pourquoi {v} kg ?", { v: nb(kg) }) : tr("Pourquoi cette proposition ?")} className="border-t border-border/70 px-4 pt-2.5">
              {prop.why}
            </Pourquoi>
          )}
          <div className="grid grid-cols-2 gap-2 border-t border-border/70 p-3">
            <Pas titre={tr("Séries")} val={e.s} moins={() => regl(i, "s", -1)} plus={() => regl(i, "s", 1)} d1={e.s <= 1} d2={e.s >= 6} />
            <Pas titre={x.ch === "temps" ? tr("Secondes") : x.ch === "dist" ? tr("Mètres") : tr("Répétitions")} val={e.r} moins={() => regl(i, "r", -pas)} plus={() => regl(i, "r", pas)} d1={e.r <= pas} />
            <Pas titre={tr("Repos")} val={e.p} moins={() => reglRepos(i, -1)} plus={() => reglRepos(i, 1)} />
            <Pas titre={tr("Position")} val={`${i + 1} / ${n}`} moins={() => deplacer(i, -1)} plus={() => deplacer(i, 1)} d1={i === 0} d2={i === n - 1} />
          </div>
          <div className="grid grid-cols-3 border-t border-border/70">
            <Outil onClick={onFiche} icone={<InfoIcon className="size-5" />} label={tr("Fiche")} />
            <Outil onClick={onRemplacer} icone={<ArrowsLeftRightIcon className="size-5" />} label={tr("Remplacer")} />
            <Outil onClick={onRetirer} icone={<TrashIcon className="size-5 text-destructive" />} label={tr("Retirer")} />
          </div>
        </div>
      )}
    </div>
  );
}

function Pas({ titre, val, moins, plus, d1, d2 }: { titre: string; val: React.ReactNode; moins: () => void; plus: () => void; d1?: boolean; d2?: boolean }) {
  return (
    <div className="rounded-2xl bg-muted/70 p-2.5">
      <div className="mb-1.5 text-[10.5px] font-medium tracking-[0.1em] text-muted-foreground uppercase">{titre}</div>
      <div className="flex items-center justify-between gap-1">
        <button onClick={moins} disabled={d1} aria-label={`${titre} moins`} className="grid size-9 place-items-center rounded-full bg-card shadow-sm active:scale-90 disabled:opacity-30"><MinusIcon className="size-4" /></button>
        <b className="num text-[19px] font-bold whitespace-nowrap">{val}</b>
        <button onClick={plus} disabled={d2} aria-label={`${titre} plus`} className="grid size-9 place-items-center rounded-full bg-card shadow-sm active:scale-90 disabled:opacity-30"><PlusIcon className="size-4" /></button>
      </div>
    </div>
  );
}

function Outil({ onClick, icone, label }: { onClick: () => void; icone: React.ReactNode; label: string }) {
  return (
    <button onClick={onClick} className="flex flex-col items-center gap-1 border-r border-border/70 py-2.5 text-[12px] font-medium last:border-r-0 active:bg-muted">
      <span className="text-muted-foreground">{icone}</span>
      {label}
    </button>
  );
}

/* Carte d'un bloc cardio dans le composeur : poignée, résumé, réglages au toucher. */
function CarteBloc({ b, glisse, onSaisir, onOuvrir }: { b: BlocCardio; glisse: boolean; onSaisir: (ev: React.PointerEvent) => void; onOuvrir: () => void }) {
  const I = ICONE_FORMAT[b.f];
  return (
    <div data-carte={"bloc-" + b.id} className={cn("overflow-hidden rounded-[20px] border bg-plate-soft transition-shadow", glisse ? "z-10 border-plate shadow-[0_14px_34px_-14px_rgba(0,0,0,.45)]" : "border-plate/40")}>
      <div className="flex items-center">
        <button onPointerDown={onSaisir} aria-label={tr("Glisser pour déplacer")} className="grid h-16 w-8 shrink-0 cursor-grab touch-none place-items-center text-plate-ink/70 active:cursor-grabbing">
          <DotsSixVerticalIcon className="size-5" />
        </button>
        <button onClick={onOuvrir} className="flex min-w-0 flex-1 items-center gap-3 py-3 pr-3 text-left" aria-label={tr("Bloc cardio : {nom}, réglages", { nom: FORMATS[b.f].nom })}>
          <span className="grid size-14 shrink-0 place-items-center rounded-[14px] bg-plate text-plate-foreground"><I className="size-7" weight="fill" /></span>
          <span className="flex min-w-0 flex-1 flex-col gap-0.5">
            <span className="flex items-center gap-1.5 text-[11px] font-semibold tracking-[0.1em] text-plate-ink uppercase"><HeartbeatIcon className="size-3.5" weight="fill" />{tr("Bloc cardio")}</span>
            <span className="truncate text-[16px] font-semibold tracking-[-0.01em]">{FORMATS[b.f].nom}</span>
            <span className="truncate text-[12.5px] text-muted-foreground">{tr("{nom} · {a} min", { nom: MACHINES[b.m].nom, a: minutesBloc(b) })}</span>
          </span>
          <CaretRightIcon className="size-5 shrink-0 text-muted-foreground" />
        </button>
      </div>
    </div>
  );
}

"use client";

/* État global de Repère.
   - Format IDENTIQUE à l'ancienne app : même clé localStorage, même ligne
     dans la table Supabase `etats`. Les données existantes s'ouvrent telles
     quelles, et l'ancienne version relirait celles-ci.
   - Toute modification passe par `muter`, qui produit un nouvel état (immer),
     l'enregistre localement et le pousse vers Supabase 1,5 s plus tard. */

import { changerLangue, choixExplicite, langue, tr } from "@/lib/i18n";
import { create } from "zustand";
import { produce } from "immer";
import type { User } from "@supabase/supabase-js";
import { EX } from "@/lib/data/exercices";
import { sb, SB_KEY, SB_URL } from "@/lib/supabase";
import type { Etat, Reponses, SeanceLibre } from "@/lib/logic/types";
import { decoderCardio, encoderCardio } from "@/lib/logic/cardio";
import { decoderBlocs, encoderBlocs } from "@/lib/logic/combinee";
import { jourDe, MAX_HIST, reconstruire, redater } from "@/lib/logic/historique";
import type { Prevu } from "@/lib/logic/agenda";
import { ROUTINES_SOIN } from "@/lib/data/soin";
import { rattacherJournaux } from "@/lib/logic/actions";
import { fusionner, recuperer } from "@/lib/logic/fusion";
import { sourceNotee } from "@/lib/source";
import { enDemo, marquerDemo } from "@/lib/demo";

export const SKEY = "palier.state.v1";
/* date (ts) de la dernière sauvegarde du compte que cet appareil a vue : si le compte a été
   modifié depuis par un autre appareil, on fusionne au lieu d'écraser (lib/logic/fusion.ts) */
const BKEY = "palier.base.v1";
const lireBase = () => { try { return +(localStorage.getItem(BKEY) || 0); } catch { return 0; } };
const noterBase = (ts: number) => { try { localStorage.setItem(BKEY, String(ts)); } catch {} };
export const PKEY = "palier.pseudo.v1";

const vide = (): Etat => ({ A: {}, LOG: {}, SWAP: {}, SWAPP: {}, PLAN: null, SEANCES: [], wk: 0, day: 0, FINI: false });

/* ---------- nettoyage ---------- */
export const sansBalise = (t: unknown) => String(t ?? "").replace(/[<>]/g, "");
export function nettoieArbre<T>(o: T): T {
  if (typeof o === "string") return sansBalise(o) as T;
  if (Array.isArray(o)) return o.map(nettoieArbre) as T;
  if (o && typeof o === "object") {
    const r: Record<string, unknown> = {};
    for (const k in o) r[k] = nettoieArbre((o as Record<string, unknown>)[k]);
    return r as T;
  }
  return o;
}
export const borne = (v: unknown, min: number, max: number, def: number) => {
  const n = Math.round(+(v as number));
  return Number.isFinite(n) ? Math.min(max, Math.max(min, n)) : def;
};

/* Un état d'une version plus ancienne peut contenir des champs qui ont changé de forme. */
export function normaliser(A: Reponses): Reponses {
  const tab = (v: unknown) => (Array.isArray(v) ? v : typeof v === "number" ? [v] : []);
  const obj = (v: unknown) => (v && typeof v === "object" && !Array.isArray(v) ? v : {});
  if (A.sport !== undefined && !Array.isArray(A.sport)) A.sport = tab(A.sport);
  if (A.sportFreq !== undefined && (typeof A.sportFreq !== "object" || Array.isArray(A.sportFreq))) {
    const n = typeof A.sportFreq === "number" ? (A.sportFreq as number) : 0;
    const prem = (A.sport || []).filter((i) => i > 0)[0];
    A.sportFreq = prem !== undefined ? { [prem]: n } : {};
  }
  (["blessure", "prio", "exclus", "acc", "epingles"] as const).forEach((k) => { if (A[k] !== undefined) (A as Record<string, unknown>)[k] = tab(A[k]); });
  (["prefs", "charges", "profil", "sportFreq"] as const).forEach((k) => { if (A[k] !== undefined) (A as Record<string, unknown>)[k] = obj(A[k]); });
  Object.keys(A.prefs || {}).forEach((g) => { if (!Array.isArray(A.prefs![g])) A.prefs![g] = []; });
  return A;
}

type Stocke = Partial<Etat> & { ts?: number };
function lireLocal(): Stocke | null {
  try { return JSON.parse(localStorage.getItem(SKEY) || "null"); } catch { return null; }
}
/* Un exercice retiré de la bibliothèque disparaît de Mes séances. Une routine de soin
   qui en contenait un reprend la composition actuelle de sa zone. */
function sansExercicesDisparus(L: SeanceLibre[]) {
  return L.map((s) => {
    if (!Array.isArray(s?.ex) || s.ex.every((x) => EX[x?.id])) return s;
    const r = s.soin && ROUTINES_SOIN.find((r) => r.z === s.soin);
    if (r) return { ...s, ex: r.ex.map((x) => ({ ...x })) };
    /* les blocs cardio sont placés après le n-ième exercice : on recompte */
    const gardes = s.ex.map((x) => !!EX[x?.id]);
    const blocs = s.blocs?.map((b) => ({ ...b, apres: gardes.slice(0, b.apres).filter(Boolean).length }));
    return { ...s, ex: s.ex.filter((x) => EX[x?.id]), ...(blocs ? { blocs } : {}) };
  });
}

export function versEtat(s: Stocke | null): Etat {
  const e = vide();
  if (!s) return e;
  e.A = normaliser({ ...(s.A || {}) });
  e.LOG = { ...(s.LOG || {}) };
  e.SWAP = { ...(s.SWAP || {}) };
  e.SWAPP = { ...(s.SWAPP || {}) };
  e.PLAN = nettoieArbre(s.PLAN) || null;
  e.SEANCES = sansExercicesDisparus(nettoieArbre(s.SEANCES) || []);
  e.wk = s.wk || 0;
  e.day = s.day || 0;
  e.FINI = !!s.FINI;
  e.SEANCES_CARDIO = Array.isArray(s.SEANCES_CARDIO) ? nettoieArbre(s.SEANCES_CARDIO) : [];
  e.CARDIO = Array.isArray(s.CARDIO) ? nettoieArbre(s.CARDIO).slice(-300) : [];
  /* Historique : absent d'un état plus ancien, on le reconstruit depuis le journal. */
  e.HIST = Array.isArray(s.HIST) ? nettoieArbre(s.HIST).slice(-MAX_HIST) : reconstruire(e);
  e.COURSE = s.COURSE && typeof s.COURSE === "object" ? nettoieArbre(s.COURSE) : null;
  e.SORTIES = Array.isArray(s.SORTIES) ? nettoieArbre(s.SORTIES).slice(-500) : [];
  /* « Mon agenda » : séances programmées ; les jours passés depuis plus de 60 jours sont oubliés */
  e.AGENDA = Array.isArray(s.AGENDA) ? (nettoieArbre(s.AGENDA) as Prevu[]).filter((p) => p && typeof p.d === "string" && p.quoi && (p.hebdo || p.d >= jourDe(Date.now() - 60 * 864e5))).slice(-200) : [];
  e.ACTIVITES = Array.isArray(s.ACTIVITES) ? (nettoieArbre(s.ACTIVITES) as NonNullable<Etat["ACTIVITES"]>).filter((a) => a && typeof a.d === "string" && typeof a.sp === "string" && Array.isArray(a.m) && a.d >= jourDe(Date.now() - 60 * 864e5)).slice(-200) : [];
  e.RETIRES = Array.isArray(s.RETIRES) ? (s.RETIRES as unknown[]).filter((x): x is string => typeof x === "string").slice(-300) : [];
  /* Oxa Plan v3 : programme en blocs (absent en v2) */
  if (s.PROG && typeof s.PROG === "object" && s.PROG.v === 3 && Array.isArray(s.PROG.blocs)) e.PROG = nettoieArbre(s.PROG);
  /* séries restées à la position d'un autre exercice (séance modifiée avant la correction) */
  rattacherJournaux(e);
  /* séance complétée après minuit, notée comme une séance du lendemain : remise sur son jour */
  e.HIST = redater(e);
  return e;
}
const instantane = (e: Etat) => ({ ...e, ts: Date.now() });

/* ---------- store ---------- */
type Store = {
  pret: boolean;
  etat: Etat;
  user: User | null;
  pseudo: string;
  sync: boolean | null; // vert : synchronisé · gris : hors ligne · null : inconnu
  session: "inconnue" | "ouverte" | "aucune";
  muter: (fn: (e: Etat) => void) => void;
  /** Démonstration : l'état d'avant, rendu tel quel à la sortie (null hors démo). */
  avantDemo: Etat | null;
  entrerDemo: () => void;
  sortirDemo: () => void;
  demarrer: () => Promise<void>;
  apresConnexion: (forcerDistant?: boolean, ajouterLocal?: boolean) => Promise<string | null>;
  creerCompte: (pseudo: string, mail?: string) => Promise<{ ok: boolean; message?: string }>;
  pousser: () => Promise<void>;
  tirer: () => Promise<void>;
  setUser: (u: User | null) => void;
  /** false si le serveur n'a pas confirmé la suppression : rien n'est alors effacé ici. */
  toutEffacer: () => Promise<boolean>;
  changerDeCompte: (garderLocal?: boolean) => Promise<void>;
  partager: (i: number) => Promise<{ code?: string; erreur?: string; avertissement?: string }>;
  partagerCardio: (i: number) => Promise<{ code?: string; erreur?: string }>;
  importer: (code: string) => Promise<{ nom?: string; absents?: number; erreur?: string; cardio?: boolean }>;
};

let minuteurPush: ReturnType<typeof setTimeout> | null = null;

/* Publie une séance sous un code de cinq caractères (quatre essais en cas de collision). */
async function publier(nom: string, ex: unknown[]): Promise<{ code?: string; erreur?: string }> {
  const c = await sb(), u = useRepere.getState().user;
  if (!c || !u) return { erreur: tr("Le partage demande un compte.") };
  const ALPHA = "ABCDEFGHJKLMNPQRSTUVWXYZ23456789";
  let err: string | undefined;
  for (let essai = 0; essai < 4; essai++) {
    const x = Array.from(crypto.getRandomValues(new Uint32Array(5)), (n) => ALPHA[n % ALPHA.length]).join("");
    const { error } = await c.from("seances_partagees").insert({ code: x, nom: nom.slice(0, 60), auteur: u.id, ex });
    if (!error) return { code: x };
    err = error.message;
  }
  return { erreur: tr("Partage impossible : ") + (err || tr("réessaie")) };
}

export const useRepere = create<Store>((set, get) => ({
  pret: false,
  etat: vide(),
  user: null,
  pseudo: "",
  sync: null,
  session: "inconnue",

  avantDemo: null,
  entrerDemo() {
    if (get().avantDemo) return;
    if (minuteurPush) { clearTimeout(minuteurPush); minuteurPush = null; void get().pousser(); }
    marquerDemo(true);
    set({ avantDemo: get().etat });
  },
  sortirDemo() {
    const avant = get().avantDemo;
    if (!avant) return;
    marquerDemo(false);
    set({ etat: avant, avantDemo: null });
  },

  muter(fn) {
    const etat = produce(get().etat, fn);
    set({ etat });
    /* démonstration : rien n'est gardé ni envoyé */
    if (enDemo()) return;
    try { localStorage.setItem(SKEY, JSON.stringify(instantane(etat))); } catch {}
    if (get().user) {
      if (minuteurPush) clearTimeout(minuteurPush);
      minuteurPush = setTimeout(() => get().pousser(), 1500);
    }
  },

  async pousser() {
    const c = await sb(), u = get().user;
    if (!c || !u || enDemo()) return;
    try {
      /* un autre appareil a écrit depuis notre dernière lecture : on fusionne avant d'envoyer */
      const { data } = await c.from("etats").select("etat").eq("user_id", u.id).maybeSingle();
      const distant = data?.etat as Stocke | undefined;
      let envoi = instantane(get().etat);
      if (distant && (distant.ts || 0) > lireBase()) {
        const etat = versEtat(fusionner(distant, envoi));
        set({ etat });
        envoi = instantane(etat);
        try { localStorage.setItem(SKEY, JSON.stringify(envoi)); } catch {}
      }
      /* l'étiquette du lien d'arrivée (?src=…), si l'appareil en a une */
      const src = sourceNotee();
      const { error } = await c.from("etats").upsert({ user_id: u.id, pseudo: get().pseudo, etat: envoi, maj: new Date().toISOString(), ...(src ? { source: src } : {}) });
      if (!error) noterBase(envoi.ts);
      set({ sync: !error });
    } catch {
      set({ sync: false });
    }
  },

  /* Retour sur l'app (ou retour du réseau) : on reprend ce qu'un autre appareil a fait entre-temps. */
  async tirer() {
    const c = await sb(), u = get().user;
    if (!c || !u || enDemo()) return;
    try {
      const { data } = await c.from("etats").select("etat").eq("user_id", u.id).maybeSingle();
      const distant = data?.etat as Stocke | undefined;
      if (!distant || (distant.ts || 0) <= lireBase()) return;
      const local = instantane(get().etat), etat = versEtat(fusionner(distant, local));
      set({ etat, sync: true });
      try { localStorage.setItem(SKEY, JSON.stringify(instantane(etat))); } catch {}
      noterBase(distant.ts || 0);
      /* il y avait ici des choses que le compte n'avait pas : on les lui envoie */
      await get().pousser();
    } catch {}
  },

  setUser(u) { set({ user: u, session: u ? "ouverte" : "aucune" }); },

  /* L'écran s'affiche tout de suite avec l'état local ; la session Supabase
     (client chargé en différé) arrive ensuite et peut le remplacer s'il est
     plus récent sur le serveur. */
  async demarrer() {
    let pseudo = "";
    try { pseudo = sansBalise(localStorage.getItem(PKEY)) || ""; } catch {}
    set({ etat: versEtat(lireLocal()), pret: true, pseudo });
    /* retour sur l'app, ou retour du réseau : on reprend ce qu'un autre appareil a fait */
    if (typeof document !== "undefined") {
      document.addEventListener("visibilitychange", () => { if (document.visibilityState === "visible") void get().tirer(); });
      window.addEventListener("online", () => void get().tirer());
    }
    const c = await sb();
    if (!c) { set({ sync: false, session: "aucune" }); return; }
    try {
      const { data } = await c.auth.getSession();
      if (data?.session) {
        set({ user: data.session.user, pseudo: pseudo || "toi", session: "ouverte" });
        await get().apresConnexion();
        return;
      }
    } catch {}
    set({ session: "aucune" });
  },

  /* forcerDistant : à la récupération sur un nouvel appareil, le compte a raison. */
  /* ajouterLocal (récupération) : ce qui a été fait sur cet appareil s'ajoute au compte ; sinon le compte remplace */
  async apresConnexion(forcerDistant, ajouterLocal = true) {
    const c = await sb(), u = get().user;
    let distant: Stocke | null = null, info: string | null = null;
    if (c && u) {
      try {
        const { data } = await c.from("etats").select("etat,pseudo").eq("user_id", u.id).maybeSingle();
        if (data) { distant = data.etat; if (data.pseudo) set({ pseudo: sansBalise(data.pseudo) }); }
      } catch {}
    }
    const local = lireLocal();
    /* même compte des deux côtés : on fusionne (rien de fait ne se perd) ; récupération sur un
       nouvel appareil : le compte a raison */
    /* récupération sur un appareil : le compte garde ses réglages, mais ce qui a été fait ici s'y ajoute */
    const choisi = distant && local ? (forcerDistant ? (ajouterLocal ? recuperer(distant, local) : distant) : fusionner(distant, local)) : distant || local;
    const ajoutees = forcerDistant && distant ? (choisi?.HIST?.length || 0) - (distant.HIST?.length || 0) : 0;
    if (distant) noterBase(distant.ts || 0);
    set({ etat: versEtat(choisi), pret: true, sync: true });
    /* Compte retrouvé sur un appareil où la langue n'a jamais été choisie : on reprend celle du compte. */
    const l = get().etat.A.langue;
    if ((l === "fr" || l === "en") && l !== langue() && !choixExplicite()) changerLangue(l);
    if (forcerDistant && !distant)
      info = tr("Compte ouvert, mais il ne contenait aucune sauvegarde. Ce qui était sur cet appareil a été conservé et lui est maintenant rattaché.");
    else if (ajoutees > 0)
      info = ajoutees === 1 ? tr("Compte ouvert. La séance faite sur ce téléphone a été ajoutée à ton compte.") : tr("Compte ouvert. Les {n} séances faites sur ce téléphone ont été ajoutées à ton compte.", { n: ajoutees });
    try { if (get().pseudo) localStorage.setItem(PKEY, get().pseudo); } catch {}
    /* toujours réécrit : sinon, quand le compte remplace l'appareil, l'ancien contenu revenait au lancement suivant */
    try { localStorage.setItem(SKEY, JSON.stringify(instantane(get().etat))); } catch {}
    if (choisi !== distant) await get().pousser();
    return info;
  },

  async creerCompte(pseudo, mail) {
    const c = await sb();
    const p = sansBalise(pseudo.trim());
    set({ pseudo: p });
    try { localStorage.setItem(PKEY, p); } catch {}
    if (!c) { set({ etat: versEtat(lireLocal()), pret: true }); return { ok: true, message: tr("Mode local : tes données restent sur ce téléphone.") }; }
    const { data, error } = await c.auth.signInAnonymously();
    /* le serveur refuse (connexion anonyme désactivée, quota…) : on continue sur ce téléphone */
    if (error || !data.user) {
      set({ etat: versEtat(lireLocal()), pret: true });
      return { ok: true, message: tr("Le serveur n'accepte pas de compte pour l'instant : tu continues sur ce téléphone, tes données y restent. Tu pourras créer ton compte plus tard depuis Profil.") + (mail ? " " + tr("Ton adresse n'a pas pu être enregistrée.") : "") };
    }
    set({ user: data.user, session: "ouverte" });
    let message: string | undefined;
    if (mail) {
      const r = await c.auth.updateUser({ email: mail });
      if (r.error) message = tr("Ton compte est créé, mais l'adresse n'a pas pu y être rattachée. Tu peux réessayer depuis l'onglet Compte.");
      else set({ user: r.data.user ? { ...r.data.user, new_email: r.data.user.new_email || mail } : get().user });
    }
    await get().apresConnexion();
    return { ok: true, message };
  },

  /* Tout effacer : ici comme sur le serveur, compte compris. */
  async toutEffacer() {
    const c = await sb(), u = get().user;
    if (c && u) {
      /* Le compte n'est déclaré effacé que si le serveur l'a confirmé : sinon l'utilisateur
         croirait ses données supprimées alors qu'elles restent (droit à l'effacement). */
      try {
        await (await import("@/lib/rappels")).couperRappels().catch(() => {});
        const { data } = await c.auth.getSession();
        if (!data.session) return false;
        const r = await fetch(SB_URL.replace(/\/$/, "") + "/functions/v1/oublier", {
          method: "POST",
          headers: { "Content-Type": "application/json", Authorization: "Bearer " + data.session.access_token, apikey: SB_KEY },
          body: "{}",
        });
        if (!r.ok) return false;
      } catch { return false; }
      try { await c.auth.signOut(); } catch {}
    }
    try {
      [SKEY, PKEY, BKEY, "repere.cycle.v1", "repere.appareil", "repere.mesure.file", "repere.programme.acces", "repere.programme"].forEach((k) => localStorage.removeItem(k));
    } catch {}
    try { await caches.delete("repere-photos"); } catch {}
    // Rechargement complet voulu : repartir d'un état vierge.
    // eslint-disable-next-line @next/next/no-location-assign-relative-destination
    location.href = "/";
    return true;
  },

  /* Changer de compte : dernière synchronisation, déconnexion, puis le
     téléphone est vidé. Les données restent sur le serveur, rattachées au
     compte qu'on quitte ; elles reviennent en s'y reconnectant. */
  /* garderLocal : l'appareil n'a pas de compte à adresse, on garde ce qu'il contient pour pouvoir
     l'ajouter au compte retrouvé (Bienvenue › code) au lieu de l'effacer */
  async changerDeCompte(garderLocal = false) {
    if (minuteurPush) { clearTimeout(minuteurPush); minuteurPush = null; }
    const c = await sb();
    if (get().user) {
      await get().pousser();
      /* les rappels de ce compte ne doivent plus arriver sur ce téléphone */
      try { await (await import("@/lib/rappels")).couperRappels(); } catch {}
      try { await c?.auth.signOut(); } catch {}
    }
    if (garderLocal) {
      try { localStorage.setItem(SKEY, JSON.stringify(instantane(get().etat))); localStorage.removeItem(PKEY); localStorage.removeItem(BKEY); } catch {}
      set({ user: null, pseudo: "", sync: null, session: "aucune" });
      return;
    }
    try { localStorage.removeItem(SKEY); localStorage.removeItem(PKEY); localStorage.removeItem(BKEY); localStorage.removeItem("repere.cycle.v1"); } catch {}
    set({ etat: vide(), user: null, pseudo: "", sync: null, session: "aucune" });
  },

  /* ---------- partage d'une séance ---------- */
  async partager(i) {
    const s = get().etat.SEANCES[i];
    if (!s) return { erreur: tr("Séance introuvable.") };
    if (s.code) return { code: s.code };
    /* Séance combinée : les blocs cardio voyagent aussi, s'il reste de la place (12 éléments au plus). */
    const blocs = encoderBlocs(s.blocs);
    const place = s.ex.length + blocs.length <= 12;
    const r = await publier(s.nom, [...s.ex.map((e) => ({ id: e.id, s: e.s, r: e.r, p: e.p })), ...(place ? blocs : [])]); // jamais les charges
    if (r.code) get().muter((e) => { e.SEANCES[i].code = r.code!; });
    return blocs.length && !place && r.code ? { ...r, avertissement: tr("Séance trop longue : les blocs cardio n'ont pas pu être joints au partage.") } : r;
  },

  /* Une séance cardio voyage dans le même format (voir encoderCardio). */
  async partagerCardio(i) {
    const s = get().etat.SEANCES_CARDIO?.[i];
    if (!s) return { erreur: tr("Séance introuvable.") };
    if (s.code) return { code: s.code };
    const r = await publier(s.nom, encoderCardio(s));
    if (r.code) get().muter((e) => { e.SEANCES_CARDIO![i].code = r.code!; });
    return r;
  },

  async importer(codeBrut) {
    const code = (codeBrut || "").trim().toUpperCase().replace(/[^A-Z0-9]/g, "");
    if (code.length < 4) return { erreur: tr("Le code fait cinq caractères.") };
    const c = await sb();
    if (!c) return { erreur: tr("L'import demande une connexion.") };
    try {
      const { data, error } = await c.rpc("lire_seance", { p_code: code }).maybeSingle<{ nom: string; ex: unknown }>();
      if (error) throw error;
      if (!data) return { erreur: tr("Aucune séance ne correspond au code ") + code + "." };
      const cardio = decoderCardio(sansBalise(data.nom).slice(0, 60) || tr("Cardio"), data.ex);
      if (cardio) {
        get().muter((e) => { (e.SEANCES_CARDIO ??= []).push({ ...cardio, nom: cardio.nom + tr(" (reçue)") }); });
        return { nom: cardio.nom, cardio: true };
      }
      const ex = (Array.isArray(data.ex) ? data.ex : [])
        .filter((e: { id?: string }) => e && e.id && EX[e.id]).slice(0, 12)
        .map((e: { id: string; s: unknown; r: unknown; p: unknown }) => ({
          id: e.id, s: borne(e.s, 1, 10, 3), r: borne(e.r, 1, 600, 10), p: sansBalise(e.p).slice(0, 12) || tr("90 s"),
        }));
      if (!ex.length) return { erreur: tr("Cette séance ne contient aucun exercice reconnu.") };
      const nom = sansBalise(data.nom).slice(0, 60) || tr("Séance");
      const blocs = decoderBlocs(data.ex).map((b) => ({ ...b, apres: Math.min(b.apres, ex.length) }));
      get().muter((e) => { e.SEANCES.push({ nom: nom + tr(" (reçue)"), ex, ...(blocs.length ? { blocs } : {}) } as SeanceLibre); });
      return { nom, absents: 0 };
    } catch (e) {
      return { erreur: tr("Import impossible : ") + (e as Error).message };
    }
  },
}));

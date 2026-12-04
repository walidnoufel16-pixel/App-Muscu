/* Oxa Plan v3 — textes par l'IA (docs/oxa-plan-v3/plan.md §7, lot 6).
   Le moteur n'attend jamais l'IA : les textes modèles (libelles.ts) s'affichent tout de suite ; ceux de l'IA
   les remplacent quand ils arrivent et qu'ils correspondent encore au bloc (même signature de résumé).
   En cas d'échec, les modèles restent.
   L'IA ne reçoit qu'un résumé structurel du bloc : objectif, découpage, durée, type, priorités, contraintes.
   Jamais d'âge, de poids, de sexe ni de charge (test : plan3-textes.test.ts). */
import type { Niveau, TypeBloc } from "./constantes";
import { butBloc, nomBloc, texteRaison } from "./libelles";
import type { Bloc, Prog, Raison, TypeSeance } from "./types";

export type ResumeBloc = {
  langue: "fr" | "en";
  /** 0 prendre du muscle, 1 force, 2 s'affiner, 3 forme. */
  objectif: number;
  niveau: Niveau;
  type: TypeBloc;
  raison: Raison;
  /** Type du bloc précédent (pour « pourquoi ce bloc »). */
  avant?: TypeBloc;
  semaines: number;
  /** Séances par semaine. */
  jours: number;
  /** Minutes par séance. */
  duree: number;
  /** Type de chaque séance de la semaine, dans l'ordre. */
  decoupage: TypeSeance[];
  /** Groupes prioritaires et exclus (noms de PAT2GRP). */
  prio: string[];
  exclus: string[];
  /** Zones à ménager (index de BLESN). */
  blessures: number[];
  /** Échelle de matériel : 0 salle complète … 3 poids du corps. */
  materiel: number;
};

export type ChoixExplique = { titre: string; texte: string };
export type TextesBloc = {
  /** Signature du résumé envoyé : les textes ne valent que pour ce résumé. */
  sig: string;
  titre: string;
  intro: string;
  choix: ChoixExplique[];
  pourquoi: string;
};

/** Le résumé envoyé à l'IA. Liste blanche : rien d'autre du profil ni de l'historique n'en sort. */
export function resumeBloc(P: Prog, bloc: Bloc, langue: "fr" | "en", avant?: Bloc): ResumeBloc {
  const p = P.profil;
  const prec = avant ?? P.blocs.find((b) => b.n === bloc.n - 1);
  const r: ResumeBloc = {
    langue,
    objectif: p.objectif,
    niveau: p.niveau,
    type: bloc.type,
    raison: bloc.raison,
    semaines: bloc.semaines,
    jours: bloc.seances.length,
    duree: P.duree,
    decoupage: bloc.seances.map((s) => s.type),
    prio: [...p.prio].sort(),
    exclus: [...p.exclus].sort(),
    blessures: [...p.blessures].sort((a, b) => a - b),
    materiel: p.materiel,
  };
  if (prec && prec.n !== bloc.n) r.avant = prec.type;
  return r;
}

/** Signature courte et stable d'un résumé (FNV-1a sur le JSON aux clés triées). */
export function signatureResume(r: ResumeBloc): string {
  const s = JSON.stringify(r, Object.keys(r).sort());
  let h = 0x811c9dc5;
  for (let i = 0; i < s.length; i++) { h ^= s.charCodeAt(i); h = Math.imul(h, 0x01000193) >>> 0; }
  return h.toString(36);
}

/** Textes écrits en dur (FR/EN via tr), affichés tout de suite et gardés si l'IA échoue. */
export const textesModeles = (bloc: Bloc): Omit<TextesBloc, "sig"> => ({
  titre: nomBloc(bloc.type),
  intro: butBloc(bloc.type),
  choix: [],
  pourquoi: texteRaison(bloc.raison),
});

export type TextesAffiches = Omit<TextesBloc, "sig"> & { ia: boolean };

/** Ce qu'affiche l'écran pour un bloc : les textes de l'IA s'ils valent pour ce résumé, sinon les modèles. */
export function textesAffiches(P: Prog, bloc: Bloc, sig: string): TextesAffiches {
  const t = P.textes?.[String(bloc.n)];
  if (t && t.sig === sig) return { titre: t.titre, intro: t.intro, choix: t.choix, pourquoi: t.pourquoi, ia: true };
  return { ...textesModeles(bloc), ia: false };
}

/** Le programme avec les textes d'un bloc (rangés par numéro de bloc). */
export const avecTextes = (P: Prog, n: number, t: TextesBloc): Prog => ({ ...P, textes: { ...P.textes, [String(n)]: t } });

/* ---------- réponse du serveur ---------- */

const texte = (x: unknown, max: number) => (typeof x === "string" ? x.replace(/[<>]/g, "").replace(/\s+/g, " ").trim().slice(0, max) : "");

/** Textes reçus, vérifiés (forme, longueurs, trois choix) ; null si inutilisables. */
export function lireTextes(x: unknown, sig: string): TextesBloc | null {
  const o = x as Record<string, unknown> | null;
  if (!o || typeof o !== "object") return null;
  const titre = texte(o.titre, 60), intro = texte(o.intro, 400), pourquoi = texte(o.pourquoi, 300);
  const choix = (Array.isArray(o.choix) ? o.choix : [])
    .map((c) => ({ titre: texte((c as ChoixExplique)?.titre, 60), texte: texte((c as ChoixExplique)?.texte, 240) }))
    .filter((c) => c.titre && c.texte);
  if (!titre || !intro || !pourquoi || choix.length !== 3) return null;
  return { sig, titre, intro, choix, pourquoi };
}

/** Appelle le serveur une seule fois, sans jamais lever ni dépasser `delai` : null en cas d'échec
    (réseau, refus, délai, réponse inutilisable). L'écran garde alors les modèles. */
export async function demanderTextes(
  r: ResumeBloc,
  appel: (corps: { mode: "textes"; resume: ResumeBloc }, signal: AbortSignal) => Promise<Response>,
  delai = 30000,
): Promise<TextesBloc | null> {
  const ac = new AbortController();
  let minuteur: ReturnType<typeof setTimeout> | undefined;
  const expire = new Promise<null>((ok) => { minuteur = setTimeout(() => { ac.abort(); ok(null); }, delai); });
  const essai = (async () => {
    try {
      const rep = await appel({ mode: "textes", resume: r }, ac.signal);
      if (!rep.ok) return null;
      const j = await rep.json();
      return lireTextes(j?.textes, signatureResume(r));
    } catch { return null; }
  })();
  try { return await Promise.race([essai, expire]); } finally { clearTimeout(minuteur); }
}

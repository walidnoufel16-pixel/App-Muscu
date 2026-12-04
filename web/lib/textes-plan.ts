"use client";

/* Oxa Plan v3, lot 6 : textes d'un bloc par l'IA (fonction Edge `generer`, mode « textes »). L'écran affiche
   les modèles tout de suite ; ce crochet range les textes de l'IA dans Etat.PROG quand ils arrivent. Un échec
   ne bloque rien et n'est pas retenté avant le prochain lancement de l'app. */
import { useEffect, useMemo } from "react";
import { langue } from "@/lib/i18n";
import { sb, SB_KEY, SB_URL } from "@/lib/supabase";
import { useRepere } from "@/lib/store";
import { avecTextes, demanderTextes, resumeBloc, signatureResume, textesAffiches, type ResumeBloc, type TextesAffiches } from "@/lib/logic/plan3/textes";
import type { Bloc, Prog } from "@/lib/logic/plan3/types";

const enCours = new Set<string>();

async function appelServeur(corps: { mode: "textes"; resume: ResumeBloc }, signal: AbortSignal): Promise<Response> {
  const c = await sb();
  const { data } = c ? await c.auth.getSession() : { data: { session: null } };
  if (!data.session) return new Response(null, { status: 401 });
  return fetch(SB_URL.replace(/\/$/, "") + "/functions/v1/generer", {
    method: "POST", signal,
    headers: { "Content-Type": "application/json", Authorization: "Bearer " + data.session.access_token, apikey: SB_KEY },
    body: JSON.stringify(corps),
  });
}

/** Textes à afficher pour un bloc (en cours, ou aperçu du suivant au bilan, `avant` = bloc qui finit).
    `attente` retarde la demande (aperçu qui change pendant qu'on règle ses jours). */
export function useTextesBloc(P: Prog, bloc: Bloc | undefined, o: { avant?: Bloc; attente?: number } = {}): TextesAffiches | null {
  const muter = useRepere((s) => s.muter);
  const r = useMemo(() => (bloc ? resumeBloc(P, bloc, langue(), o.avant) : null), [P, bloc, o.avant]);
  const sig = r ? signatureResume(r) : "";
  const vue = bloc ? textesAffiches(P, bloc, sig) : null;
  const manque = !!bloc && !!vue && !vue.ia, n = bloc?.n ?? 0, cle = `${n}|${sig}`;
  useEffect(() => {
    if (!manque || !r || enCours.has(cle)) return;
    let annule = false;
    const t = setTimeout(async () => {
      if (annule) return;
      enCours.add(cle);   // gardé même après un échec : pas de nouvel essai payant dans la session
      const x = await demanderTextes(r, appelServeur);
      if (x) muter((E) => { if (E.PROG) E.PROG = avecTextes(E.PROG, n, x); });
    }, o.attente ?? 0);
    return () => { annule = true; clearTimeout(t); };
    // r et muter suivent sig : la clé suffit
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [manque, cle]);
  return vue;
}

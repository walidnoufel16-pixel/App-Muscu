"use client";

import { useEffect } from "react";
import { useRouter } from "next/navigation";
import { useProgrammeActif } from "@/lib/fonctionnalites";
import { QuestionnaireV3 } from "@/components/repere/questionnaire-v3";

/* Le questionnaire Oxa Plan (v3) ; programme fermé pour ce compte : retour aux séances libres. */
export default function PageQuestionnaire() {
  const router = useRouter();
  const prog = useProgrammeActif();
  useEffect(() => { if (!prog) router.replace("/entrainement"); }, [prog, router]);
  return <QuestionnaireV3 />;
}

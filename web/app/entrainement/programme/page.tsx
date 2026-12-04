"use client";

/* Programme Oxa Plan : le programme par blocs (components/repere/programme-v3.tsx). */
import { useEffect } from "react";
import { useRouter } from "next/navigation";
import { useProgrammeActif } from "@/lib/fonctionnalites";
import { ProgrammeV3 } from "@/components/repere/programme-v3";

export default function PageProgramme() {
  const router = useRouter();
  /* programme fermé pour ce compte : retour aux séances libres */
  const prog = useProgrammeActif();
  useEffect(() => { if (!prog) router.replace("/entrainement"); }, [prog, router]);
  return <ProgrammeV3 />;
}

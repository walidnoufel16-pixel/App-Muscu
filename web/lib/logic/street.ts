/* Oxa Street : les séances d'un programme ajoutées à Mes séances (groupe Street workout), sans doublon,
   et le test d'entrée rangé dans le compte. Logique pure, reprise par l'appli mobile
   (mobile/lib/logique/street.dart). */
import type { ProgrammeStreet, TestStreet } from "@/lib/data/street";
import type { Etat } from "./types";

/** Ajoute les séances d'un niveau qui manquent. Change E ; renvoie le nombre ajouté et l'index de la séance A. */
export function ajouterProgramme(E: Pick<Etat, "SEANCES">, p: ProgrammeStreet): { ajoutees: number; i: number } {
  let ajoutees = 0;
  for (const s of p.seances) {
    const cle = `${p.niv}-${s.k}`;
    if (E.SEANCES.some((x) => x.street === cle)) continue;
    E.SEANCES.push({ nom: `${s.k} · ${s.nom}`, ex: s.ex.map((e) => ({ ...e })), street: cle });
    ajoutees++;
  }
  return { ajoutees, i: E.SEANCES.findIndex((x) => x.street === `${p.niv}-A`) };
}

/** Range un test d'entrée (les 12 derniers sont gardés). */
export function noterTest(E: Pick<Etat, "A">, t: TestStreet) {
  E.A.testsStreet = [...(E.A.testsStreet || []), t].slice(-12);
}

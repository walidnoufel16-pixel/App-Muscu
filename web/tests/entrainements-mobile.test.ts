/* La référence des tests Flutter de « Plus d'entraînements » (mobile/test/entrainements_site.json) : ce que
   la logique du site calcule pour Soin & mobilité et Oxa Street. Les tests Dart (mobile/test/soin_test.dart,
   street_test.dart) vérifient que l'appli calcule la même chose. Ce test échoue si la référence n'est plus à
   jour : la régénérer avec ECRIRE_REFERENCE=1 npx vitest run tests/entrainements-mobile.test.ts, puis reporter
   le changement de logique dans mobile/lib/logique/. */
import { describe, expect, it } from "vitest";
import fs from "node:fs";
import path from "node:path";
import { ROUTINES_SOIN } from "@/lib/data/soin";
import { etapesDe, FAMILLES_STREET, MATERIEL_STREET, niveauConseille, OUTILS_STREET, PROGRAMMES_STREET, testARefaire, type TestStreet } from "@/lib/data/street";
import { echauffementSoin, lancerRoutine, minutesRoutine, zonesASoigner } from "@/lib/logic/soin";
import { ajouterProgramme, noterTest } from "@/lib/logic/street";
import type { Etat, Reponses, SeanceLibre } from "@/lib/logic/types";

process.env.TZ = "UTC";
const FICHIER = path.join(__dirname, "../../mobile/test/entrainements_site.json");
const AUJ = "2026-11-20";
const T = Date.parse(`${AUJ}T12:00:00Z`);

function reference() {
  const A: Record<string, Reponses> = {
    aucune: {},
    epaules: { blessure: [0] },
    plusieurs: { blessure: [3, 1, 0] },
    douleur: { blessure: [2], forme: { d: AUJ, douleur: [0, 2] } } as Reponses,
    ancienne: { forme: { d: "2026-11-01", douleur: [1] } } as Reponses,
    horsBornes: { blessure: [7, -1, 1] },
  };
  /* routines lancées l'une après l'autre : la séance ajoutée, puis retrouvée */
  const E = { SEANCES: [{ nom: "Jambes", ex: [{ id: "sq", s: 3, r: 8, p: "2 min" }] }] as SeanceLibre[] };
  const lancees = (["dos", "epaules", "dos"] as const).map((z) => lancerRoutine(E, z));
  /* programmes : ajoutés à un compte vide, à un compte qui a déjà la séance B des Fondations, puis une 2e fois */
  const P = { SEANCES: [] as SeanceLibre[] };
  const Q = { SEANCES: [{ nom: "Pecs", ex: [] }, { nom: "B · ancienne", ex: [], street: "debutant-B" }] as SeanceLibre[] };
  const programmes = [
    ajouterProgramme(P, PROGRAMMES_STREET[1]), ajouterProgramme(P, PROGRAMMES_STREET[1]),
    ajouterProgramme(Q, PROGRAMMES_STREET[0]), ajouterProgramme(Q, PROGRAMMES_STREET[2]),
  ];
  const tests = { A: { testsStreet: [] } } as unknown as Pick<Etat, "A">;
  for (let k = 0; k < 13; k++) noterTest(tests, { d: `2026-01-${String(k + 1).padStart(2, "0")}`, tr: k, po: 2 * k, di: k, sq: 3 * k });
  const ids = [...new Set([...FAMILLES_STREET.flatMap((f) => f.ex), "cpoi", "sq", "zzz"])];
  const essais: Omit<TestStreet, "d">[] = [];
  for (const tr of [0, 4, 5, 11, 12, 14]) for (const di of [0, 7, 8, 14, 15, 20]) essais.push({ tr, po: 10, di, sq: 20 });
  const dates = ["2026-10-01", "2026-10-09", "2026-10-10", "2026-09-10", "2026-11-20"];
  return {
    auj: AUJ,
    minutes: Object.fromEntries(ROUTINES_SOIN.map((r) => [r.z, minutesRoutine(r)])),
    zones: Object.fromEntries(Object.entries(A).map(([k, a]) => [k, { A: a, z: zonesASoigner(a, T) }])),
    echauffement: Object.fromEntries(Object.entries(A).map(([k, a]) => [k, echauffementSoin(a, T)])),
    materielStreet: { depart: MATERIEL_STREET, outils: OUTILS_STREET },
    lancer: { i: lancees, seances: E.SEANCES },
    programmes: { resultats: programmes, P: P.SEANCES, Q: Q.SEANCES },
    tests: tests.A.testsStreet,
    etapes: Object.fromEntries(ids.map((o) => [o, etapesDe(o)])),
    niveaux: essais.map((t) => [t.tr, t.di, niveauConseille(t)]),
    aRefaire: [[null, testARefaire(undefined, AUJ)], ...dates.map((d) => [d, testARefaire({ d, tr: 1, po: 1, di: 1, sq: 1 }, AUJ)])],
  };
}

describe("référence des tests Flutter de « Plus d'entraînements »", () => {
  it("mobile/test/entrainements_site.json est à jour", () => {
    const ref = JSON.parse(JSON.stringify(reference()));
    if (process.env.ECRIRE_REFERENCE) fs.writeFileSync(FICHIER, JSON.stringify(ref) + "\n");
    expect(JSON.parse(fs.readFileSync(FICHIER, "utf8"))).toEqual(ref);
  });
});

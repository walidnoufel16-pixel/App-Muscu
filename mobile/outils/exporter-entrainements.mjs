/* Copie les données de « Plus d'entraînements » du site vers l'appli mobile (assets/entrainements.json),
   en ne gardant que ce que l'appli lit (le français, pas l'anglais) :
   - Soin & mobilité (web/lib/data/soin.ts) : les zones dans l'ordre, la routine de chaque zone, la zone de
     soin de chaque gêne du questionnaire, l'avertissement, et les exercices de chaque zone (champ soin de
     web/lib/data/exercices.ts, dans l'ordre du catalogue) ;
   - Oxa Street (web/lib/data/street.ts) : les familles d'exercices, de la plus facile à la plus dure, et les
     programmes par niveau avec leurs séances.
   À relancer après chaque changement de ces fichiers : node outils/exporter-entrainements.mjs
   (la CI vérifie que assets/entrainements.json est à jour). */
import { readFileSync, writeFileSync } from "node:fs";
import { dirname, join } from "node:path";
import { fileURLToPath } from "node:url";

const ici = dirname(fileURLToPath(import.meta.url));
const lire = (f) => readFileSync(join(ici, "../../web/lib", f), "utf8");

/* Le littéral qui suit `debut` (tableau ou objet), jusqu'à son crochet fermant : du JavaScript
   simple (pas de types à l'intérieur), évalué tel quel, avec `avant` (des déclarations) devant. */
function litteral(src, debut, avant = "") {
  const i = src.indexOf(debut);
  if (i < 0) throw new Error(`introuvable : ${debut}`);
  const d = src.indexOf("=", i + debut.length) + 1;
  const o = src.slice(d).search(/[[{]/) + d;
  let n = 0, chaine = null;
  for (let k = o; k < src.length; k++) {
    const c = src[k];
    if (chaine) {
      if (c === "\\") k++;
      else if (c === chaine) chaine = null;
      continue;
    }
    if (c === '"' || c === "'" || c === "`") chaine = c;
    else if (c === "/" && src[k + 1] === "*") k = src.indexOf("*/", k) + 1;
    else if (c === "/" && src[k + 1] === "/") k = src.indexOf("\n", k);
    else if (c === "[" || c === "{") n++;
    else if ((c === "]" || c === "}") && --n === 0) return new Function(`${avant}\nreturn (${src.slice(o, k + 1)});`)();
  }
  throw new Error(`illisible : ${debut}`);
}

const soin = lire("data/soin.ts"), street = lire("data/street.ts"), exercices = lire("data/exercices.ts");

/* le catalogue (même lecture que outils/exporter-exercices.mjs) */
const debut = exercices.indexOf("{", exercices.indexOf("export const EX:"));
const EX = JSON.parse(exercices.slice(debut, exercices.indexOf("\n};", debut) + 2));

const ZONES = litteral(soin, "export const ZONES_SOIN");
const ROUTINES = litteral(soin, "export const ROUTINES_SOIN");
const DE_BLESSURE = litteral(soin, "export const SOIN_DE_BLESSURE");
const DE_ZONE = litteral(soin, "export const SOIN_DE_ZONE");
const AVERTISSEMENT = soin.match(/export const AVERTISSEMENT_SOIN = "([^"]+)";/)?.[1];

/* Les séances des programmes s'écrivent avec deux raccourcis de street.ts : e(id, séries, répétitions,
   repos) et les échauffements poignets et omoplates. On les reprend ici, après avoir vérifié qu'ils n'ont
   pas changé sur le site. */
const RACCOURCIS = [
  'const e = (id: string, s: number, r: number, p = "90 s"): ExLibre => ({ id, s, r, p });',
  'const poignets = e("cpoi", 1, 10, "15 s"), omoplates = e("scappu", 2, 8, "45 s");',
];
for (const l of RACCOURCIS) if (!street.includes(l)) throw new Error(`street.ts a changé : ${l}`);
const avant = 'const e = (id, s, r, p = "90 s") => ({ id, s, r, p });\nconst poignets = e("cpoi", 1, 10, "15 s"), omoplates = e("scappu", 2, 8, "45 s");';
const FAMILLES = litteral(street, "export const FAMILLES_STREET");
const PROGRAMMES = litteral(street, "export const PROGRAMMES_STREET", avant);

if (ZONES.length < 5 || ROUTINES.length !== ZONES.length || !AVERTISSEMENT || FAMILLES.length < 5 || PROGRAMMES.length !== 3) {
  throw new Error("données de Soin & mobilité ou d'Oxa Street illisibles");
}
const inconnus = [...ROUTINES.flatMap((r) => r.ex.map((x) => x.id)), ...FAMILLES.flatMap((f) => f.ex), ...PROGRAMMES.flatMap((p) => p.seances.flatMap((s) => s.ex.map((x) => x.id)))]
  .filter((id) => !EX[id]);
if (inconnus.length) throw new Error(`exercices inconnus : ${inconnus.join(", ")}`);

const sortie = {
  soin: {
    zones: ZONES,
    routines: ROUTINES.map(({ z, nom, but, ex }) => ({ z, nom, but, ex })),
    exercices: Object.fromEntries(ZONES.map(([z]) => [z, Object.keys(EX).filter((o) => EX[o].soin === z)])),
    deBlessure: DE_BLESSURE,
    deZone: DE_ZONE,
    avertissement: AVERTISSEMENT,
  },
  street: {
    familles: FAMILLES.map(({ k, n, ex }) => ({ k, n, ex })),
    programmes: PROGRAMMES.map(({ niv, nom, but, pour, objectif, fourchette, seances }) => ({ niv, nom, but, pour, objectif, fourchette, seances })),
  },
};
writeFileSync(join(ici, "../assets/entrainements.json"), JSON.stringify(sortie) + "\n");
console.log(`${ROUTINES.length} routines de soin, ${FAMILLES.length} familles et ${PROGRAMMES.length} programmes street exportés`);

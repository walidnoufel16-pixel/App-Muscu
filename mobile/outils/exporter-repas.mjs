/* Copie les données de l'onglet Repas du site vers l'appli mobile (assets/repas.json), en ne gardant
   que ce que l'appli lit (le français, pas l'anglais) :
   - les aliments (web/lib/data/aliments.ts) : nom, rayon, valeurs pour 100 g, marques, unité, emoji ;
   - les rayons, dans l'ordre du magasin ;
   - les recettes (web/lib/data/recettes.ts) : nom, moment, temps, étiquettes, matériel, ingrédients,
     étapes, conseil, et la photo Unsplash quand elle existe (web/lib/medias.ts) ;
   - les prix de référence et la fourchette selon le magasin (web/lib/data/prix.ts).
   À relancer après chaque changement de ces fichiers : node outils/exporter-repas.mjs
   (la CI vérifie que assets/repas.json est à jour). */
import { readFileSync, writeFileSync } from "node:fs";
import { dirname, join } from "node:path";
import { fileURLToPath } from "node:url";

const ici = dirname(fileURLToPath(import.meta.url));
const lire = (f) => readFileSync(join(ici, "../../web/lib", f), "utf8");

/* Le littéral qui suit `debut` (tableau ou objet), jusqu'à son crochet fermant : du JavaScript
   simple (pas de types à l'intérieur), évalué tel quel. */
function litteral(src, debut) {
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
    else if ((c === "]" || c === "}") && --n === 0) return new Function(`return (${src.slice(o, k + 1)});`)();
  }
  throw new Error(`illisible : ${debut}`);
}

const aliments = lire("data/aliments.ts"), recettes = lire("data/recettes.ts"), prix = lire("data/prix.ts"), medias = lire("medias.ts");
const L = litteral(aliments, "const L: Ligne[]");
const EMOJI = litteral(aliments, "export const EMOJI");
const RAYONS = litteral(aliments, "export const RAYONS");
const RECETTES = litteral(recettes, "export const RECETTES");
const PRIX = litteral(prix, "export const PRIX");
const FOURCHETTE = litteral(prix, "export const FOURCHETTE");
const PHOTOS = litteral(medias, "const PHOTOS_RECETTES:");
if (L.length < 50 || RECETTES.length < 50 || Object.keys(PRIX).length < 50) throw new Error("données des repas illisibles");

const sortie = {
  aliments: L.map(([id, n, , ray, kcal, p, g, l, m, u]) => ({ id, n, ray, kcal, p, g, l, m, ...(u ? { u: [u[0], u[2]] } : {}), e: EMOJI[id] ?? "🛒" })),
  rayons: RAYONS.map(({ k, n }) => ({ k, n })),
  recettes: RECETTES.map((r) => ({
    id: r.id, n: r.n, m: r.m, min: r.min, t: r.t, mat: r.mat, ing: r.ing, e: r.e, note: r.note,
    ...(PHOTOS[r.id] ? { photo: { img: PHOTOS[r.id].img, auteur: PHOTOS[r.id].auteur } } : {}),
  })),
  prix: PRIX,
  fourchette: FOURCHETTE,
};
writeFileSync(join(ici, "../assets/repas.json"), JSON.stringify(sortie) + "\n");
console.log(`${sortie.recettes.length} recettes et ${sortie.aliments.length} aliments exportés`);

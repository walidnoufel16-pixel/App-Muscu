/* Toutes les images de l'app passent par ici, avec leur crédit.
   Le jour où un pack sous licence remplace les démonstrations, il suffit
   d'ajouter sa source ci-dessous et de l'associer aux exercices concernés :
   les écrans n'ont pas à changer. */
import { tr } from "@/lib/i18n";
import { EX } from "@/lib/data/exercices";
import { POSTES } from "@/lib/data/salle";

export type Source = { nom: string; licence: string; lien: string; mention: string };

export const SOURCES = {
  fedb: {
    nom: "free-exercise-db",
    licence: tr("Domaine public (Unlicense)"),
    lien: "https://github.com/yuhonas/free-exercise-db",
    mention: tr("Illustrations · free-exercise-db · domaine public · retouche Oxa"),
  },
  pixabay: {
    nom: "Pixabay",
    licence: tr("Licence du contenu Pixabay"),
    lien: "https://pixabay.com/service/license-summary/",
    mention: tr("Photo · Pixabay · retouche Oxa"),
  },
  pexels: {
    nom: "Pexels",
    licence: tr("Licence Pexels"),
    lien: "https://www.pexels.com/license/",
    mention: tr("Photo · Pexels"),
  },
  unsplash: {
    nom: "Unsplash",
    licence: tr("Licence Unsplash"),
    lien: "https://unsplash.com/license",
    mention: tr("Photo · Unsplash"),
  },
} satisfies Record<string, Source>;

export type CleSource = keyof typeof SOURCES;

/* Source des démonstrations de chaque exercice (free-exercise-db, sauf celles-ci). */
/* Photos uniques (Pixabay, 20/11/2026) pour les exercices sans image ou qui empruntaient celle d'un
   autre : une seule photo au lieu du duo départ / fin. Originaux dans medias/pixabay. */
export const PHOTOS_EX: Record<string, { auteur: string; lien: string; us?: string; px?: true }> = {
  susp: { auteur: "JackieJoy", lien: "https://pixabay.com/photos/outdoors-people-sports-3334154/" },
  curlel: { auteur: "Pexels", lien: "https://pixabay.com/photos/man-indian-fit-fitness-gym-1868632/" },
  trxrows: { auteur: "tanjashaw", lien: "https://pixabay.com/photos/trx-row-workout-fitness-strength-1730331/" },
  trxfly: { auteur: "jborner", lien: "https://pixabay.com/photos/eaglefit-training-woman-fitness-3959017/" },
  trxt: { auteur: "eaglefit1", lien: "https://pixabay.com/photos/isolated-young-background-atelier-3085940/" },
  /* photos choisies le 20/11/2026 pour remplacer les illustrations des exercices les plus courants
     (originaux dans medias/etape2, medias/etape3 et medias/machines) */
  plat: { auteur: "HannahWells", lien: "https://pixabay.com/photos/plank-fitness-muscular-exercising-1327256/" },
  rw: { auteur: "karabulakastan", lien: "https://pixabay.com/photos/kettlebell-fitness-crossfit-fit-3293452/" },
  gai: { auteur: "Anilsharma26", lien: "https://pixabay.com/photos/women-fitness-plank-pose-portrait-9421835/" },
  rh: { auteur: "eduardoonef", lien: "https://pixabay.com/photos/bodybuilder-exercise-gym-7200531/" },
  curlb: { auteur: "TotalShape", lien: "https://pixabay.com/photos/fitness-and-health-fitness-abs-5711489/" },
  kbdm: { auteur: "tacofleur", lien: "https://pixabay.com/photos/kettlebells-crossfit-taco-fleur-3670543/" },
  pistol: { auteur: "alex73qr95", lien: "https://pixabay.com/photos/outdoors-exercise-workout-fitness-4245628/" },
  /* machines de Ma salle (leg extension, traîneau) : la photo de leur exercice */
  lext: { auteur: "eduardoonef", lien: "https://pixabay.com/photos/woman-gym-leg-day-exercise-fitness-7200528/" },
  trpush: { auteur: "tsquaredlab", lien: "https://pixabay.com/photos/trainer-gym-sled-training-fitness-7808159/" },
  /* Pexels (27/11/2026, choisies par Walid) : des photos en portrait, posées entières sur un fond flou
     (scripts/photos-pexels.mjs, originaux réduits dans medias/pexels). Le squat barre remplace sa
     photo Pixabay. Le 2/12/2026 : soulevé de terre roumain, hip thrust barre et trap bar (photo
     d'aperçu ; l'animation de la fiche reste la démonstration). */
  ...Object.fromEntries(["dc", "dh", "dhi", "chpm", "pecdk", "dmh", "pompk", "tr", "tp", "tps", "sq", "sqf", "smith", "gob", "fe", "bul", "rm", "ht", "trap"]
    .map((id) => [id, { auteur: "Pexels", lien: "https://www.pexels.com", px: true as const }])),
  /* Unsplash : affichées depuis leurs serveurs (règles d'Unsplash, comme les machines et les recettes).
     Soulevé de terre (27/11/2026) revient à la démonstration : sa photo montrait un visage, pas le
     mouvement. */
  pr: { auteur: "Jonathan Borba", lien: "https://unsplash.com/photos/JD6RMKGwSCQ", us: "photo-1571019613723-c7e5b75bd4c6" },
  pont: { auteur: "Margaret Young", lien: "https://unsplash.com/photos/Je4hwBwCWlQ", us: "photo-1767611086180-6b1176976371" },
  sqpc: { auteur: "SUNDAY II SUNDAY", lien: "https://unsplash.com/photos/snM3yEpvklU", us: "photo-1649887974297-4be052375a67" },
};
/* Cadrage des vignettes carrées (27/11/2026) : la photo est plus large que haute et la vignette en
   garde le centre ; quand la personne est sur un côté, elle était coupée ou absente. Position
   horizontale de la vignette dans la photo, en % (0 = bord gauche, 100 = bord droit ; 50 par défaut),
   relevée photo par photo. */
const CADRAGE: Record<string, number> = {
  dip: 70, ra: 80, fp: 0, tpn: 100, lext: 35, rmf: 100, arn: 65,
  nuq: 80, molA: 100, add: 90, molp: 0, pal: 100, russ: 80, fepc: 0, velo: 10, abd: 95,
  stair: 75, elgm: 25, dmhd: 35, cuban: 80, rotp: 80, eloi: 100, tp1: 5, tbtc: 0, tps1: 35,
  lext1: 100, addp: 80, buch: 35, crinvp: 20, rintel: 100, chd: 35, trxrows: 100, trxfp: 0,
  trxlc: 80, trxfo: 20, trxpl: 70, dipan: 35, sautl: 5, trpull: 0,
};
/** Position de la vignette carrée dans la photo de l'exercice (CSS object-position), si elle n'est pas centrée. */
export const cadrageEx = (id: string) => (CADRAGE[id] != null ? `${CADRAGE[id]}% 50%` : undefined);

/** L'exercice a-t-il une illustration (duo de démonstration ou photo unique) ? */
export const aUneImage = (id: string) => !!PHOTOS_EX[id] || !!EX[id]?.img;
const SOURCE_EX: Partial<Record<string, CleSource>> = {
  ...Object.fromEntries(Object.entries(PHOTOS_EX).map(([id, ph]) => [id, ph.us ? ("unsplash" as const) : ph.px ? ("pexels" as const) : ("pixabay" as const)])),
};
export const sourceEx = (id: string): Source => SOURCES[SOURCE_EX[id] ?? "fedb"];
/** Photographe d'une photo unique d'exercice (Pixabay ou Unsplash). */
export const auteurEx = (id: string) => {
  const ph = PHOTOS_EX[id];
  if (ph?.px) return { nom: "Pexels", lien: ph.lien };
  return ph && { nom: tr(ph.us ? "{n} sur Unsplash" : "{n} sur Pixabay", { n: ph.auteur }), lien: ph.us ? ph.lien + UTM : ph.lien };
};
const usEx = (id: string, grand: boolean) =>
  `https://images.unsplash.com/${PHOTOS_EX[id].us}?${grand ? "w=1080&h=720" : "w=420&h=280"}&fit=crop&crop=faces,entropy&auto=format&q=70`;

/** Photo de démonstration : 0 = départ, 1 = fin. */
export const imgEx = (id: string, n: 0 | 1 = 0) =>
  PHOTOS_EX[id]?.us ? usEx(id, false) : PHOTOS_EX[id] ? `/img/ex-${id}.avif` : `/img/${EX[id]?.img}_${n}.avif`;
/** La même en grand (850 px au lieu de 420), pour l'afficher à pleine largeur (scripts/photos-grand.mjs).
    Gardée sur le téléphone quand on la regarde ; hors connexion sans elle, on reprend la petite. */
export const imgExGrand = (id: string, n: 0 | 1 = 0) =>
  PHOTOS_EX[id]?.us ? usEx(id, true) : PHOTOS_EX[id] ? `/img/grand/ex-${id}.avif` : `/img/grand/${EX[id]?.img}_${n}.avif`;

/** Les images départ (0) et fin (1) de l'animation, même pour un exercice qui a une photo unique
    (celle-ci sert d'aperçu ; l'animation reste dans la fiche). */
export const imgDuo = (id: string, n: 0 | 1) => `/img/${EX[id]?.img}_${n}.avif`;
export const imgDuoGrand = (id: string, n: 0 | 1) => `/img/grand/${EX[id]?.img}_${n}.avif`;

/* Photos Unsplash des machines sans exercice illustré (Ma salle). Règles d'Unsplash :
   l'image s'affiche depuis leurs serveurs (jamais copiée dans public/) et son
   photographe est cité dans Crédits, avec un lien vers son profil. */
const UTM = "?utm_source=repere&utm_medium=referral";
const PHOTOS_POSTES: Record<string, { img: string; auteur: string; profil: string }> = {
  bancreg: { img: "photo-1735647134600-fd2b75fba36d", auteur: "LIFE FIT", profil: "lifefitinda1" },
  functr: { img: "photo-1591940806652-c400764a8da8", auteur: "Andrew Valdivia", profil: "donovan_valdivia" },
  ghd: { img: "photo-1591940808747-05d59b31a299", auteur: "Andrew Valdivia", profil: "donovan_valdivia" },
  chaise: { img: "photo-1434656742621-5c4a7d73d0e7", auteur: "Scott Webb", profil: "scottwebb" },
  airbike: { img: "photo-1685633224623-7551691bb604", auteur: "Ambitious Studio* | Rick Barrett", profil: "weareambitious" },
  velosa: { img: "photo-1637714102098-6514a99eefd3", auteur: "Intenza Fitness", profil: "intenzafitness" },
};

/* Photos sous licence libre (Creative Commons), copiées dans public/img, recadrées au carré. */
const PHOTOS_LIBRES: Record<string, { auteur: string; licence: string; lien: string }> = {
};

/* Photos du fabricant (catalogues Core Health & Fitness 2026, marques Throwdown et Impulse), utilisées
   avec son accord : la machine sur fond blanc, copiées dans public/img. Machines ajoutées le 17 novembre 2026. */
const MARQUES = { th: "Throwdown", im: "Impulse Fitness" } as const;
const PHOTOS_CATALOGUE: Record<string, keyof typeof MARQUES> = Object.fromEntries([
  ...["battle", "plyo", "sac", "sandbag", "skierg", "slam"].map((id) => [id, "th"] as const),
  ...["bancabdo", "bancplat", "biking", "extlomb", "hyper45", "multihanche", "pecfly", "pressehor", "tapiscourbe"].map((id) => [id, "im"] as const),
]);

/* Photos Pexels de machines choisies par Walid (20/11/2026), copiées dans public/img (originaux dans
   medias/salle) : elles passent avant la photo de l'exercice du poste. Pexels est cité dans Crédits. */
const PEXELS = { nom: "Pexels", lien: "https://www.pexels.com/license/", licence: tr("Licence Pexels") };
export const PHOTOS_SALLE: Record<string, true> = Object.fromEntries(["pendule", "mollets", "hipthr", "devinc", "latm", "mollass", "legcurl"].map((id) => [id, true]));

/** Photo d'un poste de « Ma salle » : celle de son exercice, sinon une photo libre ou Unsplash, sinon rien (icône). */
export const imgPoste = (p: { id: string; img?: string }) => {
  if (PHOTOS_SALLE[p.id]) return `/img/poste-${p.id}.avif`;
  if (PHOTOS_CATALOGUE[p.id]) return `/img/poste-${p.id}.avif`;
  if (p.img) return imgEx(p.img);
  if (PHOTOS_LIBRES[p.id]) return `/img/poste-${p.id}.avif`;
  const ph = PHOTOS_POSTES[p.id];
  return ph && `https://images.unsplash.com/${ph.img}?w=360&h=360&fit=crop&auto=format&q=70`;
};
/** La même photo en grand, sans recadrage, pour la voir en plein écran. */
export const imgPosteGrand = (p: { id: string; img?: string }) => {
  if (PHOTOS_SALLE[p.id]) return `/img/poste-${p.id}-grand.avif`;
  if (PHOTOS_CATALOGUE[p.id]) return `/img/poste-${p.id}-grand.avif`;
  if (p.img) return imgExGrand(p.img);
  if (PHOTOS_LIBRES[p.id]) return `/img/poste-${p.id}-grand.avif`;
  const ph = PHOTOS_POSTES[p.id];
  return ph && `https://images.unsplash.com/${ph.img}?w=1080&fit=max&auto=format&q=75`;
};
/** Qui a fait la photo d'un poste, pour la mention sous la photo en grand. */
export const creditPoste = (p: { id: string; img?: string }): { nom: string; lien: string; licence: string } | undefined => {
  if (PHOTOS_SALLE[p.id]) return { ...PEXELS };
  /* l'accord du fabricant est mentionné une fois, dans Crédits, pas sous chaque photo */
  if (PHOTOS_CATALOGUE[p.id]) return { nom: MARQUES[PHOTOS_CATALOGUE[p.id]], lien: "https://www.corehandf.com", licence: "" };
  if (p.img) {
    const a = auteurEx(p.img), s = sourceEx(p.img);
    return a ? { nom: a.nom, lien: a.lien, licence: s.licence } : { nom: s.nom, lien: s.lien, licence: s.licence };
  }
  if (PHOTOS_LIBRES[p.id]) { const ph = PHOTOS_LIBRES[p.id]; return { nom: ph.auteur, lien: ph.lien, licence: ph.licence }; }
  const ph = PHOTOS_POSTES[p.id];
  return ph && { nom: tr("{n} sur Unsplash", { n: ph.auteur }), lien: `https://unsplash.com/@${ph.profil}${UTM}`, licence: tr("Licence Unsplash") };
};

/* Photos Unsplash des recettes (partie Repas), mêmes règles que celles des machines. */
const PHOTOS_RECETTES: Record<string, { img: string; auteur: string; profil: string }> = {
  "porridge-prot": { img: "photo-1587708062699-8553e1b270ba", auteur: "Ellie Ellien", profil: "ellienelie" },
  "omelette-epinards": { img: "photo-1677844592730-ce9c936d8f1a", auteur: "Bakd&Raw by Karolin Baitinger", profil: "bakdandraw" },
  "skyr-bowl": { img: "photo-1640458348210-6c46cc136f18", auteur: "Kate Mishchankova", profil: "katemi" },
  "pancakes-avoine": { img: "photo-1606149186228-4e5ac94a742e", auteur: "Eiliv Aceron", profil: "shootdelicious" },
  "overnight-oats": { img: "photo-1541809570-cce873416d94", auteur: "Ella Olsson", profil: "ellaolsson" },
  "tartines-oeuf-avocat": { img: "photo-1687276287139-88f7333c8ca4", auteur: "Imad 786", profil: "imad8321" },
  "smoothie-vert": { img: "photo-1639428134482-c14811a73e41", auteur: "Maja Vujic", profil: "majavujic87" },
  "brouillade-tofu": { img: "photo-1738306118397-51ecebd87fd5", auteur: "Raynil Kumar BS", profil: "raynilkumar" },
  "muffins-oeufs": { img: "photo-1518310532637-f5225f94f3c3", auteur: "Kaitlyn Chow", profil: "kaitlynraeann" },
  "fromage-blanc-granola": { img: "photo-1658935007074-39816bd8b47e", auteur: "Oksana Zub", profil: "oxanamiles" },
  "wrap-matin": { img: "photo-1707528903761-f63b970bd612", auteur: "Inna Safa", profil: "innasafa" },
  "pain-perdu-prot": { img: "photo-1484723091739-30a097e8f929", auteur: "Joseph Gonzalez", profil: "miracletwentyone" },
  "porridge-vegan": { img: "photo-1573688886153-76daa1aff29c", auteur: "Jakub Durian", profil: "jakubdurian" },
  "tartines-tofu-houmous": { img: "photo-1515041761709-f9fc96e04cd3", auteur: "Anna Pelzer", profil: "annapelzer" },
  "poulet-riz-brocoli": { img: "photo-1605291566628-6f0c7f5b9453", auteur: "logan jeffrey", profil: "foodjetsexpress" },
  "saumon-patate-douce": { img: "photo-1622453282363-0a957232df65", auteur: "George Serb", profil: "georgeserb" },
  "chili-con-carne": { img: "photo-1666819632298-fe15dc7d4c34", auteur: "Leanna Myers", profil: "myerslk88" },
  "bolognaise-lentilles": { img: "photo-1622973536968-3ead9e780960", auteur: "Homescreenify", profil: "homescreenify" },
  "curry-pois-chiches": { img: "photo-1731328351443-ea233d9b8037", auteur: "Benoit Roy", profil: "beroy" },
  "buddha-bowl": { img: "photo-1623428187969-5da2dcea5ebf", auteur: "Sonny Mauricio", profil: "northernstatemedia" },
  "wok-boeuf": { img: "photo-1666613710166-91a0cb67fad9", auteur: "Batkhuyag Enkhtuvshin", profil: "batkhuyag" },
  "cabillaud-puree": { img: "photo-1622123268092-d99ea535491e", auteur: "Stefan Schauberger", profil: "wuf2018" },
  "poke-saumon": { img: "photo-1604259596863-57153177d40b", auteur: "Miu Sua", profil: "phanhfank" },
  "dahl-lentilles": { img: "photo-1596560314766-08c0c6890024", auteur: "Kalyani Akella", profil: "mekalluakella" },
  "tacos-dinde": { img: "photo-1627564803215-ad55bad5c5ea", auteur: "montatip lilitsanong", profil: "montatip" },
  "salade-thon": { img: "photo-1604909052743-94e838986d24", auteur: "Farhad Ibrahimzade", profil: "ferhadd" },
  "gratin-pates-poulet": { img: "photo-1586032340517-0475038cee18", auteur: "micheile henderson", profil: "micheile" },
  "steak-haricots-pdt": { img: "photo-1695390837115-408e49a2041e", auteur: "Payam Moin Afshari", profil: "panevesht" },
  "risotto-champignons": { img: "photo-1662114757324-fb95be6dceaf", auteur: "Yu Hosoi", profil: "yu_grino" },
  "tofu-legumes-four": { img: "photo-1617307744152-60bf7d1da3f8", auteur: "Lottie Griffiths", profil: "lottiegriffiths" },
  "couscous-poulet": { img: "photo-1607116685391-29c9e9726561", auteur: "Karolina Kołodziejczak", profil: "rabbit_in_blue" },
  "omelette-pdt": { img: "photo-1639669794539-952631b44515", auteur: "blackieshoot", profil: "blackieshoot" },
  "crevettes-ail-riz": { img: "photo-1736618848691-2d3d0249997c", auteur: "Lucas Cipriano", profil: "lucasccipriano" },
  "soupe-lentilles": { img: "photo-1620791144170-8a443bf37a33", auteur: "Max Griss", profil: "grissphoto" },
  "porc-moutarde": { img: "photo-1570654265967-bdf0aa5078ad", auteur: "Kristina Petrick", profil: "dayinmydreams" },
  "pizza-tortilla": { img: "photo-1588315029754-2dd089d39a1a", auteur: "Kelvin T", profil: "gogofoto" },
  "burger-maison": { img: "photo-1661529515642-fef696c86f64", auteur: "Theo Crazzolara", profil: "theocrazzolara" },
  "salade-quinoa-feta": { img: "photo-1762631882502-c16fa08c9e14", auteur: "joe boshra", profil: "joestudios" },
  "gnocchis-poulet-pesto": { img: "photo-1710532767830-177d374589c9", auteur: "Luke Tokaryk", profil: "lukelukeluke" },
  "dinde-curry-coco": { img: "photo-1588166524941-3bf61a9c41db", auteur: "charlesdeluvio", profil: "charlesdeluvio" },
  "sardines-tartines": { img: "photo-1654171570628-e7a4602f56ad", auteur: "Chris Curry", profil: "chriscurry92" },
  "chili-vegan": { img: "photo-1591266798549-32fa7cd32f45", auteur: "micheile henderson", profil: "micheile" },
  "wrap-poulet-houmous": { img: "photo-1626700051175-6818013e1d4f", auteur: "Max Griss", profil: "grissphoto" },
  "butternut-lentilles": { img: "photo-1643978887361-8a1d580c89f4", auteur: "Filipp Romanovski", profil: "filipp_roman_photography" },
  "oeufs-cocotte": { img: "photo-1682622110419-b671026a4536", auteur: "Alex Bayev", profil: "alexbayev" },
  "riz-saute-oeuf": { img: "photo-1748286993010-73db79cf6fbb", auteur: "Dmytro Glazunov", profil: "d_glazun0v" },
  "shaker-banane": { img: "photo-1740637372899-e27569049917", auteur: "Elena Leya", profil: "foodistika" },
  "galettes-cacahuete": { img: "photo-1676976198284-e94a1de93e96", auteur: "Kashish Lamba", profil: "drunkenchimp" },
  "skyr-fruits": { img: "photo-1595787572590-545171362a1c", auteur: "Julian Hochgesang", profil: "julianhochgesang" },
  "oeufs-durs-crudites": { img: "photo-1570639518322-96c1d2f28f86", auteur: "Aris Dwiyanto", profil: "arisdwiy" },
  "cottage-fruits": { img: "photo-1611575330633-551252bafad7", auteur: "Nataliya Melnychuk", profil: "natinati" },
  "energy-balls": { img: "photo-1596723455658-72ebb0d12edd", auteur: "Abbie Whiddett", profil: "abbiew" },
  "tartine-jambon": { img: "photo-1612182062808-9929a1873b3e", auteur: "Jaqueline Pelzer", profil: "jaqui123456" },
  "pomme-amandes": { img: "photo-1568702846914-96b305d2aaeb", auteur: "an_vision", profil: "anvision" },
  "lait-chocolat": { img: "photo-1553909489-ec2175ef3f52", auteur: "Mae Mu", profil: "picoftasty" },
  "yaourt-grec-miel": { img: "photo-1589963465859-7b5c846d79af", auteur: "Mahbod Akhzami", profil: "mahbodakhzami" },
  "smoothie-mangue": { img: "photo-1623065422902-30a2d299bbe4", auteur: "Julia Zyablova", profil: "foyu" },
  "edamame-tofu": { img: "photo-1544519685-86ccb2dab444", auteur: "Yoav Aziz", profil: "yoavaziz" },
  "mug-cake": { img: "photo-1609521631190-554ad604e687", auteur: "Hanna Balan", profil: "fu_psi" },
  "cheesecake-verrine": { img: "photo-1635197026346-2c1904434c10", auteur: "Jana Ohajdova", profil: "jankao" },
  "pudding-chia": { img: "photo-1629180050285-7c56c6671f19", auteur: "Helen Van", profil: "uynnha" },
  "pomme-four": { img: "photo-1559057833-5290188ac9ef", auteur: "David B Townsend", profil: "dbtownsend" },
  "banane-glacee": { img: "photo-1749863438325-ec3ae343b014", auteur: "Elvira Syamsir", profil: "vira_yanar" },
  /* ajoutées le 20/11/2026 (choix de Walid) */
  "brouillade-tofu-micro": { img: "photo-1573678811620-2e1eccc3cdba", auteur: "Tim Bish", profil: "tjsocoz" },
  "porridge-quinoa": { img: "photo-1715098841757-0e9690ec12d6", auteur: "Dimitris Asproloupos", profil: "dimaspros" },
  "wrap-tofu-houmous": { img: "photo-1631021967255-898a52176fea", auteur: "Vije Vijendranath", profil: "vijev" },
  "nouilles-tofu-wok": { img: "photo-1655427221151-870cc71a63c2", auteur: "Drake Whitney", profil: "thesupremechips" },
  "salade-pois-chiches-haricots": { img: "photo-1688807450144-9d10de5eb913", auteur: "Bakd&Raw by Karolin Baitinger", profil: "bakdandraw" },
  "chili-tempeh-express": { img: "photo-1658308766948-01c85ade2737", auteur: "Svitlana", profil: "kekse_und_ich" },
  "quinoa-tempeh-bowl": { img: "photo-1579619002916-88cd4c81a70c", auteur: "James Frewin", profil: "jamesfrewin" },
  "pates-thon-micro": { img: "photo-1673442635965-34f1b36d8944", auteur: "Sofia Ciravegna", profil: "sociravegna" },
  "bol-riz-thon-micro": { img: "photo-1682566509568-ded8649b26bb", auteur: "Xavier Chng", profil: "cohesionsingapore" },
  "couscous-pois-chiches-micro": { img: "photo-1673960802455-ec189a6207e5", auteur: "Sandie Clarke", profil: "honeypoppet" },
};

/* Photos Pixabay des recettes (20/11/2026) : copiées dans public/img (originaux dans medias/recettes),
   en carré 240 px et en large 1080 × 540. */
const PHOTOS_RECETTES_PX: Record<string, { auteur: string; lien: string }> = {
  "pudding-chia-prot": { auteur: "Be_Stasya", lien: "https://pixabay.com/photos/berries-chia-pudding-breakfast-6514670/" },
  "galettes-tofu-avocat": { auteur: "DanielaElenaTentis", lien: "https://pixabay.com/photos/rice-cake-avocado-smoked-salmon-2162364/" },
  "dal-tofu-micro": { auteur: "sapnac2020", lien: "https://pixabay.com/photos/soup-bowl-food-spoon-dinner-3192814/" },
  "patate-douce-oeufs-micro": { auteur: "RitaE", lien: "https://pixabay.com/photos/fried-egg-egg-meatloaf-mustard-3409076/" },
  "omelette-patate-douce": { auteur: "CrafterChef", lien: "https://pixabay.com/photos/cheese-baked-pizza-delicious-8305772/" },
};

/** Photo d'une recette : carrée (listes) ou large (fiche). Sans photo : rien, la vignette garde sa pastille. */
export const imgRecette = (id: string, format: "carre" | "large" = "carre") => {
  if (PHOTOS_RECETTES_PX[id]) return `/img/recette-${id}${format === "large" ? "-large" : ""}.avif`;
  const ph = PHOTOS_RECETTES[id];
  return ph && `https://images.unsplash.com/${ph.img}?${format === "carre" ? "w=240&h=240" : "w=1080&h=540&crop=entropy"}&fit=crop&auto=format&q=70`;
};
/** Photographe d'une recette, pour la mention sous la photo. */
export const auteurRecette = (id: string) => {
  if (PHOTOS_RECETTES_PX[id]) return { nom: PHOTOS_RECETTES_PX[id].auteur, lien: PHOTOS_RECETTES_PX[id].lien };
  const ph = PHOTOS_RECETTES[id];
  return ph && { nom: ph.auteur, lien: `https://unsplash.com/@${ph.profil}${UTM}` };
};

/** Toutes les photos servies par Unsplash (recettes, machines, exercices, petites et grandes) : l'app les
    garde sur le téléphone pour les montrer hors connexion (lib/photos-hors-ligne.ts). */
export const photosDistantes = () => [
  ...Object.keys(PHOTOS_RECETTES).flatMap((id) => [imgRecette(id, "carre")!, imgRecette(id, "large")!]),
  ...POSTES.filter((p) => !p.img && PHOTOS_POSTES[p.id]).flatMap((p) => [imgPoste(p)!, imgPosteGrand(p)!]),
  ...Object.keys(PHOTOS_EX).filter((id) => PHOTOS_EX[id].us).flatMap((id) => [imgEx(id), imgExGrand(id)]),
];

/* Photos des aperçus de séance (accueil, rubriques) : libres de droits (CC0), via Openverse.
   Les photos de démonstration servent aux exercices seulement. */
const PHOTOS_SEANCES: { nom: string; auteur: string; site: string; lien: string }[] = [
  { nom: "seance-pecs", auteur: "U.S. Army", site: "rawpixel", lien: "https://www.rawpixel.com/image/11072620/10th-mdsb-command-mentorship" },
  { nom: "seance-dos", auteur: "", site: "rawpixel", lien: "https://www.rawpixel.com/image/5975039/man-performing-pull-ups" },
  { nom: "seance-jambes", auteur: "Matt Moloney", site: "StockSnap", lien: "https://stocksnap.io/photo/female-fitness-7VAQUG1X3B" },
  { nom: "seance-epaules", auteur: "Leeroy", site: "StockSnap", lien: "https://stocksnap.io/photo/bodybuilder-muscles-O8HQW8Q465" },
  { nom: "seance-bras", auteur: "Direct Media", site: "StockSnap", lien: "https://stocksnap.io/photo/male-fitness-AN1YTW9AJX" },
  { nom: "seance-corps", auteur: "", site: "rawpixel", lien: "https://www.rawpixel.com/image/5926278/photo-image-public-domain-free-plates" },
  { nom: "seance-cardio", auteur: "The Lazy Artist Gallery", site: "StockSnap", lien: "https://stocksnap.io/photo/man-workout-GZ36IBWBDL" },
  { nom: "seance-repos", auteur: "Healthy Living", site: "StockSnap", lien: "https://stocksnap.io/photo/yoga-meditation-GG3SROJUUS" },
  { nom: "seance-soin", auteur: "Daria Shevtsova", site: "StockSnap", lien: "https://stocksnap.io/photo/woman-stretch-MVCPFTBOTT" },
  { nom: "seance-libre", auteur: "", site: "rawpixel", lien: "https://www.rawpixel.com/image/6031193/photo-image-public-domain-hands-person" },
  { nom: "seance-plan", auteur: "", site: "rawpixel", lien: "https://www.rawpixel.com/image/5923091/photo-image-public-domain-free-plates" },
];

/* Tout ce que l'app emprunte, pour la page Compte › Crédits. */
export const CREDITS: { quoi: string; nom: string; licence: string; lien: string }[] = [
  ...Object.values(SOURCES).map((s) => ({ quoi: tr("Photos des exercices"), nom: s.nom, licence: s.licence, lien: s.lien })),
  /* chaque photographe des photos uniques d'exercice, avec un lien vers sa photo */
  ...Object.keys(PHOTOS_EX).map((id) => ({ quoi: tr("Photo · {n}", { n: EX[id]?.n ?? id }), nom: auteurEx(id)!.nom, licence: tr(PHOTOS_EX[id].us ? "Licence Unsplash" : PHOTOS_EX[id].px ? "Licence Pexels" : "Licence du contenu Pixabay"), lien: auteurEx(id)!.lien })),
  ...POSTES.filter((p) => PHOTOS_POSTES[p.id]).map((p) => {
    const ph = PHOTOS_POSTES[p.id];
    return { quoi: tr("Photo · {n}", { n: p.n }), nom: tr("{n} sur Unsplash", { n: ph.auteur }), licence: tr("Licence Unsplash"), lien: `https://unsplash.com/@${ph.profil}${UTM}` };
  }),
  ...POSTES.filter((p) => PHOTOS_LIBRES[p.id]).map((p) => {
    const ph = PHOTOS_LIBRES[p.id];
    return { quoi: tr("Photo recadrée · {n}", { n: p.n }), nom: ph.auteur, licence: ph.licence, lien: ph.lien };
  }),
  { quoi: tr("Photos des machines (Ma salle)"), ...PEXELS },
  { quoi: tr("Photos des machines (Ma salle)"), nom: tr("Core Health & Fitness · Throwdown et Impulse Fitness"), licence: tr("Avec l'accord du fabricant"), lien: "https://www.corehandf.com" },
  /* les sources ne sont plus sous les photos : chaque photographe des recettes est cité ici, avec un lien vers son profil */
  ...[...new Map(Object.values(PHOTOS_RECETTES).map((ph) => [ph.profil, ph])).values()].map((ph) => ({ quoi: tr("Photos des recettes"), nom: tr("{n} sur Unsplash", { n: ph.auteur }), licence: tr("Licence Unsplash"), lien: `https://unsplash.com/@${ph.profil}${UTM}` })),
  ...Object.values(PHOTOS_RECETTES_PX).map((ph) => ({ quoi: tr("Photos des recettes"), nom: tr("{n} sur Pixabay", { n: ph.auteur }), licence: tr("Licence du contenu Pixabay"), lien: ph.lien })),
  ...PHOTOS_SEANCES.map((ph) => ({ quoi: tr("Photos des séances"), nom: ph.auteur ? tr("{n} sur {s}", { n: ph.auteur, s: ph.site }) : ph.site, licence: "CC0", lien: ph.lien })),
  { quoi: tr("Schéma du corps"), nom: tr("react-native-body-highlighter, Hicham Elabbassi"), licence: "MIT", lien: "https://github.com/HichamELBSI/react-native-body-highlighter" },
  { quoi: tr("Icônes"), nom: tr("Phosphor Icons"), licence: "MIT", lien: "https://phosphoricons.com" },
  { quoi: tr("Polices"), nom: tr("Geist (Vercel) · Barlow Condensed (Jeremy Tribby)"), licence: tr("SIL Open Font License"), lien: "https://vercel.com/font" },
];

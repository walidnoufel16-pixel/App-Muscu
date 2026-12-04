// ============================================================
//  Repère — génération du cycle par IA (fonction Edge "generer")
//  Secret requis : ANTHROPIC_API_KEY (Edge Functions → Secrets)
//  Secrets optionnels : QUOTA_PAR_UTILISATEUR (défaut 5 / jour),
//                       QUOTA_TOTAL (défaut 150 / jour, tous comptes confondus)
// ============================================================

const CORS = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};
/* Aucun texte renvoyé à l'app ne doit pouvoir former une balise HTML. */
const sansBalise = (t: unknown) => String(t ?? "").replace(/[<>]/g, "");
/* Coupe au dernier point plutôt qu'au caractère près, pour ne pas laisser
   de phrase inachevée à l'écran.                                          */
function coupe(t: unknown, max: number) {
  const s = sansBalise(t).trim();
  if (s.length <= max) return s;
  const tronc = s.slice(0, max);
  const fin = Math.max(tronc.lastIndexOf(". "), tronc.lastIndexOf(" ! "), tronc.lastIndexOf(" ? "));
  return fin > max * 0.5 ? tronc.slice(0, fin + 1) : tronc.slice(0, tronc.lastIndexOf(" ")) + "…";
}
const rep = (o: unknown, s = 200) =>
  new Response(JSON.stringify(o), { status: s, headers: { ...CORS, "Content-Type": "application/json" } });

/* Bibliothèque fermée : l'IA ne peut choisir QUE dans cette liste.
   eq  0 machine/poulie · 1 barre · 2 haltères · 3 poids du corps
   ch  kg | lest | aucune | temps | dist                              */
type Exo = { id: string; nom: string; pat: string; eq: number; ch: string; acc?: string; ou?: string };
const LIB: Exo[] = [
  {id:"dc",nom:"Développé couché barre",pat:"ph",eq:1,ch:"kg"},
  {id:"dh",nom:"Développé couché haltères",pat:"ph",eq:2,ch:"kg"},
  {id:"pomp",nom:"Pompes",pat:"ph",eq:3,ch:"aucune"},
  {id:"dip",nom:"Dips",pat:"ph",eq:3,ch:"lest"},
  {id:"dm",nom:"Développé militaire",pat:"pv",eq:1,ch:"kg"},
  {id:"dmh",nom:"Développé épaules haltères",pat:"pv",eq:2,ch:"kg"},
  {id:"pv3",nom:"Pompes en appui vertical",pat:"pv",eq:3,ch:"aucune"},
  {id:"tr",nom:"Tractions pronation",pat:"tv",eq:3,ch:"lest"},
  {id:"tp",nom:"Tirage vertical à la poulie",pat:"tv",eq:0,ch:"kg"},
  {id:"rw",nom:"Rowing barre",pat:"th",eq:1,ch:"kg"},
  {id:"rh",nom:"Rowing haltère un bras",pat:"th",eq:2,ch:"kg"},
  {id:"ra",nom:"Rowing australien",pat:"th",eq:3,ch:"aucune"},
  {id:"sq",nom:"Squat barre",pat:"eg",eq:1,ch:"kg"},
  {id:"pr",nom:"Presse à cuisses",pat:"eg",eq:0,ch:"kg"},
  {id:"fe",nom:"Fentes haltères",pat:"eg",eq:2,ch:"kg"},
  {id:"rm",nom:"Soulevé de terre roumain",pat:"fh",eq:1,ch:"kg"},
  {id:"ht",nom:"Hip thrust barre",pat:"fh",eq:1,ch:"kg"},
  {id:"el",nom:"Élévations latérales",pat:"ep",eq:2,ch:"kg"},
  {id:"fp",nom:"Face pull",pat:"re",eq:0,ch:"kg"},
  {id:"cu",nom:"Curl haltères incliné",pat:"fc",eq:2,ch:"kg"},
  {id:"tri",nom:"Extensions à la poulie",pat:"ec",eq:0,ch:"kg"},
  {id:"gai",nom:"Gainage ventral",pat:"ae",eq:3,ch:"temps"},
  {id:"rj",nom:"Relevés de jambes suspendu",pat:"ft",eq:3,ch:"aucune"},
  {id:"lom",nom:"Extensions lombaires au banc",pat:"lo",eq:3,ch:"lest"},
  {id:"ram",nom:"Rameur, intervalles",pat:"ca",eq:0,ch:"dist"},
  {id:"hip",nom:"Étirement des fléchisseurs de hanche",pat:"mo",eq:3,ch:"temps"},
  {id:"tho",nom:"Étirement du chat",pat:"mo",eq:3,ch:"aucune"},
  {id:"dci",nom:"Développé incliné barre",pat:"ph",eq:1,ch:"kg"},
  {id:"dhi",nom:"Développé incliné haltères",pat:"ph",eq:2,ch:"kg"},
  {id:"ecart",nom:"Écarté à la poulie",pat:"ph",eq:0,ch:"kg"},
  {id:"arn",nom:"Développé Arnold",pat:"pv",eq:2,ch:"kg"},
  {id:"trs",nom:"Tractions supination",pat:"tv",eq:3,ch:"lest"},
  {id:"tpn",nom:"Tirage poulie prise serrée",pat:"tv",eq:0,ch:"kg"},
  {id:"tps",nom:"Tirage horizontal à la poulie",pat:"th",eq:0,ch:"kg"},
  {id:"rw2",nom:"Rowing deux haltères",pat:"th",eq:2,ch:"kg"},
  {id:"fb",nom:"Fentes barre",pat:"eg",eq:1,ch:"kg"},
  {id:"lext",nom:"Leg extension",pat:"eg",eq:0,ch:"kg"},
  {id:"sqf",nom:"Squat avant",pat:"eg",eq:1,ch:"kg"},
  {id:"lc",nom:"Leg curl allongé",pat:"fh",eq:0,ch:"kg"},
  {id:"gm",nom:"Good morning",pat:"fh",eq:1,ch:"kg"},
  {id:"sdt",nom:"Soulevé de terre",pat:"fh",eq:1,ch:"kg"},
  {id:"elf",nom:"Élévations frontales",pat:"ep",eq:2,ch:"kg"},
  {id:"rmf",nom:"Oiseau à la machine",pat:"re",eq:0,ch:"kg"},
  {id:"rot",nom:"Rotation externe haltère",pat:"re",eq:2,ch:"kg"},
  {id:"curlb",nom:"Curl barre",pat:"fc",eq:1,ch:"kg"},
  {id:"mart",nom:"Curl marteau",pat:"fc",eq:2,ch:"kg"},
  {id:"pup",nom:"Curl au pupitre",pat:"fc",eq:1,ch:"kg"},
  {id:"dipt",nom:"Dips prise serrée",pat:"ec",eq:3,ch:"lest"},
  {id:"nuq",nom:"Extension nuque à la corde",pat:"ec",eq:0,ch:"kg"},
  {id:"bdips",nom:"Dips sur banc",pat:"ec",eq:3,ch:"aucune"},
  {id:"plat",nom:"Gainage latéral",pat:"ae",eq:3,ch:"temps"},
  {id:"crp",nom:"Crunch à la poulie",pat:"ft",eq:0,ch:"kg"},
  {id:"cr",nom:"Crunch au sol",pat:"ft",eq:3,ch:"aucune"},
  {id:"sup",nom:"Superman",pat:"lo",eq:3,ch:"temps"},
  {id:"corde",nom:"Corde à sauter",pat:"ca",eq:3,ch:"temps"},
  {id:"enf",nom:"Posture de l'enfant",pat:"mo",eq:3,ch:"temps"},
  {id:"mol",nom:"Mollets debout",pat:"mol",eq:0,ch:"kg"},
  {id:"molA",nom:"Mollets assis",pat:"mol",eq:0,ch:"kg"},
  {id:"molP",nom:"Mollets au poids du corps",pat:"mol",eq:3,ch:"aucune"},
  {id:"shr",nom:"Shrugs barre",pat:"tra",eq:1,ch:"kg"},
  {id:"shrH",nom:"Shrugs haltères",pat:"tra",eq:2,ch:"kg"},
  {id:"tir",nom:"Rowing menton",pat:"tra",eq:1,ch:"kg"},
  {id:"poi",nom:"Curl de poignets",pat:"avb",eq:1,ch:"kg"},
  {id:"poiI",nom:"Curl de poignets inversé",pat:"avb",eq:1,ch:"kg"},
  {id:"ferm",nom:"Marche du fermier",pat:"avb",eq:2,ch:"kg"},
  {id:"add",nom:"Adducteurs à la machine",pat:"add",eq:0,ch:"kg"},
  {id:"sumo",nom:"Squat sumo haltère",pat:"add",eq:2,ch:"kg"},
  {id:"molh",nom:"Mollets debout haltères",pat:"mol",eq:2,ch:"kg"},
  {id:"molp",nom:"Mollets à la presse",pat:"mol",eq:0,ch:"kg"},
  {id:"mol1",nom:"Mollets sur une jambe",pat:"mol",eq:3,ch:"lest"},
  {id:"elp",nom:"Élévations latérales à la poulie",pat:"ep",eq:0,ch:"kg"},
  {id:"scap",nom:"Élévations en Y",pat:"ep",eq:2,ch:"kg"},
  {id:"dbug",nom:"Dead bug",pat:"ae",eq:3,ch:"aucune"},
  {id:"pal",nom:"Pallof press",pat:"ae",eq:0,ch:"kg"},
  {id:"rkp",nom:"Soulevé de terre partiel",pat:"lo",eq:1,ch:"kg"},
  {id:"lomsol",nom:"Extensions lombaires au sol",pat:"lo",eq:3,ch:"aucune"},
  {id:"tirp",nom:"Rowing menton à la poulie",pat:"tra",eq:0,ch:"kg"},
  {id:"poih",nom:"Curl de poignets haltères",pat:"avb",eq:2,ch:"kg"},
  {id:"poiinv",nom:"Curl de poignets inversé haltères",pat:"avb",eq:2,ch:"kg"},
  {id:"addsol",nom:"Élévations de jambe au sol",pat:"add",eq:3,ch:"aucune"},
  {id:"sqlat",nom:"Squat latéral barre",pat:"add",eq:1,ch:"kg"},
  {id:"ois",nom:"Oiseau haltères",pat:"re",eq:2,ch:"kg"},
  {id:"crinv",nom:"Crunch inversé",pat:"ft",eq:3,ch:"aucune"},
  {id:"russ",nom:"Russian twist",pat:"ft",eq:3,ch:"aucune"},
  {id:"pont",nom:"Pont fessier au sol",pat:"fh",eq:3,ch:"aucune"},
  {id:"pont1",nom:"Pont fessier une jambe",pat:"fh",eq:3,ch:"aucune"},
  {id:"kick",nom:"Kickback à la poulie",pat:"fh",eq:0,ch:"kg"},
  {id:"pth",nom:"Pull through à la poulie",pat:"fh",eq:0,ch:"kg"},
  {id:"bul",nom:"Fentes bulgares haltères",pat:"eg",eq:2,ch:"kg"},
  {id:"mont",nom:"Montées sur banc haltères",pat:"eg",eq:2,ch:"kg"},
  {id:"sqpc",nom:"Squat au poids du corps",pat:"eg",eq:3,ch:"aucune"},
  {id:"fepc",nom:"Fentes marchées",pat:"eg",eq:3,ch:"aucune"},
  {id:"bfront",nom:"Barre au front",pat:"ec",eq:1,ch:"kg"},
  {id:"extnh",nom:"Extension nuque haltère",pat:"ec",eq:2,ch:"kg"},
  {id:"kickt",nom:"Kickback triceps haltère",pat:"ec",eq:2,ch:"kg"},
  {id:"curlp",nom:"Curl à la poulie",pat:"fc",eq:0,ch:"kg"},
  {id:"dmm",nom:"Développé épaules machine",pat:"pv",eq:0,ch:"kg"},
  {id:"velo",nom:"Vélo, intervalles",pat:"ca",eq:0,ch:"temps"},
  {id:"scappu",nom:"Tractions scapulaires",pat:"tra",eq:3,ch:"aucune"},
  {id:"pompe",nom:"Pompes pieds surélevés",pat:"ph",eq:3,ch:"lest"},
  {id:"pecdk",nom:"Pec deck (butterfly)",pat:"ph",eq:0,ch:"kg"},
  {id:"chpm",nom:"Chest press à la machine",pat:"ph",eq:0,ch:"kg"},
  {id:"ecah",nom:"Écarté haltères",pat:"ph",eq:2,ch:"kg"},
  {id:"ecai",nom:"Écarté incliné haltères",pat:"ph",eq:2,ch:"kg"},
  {id:"ecab",nom:"Écarté poulie basse",pat:"ph",eq:0,ch:"kg"},
  {id:"rwapp",nom:"Rowing buste appuyé haltères",pat:"th",eq:2,ch:"kg"},
  {id:"tbar",nom:"Rowing T-bar",pat:"th",eq:1,ch:"kg"},
  {id:"rwm",nom:"Rowing à la machine",pat:"th",eq:0,ch:"kg"},
  {id:"tbt",nom:"Tirage bras tendus à la poulie",pat:"tv",eq:0,ch:"kg"},
  {id:"pull",nom:"Pull-over haltère",pat:"tv",eq:2,ch:"kg"},
  {id:"oisp",nom:"Oiseau à la poulie",pat:"re",eq:0,ch:"kg"},
  {id:"pp",nom:"Push press",pat:"pv",eq:1,ch:"kg"},
  {id:"dcs",nom:"Développé couché prise serrée",pat:"ec",eq:1,ch:"kg"},
  {id:"dipm",nom:"Dips à la machine",pat:"ec",eq:0,ch:"kg"},
  {id:"curlc",nom:"Curl concentré",pat:"fc",eq:2,ch:"kg"},
  {id:"martc",nom:"Curl marteau à la corde",pat:"fc",eq:0,ch:"kg"},
  {id:"zott",nom:"Curl Zottman",pat:"fc",eq:2,ch:"kg"},
  {id:"hack",nom:"Hack squat",pat:"eg",eq:0,ch:"kg"},
  {id:"smith",nom:"Squat à la Smith machine",pat:"eg",eq:0,ch:"kg"},
  {id:"gob",nom:"Goblet squat",pat:"eg",eq:2,ch:"kg",ou:"kb"},
  {id:"rmh",nom:"Soulevé de terre roumain haltères",pat:"fh",eq:2,ch:"kg"},
  {id:"sdts",nom:"Soulevé de terre sumo",pat:"fh",eq:1,ch:"kg"},
  {id:"trap",nom:"Soulevé de terre à la trap bar",pat:"fh",eq:0,ch:"kg"},
  {id:"abd",nom:"Abducteurs à la machine",pat:"fh",eq:0,ch:"kg"},
  {id:"nord",nom:"Nordic curl",pat:"fh",eq:3,ch:"aucune"},
  {id:"roue",nom:"Roue abdominale",pat:"ae",eq:3,ch:"aucune"},
  {id:"rgen",nom:"Relevés de genoux aux barres",pat:"ft",eq:3,ch:"aucune"},
  {id:"mclimb",nom:"Mountain climbers",pat:"ae",eq:3,ch:"temps"},
  {id:"ellip",nom:"Vélo elliptique",pat:"ca",eq:0,ch:"temps"},
  {id:"stair",nom:"Stairmaster",pat:"ca",eq:0,ch:"temps"},
  {id:"tapis",nom:"Course sur tapis",pat:"ca",eq:0,ch:"temps"},
  {id:"wgs",nom:"World's greatest stretch",pat:"mo",eq:3,ch:"aucune"},
  {id:"ischs",nom:"Étirement des ischio-jambiers",pat:"mo",eq:3,ch:"temps"},
  {id:"kbsw",nom:"Swing kettlebell à un bras",pat:"fh",eq:3,ch:"kg",acc:"kb"},
  {id:"kbfs",nom:"Front squat deux kettlebells",pat:"eg",eq:3,ch:"kg",acc:"kb"},
  {id:"kbsdt1",nom:"Soulevé de terre une jambe kettlebell",pat:"fh",eq:3,ch:"kg",acc:"kb"},
  {id:"kbdm",nom:"Développé militaire deux kettlebells",pat:"pv",eq:3,ch:"kg",acc:"kb"},
  {id:"kbfp",nom:"Floor press kettlebell",pat:"ph",eq:3,ch:"kg",acc:"kb"},
  {id:"kbrw",nom:"Rowing kettlebell un bras",pat:"th",eq:3,ch:"kg",acc:"kb"},
  {id:"kbhp",nom:"Tirage menton sumo kettlebell",pat:"tra",eq:3,ch:"kg",acc:"kb"},
  {id:"kbtgu",nom:"Turkish get-up",pat:"ae",eq:3,ch:"kg",acc:"kb"},
  {id:"kbwm",nom:"Windmill kettlebell",pat:"ae",eq:3,ch:"kg",acc:"kb"},
  {id:"kbthr",nom:"Thruster kettlebell",pat:"pv",eq:3,ch:"kg",acc:"kb"},
  {id:"elpa",nom:"Écartés bras tendus à l'élastique",pat:"re",eq:3,ch:"aucune",acc:"el"},
  {id:"elrot",nom:"Rotation externe à l'élastique",pat:"re",eq:3,ch:"aucune",acc:"el"},
  {id:"eldm",nom:"Développé épaules à l'élastique",pat:"pv",eq:3,ch:"aucune",acc:"el"},
  {id:"elel",nom:"Élévations latérales à l'élastique",pat:"ep",eq:3,ch:"aucune",acc:"el"},
  {id:"elec",nom:"Écarté à l'élastique",pat:"ph",eq:3,ch:"aucune",acc:"el"},
  {id:"elsq",nom:"Squat à l'élastique",pat:"eg",eq:3,ch:"aucune",acc:"el"},
  {id:"elgm",nom:"Good morning à l'élastique",pat:"fh",eq:3,ch:"aucune",acc:"el"},
  {id:"elpt",nom:"Pull through à l'élastique",pat:"fh",eq:3,ch:"aucune",acc:"el"},
  {id:"elmw",nom:"Monster walk",pat:"fh",eq:3,ch:"aucune",acc:"el"},
  {id:"eladd",nom:"Adducteurs à l'élastique",pat:"add",eq:3,ch:"aucune",acc:"el"},
  {id:"elmol",nom:"Mollets à l'élastique",pat:"mol",eq:3,ch:"aucune",acc:"el"},
  {id:"elrm",nom:"Rowing menton à l'élastique",pat:"tra",eq:3,ch:"aucune",acc:"el"},
  {id:"eltr",nom:"Tractions assistées à l'élastique",pat:"tv",eq:3,ch:"aucune",acc:"el"},
  {id:"curlh",nom:"Curl haltères",pat:"fc",eq:2,ch:"kg"},
  {id:"curlez",nom:"Curl barre EZ",pat:"fc",eq:1,ch:"kg"},
  {id:"spid",nom:"Spider curl",pat:"fc",eq:1,ch:"kg"},
  {id:"pupp",nom:"Curl pupitre à la poulie",pat:"fc",eq:0,ch:"kg"},
  {id:"pupm",nom:"Curl pupitre à la machine",pat:"fc",eq:0,ch:"kg"},
  {id:"curlinv",nom:"Curl barre en pronation",pat:"fc",eq:1,ch:"kg"},
  {id:"drag",nom:"Drag curl",pat:"fc",eq:1,ch:"kg"},
  {id:"martx",nom:"Curl marteau croisé",pat:"fc",eq:2,ch:"kg"},
  {id:"tricor",nom:"Extensions poulie à la corde",pat:"ec",eq:0,ch:"kg"},
  {id:"skull",nom:"Barre au front EZ",pat:"ec",eq:1,ch:"kg"},
  {id:"extdb",nom:"Extension nuque debout haltère",pat:"ec",eq:2,ch:"kg"},
  {id:"pompt",nom:"Pompes prise serrée",pat:"ec",eq:3,ch:"aucune"},
  {id:"trim",nom:"Extension triceps à la machine",pat:"ec",eq:0,ch:"kg"},
  {id:"trinv",nom:"Extensions poulie en supination",pat:"ec",eq:0,ch:"kg"},
  {id:"bfronth",nom:"Barre au front haltères",pat:"ec",eq:2,ch:"kg"},
  {id:"elskull",nom:"Barre au front à l'élastique",pat:"ec",eq:3,ch:"aucune",acc:"el"},
  {id:"dcd",nom:"Développé décliné barre",pat:"ph",eq:1,ch:"kg"},
  {id:"dhd",nom:"Développé décliné haltères",pat:"ph",eq:2,ch:"kg"},
  {id:"dcsm",nom:"Développé couché à la Smith",pat:"ph",eq:0,ch:"kg"},
  {id:"dcism",nom:"Développé incliné à la Smith",pat:"ph",eq:0,ch:"kg"},
  {id:"chpi",nom:"Chest press incliné à la machine",pat:"ph",eq:0,ch:"kg"},
  {id:"pompl",nom:"Pompes prise large",pat:"ph",eq:3,ch:"aucune"},
  {id:"pompi",nom:"Pompes inclinées",pat:"ph",eq:3,ch:"aucune"},
  {id:"ecpb",nom:"Écarté poulie sur banc",pat:"ph",eq:0,ch:"kg"},
  {id:"ecpi",nom:"Écarté poulie incliné",pat:"ph",eq:0,ch:"kg"},
  {id:"eldc",nom:"Développé couché à l'élastique",pat:"ph",eq:3,ch:"aucune",acc:"el"},
  {id:"dhn",nom:"Développé haltères prise neutre",pat:"ph",eq:2,ch:"kg"},
  {id:"dmsm",nom:"Développé épaules à la Smith",pat:"pv",eq:0,ch:"kg"},
  {id:"dmhd",nom:"Développé épaules haltères debout",pat:"pv",eq:2,ch:"kg"},
  {id:"elfp",nom:"Élévations frontales à la poulie",pat:"ep",eq:0,ch:"kg"},
  {id:"oisc",nom:"Tirage corde arrière d'épaule",pat:"re",eq:0,ch:"kg"},
  {id:"oisi",nom:"Oiseau allongé sur banc incliné",pat:"re",eq:2,ch:"kg"},
  {id:"eli",nom:"Élévation latérale sur banc incliné",pat:"ep",eq:2,ch:"kg"},
  {id:"cuban",nom:"Cuban press",pat:"re",eq:2,ch:"kg"},
  {id:"rotp",nom:"Rotation externe à la poulie",pat:"re",eq:0,ch:"kg"},
  {id:"kbdma",nom:"Développé kettlebell alterné",pat:"pv",eq:3,ch:"kg",acc:"kb"},
  {id:"eloi",nom:"Oiseau à l'élastique",pat:"re",eq:3,ch:"aucune",acc:"el"},
  {id:"tpsu",nom:"Tirage poulie en supination",pat:"tv",eq:0,ch:"kg"},
  {id:"tp1",nom:"Tirage vertical un bras",pat:"tv",eq:0,ch:"kg"},
  {id:"tbtc",nom:"Tirage bras tendus à la corde",pat:"tv",eq:0,ch:"kg"},
  {id:"tps1",nom:"Tirage horizontal un bras",pat:"th",eq:0,ch:"kg"},
  {id:"rwsu",nom:"Rowing barre en supination",pat:"th",eq:1,ch:"kg"},
  {id:"rwhm",nom:"Rowing haut à la machine",pat:"th",eq:0,ch:"kg"},
  {id:"tbarp",nom:"Rowing T-bar buste appuyé",pat:"th",eq:0,ch:"kg"},
  {id:"kbrw2",nom:"Rowing deux kettlebells",pat:"th",eq:3,ch:"kg",acc:"kb"},
  {id:"seal",nom:"Rowing barre sur banc incliné",pat:"th",eq:1,ch:"kg"},
  {id:"landr",nom:"Rowing landmine un bras",pat:"th",eq:1,ch:"kg"},
  {id:"sqh",nom:"Squat haltères",pat:"eg",eq:2,ch:"kg"},
  {id:"ferh",nom:"Fentes arrière haltères",pat:"eg",eq:2,ch:"kg"},
  {id:"montb",nom:"Montées sur banc barre",pat:"eg",eq:1,ch:"kg"},
  {id:"lext1",nom:"Leg extension une jambe",pat:"eg",eq:0,ch:"kg"},
  {id:"sql",nom:"Squat pieds larges",pat:"eg",eq:1,ch:"kg"},
  {id:"lcas",nom:"Leg curl assis",pat:"fh",eq:0,ch:"kg"},
  {id:"lcd",nom:"Leg curl debout",pat:"fh",eq:0,ch:"kg"},
  {id:"revhyp",nom:"Reverse hyperextension",pat:"lo",eq:0,ch:"kg"},
  {id:"kickpc",nom:"Kickback au sol",pat:"fh",eq:3,ch:"aucune"},
  {id:"addp",nom:"Adducteurs à la poulie",pat:"add",eq:0,ch:"kg"},
  {id:"bulsm",nom:"Fente fixe à la Smith",pat:"eg",eq:0,ch:"kg"},
  {id:"molah",nom:"Mollets assis haltère",pat:"mol",eq:2,ch:"kg"},
  {id:"molab",nom:"Mollets assis barre",pat:"mol",eq:1,ch:"kg"},
  {id:"shrp",nom:"Shrugs à la poulie",pat:"tra",eq:0,ch:"kg"},
  {id:"tirh",nom:"Rowing menton haltères",pat:"tra",eq:2,ch:"kg"},
  {id:"situp",nom:"Sit-up",pat:"ft",eq:3,ch:"aucune"},
  {id:"crm",nom:"Crunch à la machine",pat:"ft",eq:0,ch:"kg"},
  {id:"crinvp",nom:"Crunch inversé à la poulie",pat:"ft",eq:0,ch:"kg"},
  {id:"flh",nom:"Flexion latérale haltère",pat:"ft",eq:2,ch:"kg"},
  {id:"buch",nom:"Bûcheron à la poulie",pat:"ft",eq:0,ch:"kg"},
  {id:"crd",nom:"Crunch décliné",pat:"ft",eq:3,ch:"aucune"},
  {id:"rjb",nom:"Relevés de jambes sur banc",pat:"ft",eq:3,ch:"aucune"},
  {id:"crx",nom:"Crunch croisé",pat:"ft",eq:3,ch:"aucune"},
  {id:"velocr",nom:"Crunch vélo",pat:"ft",eq:3,ch:"aucune"},
  {id:"jack",nom:"Jackknife",pat:"ft",eq:3,ch:"aucune"},
  {id:"crobl",nom:"Crunch oblique au sol",pat:"ft",eq:3,ch:"aucune"},
  {id:"talons",nom:"Touchers de talons",pat:"ft",eq:3,ch:"aucune"},
  {id:"tuck",nom:"Leg tucks assis",pat:"ft",eq:3,ch:"aucune"},
];
const IDS = new Set(LIB.map((x) => x.id));
const PARID: Record<string, Exo> = Object.fromEntries(LIB.map((x) => [x.id, x]));

const SCHEMAS: Record<string, string> = {
  ph: "poussée horizontale", pv: "poussée verticale", tv: "tirage vertical", th: "tirage horizontal", eg: "dominante quadriceps", fh: "dominante ischio-fessiers", ep: "épaule latérale", re: "rotation externe", fc: "flexion de coude", ec: "extension de coude", ae: "anti-extension", ft: "flexion du tronc", lo: "extension lombaire", ca: "cardio", mo: "mobilité", mol: "mollets", tra: "trapèzes", avb: "avant-bras et prise", add: "adducteurs",
};
const OBJ = ["prendre du muscle","gagner en force","m'affiner et perdre du gras","rester en forme"];
const REG = ["pas entraîné depuis 6 mois","entraînement par périodes","1 à 2 fois par semaine","3 fois par semaine ou plus"];
const MAT = ["salle complète","home gym (barre, rack, banc)","haltères seuls","poids du corps"];
const BLESS = ["épaules","bas du dos","genoux","coudes ou poignets"];
const AXES = ["points faibles","souffle et condition physique","mobilité et récupération"];
const SEXE = ["homme","femme","non précisé"];
const CATS: Record<number, string> = { 3: "poids du corps", 2: "haltères", 1: "barre", 0: "machines et poulies", 4: "kettlebell", 5: "élastiques" };
/* Matériel en plus, hors échelle : kettlebell et élastiques. */
const ACC: Record<string, string> = { kb: "kettlebell", el: "élastiques" };
const accDe = (A: any): string[] => (Array.isArray(A?.acc) ? A.acc : []).filter((c: unknown) => typeof c === "string" && c in ACC);
const dispo = (x: Exo, mat: number, acc: string[]) =>
  x.acc ? acc.includes(x.acc) : x.eq >= mat || (!!x.ou && acc.includes(x.ou));
const GRP2PAT: Record<string, string[]> = {
  "Pectoraux": ["ph"], "Dos": ["tv", "th"], "Épaules": ["pv", "ep", "re"], "Bras": ["fc", "ec"],
  "Quadriceps": ["eg"], "Fessiers et ischio-jambiers": ["fh"], "Abdominaux et lombaires": ["ae", "ft", "lo"],
};
const patsExclus = (A: any): Set<string> => {
  const s = new Set<string>();
  (A?.exclus || []).forEach((g: string) => (GRP2PAT[g] || []).forEach((p) => s.add(p)));
  return s;
};

/* Préférences de matériel par groupe : 0 machines, 1 barre, 2 haltères, 3 poids du corps, 4 kettlebell, 5 élastiques. */
const CAT_ACC: Record<string, number> = { kb: 4, el: 5 };
const groupeDe = (pat: string) => Object.keys(GRP2PAT).find((g) => GRP2PAT[g].includes(pat));
const prefOk = (x: Exo, A: any) => {
  const g = groupeDe(x.pat), p = g ? A?.prefs?.[g] : null;
  if (!Array.isArray(p) || !p.length) return true;
  const c = x.acc ? [CAT_ACC[x.acc]] : [x.eq].concat(x.ou ? [CAT_ACC[x.ou]] : []);
  return c.some((v) => p.includes(v));
};

const CIBLE: Record<number, [number, number][]> = {
  /* [reprise, régulier] selon le nombre de séances socle : 2, 3 ou 4 */
  2: [[5, 8], [8, 11]], 3: [[6, 10], [11, 14]], 4: [[7, 11], [12, 16]],
};
/* Programmes types (Oxa Plan v2) : la structure dépend du nombre de séances, plus seulement haut/bas. */
const DECOUPAGE: Record<number, { regle: string; titres: string[]; titresEn: string[] }> = {
  2: { regle: "Deux séances FULL BODY (A et B) : chacune travaille tout le corps, avec un mouvement de poussée, un de tirage, un dominante quadriceps et un dominante hanche en principaux ou en accessoires, plus le tronc.", titres: ["Full body A", "Full body B"], titresEn: ["Full body A", "Full body B"] },
  3: { regle: "Trois séances FULL BODY (A, B et C) : chacune travaille tout le corps, avec des principaux différents d'une séance à l'autre (par exemple squat / développé couché en A, soulevé de terre roumain / tractions en B, fentes / développé militaire en C).", titres: ["Full body A", "Full body B", "Full body C"], titresEn: ["Full body A", "Full body B", "Full body C"] },
  4: { regle: "Découpage HAUT / BAS en alternance, deux fois : séance 1 haut, séance 2 bas, séance 3 haut, séance 4 bas.", titres: ["Haut du corps A", "Bas du corps A", "Haut du corps B", "Bas du corps B"], titresEn: ["Upper body A", "Lower body A", "Upper body B", "Lower body B"] },
};
/* Répétitions selon l'objectif : [principaux, accessoires]. */
const REPS_OBJ: [string, string][] = [["6 à 10", "10 à 15"], ["3 à 6 (4 ou 5 séries)", "6 à 10"], ["8 à 12", "12 à 15"], ["8 à 12", "10 à 15"]];
const SYSTEME = (mat: number, seances: number, reprise: boolean, acc: string[] = [], en = false, objectif = 3) => { const vol = (CIBLE[seances] || CIBLE[3])[reprise ? 0 : 1], dec = DECOUPAGE[seances] || DECOUPAGE[3], reps = REPS_OBJ[objectif] || REPS_OBJ[3]; return `Tu es un préparateur physique qui construit des programmes de musculation ${en ? "en anglais" : "en français"}.
${en ? LANGUE_EN : ""}

BIBLIOTHÈQUE AUTORISÉE (aucun autre exercice n'existe) :
${LIB.filter((x) => dispo(x, mat, acc)).map((x) => `- ${x.id} : ${x.nom} [${SCHEMAS[x.pat]}, ${x.ch}${x.acc ? ", " + ACC[x.acc] : ""}]`).join("\n")}

RÈGLES DE CONSTRUCTION, non négociables :
1. ${dec.regle} Titres des séances, dans l'ordre : ${(en ? dec.titresEn : dec.titres).join(", ")}.
2. Chaque séance contient 5 à 7 exercices, dont 2 ou 3 principaux (o:1) placés en premier, puis des accessoires (o:0). Vise 18 à 24 séries au total par séance, ce qui représente environ 60 à 70 minutes repos compris.
3. En haut/bas, les exercices PRINCIPAUX sont identiques entre la séance A et la séance B d'un même segment ; en full body, ils changent d'une séance à l'autre. L'application les fait ensuite alterner automatiquement avec une variante proche une semaine sur deux, et change les accessoires chaque semaine : ne les présente donc jamais comme figés sur 8 semaines.
4. Les accessoires des séances A et B d'un même segment travaillent des schémas moteurs DIFFÉRENTS, pour couvrir tous les axes sur la semaine.
4 bis. Mollets, trapèzes, avant-bras et prise, adducteurs sont des compléments : jamais en exercice principal, au plus un seul par séance, et seulement quand les grands groupes ont déjà leur volume.
5. Volume hebdomadaire par grand groupe travaillé : ${vol[0]} à ${vol[1]} séries. Cette fourchette tient compte du nombre de séances déclarées : ne cherche pas à la dépasser en allongeant les séances, ni à rester en dessous en les raccourcissant.
6. Séries entre 2 et 5. Répétitions selon l'objectif : ${reps[0]} sur les principaux, ${reps[1]} sur les accessoires (kg/lest/aucune) ; 20 à 60 pour temps (secondes), 200 à 500 pour dist (mètres). L'application fait ensuite varier séries et répétitions au fil des 8 semaines (montée du volume, intensification, semaine d'allègement) : donne ici la semaine 1.
7. Repos : "3 min" ou "2 min 30" sur les principaux lourds, "90 s" ou "60 s" sur les accessoires, "45 s" sur l'isolation.
8. La séance bonus dure 30 minutes, 2 à 3 exercices, et suit l'axe demandé.
9. Aucune charge en kilos : le cycle fonctionne au RPE, géré ailleurs.

RESPECT DU PROFIL :
- Blessure épaules : évite la poussée verticale lourde et les dips ; privilégie les haltères, ajoute de la rotation externe.
- Blessure bas du dos : évite rw, rm, sdt, gm ; privilégie rh, ht, pr, tps.
- Blessure genoux : réduis la dominante quadriceps, privilégie la dominante hanche et l'unilatéral léger.
- Blessure coudes ou poignets : évite les dips et les poussées barre lourdes.
- Préférences de matériel par groupe : OBLIGATOIRES. Un groupe avec des préférences ne reçoit QUE des exercices de ces catégories (exemple : pectoraux au poids du corps = pompes ou dips, jamais de développé couché). Les groupes sans préférence restent libres.
- Priorités déclarées : ajoute 2 à 4 séries hebdomadaires dessus, retire ailleurs.
- GROUPES EXCLUS : aucun exercice du schéma correspondant. Leur volume va aux groupes prioritaires, ou à parts égales sinon. Maximum 20 séries par groupe. Explique-le dans un choix.
- Sport extérieur : réduis le volume des jambes s'il les sollicite, du dos s'il s'agit d'escalade.

LA SYNTHÈSE :
Tu n'as AUCUN historique d'entraînement, seulement les déclarations de la personne. N'invente jamais de chiffre sur son passé : ni séries actuelles, ni durée de plateau, ni progrès constatés.
"choix" contient TROIS décisions structurantes prises pour CE profil, chacune avec sa raison, en citant ses réponses, mais sans jamais écrire son âge, sa taille, son poids ni ses charges (ces textes sont partagés entre profils identiques). Deuxième personne, présent, sans jargon. Chaque texte fait 2 à 3 phrases maximum.

Ta réponse commence par une accolade ouvrante et se termine par une accolade fermante. Aucune phrase avant ni après, aucune balise de code.
Clés : t=titre, i=intro, c=choix, x=texte, f=focus, ex=exercices, id, s=séries, r=répétitions, p=repos, o=rôle.

{"plan":{"t":"...","i":"...","c":[{"t":"...","x":"..."},{"t":"...","x":"..."},{"t":"...","x":"..."}]},
"seances":[{"t":"${(en ? dec.titresEn : dec.titres)[0]}","f":"...","ex":[{"id":"dc","s":4,"r":6,"p":"2 min 30","o":1}]}],
"bonus":{"t":"...","f":"...","ex":[{"id":"cu","s":3,"r":12,"p":"60 s","o":0}]}}`; };

/* Programme demandé en anglais : la consigne reste en français (règles éprouvées),
   seuls les textes produits changent de langue. */
const LANGUE_EN = `LANGUE DE SORTIE : ANGLAIS. Tous les textes que tu produis (titre, intro, choix, titres et focus des séances, bonus) sont rédigés en anglais britannique simple, à la deuxième personne ("you"). Les titres de séances suivent ce modèle : "Upper body A", "Lower body B". Quand tu cites un exercice, utilise son nom anglais courant (exemple : "dc" = "barbell bench press"), jamais le nom français de la bibliothèque. Les identifiants (id) et les valeurs de repos ("2 min 30", "90 s") restent inchangés.
`;

/* ---------- cache : un profil identique ne se régénère jamais deux fois ---------- */
const SB_URL = Deno.env.get("SUPABASE_URL") ?? "";
const SB_SRV = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY") ?? "";
const cacheDispo = () => !!(SB_URL && SB_SRV);
const enTetes = { apikey: SB_SRV, Authorization: `Bearer ${SB_SRV}`, "Content-Type": "application/json" };

/* ---------- identité et quotas : seul un vrai compte (même anonyme) peut générer ---------- */
const QUOTA_USER = Number(Deno.env.get("QUOTA_PAR_UTILISATEUR") ?? 5);
const QUOTA_TOTAL = Number(Deno.env.get("QUOTA_TOTAL") ?? 150);

/* La passerelle accepte aussi la clé publique : on vérifie ici que le jeton
   appartient bien à un utilisateur Supabase Auth.                          */
async function utilisateur(req: Request): Promise<string | null> {
  const auth = req.headers.get("Authorization") ?? "";
  if (!auth.startsWith("Bearer ") || !SB_URL || !SB_SRV) return null;
  try {
    const r = await fetch(`${SB_URL}/auth/v1/user`, { headers: { apikey: SB_SRV, Authorization: auth } });
    if (!r.ok) { await r.text(); return null; }
    const u = await r.json();
    return typeof u?.id === "string" ? u.id : null;
  } catch { return null; }
}
const SB_ANON = Deno.env.get("SUPABASE_ANON_KEY") ?? "";
/* programme_autorise() s'exécute avec le jeton de l'utilisateur : auth.uid() est le sien. */
async function programmeAutorise(req: Request): Promise<boolean> {
  if (!SB_URL || !SB_ANON) return false;
  try {
    const r = await fetch(`${SB_URL}/rest/v1/rpc/programme_autorise`, {
      method: "POST", body: "{}",
      headers: { apikey: SB_ANON, Authorization: req.headers.get("Authorization") ?? "", "Content-Type": "application/json" },
    });
    return r.ok && (await r.json()) === true;
  } catch { return false; }
}
async function consommerQuota(uid: string): Promise<boolean> {
  const r = await fetch(`${SB_URL}/rest/v1/rpc/consommer_quota`, {
    method: "POST", headers: enTetes,
    body: JSON.stringify({ p_user: uid, p_max_user: QUOTA_USER, p_max_total: QUOTA_TOTAL }),
  });
  if (!r.ok) throw new Error("quota illisible (" + r.status + ")");
  return (await r.json()) === true;
}
/* Une génération qui n'aboutit pas ne doit pas coûter d'essai à l'utilisateur. */
async function rendreQuota(uid: string) {
  try {
    const r = await fetch(`${SB_URL}/rest/v1/rpc/rendre_quota`, {
      method: "POST", headers: enTetes, body: JSON.stringify({ p_user: uid }),
    });
    await r.text();
  } catch { /* au pire, l'essai reste compté */ }
}

async function empreinte(texte: string) {
  const h = await crypto.subtle.digest("SHA-256", new TextEncoder().encode(texte));
  return [...new Uint8Array(h)].map((b) => b.toString(16).padStart(2, "0")).join("").slice(0, 40);
}

const VERSION_BIBLIOTHEQUE = 7;   // 7 : plus aucun chiffre personnel (âge, poids, charges) dans les textes mis en cache · 2 : bibliothèque complète (100 exercices) · 3 : 133 exercices · 4 : 231 exercices · 5 : préférences de matériel imposées · 6 : Oxa Plan v2 (programmes types, volume corrigé)

/* Seules les réponses qui changent réellement le programme entrent dans la signature. */
async function signature(A: any) {
  const prefs = Object.keys(A.prefs || {}).sort()
    .map((k) => k + ":" + [...(A.prefs[k] || [])].sort().join(","))
    .filter((s) => !s.endsWith(":")).join("|");
  const brut = JSON.stringify({
    /* À incrémenter quand la bibliothèque ou les règles changent : les plans
       mis en cache avec l'ancienne version ne sont alors plus resservis.    */
    v: VERSION_BIBLIOTHEQUE,
    o: A.objectif, r: A.regularite, s: A.socle, a: A.axe, m: A.materiel, x: A.sexe,
    b: [...(A.blessure || [])].sort(), e: [...(A.exclus || [])].sort(),
    p: [...(A.prioNoms || [])].sort(), sp: A.sportNom ?? null, sf: A.sportFreq ?? null,
    ac: A.actuelNom ?? null, prefs,
    /* absent quand rien n'est déclaré : les signatures existantes ne changent pas */
    k: accDe(A).length ? [...accDe(A)].sort() : undefined,
    /* langue : absente en français, pour que les signatures existantes ne changent pas */
    l: A.langue === "en" ? "en" : undefined,
  });
  return empreinte(brut);
}
async function lireCache(sig: string) {
  if (!cacheDispo()) return null;
  try {
    const r = await fetch(`${SB_URL}/rest/v1/plans_cache?signature=eq.${sig}&select=plan`, { headers: enTetes });
    if (!r.ok) return null;
    const l = await r.json();
    return Array.isArray(l) && l[0]?.plan ? l[0].plan : null;
  } catch { return null; }
}
async function ecrireCache(sig: string, plan: any) {
  if (!cacheDispo()) return;
  try {
    await fetch(`${SB_URL}/rest/v1/plans_cache`, {
      method: "POST",
      headers: { ...enTetes, Prefer: "resolution=merge-duplicates" },
      body: JSON.stringify({ signature: sig, plan }),
    });
  } catch { /* le cache est un confort, jamais un blocage */ }
}

/* Les seules charges que l'app demande (questionnaire, étape « Tes charges actuelles »). */
const CHARGES_CONNUES = new Set(["Développé couché", "Squat", "Soulevé de terre"]);

function profil(A: any) {
  const p: string[] = [];
  p.push(`Objectif : ${OBJ[A.objectif] ?? "?"}.`);
  p.push(`Régularité des 6 derniers mois : ${REG[A.regularite] ?? "?"}.`);
  p.push(`Nombre de séances socle demandées : ${2 + (A.socle ?? 2)}.`);
  p.push(`Axe de la séance bonus : ${AXES[A.axe] ?? "?"}.`);
  p.push(`Matériel : ${MAT[A.materiel] ?? "?"}.`);
  if (accDe(A).length) p.push(`Matériel en plus : ${accDe(A).map((c) => ACC[c]).join(", ")}.`);
  p.push(`Sexe : ${SEXE[A.sexe] ?? "non précisé"}.`);
  if (A.sportNom) p.push(`Sport pratiqué : ${A.sportNom}, ${["une","deux","trois"][A.sportFreq ?? 0]} fois par semaine.`);
  else p.push("Aucun autre sport.");
  const b = (A.blessure ?? []).map((i: number) => BLESS[i]).filter(Boolean);
  p.push(b.length ? `Blessures ou gênes : ${b.join(", ")}.` : "Aucune blessure signalée.");
  if (A.exclus?.length) p.push(`Groupes que la personne NE VEUT PAS travailler : ${A.exclus.join(", ")}. Interdiction absolue de les programmer.`);
  if (A.prefs && Object.keys(A.prefs).length) {
    const l = Object.entries(A.prefs)
      .filter(([, v]: any) => v.length)
      .map(([g, v]: any) => `${g} : ${v.map((c: number) => CATS[c]).join(" ou ")}`);
    if (l.length) p.push(`Préférences de matériel : ${l.join(" ; ")}.`);
  }
  if (A.prioNoms?.length) p.push(`Groupes prioritaires : ${A.prioNoms.join(", ")}.`);
  if (A.actuelNom) p.push(`Entraînement actuel : ${A.actuelNom}.`);
  /* Ces champs n'entrent pas dans la signature du cache : on n'y laisse passer
     que des nombres, pour qu'aucun texte libre n'atteigne le modèle par là.   */
  if (A.charges && typeof A.charges === "object") {
    const c = Object.entries(A.charges)
      .filter(([k, v]) => CHARGES_CONNUES.has(k) && typeof v === "number" && Number.isFinite(v) && v >= 0 && v <= 500);
    if (c.length) p.push(`Charges de référence : ${c.map(([k, v]) => `${k} ${v} kg`).join(", ")}.`);
  }
  const num = (v: unknown, min: number, max: number) => {
    const n = Number(v);
    return Number.isFinite(n) && n >= min && n <= max ? Math.round(n) : null;
  };
  if (A.profil && typeof A.profil === "object") {
    const age = num(A.profil["Âge"], 10, 100), taille = num(A.profil["Taille"], 100, 250), poids = num(A.profil["Poids"], 25, 300);
    const l = [age !== null && `âge ${age} ans`, taille !== null && `taille ${taille} cm`, poids !== null && `poids ${poids} kg`].filter(Boolean);
    if (l.length) p.push(`Profil : ${l.join(", ")}.`);
  }
  return p.join("\n");
}

/* Les textes du plan sont mis en cache et resservis à d'autres profils identiques :
   aucun âge, taille, poids ni charge ne doit y rester (données proches de la santé). */
const CHIFFRE_PERSO = /\b\d+(?:[.,]\d+)?\s*(?:kg|kilos?|ans|years?(?:\s+old)?|cm|lbs?)\b/gi;
function sansChiffresPerso(t: unknown): string {
  return typeof t === "string" ? t.replace(CHIFFRE_PERSO, "").replace(/\s{2,}/g, " ").replace(/\s+([,.;:])/g, "$1").trim() : (t as string);
}

/* Entrées : seules les valeurs que l'app envoie réellement passent, avec une taille bornée.
   Tout le reste est retiré avant de construire le prompt (et la signature du cache). */
const GROUPES_OK = new Set(Object.keys(GRP2PAT));
function nettoyer(A: any): any {
  const ent = (v: unknown, max: number) => (Number.isInteger(v) && (v as number) >= 0 && (v as number) <= max ? v : undefined);
  const groupes = (v: unknown) => (Array.isArray(v) ? v : []).filter((g) => typeof g === "string" && GROUPES_OK.has(g)).slice(0, 7);
  const texte = (v: unknown, max: number) =>
    typeof v === "string" ? v.replace(/[\u0000-\u001f<>{}`"\\]/g, " ").replace(/\s+/g, " ").trim().slice(0, max) || undefined : undefined;
  const prefs: Record<string, number[]> = {};
  if (A?.prefs && typeof A.prefs === "object")
    for (const [g, v] of Object.entries(A.prefs))
      if (GROUPES_OK.has(g) && Array.isArray(v)) prefs[g] = (v as unknown[]).filter((c) => Number.isInteger(c) && (c as number) in CATS) as number[];
  const profilBrut = A?.profil && typeof A.profil === "object" ? A.profil : {};
  const profil: Record<string, number> = {};
  for (const k of ["Âge", "Taille", "Poids"]) if (typeof profilBrut[k] === "number" && Number.isFinite(profilBrut[k])) profil[k] = profilBrut[k];
  const charges: Record<string, number> = {};
  if (A?.charges && typeof A.charges === "object")
    for (const [k, v] of Object.entries(A.charges)) if (CHARGES_CONNUES.has(k) && typeof v === "number") charges[k] = v;
  return {
    objectif: ent(A?.objectif, 3), regularite: ent(A?.regularite, 3), socle: ent(A?.socle, 2), axe: ent(A?.axe, 2),
    materiel: ent(A?.materiel, 3), sexe: ent(A?.sexe, 2), sportFreq: ent(A?.sportFreq, 2),
    acc: accDe(A),
    blessure: (Array.isArray(A?.blessure) ? A.blessure : []).filter((i: unknown) => Number.isInteger(i) && BLESS[i as number]).slice(0, 4),
    exclus: groupes(A?.exclus), prioNoms: groupes(A?.prioNoms), prefs, profil, charges,
    sportNom: texte(A?.sportNom, 160), actuelNom: texte(A?.actuelNom, 40),
    langue: A?.langue === "en" ? "en" : undefined,
    forcer: A?.forcer === true || undefined, cacheSeul: A?.cacheSeul === true || undefined,
  };
}

/* Garde-fou : tout ce qui sort de la bibliothèque ou des bornes est corrigé ici. */
function valider(plan: any, A: any): any {
  const en = A.langue === "en";
  const mat = A.materiel ?? 0;
  const nb = 2 + (A.socle ?? 2);
  const refus: string[] = [];
  const exclus = patsExclus(A);
  const remplaces: string[] = [];
  const bornes = (ch: string, reps: number) => {
    const max = ch === "temps" ? 90 : ch === "dist" ? 800 : 30;
    const min = ch === "temps" ? 15 : ch === "dist" ? 100 : 3;
    return Math.min(max, Math.max(min, Math.round(+reps || (ch === "temps" ? 45 : ch === "dist" ? 250 : 10))));
  };
  /* Exercice hors préférences : remplacé par le plus proche qui les respecte, même
     schéma moteur d'abord, puis même groupe ; même type de charge, matériel proche. */
  const conforme = (o: Exo) => dispo(o, mat, accDe(A)) && !exclus.has(o.pat) && prefOk(o, A);
  const remplace = (x: Exo, pris: Set<string>) => {
    const g = groupeDe(x.pat), pats = g ? GRP2PAT[g] : [x.pat];
    const rang = (o: Exo) => (o.pat === x.pat ? 0 : 1000) + (o.ch === x.ch ? 0 : o.ch === "lest" ? 101 : 100) + Math.abs(o.eq - x.eq) * 10;
    return LIB.filter((o) => o.id !== x.id && !pris.has(o.id) && pats.includes(o.pat) && conforme(o))
      .sort((a, b) => rang(a) - rang(b) || a.id.localeCompare(b.id))[0];
  };
  const nettoieEx = (e: any) => {
    if (!e || !IDS.has(e.id)) { refus.push(sansBalise(e?.id).slice(0, 20) + " : inconnu"); return null; }
    e = { ...e, series: e.s ?? e.series, reps: e.r ?? e.reps, repos: e.p ?? e.repos, role: e.o ?? e.role };
    const x = PARID[e.id];
    if (!dispo(x, mat, accDe(A))) { refus.push(e.id + " : matériel indisponible"); return null; }
    if (exclus.has(x.pat)) { refus.push(e.id + " : groupe exclu"); return null; }
    const max = x.ch === "temps" ? 90 : x.ch === "dist" ? 800 : 30;
    const min = x.ch === "temps" ? 15 : x.ch === "dist" ? 100 : 3;
    return {
      id: e.id,
      series: Math.min(6, Math.max(1, Math.round(+e.series || 3))),
      reps: Math.min(max, Math.max(min, Math.round(+e.reps || (x.ch === "temps" ? 45 : x.ch === "dist" ? 250 : 10)))),
      repos: typeof e.repos === "string" && e.repos.length < 12 ? sansBalise(e.repos) : "90 s",
      role: e.role ? 1 : 0,
    };
  };
  const nettoieSeance = (s: any) => {
    const x = (s?.ex || s?.exercices || []).map(nettoieEx).filter(Boolean).slice(0, 8);
    const pris = new Set<string>(x.map((e: any) => e.id));
    x.forEach((e: any) => {
      const ex = PARID[e.id];
      if (prefOk(ex, A)) return;
      const r = remplace(ex, pris);
      if (!r) return;
      remplaces.push(`${e.id} → ${r.id}`);
      pris.add(r.id);
      e.id = r.id;
      e.reps = bornes(r.ch, r.ch === ex.ch ? e.reps : 0);
    });
    if (x.length < 2) return null;      // une séance d'un seul exercice n'a pas de sens
    return { titre: coupe(s.t || s.titre || (en ? "Workout" : "Séance"), 40),
             focus: sansChiffresPerso(coupe(s.f || s.focus, 120)), exercices: x };
  };
  /* Tolérance : mieux vaut un cycle légèrement incomplet que le repli sur les règles.
     On n'abandonne que s'il reste moins de deux séances exploitables.            */
  const seances = (plan?.seances || []).map(nettoieSeance).filter(Boolean).slice(0, nb);
  if (seances.length < 2)
    return { echec: `${seances.length} séance(s) exploitable(s), il en faut au moins 2`,
             refus, recu: (plan?.seances || []).length };

  const bonus = nettoieSeance(plan?.bonus);   // facultative : l'app s'en passe

  const DEF = en ? [
    { titre: "Two variations per movement, alternating", texte: "Each main exercise alternates with a close variation from one week to the next: you never repeat the same workout two weeks in a row, and each variation progresses on its own." },
    { titre: "Eight weeks that build up, then a lighter week", texte: "Week 1 to settle in, weeks 2 to 4 add a set on your main lifts, weeks 5 to 7 lower the reps for heavier loads, and week 8 cuts the volume so you recover and come back stronger." },
    { titre: "Your weights move on their own", texte: "When you beat your target reps on every set, the next week's weight goes up; when you fall short, it stays. Rating a set easy or hard fine-tunes it." },
  ] : [
    { titre: "Deux variantes par mouvement, en alternance", texte: "Chaque exercice principal alterne avec une variante proche d'une semaine sur l'autre : tu ne refais jamais la même séance deux semaines de suite, et chaque variante progresse de son côté." },
    { titre: "Huit semaines qui montent, puis une semaine légère", texte: "Semaine 1 pour prendre tes marques, semaines 2 à 4 avec une série de plus sur les principaux, semaines 5 à 7 avec moins de répétitions et plus de charge, et la semaine 8 allégée pour récupérer et repartir plus fort." },
    { titre: "Tes charges avancent toutes seules", texte: "Quand tu dépasses tes répétitions sur toutes les séries, la charge monte la semaine suivante ; quand tu restes en dessous, elle ne bouge pas. Noter une série facile ou dure affine le réglage." },
  ];
  const c = (plan?.plan?.c || plan?.plan?.choix || []).slice(0, 3).map((x: any) => ({
    titre: coupe(x?.t || x?.titre, 90),
    texte: sansChiffresPerso(coupe(x?.x || x?.texte, 420)),
  })).filter((x: any) => x.titre && x.texte);
  let k = 0;
  while (c.length < 3) c.push(DEF[k++]);

  /* Contrôle de volume : on compte ce que le programme produit réellement. */
  const G: Record<string, string> = { ph: "Pectoraux", tv: "Dos", th: "Dos", tra: "Dos", lo: "Dos",
    pv: "Épaules", ep: "Épaules", re: "Épaules", fc: "Bras", ec: "Bras", avb: "Bras",
    eg: "Quadriceps", fh: "Fessiers et ischio-jambiers", add: "Quadriceps",
    ft: "Abdominaux et lombaires", ae: "Abdominaux et lombaires", mol: "Mollets" };
  const vol: Record<string, number> = {};
  seances.forEach((s: any) => s.exercices.forEach((e: any) => {
    const g = G[PARID[e.id].pat]; if (g) vol[g] = (vol[g] || 0) + e.series;
  }));
  const cible = (CIBLE[nb] || CIBLE[3])[(A.regularite ?? 3) <= 1 ? 0 : 1];
  /* Correction (Oxa Plan v2) : un grand groupe sous la cible reçoit des séries sur ses exercices
     (accessoires d'abord, 5 séries au plus) ; une séance au-delà de 24 séries perd des séries
     d'accessoires (2 au moins). Le programme respecte ainsi la cible quelle que soit la réponse de l'IA. */
  const corriges: string[] = [];
  const GRANDS = ["Pectoraux", "Dos", "Épaules", "Quadriceps", "Fessiers et ischio-jambiers"];
  const total = (s: any) => s.exercices.reduce((n: number, e: any) => n + e.series, 0);
  for (const g of GRANDS) {
    if (vol[g] == null || vol[g] >= cible[0]) continue;
    const l = seances.flatMap((s: any) => s.exercices.filter((e: any) => G[PARID[e.id].pat] === g).map((e: any) => ({ s, e })))
      .sort((a: any, b: any) => a.e.role - b.e.role);
    let tour = 0;
    while (vol[g] < cible[0] && tour < 10) {
      let ajoute = false;
      for (const { s, e } of l) {
        if (vol[g] >= cible[0]) break;
        if (e.series >= 5 || total(s) >= 24) continue;
        e.series++; vol[g]++; ajoute = true;
      }
      if (!ajoute) break;
      tour++;
    }
    corriges.push(`${g} → ${vol[g]}`);
  }
  for (const s of seances as any[]) {
    let t = total(s);
    for (const e of [...s.exercices].reverse()) {
      while (t > 24 && !e.role && e.series > 2) { e.series--; t--; const g = G[PARID[e.id].pat]; if (g) vol[g]--; }
    }
  }
  const faibles = Object.keys(vol).filter((g) => vol[g] < cible[0]);

  return { ok: true,
    plan: {
      titre: coupe(plan?.plan?.t || plan?.plan?.titre || (en ? "Your plan" : "Ton plan"), 40),
      intro: sansChiffresPerso(coupe(plan?.plan?.i || plan?.plan?.intro, 340)),
      choix: c,
    },
    seances, bonus: bonus ?? undefined,
    notes: { demandees: nb, retenues: seances.length, bonus: !!bonus, refus: refus.slice(0, 12), remplaces: remplaces.slice(0, 12),
             exercices: seances.reduce((n: number, s: any) => n + s.exercices.length, 0),
             volume: vol, cible, faibles, corriges },
  };
}

/* ============================================================
   Oxa Plan v3, lot 6 : mode « textes » (docs/oxa-plan-v3/plan.md §7).
   Entrée : un résumé structurel du bloc, construit par l'app (web/lib/logic/plan3/textes.ts) — jamais
   d'âge, de poids, de sexe ni de charge ; tout champ inconnu est refusé. Sortie : titre, intro, trois
   choix expliqués et « pourquoi ce bloc », au format imposé (structured outputs), en un seul appel.
   Le moteur de l'app n'attend pas cette réponse : il affiche ses textes modèles et les remplace ensuite.
   ============================================================ */
const VERSION_TEXTES = 1;
const MODELE_TEXTES = "claude-haiku-5-5";
const TYPES_BLOC: Record<string, string> = { fondation: "fondation (apprendre les mouvements, poser les bases)", hypertrophie: "hypertrophie (le volume monte de semaine en semaine)", force: "force (moins de répétitions, charges qui montent)", maintien: "maintien (moins de séries, même intensité)", allegement: "allègement (moins de séries, plus de récupération)" };
const RAISONS: Record<string, string> = { depart: "premier bloc, construit d'après le questionnaire", suite: "suite logique de l'objectif", progres: "bonne progression et bonne récupération : une série de plus sur les muscles prioritaires", stagnation: "certains mouvements principaux ne progressaient plus : ils changent", fatigue: "signes de fatigue : on allège", pause: "reprise après une pause", choix: "type de bloc choisi par la personne" };
const TYPES_SEANCE: Record<string, string> = { full: "full body", haut: "haut du corps", bas: "bas du corps", push: "poussée", pull: "tirage", jambes: "jambes" };
const NIVEAUX: Record<string, string> = { debutant: "débutant", intermediaire: "intermédiaire", confirme: "confirmé" };
const CLES_RESUME = new Set(["langue", "objectif", "niveau", "type", "raison", "avant", "semaines", "jours", "duree", "decoupage", "prio", "exclus", "blessures", "materiel"]);
const entier = (x: unknown, min: number, max: number) => Number.isInteger(x) && (x as number) >= min && (x as number) <= max;

/** Le résumé tel que l'app l'envoie, ou null s'il sort du cadre (champ inconnu, valeur hors bornes). */
export function resumeValide(r: any): any | null {
  if (!r || typeof r !== "object" || Array.isArray(r)) return null;
  if (Object.keys(r).some((k) => !CLES_RESUME.has(k))) return null;
  if (r.langue !== "fr" && r.langue !== "en") return null;
  if (!entier(r.objectif, 0, 3) || !entier(r.materiel, 0, 3) || !entier(r.semaines, 1, 12) || !entier(r.jours, 1, 7) || !entier(r.duree, 15, 180)) return null;
  if (!(r.niveau in NIVEAUX) || !(r.type in TYPES_BLOC) || !(r.raison in RAISONS)) return null;
  if (r.avant !== undefined && !(r.avant in TYPES_BLOC)) return null;
  if (!Array.isArray(r.decoupage) || r.decoupage.length > 7 || r.decoupage.some((t: unknown) => typeof t !== "string" || !(t in TYPES_SEANCE))) return null;
  for (const k of ["prio", "exclus"]) if (!Array.isArray(r[k]) || r[k].length > 7 || r[k].some((g: unknown) => typeof g !== "string" || !GROUPES_OK.has(g))) return null;
  if (!Array.isArray(r.blessures) || r.blessures.length > BLESS.length || r.blessures.some((b: unknown) => !entier(b, 0, BLESS.length - 1))) return null;
  const { langue, objectif, niveau, type, raison, avant, semaines, jours, duree, decoupage, prio, exclus, blessures, materiel } = r;
  return { langue, objectif, niveau, type, raison, avant, semaines, jours, duree, decoupage, prio, exclus, blessures, materiel };
}

function promptTextes(r: any) {
  const en = r.langue === "en";
  return {
    system: `Tu es un coach de musculation qui présente à une personne le bloc d'entraînement que l'app vient de construire pour elle. Le programme est déjà fait : tu ne le changes pas, tu expliques ses choix.
Écris ${en ? "en anglais britannique simple, à la deuxième personne (\"you\")" : "en français simple, en tutoyant"}, sur un ton direct et chaleureux, sans jargon ni emoji.
- titre : nom court du bloc (40 caractères au plus).
- intro : deux phrases au plus sur ce que fait ce bloc et ce qu'il demande.
- choix : exactement trois choix du programme expliqués (par exemple le découpage, la durée du bloc, le type de bloc, les priorités, les contraintes respectées). Chaque choix : un titre de quelques mots et une phrase d'explication.
- pourquoi : une phrase qui dit pourquoi ce bloc arrive maintenant, d'après la raison donnée.
N'invente aucun chiffre sur la personne (âge, poids, charges, mesures) et ne cite aucun exercice précis.`,
    user: [
      `Objectif : ${OBJ[r.objectif]}`,
      `Niveau : ${NIVEAUX[r.niveau]}`,
      `Bloc : ${TYPES_BLOC[r.type]}, ${r.semaines} semaine(s)`,
      `Raison du bloc : ${RAISONS[r.raison]}${r.avant ? ` (bloc précédent : ${r.avant})` : ""}`,
      `Semaine : ${r.jours} séance(s) de ${r.duree} min — ${r.decoupage.map((t: string) => TYPES_SEANCE[t]).join(", ")}`,
      `Matériel : ${MAT[r.materiel]}`,
      r.prio.length ? `Groupes prioritaires : ${r.prio.join(", ")}` : "Aucun groupe prioritaire",
      r.exclus.length ? `Groupes exclus : ${r.exclus.join(", ")}` : "",
      r.blessures.length ? `Zones à ménager : ${r.blessures.map((b: number) => BLESS[b]).join(", ")}` : "",
    ].filter(Boolean).join("\n"),
  };
}

const SCHEMA_TEXTES = {
  type: "object",
  properties: {
    titre: { type: "string", description: "40 caractères au plus" },
    intro: { type: "string", description: "deux phrases au plus" },
    choix: {
      type: "array", description: "exactement trois éléments",
      items: { type: "object", properties: { titre: { type: "string" }, texte: { type: "string" } }, required: ["titre", "texte"], additionalProperties: false },
    },
    pourquoi: { type: "string", description: "une phrase" },
  },
  required: ["titre", "intro", "choix", "pourquoi"],
  additionalProperties: false,
};

/** Textes renvoyés à l'app (et mis en cache) : nettoyés, bornés, sans chiffre personnel ; null si la forme est fausse. */
export function textesPropres(o: any): any | null {
  const t = (x: unknown, max: number) => (typeof x === "string" ? coupe(sansChiffresPerso(x), max) : "");
  if (!o || typeof o !== "object") return null;
  const choix = (Array.isArray(o.choix) ? o.choix : []).slice(0, 3).map((c: any) => ({ titre: t(c?.titre, 60), texte: t(c?.texte, 240) }));
  const r = { titre: t(o.titre, 60), intro: t(o.intro, 400), choix, pourquoi: t(o.pourquoi, 300) };
  return r.titre && r.intro && r.pourquoi && choix.length === 3 && choix.every((c: any) => c.titre && c.texte) ? r : null;
}

async function textesBloc(J: any, uid: string, cle: string): Promise<Response> {
  const r = resumeValide(J?.resume);
  if (!r) return rep({ erreur: "Résumé refusé." }, 400);
  /* préfixe « t » : jamais confondu avec la signature d'un plan v2 */
  const sig = "t" + (await empreinte(JSON.stringify({ v: VERSION_TEXTES, ...r }))).slice(1);
  const enCache = await lireCache(sig);
  if (enCache) return rep({ textes: enCache, cache: true });
  try {
    if (!(await consommerQuota(uid))) return rep({ erreur: "Limite atteinte." }, 429);
  } catch (e) { console.error("quota textes", e); return rep({ erreur: "Indisponible." }, 503); }
  let facture = false;
  try {
    const p = promptTextes(r);
    const ac = new AbortController();
    const minuteur = setTimeout(() => ac.abort(), 25000);
    const reponse = await fetch("https://api.anthropic.com/v1/messages", {
      method: "POST", signal: ac.signal,
      headers: { "content-type": "application/json", "x-api-key": cle, "anthropic-version": "2023-06-01" },
      body: JSON.stringify({
        model: MODELE_TEXTES, max_tokens: 900, system: p.system,
        messages: [{ role: "user", content: p.user }],
        output_config: { format: { type: "json_schema", schema: SCHEMA_TEXTES } },
      }),
    });
    clearTimeout(minuteur);
    if (!reponse.ok) {
      console.error("textes Anthropic", reponse.status, (await reponse.text()).slice(0, 300));
      await rendreQuota(uid);
      return rep({ erreur: "Le service de textes n'a pas répondu." }, 502);
    }
    facture = true;
    const d = await reponse.json();
    const txt = (Array.isArray(d.content) ? d.content : []).filter((b: any) => b?.type === "text").map((b: any) => b.text || "").join("");
    const textes = textesPropres(JSON.parse(txt));
    if (!textes) return rep({ erreur: "Textes refusés par la validation." }, 502);
    await ecrireCache(sig, textes);
    return rep({ textes, cache: false });
  } catch (e) {
    if (!facture) await rendreQuota(uid);
    console.error("textes", e);
    return rep({ erreur: "Textes impossibles." }, 500);
  }
}

Deno.serve(async (req) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: CORS });
  if (req.method !== "POST") return rep({ erreur: "Méthode non autorisée." }, 405);

  const uid = await utilisateur(req);
  if (!uid) return rep({ erreur: "Connexion requise." }, 401);

  const cle = Deno.env.get("ANTHROPIC_API_KEY");
  if (!cle) { console.error("ANTHROPIC_API_KEY absente"); return rep({ erreur: "Génération momentanément indisponible." }, 500); }

  /* Le programme sur 8 semaines n'est ouvert qu'aux comptes autorisés : vérifié ici,
     pas seulement dans l'app (sinon n'importe quel compte appellerait l'IA payante). */
  if (!(await programmeAutorise(req))) return rep({ erreur: "Le programme n'est pas encore ouvert pour ce compte." }, 403);

  let A: any, J: any;
  try {
    const brut = await req.text();
    if (brut.length > 8000) return rep({ erreur: "Requête trop longue." }, 413);
    J = JSON.parse(brut);
    if (J?.mode !== "textes") A = nettoyer(J);
  } catch { return rep({ erreur: "Requête illisible." }, 400); }
  /* Oxa Plan v3 : textes d'un bloc (le plan v2 ci-dessous n'est pas concerné) */
  if (J?.mode === "textes") return await textesBloc(J, uid, cle);

  /* Un profil déjà rencontré est renvoyé instantanément, sans appel payant. */
  const t0 = Date.now();
  const sig = await signature(A);
  let cacheOK = false;
  if (cacheDispo()) {
    try {
      const test = await fetch(`${SB_URL}/rest/v1/plans_cache?select=signature&limit=1`, { headers: enTetes });
      cacheOK = test.ok;
      if (!test.ok) await test.text();
    } catch { cacheOK = false; }
  }
  /* Une régénération forcée ne touche jamais le cache partagé : elle est rangée
     sous une signature propre à l'utilisateur, où ses tentatives suivantes
     (cacheSeul) viennent la chercher.                                         */
  const sigCache = A.forcer ? "u" + (await empreinte(sig + ":" + uid)).slice(1) : sig;
  if (cacheOK && (!A.forcer || A.cacheSeul)) {
    const cache = await lireCache(sigCache);
    if (cache) return rep({ plan: cache, cache: true, cache_dispo: true, ms: Date.now() - t0, signature: sigCache });
  }
  /* Deuxième tentative du navigateur : on ne relance pas une génération payante,
     on répond aussitôt pour qu'il retente une fois le cache rempli.             */
  if (A.cacheSeul) return rep({ erreur: "Pas encore en cache.", diagnostic: { cache_dispo: cacheOK, signature: sig } }, 404);

  /* Au-delà du cache, chaque génération coûte : elle est décomptée du quota. */
  try {
    if (!(await consommerQuota(uid)))
      return rep({ erreur: A.langue === "en" ? `Limit of ${QUOTA_USER} generations per day reached, try again tomorrow.` : `Limite de ${QUOTA_USER} générations par jour atteinte, réessaie demain.` }, 429);
  } catch (e) {
    console.error("quota", e);
    return rep({ erreur: "Génération momentanément indisponible." }, 503);
  }

  /* Le quota n'est rendu que si AUCUN appel n'a été facturé par Anthropic : une réponse
     reçue, même inutilisable, a coûté. Sinon un appelant pourrait boucler gratuitement. */
  let facture = false;
  try {
    const MODELE = "claude-haiku-4-5-20251001";
    /* La réflexion interne est active par défaut sur ce modèle : elle consommait
       plus de 6000 jetons de sortie et tronquait le JSON. On la désactive, ce qui
       autorise du même coup l'amorçage de la réponse, interdit quand elle tourne. */
    const appel = (amorce: boolean, reflexion: boolean, plafond: number) => {
      const messages: any[] = [{ role: "user", content: "Construis le cycle pour ce profil :\n\n" + profil(A) }];
      if (amorce) messages.push({ role: "assistant", content: "{" });
      const corps: any = {
        model: MODELE,
        max_tokens: plafond,
        system: SYSTEME(A.materiel ?? 0, 2 + (A.socle ?? 2), (A.regularite ?? 3) <= 1, accDe(A), A.langue === "en", A.objectif ?? 3),
        messages,
      };
      if (!reflexion) corps.thinking = { type: "disabled" };
      const ac = new AbortController();
      setTimeout(() => ac.abort(), 55000);    // 55 s par tentative
      return fetch("https://api.anthropic.com/v1/messages", {
        method: "POST", signal: ac.signal,
        headers: { "content-type": "application/json", "x-api-key": cle, "anthropic-version": "2023-06-01" },
        body: JSON.stringify(corps),
      });
    };

    /* Cascade : on ne bascule sur la réflexion, lente et coûteuse, qu'en dernier
       recours. Chaque échec est mémorisé pour pouvoir être affiché.              */
    const plan_b: Array<[string, boolean, boolean, number]> = [
      ["réflexion coupée + amorçage", true,  false, 5000],
      ["réflexion coupée, sans amorçage", false, false, 5000],
      ["réflexion laissée active", false, true, 12000],
    ];
    let r: Response | null = null, amorce = false;
    const journal: string[] = [];
    for (const [nom, am, refl, plaf] of plan_b) {
      const t1 = Date.now();
      try {
        const essai = await appel(am, refl, plaf);
        if (essai.ok) { r = essai; amorce = am; facture = true; journal.push(`${nom} : ok en ${Date.now() - t1} ms`); break; }
        journal.push(`${nom} : ${essai.status} — ${(await essai.text()).slice(0, 160)}`);
      } catch (e) {
        journal.push(`${nom} : interrompu après ${Date.now() - t1} ms (${(e as Error).name})`);
      }
    }
    if (!r) {
      await rendreQuota(uid);
      const cleRefusee = journal.some((l) => l.includes(": 401 "));
      console.error("Anthropic", journal);
      return rep({ erreur: cleRefusee ? "Génération momentanément indisponible." : "Le service de génération n'a pas répondu." }, 502);
    }
    const d = await r.json();
    const blocs = Array.isArray(d.content) ? d.content : [];
    let txt = blocs.filter((b: any) => b && b.type === "text").map((b: any) => b.text || "").join("").trim();
    txt = txt.replace(/^```(?:json)?/i, "").replace(/```$/, "").trim();
    if (amorce && txt && !txt.startsWith("{")) txt = "{" + txt;   // l'amorçage n'est pas renvoyé par l'API

    const i = txt.indexOf("{"), j = txt.lastIndexOf("}");
    if (i < 0 || j <= i) {
      console.error("sans JSON", { modele: d.model, stop: d.stop_reason, debut: txt.slice(0, 400), usage: d.usage });
      return rep({ erreur: "Aucun JSON dans la réponse du modèle.", diagnostic: { stop_reason: d.stop_reason ?? null } }, 502);
    }
    let obj: any;
    try { obj = JSON.parse(txt.slice(i, j + 1)); }
    catch (err) {
      console.error("JSON invalide", { detail: String(err).slice(0, 200), fin: txt.slice(-300), usage: d.usage });
      return rep({ erreur: "JSON invalide, réponse probablement tronquée.", diagnostic: { stop_reason: d.stop_reason ?? null } }, 502);
    }
    const v = valider(obj, A);
    void journal;
    if (!v?.ok) {
      return rep({ erreur: "Programme refusé par la validation.", diagnostic: {
        raison: v?.echec ?? "inconnue", exercices_refuses: (v?.refus ?? []).slice(0, 12),
        cles_recues: Object.keys(obj || {}), stop_reason: d.stop_reason ?? null } }, 502);
    }
    const { ok: _ok, ...plan } = v;
    await ecrireCache(sigCache, plan);
    return rep({ plan, cache: false, cache_dispo: cacheOK,
                 ms: Date.now() - t0, tentatives: journal, signature: sig });
  } catch (e) {
    if (!facture) await rendreQuota(uid);
    console.error("génération", e);
    return rep({ erreur: "Génération impossible." }, 500);
  }
});

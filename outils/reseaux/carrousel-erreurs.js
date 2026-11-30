// Carrousel « Ton record ne bouge plus ? 3 erreurs classiques » · 4 slides 1080×1350, photo en fond (Pexels).
// Lancer : NODE_PATH=$(npm root -g) node outils/reseaux/carrousel-erreurs.js
// Photos : docs/reseaux/semaine-6/carrousel-erreurs/photos/, passées en noir et blanc bleuté pour unifier.
const { chromium } = require("playwright");
const fs = require("fs");
const RACINE = "/home/user/App-Muscu";
const O = `${RACINE}/docs/reseaux/semaine-6/carrousel-erreurs`;
const LOGO = fs.readFileSync(`${RACINE}/docs/reseaux/photo-profil-oxa.png`).toString("base64");
const photo = (f) => `data:image/jpeg;base64,${fs.readFileSync(`${O}/photos/${f}`).toString("base64")}`;
const nb = (t = "") => t.replace(/ ([?!:;%»])/g, "&nbsp;$1").replace(/« /g, "«&nbsp;");

const S = [
  { couv: 1, f: "1-capuche.jpg", pos: "50% 0%", voile: "linear-gradient(180deg,rgba(0,0,0,.85) 0%,rgba(0,0,0,.6) 36%,rgba(0,0,0,0) 52%,rgba(0,0,0,0) 85%,rgba(0,0,0,.6) 100%)", k: "Progression", t: "Ton record ne bouge <em>plus</em>&nbsp;?", s: "3 erreurs classiques. La 2ᵉ, presque tout le monde la fait." },
  { f: "2-barre.jpg", pos: "35% 50%", voile: "linear-gradient(180deg,rgba(0,0,0,.5) 0%,rgba(0,0,0,0) 15%,rgba(0,0,0,0) 50%,rgba(0,0,0,.8) 68%,rgba(0,0,0,.94) 100%)", t: "1. Tu changes de programme toutes les <em>2 semaines</em>.", p: "Ton corps n'a pas le temps de s'adapter." },
  { f: "3-magnesie.jpg", pos: "15% 50%", t: "2. Tu ne notes <em>rien</em>.", t2: "3. Tu vas à l'échec à <em>chaque série</em>.", q: "Laquelle tu fais&nbsp;? 1, 2 ou 3&nbsp;👇" },
  { fin: 1, f: "4-salle.jpg", pos: "50% 50%", t: "Garde un programme <em>6 à 8 semaines</em>. Suis tes charges.", a: "Enregistre pour ta prochaine séance.", o: "Oxa garde tes charges, série après série." },
];

const css = `*{margin:0;box-sizing:border-box}
body{width:1080px;height:1350px;font-family:'Inter Display',Inter,'Noto Color Emoji',sans-serif;overflow:hidden;position:relative;color:#fff;background:#0a0a0c}
.fond{position:absolute;inset:0;width:100%;height:100%;object-fit:cover;filter:grayscale(1) contrast(1.08) brightness(.9)}
.voile{position:absolute;inset:0}
em{font-style:normal;color:#2dd4bf}
.marque{position:absolute;top:70px;left:80px;display:flex;align-items:center;gap:18px;font-size:34px;font-weight:700;text-shadow:0 2px 12px rgba(0,0,0,.5)}
.marque img{width:64px;border-radius:15px}
.page{position:absolute;top:82px;right:80px;font-size:30px;color:#e4e4e7;font-weight:600;text-shadow:0 2px 12px rgba(0,0,0,.6)}
.bloc{position:absolute;left:80px;right:80px;bottom:170px;display:flex;flex-direction:column;text-shadow:0 4px 30px rgba(0,0,0,.45)}
.haut{top:190px;bottom:auto}
.etiq{align-self:flex-start;font-size:36px;font-weight:800;color:#0a0a0c;background:#2dd4bf;padding:12px 30px;border-radius:999px;margin-bottom:40px;text-shadow:none}
h1{font-size:112px;line-height:1.03;font-weight:800;letter-spacing:-3.2px}
h2{font-size:84px;line-height:1.06;font-weight:800;letter-spacing:-2px}
.trait{width:200px;height:14px;border-radius:7px;background:#2dd4bf;margin-top:48px}
.p{margin-top:36px;font-size:50px;line-height:1.25;color:#e4e4e7;font-weight:600}
.a{margin-top:28px;font-size:52px;line-height:1.2;font-weight:800}
.l{margin-top:28px;font-size:84px;line-height:1.1;font-weight:800;color:#2dd4bf;letter-spacing:-2px}
.q{margin-top:44px;padding:30px 40px;border-radius:32px;background:rgba(10,10,12,.55);border:3px solid rgba(45,212,191,.7);font-size:50px;line-height:1.2;font-weight:800;backdrop-filter:blur(6px);text-shadow:none}
.rep{display:block;margin-top:14px;font-size:40px;font-weight:700;color:#d4d4d8}
.glisse{position:absolute;bottom:72px;right:80px;font-size:36px;font-weight:700;color:#2dd4bf}
.src{position:absolute;left:80px;bottom:72px;font-size:32px;color:#e4e4e7;font-weight:600}
.cta{position:absolute;bottom:72px;left:80px;right:80px;display:flex;justify-content:space-between;align-items:center;font-size:36px;font-weight:700}
.cta span{background:#fff;color:#0a0a0c;padding:20px 40px;border-radius:999px}`;

// voile : haut assombri pour le logo, bas très sombre pour le texte (ou l'inverse sur la fin, téléphone en bas)
const VOILE = "linear-gradient(180deg,rgba(0,0,0,.55) 0%,rgba(0,0,0,0) 18%,rgba(0,0,0,0) 38%,rgba(0,0,0,.75) 62%,rgba(0,0,0,.92) 100%)";
const VOILE_FIN = "linear-gradient(180deg,rgba(0,0,0,.88) 0%,rgba(0,0,0,.7) 38%,rgba(0,0,0,0) 58%,rgba(0,0,0,0) 82%,rgba(0,0,0,.75) 100%)";

(async () => {
  const b = await chromium.launch();
  const pg = await b.newPage({ viewport: { width: 1080, height: 1350 } });
  for (let i = 0; i < S.length; i++) {
    const x = S[i];
    const fond = `<img class="fond" src="${photo(x.f)}" style="object-position:${x.pos}"><div class="voile" style="background:rgba(20,45,70,.28)"></div><div class="voile" style="background:${x.voile || (x.couv ? VOILE_FIN : (x.fin ? VOILE_FIN : VOILE))}"></div>${x.voile2 ? `<div class="voile" style="background:${x.voile2}"></div>` : ""}`;
    const haut = `<div class="marque"><img src="data:image/png;base64,${LOGO}">Oxa</div><div class="page">${i + 1}/${S.length}</div>`;
    let corps;
    if (x.couv) corps = `<div class="bloc haut"><div class="etiq">${nb(x.k)}</div><h1>${nb(x.t)}</h1>${x.s ? `<p class="p" style="margin-top:28px">${nb(x.s)}</p>` : ""}<div class="trait" style="margin-top:40px"></div></div><div class="src">@oxafit.app</div><div class="glisse">Glisse →</div>`;
    else if (x.fin) corps = `<div class="bloc haut"><h2 style="font-size:72px">${nb(x.t)}</h2><p class="a">${nb(x.a)}</p></div><div class="bloc" style="bottom:170px"><p class="p">${nb(x.o)}</p></div><div class="cta"><div>Lien dans la bio</div><span>oxafit.app</span></div>`;
    else corps = `<div class="bloc"><h2>${nb(x.t)}</h2>${x.t2 ? `<h2 style="margin-top:36px">${nb(x.t2)}</h2>` : ""}${x.l ? `<div class="l">${x.l.map(nb).join("<br>")}</div>` : ""}<p class="p">${nb(x.p)}</p>${x.q ? `<div class="q">${nb(x.q)}</div>` : ""}</div><div class="glisse">→</div>`;
    await pg.setContent(`<html><head><meta charset="utf-8"><style>${css}</style></head><body>${fond}${haut}${corps}</body></html>`);
    await pg.waitForTimeout(200);
    await pg.screenshot({ path: `${O}/${i + 1}.png` });
  }
  await b.close();
})();

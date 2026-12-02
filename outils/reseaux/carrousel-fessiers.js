// Carrousel « Fessiers et jambes : les 3 seuls exercices dont tu as besoin » · 4 slides 1080×1350, sombres.
// Modèle : carrousel-epaules.js. Lancer : NODE_PATH=$(npm root -g) node outils/reseaux/carrousel-fessiers.js
// CAPTURE_n : capture de la fiche exercice dans Oxa (sinon un emplacement « ta capture ici » est dessiné).
// Couverture : photo Pexels choisie par Walid (sources/couverture-pexels.jpg).
const { chromium } = require("playwright");
const fs = require("fs");
const RACINE = "/home/user/App-Muscu";
const O = `${RACINE}/docs/reseaux/semaine-8/carrousel-fessiers`;
const b64 = (f) => fs.readFileSync(f).toString("base64");
const LOGO = b64(`${RACINE}/docs/reseaux/photo-profil-oxa.png`);
const nb = (t = "") => t.replace(/ ([?!:;%»])/g, "&nbsp;$1").replace(/« /g, "«&nbsp;");
const img = (f) => `data:image/${f.endsWith(".png") ? "png" : "jpeg"};base64,${b64(f)}`;

// Comme le carrousel épaules : une phrase sous le titre, puis la capture de la fiche (photo recadrée,
// nom et muscles, texte « Exécution » ; sans « Ton historique »).
const EX = [
  { n: "1", nom: "Squat barre", p: "Fessiers et quadriceps&nbsp;: la base.", cap: process.env.CAPTURE_1 || `${O}/sources/capture-1.png` },
  { n: "2", nom: "Soulevé de terre roumain", p: "L'arrière des cuisses et les fessiers, en étirement.", cap: process.env.CAPTURE_2 || `${O}/sources/capture-2.png` },
  { n: "3", nom: "Hip thrust barre", p: "L'exercice qui cible le plus les fessiers.", cap: process.env.CAPTURE_3 || `${O}/sources/capture-3.png`,
    q: "💾 Enregistre ce post pour ta prochaine séance jambes", sous: "Chaque semaine, 3 exercices pour un muscle&nbsp;: abonne-toi 💪" },
];

const css = `*{margin:0;box-sizing:border-box}
body{width:1080px;height:1350px;font-family:'Inter Display',Inter,'Noto Color Emoji',sans-serif;overflow:hidden;position:relative;color:#fff;
background:radial-gradient(120% 70% at 50% 0%,#17322f 0%,#0d0f13 55%,#0a0a0c 100%)}
em{font-style:normal;color:#2dd4bf}
.marque{position:absolute;top:70px;left:80px;display:flex;align-items:center;gap:18px;font-size:34px;font-weight:700}
.marque img{width:64px;border-radius:15px}
.page{position:absolute;top:82px;right:80px;font-size:30px;color:#71717a;font-weight:600}
.glisse{position:absolute;bottom:72px;right:80px;font-size:36px;font-weight:700;color:#2dd4bf}
.pseudo{position:absolute;left:80px;bottom:78px;font-size:32px;color:#71717a;font-weight:500}
h1{font-size:92px;line-height:1.02;font-weight:800;letter-spacing:-3px}
.duo{display:flex;gap:28px;margin-top:44px}
.duo figure{flex:1;height:620px;border-radius:32px;overflow:hidden;position:relative;box-shadow:0 30px 80px rgba(0,0,0,.6)}
.duo img{width:100%;height:100%;object-fit:cover}
.duo figcaption{position:absolute;left:20px;top:20px;font-size:32px;font-weight:800;background:rgba(10,10,12,.8);padding:8px 22px;border-radius:999px}
.s{margin-top:36px;font-size:50px;color:#2dd4bf;font-weight:700}
.num{font-size:38px;font-weight:800;color:#2dd4bf;letter-spacing:1px;text-transform:uppercase}
h2{font-size:80px;line-height:1.04;font-weight:800;letter-spacing:-2px;margin-top:14px}
.p{margin-top:22px;font-size:44px;line-height:1.25;color:#d4d4d8;font-weight:500}
.cap{margin-top:30px;align-self:center;border-radius:32px;box-shadow:0 30px 80px rgba(0,0,0,.6);overflow:hidden}
.vide{display:flex;align-items:center;justify-content:center;text-align:center;border:4px dashed #3f3f46;color:#71717a;font-size:40px;font-weight:600;padding:40px}
.q{margin-top:26px;padding:26px 36px;border-radius:30px;background:rgba(45,212,191,.12);border:3px solid rgba(45,212,191,.5);font-size:48px;line-height:1.2;font-weight:800}
.cta{position:absolute;bottom:62px;left:80px;right:80px;display:flex;justify-content:space-between;align-items:center;font-size:34px;font-weight:700}
.cta span{background:#fff;color:#0a0a0c;padding:18px 38px;border-radius:999px}`;

const capture = (x, h) => x.cap
  ? `<div class="cap" style="height:${h}px"><img src="${img(x.cap)}" style="height:100%;display:block"></div>`
  : `<div class="cap vide" style="height:${h}px;width:${Math.round(h * 0.46)}px">Ta capture&nbsp;:<br>fiche ${x.nom}</div>`;

(async () => {
  const navig = await chromium.launch();
  const pg = await navig.newPage({ viewport: { width: 1080, height: 1350 } });
  const total = 1 + EX.length;
  const pages = [];
  // 1 · Couverture
  pages.push(`<div style="position:absolute;left:80px;right:80px;top:170px">
    <h1 style="font-size:84px">Fessiers et jambes&nbsp;:<br>les <em>3 seuls</em> exercices dont tu as besoin</h1>
    <div class="duo" style="margin-top:40px">
      <figure style="height:690px"><img src="${img(`${O}/sources/couverture-pexels.jpg`)}" style="object-position:50% 50%"></figure>
    </div>
  </div><div class="pseudo">@oxafit.app</div><div class="glisse">Glisse →</div>`);
  // 2 à 4 · Exercices
  EX.forEach((x, i) => {
    const dernier = i === EX.length - 1;
    pages.push(`<div style="position:absolute;left:80px;right:80px;top:170px;bottom:${dernier ? 150 : 140}px;display:flex;flex-direction:column">
      <div class="num">Exercice ${x.n}/3</div>
      <h2 style="font-size:${x.nom.length > 20 ? 68 : 80}px">${nb(x.nom)}</h2>
      <p class="p" style="margin-top:16px;font-size:42px">${nb(x.p)}</p>
      ${capture(x, dernier ? 640 : 780)}
      ${dernier ? `<div class="q" style="font-size:33px;margin-top:28px;padding:20px 26px">${nb(x.q)}<div style="margin-top:8px;font-size:29px;font-weight:600;color:#a1a1aa">${nb(x.sous)}</div></div>` : ""}
    </div>${dernier ? `<div class="cta"><div style="color:#a1a1aa">Tes séances notées sur</div><span>oxafit.app</span></div>` : `<div class="glisse">→</div>`}`);
  });
  for (let i = 0; i < pages.length; i++) {
    const haut = `<div class="marque"><img src="data:image/png;base64,${LOGO}">Oxa</div><div class="page">${i + 1}/${total}</div>`;
    await pg.setContent(`<html><head><meta charset="utf-8"><style>${css}</style></head><body>${haut}${pages[i]}</body></html>`);
    await pg.waitForTimeout(200);
    await pg.screenshot({ path: `${O}/${i + 1}.png` });
  }
  await navig.close();
  console.log("images dans " + O);
})();

// Carrousel « Comment passer de ça… à ça » · épaules aux haltères · 4 slides 1080×1350, sombres.
// Lancer : CAPTURE_1=… CAPTURE_2=… CAPTURE_3=… NODE_PATH=$(npm root -g) node outils/reseaux/carrousel-epaules.js
// CAPTURE_n : capture de la fiche exercice dans Oxa (sinon un emplacement « ta capture ici » est dessiné).
// Couverture : les deux images fournies par Walid (sources/jason-avant.jpg, sources/jason-apres.jpg).
const { chromium } = require("playwright");
const fs = require("fs");
const RACINE = "/home/user/App-Muscu";
const O = `${RACINE}/docs/reseaux/semaine-7/carrousel-epaules`;
const b64 = (f) => fs.readFileSync(f).toString("base64");
const LOGO = b64(`${RACINE}/docs/reseaux/photo-profil-oxa.png`);
const nb = (t = "") => t.replace(/ ([?!:;%»])/g, "&nbsp;$1").replace(/« /g, "«&nbsp;");
const img = (f) => `data:image/${f.endsWith(".png") ? "png" : "jpeg"};base64,${b64(f)}`;

const EX = [
  { n: "1", nom: "Développé Arnold", p: "Un développé avec rotation des poignets. Pour l'avant de l'épaule.", cap: process.env.CAPTURE_1 || `${O}/sources/capture-1.png` },
  { n: "2", nom: "Élévations latérales", p: "Le côté de l'épaule&nbsp;: c'est lui qui élargit ta carrure.", cap: process.env.CAPTURE_2 || `${O}/sources/capture-2.png` },
  { n: "3", nom: "Oiseau haltères", p: "L'arrière de l'épaule, souvent oublié.", cap: process.env.CAPTURE_3 || `${O}/sources/capture-3.png`,
    fin: "Pas de code de triche&nbsp;: note tes charges et monte petit à petit.", q: "Tu es plutôt Jason 1 ou Jason 2&nbsp;? 👇" },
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
.cap{margin-top:40px;align-self:center;border-radius:32px;box-shadow:0 30px 80px rgba(0,0,0,.6);overflow:hidden}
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
    <h1>Tes épaules&nbsp;:<br>de ça… à&nbsp;<em>ça</em>&nbsp;👀</h1><p style="margin-top:18px;font-size:54px;font-weight:700;color:#d4d4d8">juste avec des haltères</p>
    <div class="duo">
      <figure><img src="${img(`${O}/sources/jason-avant.jpg`)}" style="object-position:50% 60%"><figcaption>Avant</figcaption></figure>
      <figure><img src="${img(`${O}/sources/jason-apres-sans-fleche.jpg`)}" style="object-position:50% 0%"><figcaption>Après</figcaption></figure>
    </div>
    <p class="s">Version réaliste, sans code de triche</p>
  </div><div class="pseudo">@oxafit.app</div><div class="glisse">Glisse →</div>`);
  // 2 à 4 · Exercices
  EX.forEach((x, i) => {
    const dernier = i === EX.length - 1;
    pages.push(`<div style="position:absolute;left:80px;right:80px;top:180px;bottom:${dernier ? 150 : 140}px;display:flex;flex-direction:column">
      <div class="num">Exercice ${x.n}/3</div>
      <h2>${nb(x.nom)}</h2>
      <p class="p">${nb(x.p)}</p>
      ${capture(x, dernier ? 540 : 700)}
      ${dernier ? `<p class="p" style="font-size:40px;margin-top:26px">${nb(x.fin)}</p><div class="q">${nb(x.q)}</div>` : ""}
    </div>${dernier ? `<div class="cta"><div style="color:#a1a1aa">Lien dans la bio</div><span>oxafit.app</span></div>` : `<div class="glisse">→</div>`}`);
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

// Carrousel « La science dit » · Changer d'exercices tous les mois pour « choquer » le muscle ? · 4 slides 1080×1350.
// Couverture et fin sombres (comme carrousel-science-courbatures.js), images 2 et 3 en photo noir et blanc
// sous voile sombre (comme carrousel-erreurs.js).
// Lancer : NODE_PATH=$(npm root -g) node outils/reseaux/carrousel-changer-exercices.js
// Photos (Pexels, libres de droits) : docs/reseaux/semaine-9/carrousel-changer-exercices/photos/
//   2-squat.jpg  : https://www.pexels.com/photo/a-man-in-a-tank-top-working-out-in-a-gym-13106588/
//   3-disque.jpg : https://www.pexels.com/photo/man-putting-weight-on-metal-barbell-4793225/
const { chromium } = require("playwright");
const fs = require("fs");
const RACINE = "/home/user/App-Muscu";
const O = `${RACINE}/docs/reseaux/semaine-9/carrousel-changer-exercices`;
const LOGO = fs.readFileSync(`${RACINE}/docs/reseaux/photo-profil-oxa.png`).toString("base64");
const photo = (f) => `data:image/jpeg;base64,${fs.readFileSync(`${O}/photos/${f}`).toString("base64")}`;
const nb = (t = "") => t.replace(/ ([?!:;%»])/g, "&nbsp;$1").replace(/« /g, "«&nbsp;");

const VOILE_BAS = "linear-gradient(180deg,rgba(0,0,0,.6) 0%,rgba(0,0,0,0) 16%,rgba(0,0,0,0) 40%,rgba(0,0,0,.8) 60%,rgba(0,0,0,.94) 100%)";

const S = [
  { couv: 1, k: "La science dit", t: "Changer d'exercices tous les mois pour «&nbsp;<em>choquer</em>&nbsp;» le muscle ?", s: "Ce que disent les études →" },
  { f: "2-squat.jpg", pos: "50% 100%", n: "Non.", t: "Le muscle ne s'habitue pas à un <em>exercice</em>.", p: "Il s'habitue à une charge qui ne bouge&nbsp;pas." },
  { f: "3-disque.jpg", pos: "58% 50%", t: "Garde tes exercices <em>6 à 8 semaines</em>.", p: "Note tes charges. Ajoute un peu de poids ou une répétition.",
    q: "Tu changes souvent d'exercices ?<br><em>Oui ou non 👇</em>", src: "Baz-Valle et al., 2019 · Kassiano et al., 2022" },
  { fin: 1 },
];

const css = `*{margin:0;box-sizing:border-box}
body{width:1080px;height:1350px;font-family:'Inter Display',Inter,'Noto Color Emoji',sans-serif;overflow:hidden;position:relative;color:#fff;
background:radial-gradient(120% 70% at 50% 0%,#17322f 0%,#0d0f13 55%,#0a0a0c 100%)}
.fond{position:absolute;inset:0;width:100%;height:100%;object-fit:cover;filter:grayscale(1) contrast(1.08) brightness(.9)}
.voile{position:absolute;inset:0}
em{font-style:normal;color:#2dd4bf}
.marque{position:absolute;top:70px;left:80px;display:flex;align-items:center;gap:18px;font-size:34px;font-weight:700;text-shadow:0 2px 12px rgba(0,0,0,.5)}
.marque img{width:64px;border-radius:15px}
.page{position:absolute;top:82px;right:80px;font-size:30px;color:#a1a1aa;font-weight:600;text-shadow:0 2px 12px rgba(0,0,0,.6)}
.centre{position:absolute;left:80px;right:80px;top:0;bottom:150px;display:flex;flex-direction:column;justify-content:center}
.bas{position:absolute;left:80px;right:80px;bottom:150px;display:flex;flex-direction:column;text-shadow:0 4px 30px rgba(0,0,0,.5)}
.etiq{align-self:flex-start;font-size:38px;font-weight:800;color:#0a0a0c;background:#2dd4bf;padding:12px 32px;border-radius:999px;margin-bottom:48px}
h1{font-size:104px;line-height:1.04;font-weight:800;letter-spacing:-3.2px}
h2{font-size:80px;line-height:1.06;font-weight:800;letter-spacing:-2px}
.non{font-size:130px;line-height:1;font-weight:800;letter-spacing:-4px;color:#2dd4bf;margin-bottom:22px}
.trait{width:200px;height:14px;border-radius:7px;background:#2dd4bf;margin:56px 0 0}
.s{margin-top:40px;font-size:52px;color:#d4d4d8;font-weight:600}
.p{margin-top:30px;font-size:50px;line-height:1.25;color:#e4e4e7;font-weight:600}
.q{margin-top:36px;padding:26px 36px;border-radius:30px;background:rgba(10,10,12,.6);border:3px solid rgba(45,212,191,.7);font-size:48px;line-height:1.2;font-weight:800;text-shadow:none}
.src{position:absolute;left:80px;bottom:78px;font-size:28px;color:#a1a1aa;font-weight:500}
.glisse{position:absolute;bottom:72px;right:80px;font-size:36px;font-weight:700;color:#2dd4bf}
.enr{font-size:132px;line-height:1.02;font-weight:800;letter-spacing:-4px}
.regle{margin-top:56px;font-size:50px;line-height:1.35;color:#d4d4d8;font-weight:600}
.abo{margin-top:56px;font-size:40px;color:#a1a1aa;font-weight:600}
.cta{position:absolute;bottom:72px;left:80px;right:80px;display:flex;justify-content:space-between;align-items:center;font-size:36px;font-weight:700}
.cta span{background:#fff;color:#0a0a0c;padding:20px 40px;border-radius:999px}`;

(async () => {
  const b = await chromium.launch();
  const pg = await b.newPage({ viewport: { width: 1080, height: 1350 } });
  for (let i = 0; i < S.length; i++) {
    const x = S[i];
    const haut = `<div class="marque"><img src="data:image/png;base64,${LOGO}">Oxa</div><div class="page">${i + 1}/${S.length}</div>`;
    let corps;
    if (x.couv) corps = `<div class="centre"><div class="etiq">${nb(x.k)}</div><h1>${nb(x.t)}</h1><div class="trait"></div><p class="s">${nb(x.s)}</p></div><div class="src" style="font-size:32px;color:#71717a">@oxafit.app</div><div class="glisse">Glisse →</div>`;
    else if (x.fin) corps = `<div class="centre" style="bottom:170px"><div class="enr" style="font-size:104px;letter-spacing:-3px">Pour ça, il faut savoir ce que tu as fait <em>la dernière fois</em>.</div>
      <p class="regle" style="font-weight:800;color:#fff">💾 Enregistre ce post</p>
      <p class="abo">Un mythe démonté chaque semaine&nbsp;: abonne-toi</p></div>
      <div class="cta"><div style="color:#a1a1aa">Tes séances notées sur</div><span>oxafit.app</span></div>`;
    else corps = `<img class="fond" src="${photo(x.f)}" style="object-position:${x.pos}"><div class="voile" style="background:rgba(20,45,70,.28)"></div><div class="voile" style="background:${VOILE_BAS}"></div>
      <div class="bas">${x.n ? `<div class="non">${x.n}</div>` : ""}<h2>${nb(x.t)}</h2><p class="p">${nb(x.p)}</p>${x.q ? `<div class="q">${nb(x.q)}</div>` : ""}</div>
      ${x.src ? `<div class="src">${nb(x.src)}</div>` : ""}<div class="glisse">→</div>`;
    await pg.setContent(`<html><head><meta charset="utf-8"><style>${css}</style></head><body>${corps}${haut}</body></html>`);
    await pg.waitForTimeout(200);
    await pg.screenshot({ path: `${O}/${i + 1}.png` });
  }
  await b.close();
  console.log("images dans " + O);
})();

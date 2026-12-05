// Carrousel « Ton année à la salle en 3 chiffres » (« Wrapped 2026 » de la salle, semaine 10) · 4 slides 1080×1350.
// Nouveau style : fonds en dégradés colorés et gros chiffres (format « récap de l'année »), dernière slide sombre Oxa.
// Lancer : NODE_PATH=$(npm root -g) node outils/reseaux/carrousel-recap-2026.js
const { chromium } = require("playwright");
const fs = require("fs");
const RACINE = "/home/user/App-Muscu";
const O = `${RACINE}/docs/reseaux/semaine-10/carrousel-recap-2026`;
fs.mkdirSync(O, { recursive: true });
const LOGO = fs.readFileSync(`${RACINE}/docs/reseaux/photo-profil-oxa.png`).toString("base64");
const nb = (t = "") => t.replace(/ ([?!:;%»])/g, "&nbsp;$1").replace(/« /g, "«&nbsp;");

const S = [
  { fond: "linear-gradient(160deg,#2dd4bf 0%,#0e7490 45%,#312e81 100%)", html: `
    <div class="etiq">Wrapped 2026</div>
    <h1>Ton année à la salle, en <span class="gros">3</span> chiffres.</h1>
    <p class="s">Réponds de tête. Sans tricher 👀</p>`, bas: `<div class="glisse">Glisse →</div>` },
  { fond: "linear-gradient(160deg,#f97316 0%,#db2777 55%,#7c3aed 100%)", html: `
    <div class="cols">
      <div class="col"><div class="tete">Sans Oxa</div>
        ${["Séances", "Exercice n°1", "Record"].map((l) => `<div class="l">${l}</div><div class="v">??</div>`).join("")}</div>
      <div class="col avec"><div class="tete">Avec Oxa</div>
        ${[["Séances", "87"], ["Exercice n°1", "Squat"], ["Record", "100&nbsp;kg"]].map(([l, v]) => `<div class="l">${l}</div><div class="v">${v}</div>`).join("")}</div>
    </div>
    <div class="ex">Exemple</div>
    <div class="q">Ton nombre de séances&nbsp;? 👇</div>`, bas: `<div class="glisse">→</div>` },
  { fond: "linear-gradient(160deg,#a78bfa 0%,#6d28d9 50%,#1e1b4b 100%)", html: `
    <h2 style="font-size:84px">Tes séances en 2026&nbsp;?</h2>
    <div style="margin-top:50px">${[["1", "Moins de 50"], ["2", "50 à 100"], ["3", "Plus de 100"], ["4", "Aucune idée 😅"]].map(([n, t]) => `
      <div class="choix"><span>${n}</span>${t}</div>`).join("")}</div>
    <p class="p" style="margin-top:34px;font-size:46px">Réponds avec un chiffre 👇</p>`, bas: `<div class="glisse">→</div>` },
  { fond: "radial-gradient(120% 70% at 50% 0%,#17322f 0%,#0d0f13 55%,#0a0a0c 100%)", html: `
    <h2>Note tes séances sur Oxa.<br>En 2027, tu auras <em>tes chiffres</em>.</h2>
    <div class="q" style="background:rgba(45,212,191,.12);border-color:rgba(45,212,191,.5)">1, 2, 3 ou 4&nbsp;? 👇</div>`,
    bas: `<div class="cta"><div style="color:#a1a1aa">Lien dans la bio</div><span>oxafit.app</span></div>` },
];

const css = `*{margin:0;box-sizing:border-box}
body{width:1080px;height:1350px;font-family:'Inter Display',Inter,'Noto Color Emoji',sans-serif;overflow:hidden;position:relative;color:#fff}
em{font-style:normal;color:#2dd4bf}
.marque{position:absolute;top:70px;left:80px;display:flex;align-items:center;gap:18px;font-size:34px;font-weight:700}
.marque img{width:64px;border-radius:15px}
.page{position:absolute;top:82px;right:80px;font-size:30px;color:rgba(255,255,255,.7);font-weight:600}
.bloc{position:absolute;left:80px;right:80px;top:170px;bottom:170px;display:flex;flex-direction:column;justify-content:center}
.etiq{align-self:flex-start;font-size:38px;font-weight:800;color:#0a0a0c;background:#fff;padding:12px 32px;border-radius:999px;margin-bottom:48px}
h1{font-size:112px;line-height:1.03;font-weight:800;letter-spacing:-3.5px}
.gros{color:#fde047}
h2{font-size:92px;line-height:1.06;font-weight:800;letter-spacing:-2.4px}
.s{margin-top:48px;font-size:52px;font-weight:600;color:rgba(255,255,255,.9)}
.p{margin-top:56px;font-size:56px;line-height:1.3;font-weight:600;color:rgba(255,255,255,.9)}
.cols{display:flex;gap:28px}
.col{flex:1;padding:36px 34px 10px;border-radius:36px;background:rgba(0,0,0,.25)}
.col.avec{background:#0a0a0c;border:4px solid #2dd4bf}
.tete{font-size:46px;font-weight:900;margin-bottom:26px}
.avec .tete{color:#2dd4bf}
.col .l{font-size:30px}
.col .v{font-size:84px;letter-spacing:-2px;margin-bottom:26px;white-space:nowrap}
.ex{margin-top:14px;font-size:26px;color:rgba(255,255,255,.7);text-align:right}
.ligne{margin-bottom:40px}
.choix{display:flex;align-items:center;gap:32px;margin-bottom:26px;padding:26px 36px;border-radius:32px;background:rgba(0,0,0,.25);font-size:58px;font-weight:800}
.choix span{width:86px;height:86px;border-radius:50%;background:#fff;color:#4c1d95;display:flex;align-items:center;justify-content:center;font-size:52px;font-weight:900;flex:none}
.l{font-size:44px;font-weight:700;color:rgba(255,255,255,.85);text-transform:uppercase;letter-spacing:1px}
.v{font-size:150px;line-height:1;font-weight:900;letter-spacing:-4px}
.q{margin-top:30px;padding:34px 44px;border-radius:36px;background:rgba(0,0,0,.28);border:3px solid rgba(255,255,255,.45);font-size:56px;line-height:1.2;font-weight:800}
.glisse{position:absolute;bottom:72px;right:80px;font-size:36px;font-weight:700}
.cta{position:absolute;bottom:72px;left:80px;right:80px;display:flex;justify-content:space-between;align-items:center;font-size:36px;font-weight:700}
.cta span{background:#fff;color:#0a0a0c;padding:20px 40px;border-radius:999px}`;

(async () => {
  const b = await chromium.launch();
  const pg = await b.newPage({ viewport: { width: 1080, height: 1350 } });
  for (let i = 0; i < S.length; i++) {
    const x = S[i];
    const haut = `<div class="marque"><img src="data:image/png;base64,${LOGO}">Oxa</div><div class="page">${i + 1}/${S.length}</div>`;
    await pg.setContent(`<html><head><meta charset="utf-8"><style>${css}</style></head><body style="background:${x.fond}">${haut}<div class="bloc">${x.html}</div>${x.bas}</body></html>`);
    await pg.waitForTimeout(150);
    await pg.screenshot({ path: `${O}/${i + 1}.png` });
  }
  await b.close();
})();

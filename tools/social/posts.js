// Social media images for CraftBuddy's Instagram and YouTube accounts, in English and Turkish:
//
//   node tools/social/posts.js [--only <name>] [--lang en|tr]
//
// Writes tools/social/out/<en|tr>/:
//   01-cover.png ... 06-directions.png  Instagram feed posts, 1080 x 1350 (4:5)
//   avatar.png                          profile picture, 800 x 800 (Instagram and YouTube)
//   youtube-banner.png                  YouTube channel art, 2560 x 1440 (text inside the 1546 x 423 safe area)
//
// The feature frames come from the CurseForge gallery (tools/gallery/promo.js), drawn over
// docs/ui-mockup-v4.html, so the look stays the Modern theme's. Captions: tools/social/README.md.
// Needs Playwright with Chromium.

const fs = require("fs");
const path = require("path");
const { chromium } = require("playwright");
const { SHOTS, COPY, CSS, icon } = require("../gallery/promo");

const repo = path.join(__dirname, "..", "..");
const outRoot = path.join(__dirname, "out");
const version = (fs.readFileSync(path.join(repo, "CHANGELOG.md"), "utf8").match(/^## (\S+)/m) || [])[1] || "1.0.0";

const T = {
  en: {
    game: "WoW Forever",
    free: "Free on CurseForge",
    search: "Search: CraftBuddy",
    langs: "English & Türkçe",
    coverEyebrow: "Profession addon",
    coverTitle: "Your profession<br>companion for<br><em>WoW Forever</em>.",
    coverLede: "Every profession from 1 to 300 in one clean window.",
    features: ["Guide to 300", "Shopping list", "Profit", "Craft queue", "Gathering glows", "One-key fishing", "Directions", "Enchanting"],
    bannerTitle: "The profession addon for <em>WoW Forever</em>",
    bannerSub: "Guide to 300 · Shopping list · Profit · Gathering · Fishing · Directions",
    notAffiliated: "Not affiliated with Blizzard Entertainment",
  },
  tr: {
    game: "WoW Forever",
    free: "CurseForge'da ücretsiz",
    search: "Ara: CraftBuddy",
    langs: "Türkçe & English",
    coverEyebrow: "Meslek addonu",
    coverTitle: "<em>WoW Forever</em> için<br>meslek<br>arkadaşın.",
    coverLede: "Her meslek 1'den 300'e, tek ve sade bir pencerede.",
    features: ["300'e rehber", "Alışveriş listesi", "Kâr", "Üretim kuyruğu", "Toplama ışıltıları", "Tek tuşla balık", "Yol tarifi", "Büyü (Enchanting)"],
    bannerTitle: "<em>WoW Forever</em> için meslek addonu",
    bannerSub: "300'e rehber · Alışveriş listesi · Kâr · Toplama · Balık · Yol tarifi",
    notAffiliated: "Blizzard Entertainment ile bağlantılı değildir",
  },
};

// Portrait layout over the gallery's frame styles (#shot).
const POST_CSS = `
  #shot.post { width: 1080px; height: 1350px;
    background:
      radial-gradient(800px 700px at 50% 74%, color-mix(in srgb, var(--hue) 22%, transparent), transparent 70%),
      radial-gradient(900px 600px at 0% 0%, rgba(92,120,78,.34), transparent 62%),
      radial-gradient(900px 700px at 100% 100%, rgba(70,78,120,.42), transparent 62%),
      linear-gradient(160deg, #171d15, #0e1013 55%, #13141b); }
  #shot.post::before { -webkit-mask-image: radial-gradient(800px 800px at 50% 70%, #000, transparent 75%); }
  #shot .p-top { position: absolute; left: 72px; right: 72px; top: 64px; display: flex; align-items: center; }
  #shot .p-top .sp { flex: 1; }
  #shot .p-game { height: 44px; padding: 0 20px; border-radius: 22px; display: inline-flex; align-items: center; gap: 10px;
    font-size: 19px; font-weight: 600; color: var(--gold); background: var(--gold-soft); box-shadow: inset 0 0 0 1px color-mix(in srgb, var(--gold) 40%, transparent); }
  #shot .p-head { position: absolute; left: 72px; right: 72px; top: 150px; }
  #shot .p-head .eyebrow { margin-top: 0; font-size: 19px; }
  #shot .p-head .title { font-size: 78px; margin-top: 16px; }
  #shot .p-head .lede { font-size: 25px; line-height: 1.45; margin-top: 22px; }
  #shot.post .area { left: 56px; right: 56px; top: 480px; bottom: 150px; }
  #shot .p-foot { position: absolute; left: 72px; right: 72px; bottom: 56px; display: flex; align-items: center; gap: 16px; font-size: 22px; font-weight: 600; }
  #shot .p-foot .p-cta { height: 56px; padding: 0 26px; border-radius: 28px; background: var(--gold); color: var(--on-gold); display: inline-flex; align-items: center; gap: 10px; }
  #shot .p-foot .p-muted { color: var(--t2); font-weight: 500; }
  #shot .p-foot .sp { flex: 1; }
  #shot .p-fine { position: absolute; left: 72px; right: 72px; bottom: 22px; font-size: 13px; color: var(--t3); display: flex; }
  #shot .p-fine .sp { flex: 1; }
  /* cover */
  #shot .p-bigmark { width: 132px; height: 132px; border-radius: 34px; background: var(--gold); color: var(--on-gold); display: grid; place-items: center;
    box-shadow: 0 30px 80px color-mix(in srgb, var(--gold) 35%, transparent); }
  #shot .p-cover { position: absolute; left: 72px; right: 72px; top: 0; bottom: 150px; display: flex; flex-direction: column; justify-content: center; }
  #shot .p-cover .eyebrow { margin-top: 56px; font-size: 19px; }
  #shot .p-cover .title { font-size: 92px; margin-top: 18px; }
  #shot .p-cover .lede { font-size: 28px; margin-top: 26px; }
  #shot .p-feats { display: grid; grid-template-columns: 1fr 1fr; gap: 14px 18px; margin-top: 48px; }
  #shot .p-feat { display: flex; align-items: center; gap: 14px; font-size: 25px; font-weight: 500; }
  #shot .p-feat .ck { width: 34px; height: 34px; border-radius: 10px; background: var(--gold-soft); color: var(--gold); display: grid; place-items: center; flex: none; }
  /* avatar and banner */
  #shot.avatar { width: 800px; height: 800px; display: grid; place-items: center; background: var(--gold); }
  #shot.avatar::before { display: none; }
  #shot.avatar .p-bigmark { width: 800px; height: 800px; border-radius: 0; box-shadow: none; }
  #shot.banner { width: 2560px; height: 1440px; display: flex; flex-direction: column; align-items: center; justify-content: center; text-align: center;
    background:
      radial-gradient(1200px 500px at 50% 50%, color-mix(in srgb, var(--gold) 16%, transparent), transparent 70%),
      radial-gradient(1400px 900px at 0% 0%, rgba(92,120,78,.34), transparent 62%),
      radial-gradient(1400px 900px at 100% 100%, rgba(70,78,120,.42), transparent 62%),
      linear-gradient(160deg, #171d15, #0e1013 55%, #13141b); }
  #shot.banner::before { -webkit-mask-image: radial-gradient(1300px 600px at 50% 50%, #000, transparent 75%); }
  #shot.banner .brand2 { font-size: 64px; gap: 26px; }
  #shot.banner .brand2 .mark { width: 96px; height: 96px; border-radius: 26px; }
  #shot.banner .title { font-size: 58px; margin-top: 26px; letter-spacing: -.02em; }
  #shot.banner .lede { font-size: 30px; margin-top: 22px; }
`;

const footer = (t) => `
  <div class="p-foot"><span class="p-cta">${icon("check", 18)}${t.free}</span><span class="p-muted">${t.search}</span><span class="sp"></span><span class="p-muted">${t.langs}</span></div>`;

const top = (t) => `
  <div class="p-top"><div class="brand2"><span class="mark">${icon("logo", 26)}</span>CraftBuddy</div><span class="sp"></span><span class="p-game">${t.game}</span></div>`;

const fine = (t, lang, preview) => `
  <div class="p-fine">${preview ? `<span>${COPY[lang].preview}</span>` : ""}<span class="sp"></span><span>${t.notAffiliated}</span></div>`;

function coverPost(lang) {
  const t = T[lang];
  const feats = t.features.map((f) => `<div class="p-feat"><span class="ck">${icon("check", 18)}</span>${f}</div>`).join("");
  return `
    <div class="p-cover">
      <div class="p-bigmark">${icon("logo", 78)}</div>
      <div class="eyebrow">${t.coverEyebrow}</div>
      <div class="title">${t.coverTitle}</div>
      <div class="lede">${t.coverLede}</div>
      <div class="p-feats">${feats}</div>
    </div>
    ${footer(t)}${fine(t, lang, false)}`;
}

function featurePost(shot, lang) {
  const t = T[lang], c = shot.copy[lang];
  return `
    ${top(t)}
    <div class="p-head">
      <div class="eyebrow">${c.eyebrow}</div>
      <div class="title">${c.title}</div>
      <div class="lede">${c.lede}</div>
    </div>
    <div class="area"><div class="comp">${shot.comp(shot.ui[lang]).replace(/\{version\}/g, version)}</div></div>
    ${footer(t)}${fine(t, lang, true)}`;
}

const avatar = () => `<div class="p-bigmark">${icon("logo", 400)}</div>`;

const banner = (lang) => {
  const t = T[lang];
  return `
    <div class="brand2"><span class="mark">${icon("logo", 60)}</span>CraftBuddy</div>
    <div class="title">${t.bannerTitle}</div>
    <div class="lede">${t.bannerSub}</div>`;
};

// [file name, root class, width, height, hue, html(lang), fit the frame?]
function jobs() {
  const list = [["01-cover", "post", 1080, 1350, "#E6B04A", coverPost, false]];
  SHOTS.forEach((shot, i) => {
    list.push([`${String(i + 2).padStart(2, "0")}-${shot.name}`, "post", 1080, 1350, shot.hue, (lang) => featurePost(shot, lang), true]);
  });
  list.push(["avatar", "avatar", 800, 800, "#E6B04A", avatar, false]);
  list.push(["youtube-banner", "banner", 2560, 1440, "#E6B04A", banner, false]);
  return list;
}

async function main() {
  const arg = (name) => (process.argv.includes(name) ? process.argv[process.argv.indexOf(name) + 1] : null);
  const only = arg("--only");
  const langs = arg("--lang") ? [arg("--lang")] : ["en", "tr"];
  const browser = await chromium.launch();

  for (const [name, cls, w, h, hue, html, fit] of jobs()) {
    if (only && !name.includes(only)) continue;
    const page = await browser.newPage({ viewport: { width: w, height: h }, deviceScaleFactor: 1 });
    await page.goto("file://" + path.join(repo, "docs", "ui-mockup-v4.html"));
    await page.addStyleTag({ content: CSS + POST_CSS });
    for (const lang of langs) {
      if (name === "avatar" && lang !== langs[0]) continue; // the avatar has no text
      await page.evaluate(({ html, hue, lang, cls }) => {
        let root = document.getElementById("shot");
        if (root) root.remove();
        root = document.createElement("div");
        root.id = "shot";
        root.className = cls;
        root.lang = lang;
        root.style.setProperty("--hue", hue);
        root.innerHTML = html;
        document.body.append(root);
      }, { html: html(lang), hue, lang, cls });
      await page.evaluate(() => document.fonts.ready);
      if (fit) {
        await page.evaluate(() => {
          const area = document.querySelector("#shot .area"), comp = document.querySelector("#shot .comp");
          area.style.top = Math.round(document.querySelector("#shot .p-head").getBoundingClientRect().bottom + 36) + "px";
          const box = area.getBoundingClientRect();
          comp.style.zoom = Math.min(box.width / comp.offsetWidth, box.height / comp.offsetHeight, 1.6).toFixed(3);
        });
      }
      const dir = name === "avatar" ? outRoot : path.join(outRoot, lang);
      fs.mkdirSync(dir, { recursive: true });
      const file = path.join(dir, `${name}.png`);
      await page.screenshot({ path: file });
      console.log(path.relative(repo, file), (fs.statSync(file).size / 1e6).toFixed(2) + " MB");
    }
    await page.close();
  }
  await browser.close();
}

main().catch((e) => { console.error(e); process.exit(1); });

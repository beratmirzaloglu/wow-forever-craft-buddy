// Composes the CurseForge gallery (1920x1080) and the Reddit clip from in-game screenshots:
//
//   node tools/gallery/compose.js            (everything)
//   node tools/gallery/compose.js 01-guide   (one gallery image)
//   node tools/gallery/compose.js clip       (only the Reddit clip)
//
// Input:  docs/curseforge/gallery/raw/<name>.webp (game screenshots, English UI, Classic theme)
// Output: docs/curseforge/gallery/NN-<name>.png, tools/out/reddit/craftbuddy.mp4 and .gif (needs ffmpeg).
// Needs Playwright with Chromium and the Inter / Inter Display fonts (CraftBuddy/Media/Fonts has Inter;
// Inter Display falls back to it).
const fs = require("fs");
const path = require("path");
const { execFileSync } = require("child_process");
const { chromium } = require("playwright");

const REPO = path.join(__dirname, "..", "..");
const RAW = path.join(REPO, "docs", "curseforge", "gallery", "raw");
const FONTS = path.join(REPO, "CraftBuddy", "Media", "Fonts");
const LOGO = path.join(REPO, "docs", "curseforge", "logo-512.png");
const GALLERY = path.join(REPO, "docs", "curseforge", "gallery");
const CLIP = path.join(REPO, "tools", "out", "reddit");
const FRAMES = path.join(CLIP, "frames");
fs.mkdirSync(FRAMES, { recursive: true });

const img = (n) => "file://" + path.join(RAW, n + ".webp");

const SLIDES = [
  { id: "01-guide", src: "guide", w: 1217, h: 767,
    kicker: "Guide to 300",
    title: "Your road to 300,<br>step by step",
    body: "From your current skill: what to craft, how many, what you already have, and what it really costs after you vendor the products.",
    points: ["A trainer stop at every rank cap", "Cheapest, Recommended or I gather", "Queue any step in one click"],
    gif: "Your road to 300, step by step" },
  { id: "02-shopping", src: "shopping", w: 1217, h: 763,
    kicker: "Shopping",
    title: "Every reagent<br>for the whole way",
    body: "Counted against your bags, your bank and your other characters.",
    points: ["See exactly what is missing", "One click sends the list to Auctionator"],
    gif: "Every reagent for the whole way, one click to Auctionator" },
  { id: "03-profit", src: "profit", w: 1218, h: 763,
    kicker: "Profit",
    title: "What actually<br>makes gold",
    body: "Your recipes ranked by profit, from the cheapest source of each reagent: vendor, auction house or your own craft.",
    points: ["Recipes you know or can learn now", "Auction prices after the 5% cut"],
    gif: "What actually makes gold" },
  { id: "04-queue", src: "queue", w: 1240, h: 776,
    kicker: "Craft queue",
    title: "Queue it.<br>Craft it.",
    body: "Queue guide steps or recipes and see what the whole queue still needs.",
    points: ["One click at the profession window crafts the next row", "Missing reagents straight to Auctionator"],
    gif: "Queue it, craft it with one click" },
  { id: "05-missing-recipes", src: "missing-recipes", w: 1747, h: 818, layout: "top",
    kicker: "Missing recipes",
    title: "Recipes you are still missing, and where to get them",
    body: "Trainer, vendor, drop or quest, sorted by how big an upgrade each one is for you. Directions in one click.",
    gif: "Recipes you still miss, and where to get them" },
  { id: "06-gathering", src: "gathering", w: 1223, h: 766,
    kicker: "Gathering",
    title: "Where to gather<br>at your skill",
    body: "Every skill range with its zones. A click on a zone puts a waypoint there.",
    points: ["Sessions and gold per hour", "Glows on the vein or herb in front of you", "Node memory with a minimap route"],
    gif: "Where to gather at your skill" },
];
const GIF_EXTRA = [
  { id: "07-characters", src: "characters", w: 1237, h: 768, gif: "Every character's professions in one place" },
];

const css = `
@font-face { font-family: Inter; src: local("Inter Regular"), local("Inter"), url(file://${FONTS}/Inter-Regular.ttf); font-weight: 400; }
@font-face { font-family: Inter; src: local("Inter Medium"), url(file://${FONTS}/Inter-Medium.ttf); font-weight: 500; }
@font-face { font-family: Inter; src: local("Inter SemiBold"), url(file://${FONTS}/Inter-SemiBold.ttf); font-weight: 600; }
@font-face { font-family: InterD; src: local("Inter Display Bold"), local("Inter Bold"), url(file://${FONTS}/Inter-SemiBold.ttf); font-weight: 700; }
@font-face { font-family: InterD; src: local("Inter Display ExtraBold"), local("Inter ExtraBold"), url(file://${FONTS}/Inter-SemiBold.ttf); font-weight: 800; }
* { box-sizing: border-box; margin: 0; padding: 0; }
html, body { width: var(--W); height: var(--H); overflow: hidden; background: #0d0b09; }
body { font-family: Inter, sans-serif; color: #efe9df; position: relative; }
.bg { position: absolute; inset: -80px; background-size: cover; background-position: center; filter: blur(38px) saturate(1.1) brightness(.42); transform: scale(1.1); }
.tint { position: absolute; inset: 0;
  background:
    radial-gradient(1200px 700px at 72% 55%, rgba(255,200,90,.10), transparent 60%),
    radial-gradient(900px 600px at 0% 0%, rgba(255,210,0,.08), transparent 60%),
    linear-gradient(90deg, rgba(10,8,6,.92) 0%, rgba(10,8,6,.55) 38%, rgba(10,8,6,.35) 100%); }
.vig { position: absolute; inset: 0; box-shadow: inset 0 0 260px rgba(0,0,0,.75); }
.brand { position: absolute; display: flex; align-items: center; gap: 14px; }
.logo { width: var(--L); height: var(--L); border-radius: calc(var(--L) * .24); overflow: hidden; position: relative; flex: none;
  box-shadow: 0 6px 18px rgba(0,0,0,.5), 0 0 0 1px rgba(255,255,255,.08); }
.logo img { position: absolute; width: calc(var(--L) * 512 / 410); left: calc(var(--L) * -51 / 410); top: calc(var(--L) * -51 / 410); }
.brand b { font-family: InterD; font-weight: 800; letter-spacing: -.01em; color: #fff; }
.brand span { color: #b9ab95; font-weight: 500; }
.shot { position: absolute; border-radius: 10px; overflow: hidden;
  box-shadow: 0 40px 90px rgba(0,0,0,.65), 0 10px 30px rgba(0,0,0,.5), 0 0 0 1px rgba(255,210,120,.18); }
.shot img { display: block; width: 100%; height: 100%; }
.kicker { font-weight: 600; letter-spacing: .14em; text-transform: uppercase; color: #ffd200; }
.title { font-family: InterD; font-weight: 800; letter-spacing: -.02em; line-height: 1.04; color: #fff; text-wrap: balance; }
.body { color: #d4cabb; line-height: 1.45; }
.points { list-style: none; display: grid; gap: 14px; }
.points li { display: flex; gap: 12px; align-items: flex-start; color: #efe6d6; font-weight: 500; line-height: 1.35; }
.points li::before { content: ""; flex: none; width: 9px; height: 9px; margin-top: .48em; border-radius: 2px; transform: rotate(45deg); background: #ffd200; box-shadow: 0 0 10px rgba(255,210,0,.6); }
.foot { position: absolute; color: #9d917f; font-weight: 500; }
.foot em { font-style: normal; color: #ffd200; }
`;

function fit(w, h, maxW, maxH) {
  const s = Math.min(maxW / w, maxH / h);
  return { w: Math.round(w * s), h: Math.round(h * s) };
}

function slideHTML(s) {
  const W = 1920, H = 1080, pad = 76;
  let content;
  if (s.layout === "top") {
    const top = 250;
    const f = fit(s.w, s.h, W - pad * 2, H - top - 50 - 84);
    const x = Math.round((W - f.w) / 2);
    content = `
    <div style="position:absolute;left:${pad}px;top:${pad + 70}px;width:${W - pad * 2}px">
      <div class="kicker" style="font-size:20px">${s.kicker}</div>
      <div class="title" style="font-size:52px;margin-top:12px">${s.title}</div>
      <div class="body" style="font-size:23px;margin-top:12px;max-width:1400px">${s.body}</div>
    </div>
    <div class="shot" style="left:${x}px;top:${top + 50}px;width:${f.w}px;height:${f.h}px"><img src="${img(s.src)}"></div>`;
  } else {
    const colW = 470, gap = 64;
    const areaX = pad + colW + gap, areaW = W - areaX - pad + 20;
    const f = fit(s.w, s.h, areaW, H - pad * 2 - 40);
    const y = Math.round((H - f.h) / 2) + 14;
    content = `
    <div style="position:absolute;left:${pad}px;top:0;bottom:0;width:${colW}px;display:flex;flex-direction:column;justify-content:center">
      <div class="kicker" style="font-size:20px">${s.kicker}</div>
      <div class="title" style="font-size:62px;margin-top:18px">${s.title}</div>
      <div class="body" style="font-size:23px;margin-top:24px">${s.body}</div>
      ${s.points ? `<ul class="points" style="font-size:21px;margin-top:34px">${s.points.map((p) => `<li>${p}</li>`).join("")}</ul>` : ""}
    </div>
    <div class="shot" style="left:${areaX}px;top:${y}px;width:${f.w}px;height:${f.h}px"><img src="${img(s.src)}"></div>`;
  }
  return `<!doctype html><html><head><meta charset="utf-8"><style>:root{--W:${W}px;--H:${H}px;--L:44px}${css}</style></head><body>
  <div class="bg" style="background-image:url('${img(s.src)}')"></div><div class="tint"></div><div class="vig"></div>
  <div class="brand" style="left:${pad}px;top:${pad - 18}px"><div class="logo"><img src="file://${LOGO}"></div>
    <div style="font-size:24px"><b>CraftBuddy</b> <span>&nbsp;·&nbsp; for WoW Forever</span></div></div>
  ${content}
  <div class="foot" style="right:${pad}px;bottom:34px;font-size:17px">Free · English &amp; Turkish · every feature can be turned off</div>
  </body></html>`;
}

function frameHTML(s) {
  const W = 1280, H = 800, top = 92;
  const f = fit(s.w, s.h, W - 64, H - top - 28);
  const x = Math.round((W - f.w) / 2);
  return `<!doctype html><html><head><meta charset="utf-8"><style>:root{--W:${W}px;--H:${H}px;--L:34px}${css}</style></head><body>
  <div class="bg" style="background-image:url('${img(s.src)}')"></div><div class="tint" style="background:rgba(10,8,6,.45)"></div><div class="vig"></div>
  <div class="brand" style="left:32px;top:28px"><div class="logo"><img src="file://${LOGO}"></div></div>
  <div class="title" style="position:absolute;left:84px;right:32px;top:28px;height:34px;display:flex;align-items:center;font-size:30px;letter-spacing:-.01em">${s.gif}</div>
  <div class="shot" style="left:${x}px;top:${top}px;width:${f.w}px;height:${f.h}px;border-radius:8px"><img src="${img(s.src)}"></div>
  </body></html>`;
}

function endHTML() {
  const W = 1280, H = 800;
  return `<!doctype html><html><head><meta charset="utf-8"><style>:root{--W:${W}px;--H:${H}px;--L:150px}${css}</style></head><body>
  <div class="bg" style="background-image:url('${img("guide")}')"></div><div class="tint" style="background:rgba(10,8,6,.62)"></div><div class="vig"></div>
  <div style="position:absolute;inset:0;display:flex;flex-direction:column;align-items:center;justify-content:center;text-align:center">
    <div class="logo"><img src="file://${LOGO}"></div>
    <div class="title" style="font-size:76px;margin-top:34px">CraftBuddy</div>
    <div class="body" style="font-size:28px;margin-top:14px">Your profession companion for WoW Forever</div>
    <div class="kicker" style="font-size:22px;margin-top:40px">Free on CurseForge</div>
  </div></body></html>`;
}

(async () => {
  const browser = await chromium.launch();
  const shoot = async (html, w, h, file) => {
    const page = await browser.newPage({ viewport: { width: w, height: h }, deviceScaleFactor: 1 });
    const tmp = file.replace(/\.png$/, ".html");
    fs.writeFileSync(tmp, html);
    await page.goto("file://" + tmp, { waitUntil: "load" });
    await page.evaluate(() => document.fonts.ready);
    await page.waitForTimeout(150);
    await page.screenshot({ path: file });
    await page.close();
    fs.unlinkSync(tmp);
    console.log(file);
  };
  const only = process.argv[2];
  if (only !== "clip")
  for (const s of SLIDES) {
    if (only && !s.id.startsWith(only)) continue;
    await shoot(slideHTML(s), 1920, 1080, path.join(GALLERY, s.id + ".png"));
  }
  if (!only || only === "clip") {
    let i = 0;
    for (const s of [SLIDES[0], SLIDES[3], SLIDES[1], SLIDES[2], SLIDES[4], SLIDES[5], ...GIF_EXTRA]) {
      await shoot(frameHTML(s), 1280, 800, path.join(FRAMES, String(++i).padStart(2, "0") + ".png"));
    }
    await shoot(endHTML(), 1280, 800, path.join(FRAMES, String(++i).padStart(2, "0") + ".png"));
    makeClip(i);
  }
  await browser.close();
  for (const s of SLIDES) {
    const file = path.join(GALLERY, s.id + ".png");
    if (fs.existsSync(file) && fs.statSync(file).size > 2 * 1024 * 1024) console.warn("over CurseForge's 2 MB: " + file);
  }
})();

// Crossfades the frames into an MP4 (for Reddit) and a GIF (where video does not play).
function makeClip(n) {
  const fade = 0.45, fps = 30;
  const durs = Array.from({ length: n }, (_, i) => (i === 0 ? 3.2 : i === n - 1 ? 2.6 : 2.8));
  const args = ["-y", "-loglevel", "error"];
  durs.forEach((d, i) => args.push("-loop", "1", "-t", String(d + fade), "-framerate", String(fps), "-i", path.join(FRAMES, String(i + 1).padStart(2, "0") + ".png")));
  const parts = [];
  let prev = "0:v", offset = 0;
  for (let i = 1; i < n; i++) {
    offset += durs[i - 1];
    parts.push(`[${prev}][${i}:v]xfade=transition=fade:duration=${fade}:offset=${offset.toFixed(3)}[v${i}]`);
    prev = "v" + i;
  }
  parts.push(`[${prev}]format=yuv420p[out]`);
  const mp4 = path.join(CLIP, "craftbuddy.mp4"), gif = path.join(CLIP, "craftbuddy.gif");
  execFileSync("ffmpeg", [...args, "-filter_complex", parts.join(";"), "-map", "[out]", "-c:v", "libx264", "-crf", "18", "-preset", "slow", "-movflags", "+faststart", mp4], { stdio: "inherit" });
  execFileSync("ffmpeg", ["-y", "-loglevel", "error", "-i", mp4, "-vf",
    "fps=10,scale=960:-1:flags=lanczos,split[a][b];[a]palettegen=max_colors=128:stats_mode=full[p];[b][p]paletteuse=dither=bayer:bayer_scale=4:diff_mode=rectangle", gif], { stdio: "inherit" });
  console.log(mp4 + "\n" + gif);
}

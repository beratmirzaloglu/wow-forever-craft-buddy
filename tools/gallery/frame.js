// Frames in-game screenshots into the CurseForge gallery images, in English and Turkish:
//
//   node tools/gallery/frame.js [--only <name>] [--lang en|tr] [--plain] [--screens <dir>] [--out <dir>] [--frames <json>]
//
// --plain writes docs/curseforge/gallery/plain/: the same frames without the title and the line (for places that
// do not take written text on images, like r/wowforever's AI rule: the titles were written with AI).
//
// Reads the full-screen screenshots in docs/curseforge/screens/ (PNG or JPG, any resolution) and writes
// docs/curseforge/gallery/<en|tr>/<nn>-<name>.jpg (1920 x 1080, under CurseForge's 2 MB). Each image is the
// screenshot itself, blurred and darkened behind, with the part that matters cut out sharp and enlarged, and a
// big title and one line that read in CurseForge's small preview too. The shot list (which screenshot to take
// and how) is in docs/curseforge/PROJECT.md, Galeri. Needs Playwright with Chromium.
//
// A shot:
//   name     the output name; also the screenshot's name (docs/curseforge/screens/<src or name>.png|jpg)
//   src      another screenshot's name, when two shots use one screenshot
//   srcTr    the Turkish screenshot, when the Turkish image shows the Turkish interface
//   layout   "side": text on the left, the cut-outs on the right (for windows)
//            "scene": the screenshot sharp and whole (cropped by `view`), text in the bottom left (for the world)
//   view     [x, y, w, h] of the screenshot shown in "scene" and behind "side" (default: all of it)
//   bg       another screenshot to show behind (its `view`), when this one has too little of the game
//   maxZoom  how far the cuts may grow (default 2), for small screenshots
//   cuts     [{ box: [x, y, w, h], at: [x, y, w, h]? }]: parts of the screenshot, in its own pixels. Without `at`
//            the cuts sit side by side in the free area, as large as fits (at most 2x). `at` places a cut in the
//            output's pixels instead.
//   rings    [[x, y, r]]: gold circles around something, in the output's pixels
//   en, tr   [title, line]
//   badge    { en, tr }: a small label above the title (optional)

const fs = require("fs");
const path = require("path");
const { chromium } = require("playwright");

const repo = path.join(__dirname, "..", "..");
const argOf = (k) => (process.argv.includes(k) ? process.argv[process.argv.indexOf(k) + 1] : null);
const screens = argOf("--screens") || path.join(repo, "docs", "curseforge", "screens");
const outRoot = argOf("--out") || path.join(repo, "docs", "curseforge", "gallery");
const fontDir = path.join(repo, "CraftBuddy", "Media", "Fonts");
const logo = path.join(repo, "docs", "curseforge", "logo-512.png");
const W = 1920, H = 1080;
const LIMIT = 2000000; // CurseForge takes images up to 2 MB

// Coordinates are filled in once the screenshots are in (they depend on the screenshot's resolution and layout).
const SHOTS = require(argOf("--frames") ? path.resolve(argOf("--frames")) : "./frames.json");

const ACCENT = "#f2b45c";

const CSS = `
  * { box-sizing: border-box; margin: 0; }
  html, body { width: ${W}px; height: ${H}px; overflow: hidden; background: #0d0f12; }
  body { font-family: Inter, system-ui, sans-serif; color: #f4efe6; position: relative; }
  .bg { position: absolute; inset: -40px; background-size: cover; background-position: center; }
  .side .bg { filter: blur(14px) brightness(0.42) saturate(1.1); }
  .scene .bg { inset: 0; }
  .shade { position: absolute; inset: 0; }
  .side .shade { background: linear-gradient(90deg, rgba(8,9,12,0.88) 0%, rgba(8,9,12,0.55) 34%, rgba(8,9,12,0.15) 60%, transparent 100%); }
  .scene .shade { background:
      linear-gradient(0deg, rgba(8,9,12,0.92) 0%, rgba(8,9,12,0.65) 24%, rgba(8,9,12,0) 46%),
      linear-gradient(90deg, rgba(8,9,12,0.55) 0%, rgba(8,9,12,0) 45%); }
  .copy { position: absolute; display: flex; flex-direction: column; }
  .side .copy { left: 80px; top: 0; bottom: 0; width: 500px; justify-content: center; }
  .scene .copy { left: 88px; bottom: 80px; width: 1180px; }
  .brand { display: flex; align-items: center; gap: 14px; font-size: 26px; font-weight: 600; letter-spacing: 0.2px; }
  .brand img { width: 46px; height: 46px; border-radius: 10px; }
  .brand span { color: ${ACCENT}; }
  .brand small { font-size: 20px; font-weight: 500; color: rgba(244,239,230,0.62); margin-left: 4px; }
  .badge { align-self: flex-start; margin-top: 30px; padding: 8px 16px; border-radius: 8px; font-size: 20px; font-weight: 600;
    color: ${ACCENT}; background: rgba(242,180,92,0.14); border: 1px solid rgba(242,180,92,0.45); }
  .title { font-size: 76px; font-weight: 600; line-height: 1.06; margin-top: 26px; letter-spacing: -1px;
    text-shadow: 0 3px 18px rgba(0,0,0,0.6); }
  .side .title { font-size: 70px; }
  .scene .title { font-size: 84px; }
  .line { font-size: 31px; line-height: 1.38; margin-top: 22px; color: rgba(244,239,230,0.86); text-shadow: 0 2px 10px rgba(0,0,0,0.7); }
  .cut { position: absolute; border-radius: 14px; background-repeat: no-repeat;
    box-shadow: 0 0 0 2px rgba(242,180,92,0.75), 0 24px 70px rgba(0,0,0,0.75), 0 6px 18px rgba(0,0,0,0.5); }
  .ring { position: absolute; border-radius: 50%; border: 5px solid ${ACCENT};
    box-shadow: 0 0 0 3px rgba(0,0,0,0.45), 0 0 26px rgba(242,180,92,0.7); }
`;

function dataUri(file) {
  const ext = path.extname(file).slice(1).toLowerCase();
  return `data:image/${ext === "jpg" ? "jpeg" : ext};base64,${fs.readFileSync(file).toString("base64")}`;
}

function findScreen(name) {
  for (const ext of ["png", "jpg", "jpeg"]) {
    const file = path.join(screens, `${name}.${ext}`);
    if (fs.existsSync(file)) return file;
  }
  return null;
}

// PNG and JPEG sizes, read from the file's header (no image library needed).
function imageSize(file) {
  const b = fs.readFileSync(file);
  if (b.readUInt32BE(0) === 0x89504e47) return [b.readUInt32BE(16), b.readUInt32BE(20)];
  let i = 2;
  while (i < b.length) {
    const marker = b.readUInt16BE(i);
    const len = b.readUInt16BE(i + 2);
    if (marker >= 0xffc0 && marker <= 0xffcf && ![0xffc4, 0xffc8, 0xffcc].includes(marker)) {
      return [b.readUInt16BE(i + 7), b.readUInt16BE(i + 5)];
    }
    i += 2 + len;
  }
  throw new Error(`${file}: unknown image`);
}

// The free area the cuts go into, in output pixels.
const AREA = { side: [620, 60, W - 620 - 60, H - 120], scene: [W - 900, 70, 830, 620] };
const PLAIN_AREA = [70, 60, W - 140, H - 120]; // --plain: no text, the cut takes the frame
const GAP = 36;
const MAX_ZOOM = 2;

// Lays the cuts without `at` out in a row (or a column, if that is larger) inside the area.
function place(cuts, area, maxZoom = MAX_ZOOM) {
  const free = cuts.filter((c) => !c.at);
  if (!free.length) return;
  const [ax, ay, aw, ah] = area;
  const fit = (dir) => {
    const sumW = free.reduce((s, c) => s + c.box[2], 0), maxW = Math.max(...free.map((c) => c.box[2]));
    const sumH = free.reduce((s, c) => s + c.box[3], 0), maxH = Math.max(...free.map((c) => c.box[3]));
    const gaps = GAP * (free.length - 1);
    return dir === "row"
      ? Math.min((aw - gaps) / sumW, ah / maxH, maxZoom)
      : Math.min(aw / maxW, (ah - gaps) / sumH, maxZoom);
  };
  const dir = fit("row") >= fit("column") ? "row" : "column";
  const z = fit(dir);
  const total = free.reduce((s, c) => s + (dir === "row" ? c.box[2] : c.box[3]) * z, 0) + GAP * (free.length - 1);
  let pos = (dir === "row" ? ax + (aw - total) / 2 : ay + (ah - total) / 2);
  for (const c of free) {
    const w = c.box[2] * z, h = c.box[3] * z;
    c.at = dir === "row" ? [pos, ay + (ah - h) / 2, w, h] : [ax + (aw - w) / 2, pos, w, h];
    pos += (dir === "row" ? w : h) + GAP;
  }
}

function html(shot, lang, file, bgFile) {
  const [sw, sh] = imageSize(file);
  const src = dataUri(file);
  const [bw, bh] = bgFile ? imageSize(bgFile) : [sw, sh];
  const bgSrc = bgFile ? dataUri(bgFile) : src;
  const layout = shot.layout || "side";
  const view = shot.view || [0, 0, bw, bh];
  const cuts = (shot.cuts || []).map((c) => ({ box: c.box, at: c.at && c.at.slice() }));
  const plain = lang === "plain";
  place(cuts, plain ? PLAIN_AREA : shot.area || AREA[layout], shot.maxZoom);
  const [title, line] = plain ? ["", ""] : shot[lang];
  const badge = shot.badge && shot.badge[lang];
  const faces = [[400, "Inter-Regular"], [500, "Inter-Medium"], [600, "Inter-SemiBold"]]
    .map(([w, f]) => `@font-face { font-family: Inter; font-weight: ${w}; src: url("${dataUri(path.join(fontDir, f + ".ttf")).replace("image/ttf", "font/ttf")}"); }`)
    .join("\n");

  // The background shows `view` scaled to cover the frame.
  const bz = Math.max(W / view[2], H / view[3]);
  const bg = `background-image:url(${bgSrc});background-size:${bw * bz}px ${bh * bz}px;` +
    `background-position:${-view[0] * bz + (W - view[2] * bz) / 2}px ${-view[1] * bz + (H - view[3] * bz) / 2}px;`;
  const bgBox = layout === "scene" ? bg : bg.replace(/background-position:([-\d.]+)px ([-\d.]+)px/, (m, x, y) =>
    `background-position:${+x + 40}px ${+y + 40}px`); // .side .bg sits 40px outside the frame for the blur

  const cutHtml = cuts.map(({ box: [x, y, w, h], at: [ox, oy, ow, oh] }) => {
    const zx = ow / w, zy = oh / h;
    return `<div class="cut" style="left:${ox}px;top:${oy}px;width:${ow}px;height:${oh}px;` +
      `background-image:url(${src});background-size:${sw * zx}px ${sh * zy}px;background-position:${-x * zx}px ${-y * zy}px"></div>`;
  }).join("");
  const rings = (shot.rings || []).map(([x, y, r]) =>
    `<div class="ring" style="left:${x - r}px;top:${y - r}px;width:${2 * r}px;height:${2 * r}px"></div>`).join("");

  return `<!doctype html><html><head><meta charset="utf-8"><style>${faces}${CSS}</style></head>
  <body class="${layout}">
    <div class="bg" style="${bgBox}"></div>${plain && layout === "scene" ? "" : '<div class="shade"></div>'}
    ${cutHtml}${rings}
    ${plain ? "" : `<div class="copy">
      <div class="brand"><img src="${dataUri(logo)}"><span>CraftBuddy</span><small>· WoW Forever</small></div>
      ${badge ? `<div class="badge">${badge}</div>` : ""}
      <div class="title">${title}</div>
      <div class="line">${line}</div>
    </div>`}
  </body></html>`;
}

async function main() {
  const only = argOf("--only"), onlyLang = argOf("--lang");
  const browser = await chromium.launch();
  const page = await browser.newPage({ viewport: { width: W, height: H }, deviceScaleFactor: 1 });
  let missing = 0;
  for (const lang of process.argv.includes("--plain") ? ["plain"] : ["en", "tr"]) {
    if (onlyLang && lang !== onlyLang) continue;
    const dir = path.join(outRoot, lang);
    fs.mkdirSync(dir, { recursive: true });
    // Images are numbered among the shots that have a screenshot, so a missing one leaves no gap.
    const has = SHOTS.map((shot) => !!findScreen((lang === "tr" && shot.srcTr) || shot.src || shot.name));
    for (let i = 0; i < SHOTS.length; i++) {
      const shot = SHOTS[i];
      if (only && shot.name !== only) continue;
      const name = (lang === "tr" && shot.srcTr) || shot.src || shot.name;
      const file = findScreen(name);
      if (!file) { console.warn(`skip ${shot.name}: no docs/curseforge/screens/${name}.png`); missing++; continue; }
      const bgFile = shot.bg ? findScreen(shot.bg) : null;
      await page.setContent(html(shot, lang, file, bgFile), { waitUntil: "load" });
      await page.evaluate(() => document.fonts.ready);
      const out = path.join(dir, `${String(has.slice(0, i + 1).filter(Boolean).length).padStart(2, "0")}-${shot.name}.jpg`);
      for (const quality of [92, 86, 80, 72]) {
        await page.screenshot({ path: out, type: "jpeg", quality });
        if (fs.statSync(out).size <= LIMIT) break;
      }
      if (fs.statSync(out).size > LIMIT) throw new Error(`${path.relative(repo, out)} is over 2 MB`);
      console.log(path.relative(repo, out) + `  ${Math.round(fs.statSync(out).size / 1024)} KB`);
    }
  }
  await browser.close();
  if (missing) console.warn(`${missing} image(s) skipped: their screenshots are not in docs/curseforge/screens/ yet`);
}

main().catch((e) => { console.error(e); process.exit(1); });

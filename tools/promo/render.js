// Renders tools/promo/short.html (a 1080 × 1920 YouTube Shorts ad) frame by frame, then
// tools/promo/music.py writes the soundtrack and ffmpeg muxes both into an MP4.
//
//   node tools/promo/render.js [--lang tr|en] [--out dir] [--fps 30]
//   node tools/promo/render.js --stills 1,4,8.2     (only PNGs at these seconds, for checking)
//
// Needs Playwright with Chromium, ffmpeg, Python 3 with numpy.
const fs = require("fs");
const path = require("path");
const { execFileSync } = require("child_process");
const { chromium } = require("playwright");

const arg = (name, def) => { const i = process.argv.indexOf("--" + name); return i > 0 ? process.argv[i + 1] : def; };
const lang = arg("lang", "tr");
const fps = +arg("fps", 30);
const out = path.resolve(arg("out", path.join(__dirname, "out")));
const stills = arg("stills", null);
fs.mkdirSync(out, { recursive: true });

(async () => {
  const browser = await chromium.launch();
  const page = await browser.newPage({ viewport: { width: 1080, height: 1920 }, deviceScaleFactor: 1 });
  await page.goto("file://" + path.join(__dirname, "short.html") + "?lang=" + lang);
  await page.evaluate(() => window.ready);
  const duration = await page.evaluate(() => window.DURATION);

  if (stills) {
    for (const s of stills.split(",").map(Number)) {
      await page.evaluate((t) => window.render(t), s);
      const f = path.join(out, `still-${lang}-${s.toFixed(2)}.png`);
      await page.screenshot({ path: f });
      console.log(f);
    }
    await browser.close();
    return;
  }

  const frames = path.join(out, `frames-${lang}`);
  fs.rmSync(frames, { recursive: true, force: true });
  fs.mkdirSync(frames);
  const n = Math.round(duration * fps);
  // several pages render interleaved frames in parallel
  const workers = +arg("workers", 4);
  let done = 0;
  const work = async (w) => {
    const p = w === 0 ? page : await browser.newPage({ viewport: { width: 1080, height: 1920 }, deviceScaleFactor: 1 });
    if (w !== 0) { await p.goto("file://" + path.join(__dirname, "short.html") + "?lang=" + lang); await p.evaluate(() => window.ready); }
    for (let i = w; i < n; i += workers) {
      await p.evaluate((t) => window.render(t), i / fps);
      await p.screenshot({ path: path.join(frames, String(i).padStart(5, "0") + ".png") });
      if (++done % 60 === 0) console.log(`frame ${done}/${n}`);
    }
  };
  await Promise.all([...Array(workers).keys()].map(work));
  await browser.close();

  const wav = path.join(out, "music.wav");
  if (!fs.existsSync(wav)) execFileSync("python3", [path.join(__dirname, "music.py"), wav, String(duration)], { stdio: "inherit" });
  const mp4 = path.join(out, `craftbuddy-short-${lang}.mp4`);
  execFileSync("ffmpeg", ["-y", "-loglevel", "error", "-framerate", String(fps), "-i", path.join(frames, "%05d.png"), "-i", wav,
    "-c:v", "libx264", "-preset", "slow", "-crf", "17", "-pix_fmt", "yuv420p", "-profile:v", "high", "-movflags", "+faststart",
    "-c:a", "aac", "-b:a", "192k", "-shortest", mp4], { stdio: "inherit" });
  console.log(mp4);
})();

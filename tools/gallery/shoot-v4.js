// Renders the 4.0 proposal screens in docs/ui-mockup-v4.html to PNGs, one per section's stage:
//
//   node tools/gallery/shoot-v4.js [outDir]
//
// Default outDir: docs/proposal-v4. Needs Playwright with Chromium.
const fs = require("fs");
const path = require("path");
const { chromium } = require("playwright");

const repo = path.join(__dirname, "..", "..");
const out = process.argv[2] || path.join(repo, "docs", "proposal-v4");
fs.mkdirSync(out, { recursive: true });

(async () => {
  const browser = await chromium.launch();
  const page = await browser.newPage({ viewport: { width: 1320, height: 1000 }, deviceScaleFactor: 2 });
  await page.goto("file://" + path.join(repo, "docs", "ui-mockup-v4.html"));
  await page.evaluate(() => document.fonts.ready);
  const sections = await page.$$("section");
  for (const section of sections) {
    const id = await section.getAttribute("id");
    const stage = await section.$(".stage");
    const file = path.join(out, `${id}.png`);
    await stage.screenshot({ path: file });
    console.log(file);
  }
  await browser.close();
})();

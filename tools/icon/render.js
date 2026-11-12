// Renders the app icon (docs/icon-proposals.html, proposal C: the smiling anvil) to a 128 px PNG with a
// transparent background, then tools/icon/to_tga.py writes CraftBuddy/Media/Textures/app-icon.tga.
//
//   node tools/icon/render.js && python3 tools/icon/to_tga.py
const path = require("path");
const { chromium } = require("playwright");

const repo = path.join(__dirname, "..", "..");
(async () => {
  const browser = await chromium.launch();
  const page = await browser.newPage({ viewport: { width: 128, height: 128 }, deviceScaleFactor: 1 });
  await page.goto("file://" + path.join(repo, "docs", "icon-proposals.html"));
  await page.evaluate(() => {
    document.body.innerHTML += '<div id="only" style="position:fixed;left:0;top:0;width:128px;height:128px">' +
      '<svg width="128" height="128"><use href="#C"/></svg></div>';
    document.body.style.background = "transparent";
    document.querySelector(".sheet").style.display = "none";
  });
  await (await page.$("#only")).screenshot({ path: path.join(__dirname, "app-icon.png"), omitBackground: true });
  await browser.close();
})();

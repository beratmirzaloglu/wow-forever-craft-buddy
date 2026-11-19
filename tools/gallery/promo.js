// The CurseForge gallery: five images, each one feature told in one frame, in English and Turkish.
// tools/gallery/shoot.js renders them over docs/ui-mockup-v4.html, so the look (tokens, widgets, icons) comes
// from the mockup and the Modern theme, never from here. UI text inside the frames follows the addon's own
// strings (CraftBuddy/Locales); the copy beside them is marketing text for the project page.
//
// Each shot: name (file name), hue (eyebrow and backdrop tint), copy[lang] = { eyebrow, title (may hold <em>),
// lede, points[], chips[]? }, ui[lang] = the strings its frame uses, comp(t) -> the frame's HTML.

const money = (g, s, c) =>
  [g ? `<span class="g">${g}g</span>` : "", s ? `<span class="s">${s}s</span>` : "", c ? `<span class="c">${c}c</span>` : ""]
    .filter(Boolean).join(" ");
const icon = (id, size) => `<svg width="${size}" height="${size}"><use href="#${id}"/></svg>`;

// ---------------------------------------------------------------- 1 · Guide to 300 (the cover)

const sideProf = (hue, glyph, name, skill, pct, on, cap) => `
  <div class="nv${on ? " on" : ""}" style="--h:var(--${hue})"><span class="pi tint">${icon(glyph, 13)}</span>${name}
    <span class="r${cap ? " warnc" : ""}">${skill}</span><span class="mbar"><i style="width:${pct}%;background:var(--${hue})"></i></span></div>`;

const step = (glyphOrItem, title, cls, caption, right) => `
  <div class="st">
    ${glyphOrItem.startsWith("it-")
      ? `<span class="ico ${glyphOrItem}" style="border-radius:50%"></span>`
      : `<span class="ico tint" style="--h:${glyphOrItem === "book" ? "var(--gold)" : "var(--herb)"};border-radius:50%">${icon(glyphOrItem, 15)}</span>`}
    <div class="col"><span class="${cls}" style="font-size:13.5px;font-weight:500">${title}</span><span class="cap">${caption}</span></div>
    <span class="num" style="font-size:13px">${right}</span>
  </div>`;

function compGuide(t) {
  return `
  <div class="win" style="width:1000px;height:668px">
    <aside class="side">
      <div class="brand"><span class="mark">${icon("logo", 15)}</span>CraftBuddy</div>
      <div class="find">${icon("search", 14)}${t.search}<span class="key">N</span></div>
      <div class="grp over" style="padding-top:4px">${t.myProf}</div>
      ${sideProf("tail", "needle", t.tailoring, 142, 47, true)}
      ${sideProf("mine", "pick", t.mining, 150, 50, false, true)}
      ${sideProf("fish", "fish", t.fishing, 88, 29)}
      ${sideProf("cook", "food", t.cooking, 61, 20)}
      <div class="grp over">${t.character}</div>
      <div class="nv">${icon("users", 17)}${t.characters}</div>
      <div class="grp over">${t.general}</div>
      <div class="nv">${icon("tools", 17)}${t.conveniences}</div>
      <div class="nv">${icon("compass", 17)}${t.navigation}</div>
      <div class="nv">${icon("map", 17)}${t.layers}</div>
      <div class="foot"><div class="nv" style="flex:1">${icon("gear", 17)}${t.settings}</div><span class="cap" style="padding-right:8px">v{version}</span></div>
    </aside>
    <div class="main"><div class="body" style="padding:24px 28px 20px">
      <div class="row" style="gap:14px;align-items:flex-start;--h:var(--tail)">
        <span class="ico xl tint">${icon("needle", 24)}</span>
        <div class="col" style="gap:8px">
          <div class="row" style="gap:10px"><span class="h1">${t.tailoring}</span><span class="pill mute">${t.rank}</span><span class="sp"></span>
            <span class="num" style="font-size:15px">142 <span class="cap">/ 150</span></span></div>
          <div class="bar big"><i style="width:47.3%"></i><span class="tick" style="left:25%"></span><span class="tick" style="left:50%"></span><span class="tick" style="left:75%"></span></div>
          <div class="ticks cap"><span style="left:25%">75</span><span style="left:50%">150</span><span style="left:75%">225</span><span style="left:100%">300</span></div>
        </div>
      </div>
      <div class="tabs" style="margin-top:14px"><span class="on">${t.tabGuide}</span><span>${t.tabShopping}</span><span>${t.tabProfit}</span><span>${t.tabQueue} <span class="n">3</span></span></div>
      <div class="row" style="margin:16px 0 6px"><span class="sub">${t.summary} ${money(24, 30)}</span><span class="sp"></span>
        <div class="seg"><span class="on">${t.cheapest}</span><span>${t.gather}</span></div></div>
      <div class="row cap" style="gap:10px;padding:6px 0 12px"><span class="ico sm" style="background:var(--ok-soft);color:var(--ok);box-shadow:none;border-radius:50%">${icon("check", 12)}</span>${t.done}</div>
      <div class="card hero" style="padding:16px 18px">
        <div class="row" style="align-items:flex-start;gap:14px">
          <span class="ico lg it-shirt"></span>
          <div class="col" style="gap:3px">
            <span class="over goldc">${t.now}</span>
            <span class="ye" style="font-size:17px;font-weight:600">Double-stitched Woolen Shoulders ×8</span>
            <span class="sub">142-150 · ${t.nowCaption}</span>
          </div>
          <div style="text-align:right"><div class="num" style="font-size:16px">${money(1, 12)}</div><div class="cap">${t.reagents}</div></div>
        </div>
        <div class="row" style="gap:18px;margin-top:12px;padding-left:58px">
          <span class="sub"><span class="okc">${icon("check", 11)}</span> Fine Thread 16/16 <span class="pill mute" style="height:18px;font-size:10px">${t.vendor}</span></span>
          <span class="sub"><span class="warnc">●</span> Bolt of Woolen Cloth 18/24</span>
        </div>
        <div class="row" style="gap:8px;margin-top:14px;padding-left:58px"><span class="btn pri">${t.queue}</span><span class="btn">${t.showInWindow}</span></div>
      </div>
      <div class="tl" style="margin-top:8px">
        ${step("book", t.learnExpert, "", t.learnCaption, money(1))}
        ${step("it-silk", "Bolt of Silk Cloth ×24", "or", "150-165 · Silk Cloth ×96", money(2, 40))}
        ${step("it-moon", "Azure Silk Hood ×12", "ye", "165-180", money(3, 10))}
        ${step("it-bolt", "Silk Headband ×10", "ye", "180-190", money(2, 75))}
      </div>
      <div class="cap" style="padding-left:46px;margin-top:2px">${t.more}</div>
    </div></div>
  </div>`;
}

// ---------------------------------------------------------------- 2 · Profit

const profitRow = (it, name, caption, cost, sale, profit, kind, on) => `
  <tr${on ? ' style="background:var(--s2)"' : ""}>
    <td><div class="row"><span class="ico ${it}"></span><div class="col"><span class="h3">${name}</span><span class="cap">${caption}</span></div></div></td>
    <td class="num" style="text-align:right">${cost}</td>
    <td class="num" style="text-align:right">${sale}</td>
    <td style="text-align:right">${kind ? `<span class="pill ${kind}">${profit}</span>` : `<span class="cap">${profit}</span>`}</td>
  </tr>`;

function compProfit(t) {
  return `
  <div style="position:relative;width:1110px;height:500px">
    <div class="win" style="width:740px;height:500px;flex-direction:column">
      <div class="body" style="padding:24px 28px">
        <div class="row" style="gap:14px;--h:var(--herb)">
          <span class="ico xl tint">${icon("leaf", 24)}</span>
          <div class="col"><span class="h1">${t.alchemy}</span><span class="cap">${t.profitSummary}</span></div>
          <div class="seg"><span class="on">${t.known}</span><span>${t.learnable}</span></div>
        </div>
        <div class="tabs" style="margin-top:16px"><span>${t.tabGuide}</span><span>${t.tabShopping}</span><span class="on">${t.tabProfit}</span><span>${t.tabQueue}</span></div>
        <table class="t" style="margin-top:14px">
          <tr><th class="over">${t.recipe}</th><th class="over" style="text-align:right">${t.cost}</th><th class="over" style="text-align:right">${t.sells}</th><th class="over" style="text-align:right">${t.profit}</th></tr>
          ${profitRow("it-gem", "Elixir of Agility", t.r1, money(0, 38), money(1, 20), t.pct1, "ok", true)}
          ${profitRow("it-bag", "Greater Healing Potion", t.r2, money(0, 52), money(0, 95), t.pct2, "ok")}
          ${profitRow("it-moon", "Swiftness Potion", t.r3, money(0, 12), money(0, 40), "+26s", "mute")}
          ${profitRow("it-fish", "Lesser Mana Potion", t.r4, money(0, 9), money(0, 11), "+1s", "mute")}
          ${profitRow("it-stone", "Elixir of Fortitude", t.r5, money(0, 64), "<span class=\"cap\">—</span>", t.noPrice, "")}
        </table>
      </div>
    </div>
    <div class="tip" style="position:absolute;left:770px;top:20px;width:340px;padding:14px 16px;font-size:13px">
      <div style="font-weight:600;font-size:14px">${t.tipTitle}</div>
      <div class="kv" style="margin-top:6px"><span>Stranglekelp ×1</span><b>14s <span class="cap">${t.ah}</span></b></div>
      <div class="kv"><span>Goldthorn ×1</span><b>22s <span class="cap">${t.ah}</span></b></div>
      <div class="kv"><span>Leaded Vial ×1</span><b class="okc">2s <span class="cap">${t.vendorShort}</span></b></div>
      <div class="hd">${t.why}</div>
      <div style="color:var(--t2)">${t.whyText}</div>
      <div class="kv" style="margin-top:8px;padding-top:8px;border-top:1px solid rgba(255,255,255,.1)"><span>${t.formula}</span><b class="okc">+76s</b></div>
    </div>
    <div class="card" style="position:absolute;left:770px;top:330px;width:340px;background:rgba(16,17,21,.97);box-shadow:0 0 0 1px var(--line2),0 18px 40px rgba(0,0,0,.55)">
      <div class="row"><span class="h3">${t.tabQueue} · 3</span><span class="sp"></span><span class="cap">${t.clear}</span></div>
      <div class="row" style="margin-top:10px"><span class="ico sm it-gem"></span><span style="flex:1">Elixir of Agility</span><span class="num">×10</span></div>
      <div class="btn pri" style="width:100%;margin-top:12px;height:34px">${t.craftNext}</div>
    </div>
  </div>`;
}

// ---------------------------------------------------------------- 3 · Shopping list and tooltips

const shopRow = (it, name, have, need, src, pct, ok) => `
  <div class="row" style="padding:9px 0;border-top:1px solid var(--line)">
    <span class="ico ${it}"></span>
    <div class="col" style="gap:6px">
      <div class="row" style="gap:8px"><span class="h3">${name}</span><span class="pill mute" style="height:18px;font-size:10px">${src}</span><span class="sp"></span>
        <span class="num ${ok ? "okc" : "warnc"}">${have} / ${need}</span></div>
      <div class="bar thin" style="--h:${ok ? "var(--ok)" : "var(--warn)"}"><i style="width:${pct}%"></i></div>
    </div>
  </div>`;

function compShopping(t) {
  return `
  <div style="position:relative;width:1060px;height:600px">
    <div class="win" style="width:620px;height:auto;flex-direction:column">
      <div class="body" style="padding:24px 28px;display:flex;flex-direction:column">
        <div class="row" style="gap:14px;--h:var(--tail)">
          <span class="ico xl tint">${icon("needle", 24)}</span>
          <div class="col"><span class="h1">${t.tailoring}</span><span class="cap">142 / 150 · ${t.rank}</span></div>
        </div>
        <div class="tabs" style="margin-top:16px"><span>${t.tabGuide}</span><span class="on">${t.tabShopping}</span><span>${t.tabProfit}</span><span>${t.tabQueue}</span></div>
        <div class="sub" style="margin:14px 0 6px">${t.shopSummary} ${money(18, 40)}</div>
        ${shopRow("it-wool", "Wool Cloth", 34, 60, t.gatherSrc, 57)}
        ${shopRow("it-bolt", "Bolt of Woolen Cloth", 18, 24, t.gatherSrc, 75)}
        ${shopRow("it-silk", "Silk Cloth", 70, 180, t.auction, 39)}
        ${shopRow("it-thread", "Fine Thread", 16, 16, t.vendor, 100, true)}
        ${shopRow("it-dye", "Blue Dye", 4, 12, t.vendor, 33)}
        ${shopRow("it-moon", "Mageweave Cloth", 120, 120, t.auction, 100, true)}
        <div class="cap" style="margin-top:10px">${t.counted}</div>
        <div class="btn pri" style="height:38px;font-size:13.5px;margin-top:18px">${icon("cart", 15)}${t.send}</div>
      </div>
    </div>
    <div class="tip" style="position:absolute;left:650px;top:70px;width:390px;padding:14px 16px;font-size:13.5px">
      <div style="font-weight:600;font-size:14.5px">Silk Cloth</div>
      <div>${t.maxStack}</div>
      <div style="color:var(--t2)">${t.sellPrice} ${money(0, 0, 37)}</div>
      <div class="hd">${icon("logo", 12)}CRAFTBUDDY</div>
      <div class="goldc">${t.needs}</div>
    </div>
    <div class="tip" style="position:absolute;left:670px;top:300px;width:390px;padding:14px 16px;font-size:13.5px">
      <div style="font-weight:600;font-size:14.5px;color:#1eff00">Pattern: Azure Silk Hood</div>
      <div>${t.requires}</div>
      <div style="color:var(--t2)">${t.patternUse}</div>
      <div class="hd">${icon("logo", 12)}CRAFTBUDDY</div>
      <div><span class="okc">${t.knownBy}</span></div>
      <div class="goldc">${t.needsGuide}</div>
    </div>
  </div>`;
}

// ---------------------------------------------------------------- 4 · Gathering: sessions, analysis, glows

const zoneBar = (zone, pct, value) =>
  `<div class="r"><span>${zone}</span><div class="b"><i style="width:${pct}%"></i></div><span class="num" style="text-align:right">${value}</span></div>`;

function compGathering(t) {
  return `
  <div class="flex" style="gap:24px">
    <div class="win" style="width:600px;height:580px;flex-direction:column">
      <div class="body" style="padding:24px 28px">
        <div class="row" style="--h:var(--mine)"><span class="ico xl tint">${icon("pick", 24)}</span>
          <div class="col" style="gap:6px"><div class="row" style="gap:8px"><span class="h1">${t.mining}</span><span class="pill warn">${t.atCap}</span><span class="sp"></span><span class="num" style="font-size:15px">150 <span class="cap">/ 150</span></span></div>
            <div class="bar big"><i style="width:50%"></i><span class="tick" style="left:25%"></span><span class="tick" style="left:50%"></span><span class="tick" style="left:75%"></span></div></div></div>
        <div class="tabs" style="margin-top:16px"><span>${t.tabSessions}</span><span class="on">${t.tabAnalysis}</span><span>${t.tabTracking}</span></div>
        <div class="row" style="margin-top:16px"><div class="seg"><span class="on">${t.days30}</span><span>${t.all}</span></div><span class="sp"></span><span class="cap">${t.sessions}</span></div>
        <div class="card hero" style="margin-top:14px"><div class="row"><div class="col"><span class="over goldc">${t.best}</span><span class="h2" style="font-size:16px">Arathi Highlands</span><span class="cap">${t.bestCaption}</span></div>
          <div style="text-align:right"><div class="num" style="font-size:22px;font-weight:600">${money(4, 27)}</div><span class="cap">${t.perHour}</span></div></div></div>
        <div class="sh"><span class="over">${t.byZone}</span></div>
        <div class="chart" style="--h:var(--mine)">
          ${zoneBar("Arathi Highlands", 100, "4g 27s")}
          ${zoneBar("Badlands", 71, "3g 3s")}
          ${zoneBar("Wetlands", 39, "1g 67s")}
          ${zoneBar("Hillsbrad Foothills", 30, "1g 29s")}
          ${zoneBar("Redridge Mountains", 22, "94s")}
        </div>
        <div class="cap" style="margin-top:12px">${t.worth}</div>
        <div class="row" style="margin-top:22px;padding:12px 14px;border-radius:10px;background:var(--s1);box-shadow:inset 0 0 0 1px var(--line)"><span class="goldc">${icon("pin", 16)}</span><span class="sub" style="flex:1">${t.nodes}</span><span class="btn sm">${t.nearest}</span></div>
      </div>
    </div>
    <div style="display:flex;flex-direction:column;gap:22px;width:400px">
      <div class="card" style="background:rgba(16,17,21,.95);box-shadow:0 0 0 1px var(--line2),0 14px 34px rgba(0,0,0,.5)">
        <div class="row" style="--h:var(--mine)"><span class="ico sm tint">${icon("pick", 12)}</span><span class="h3">${t.hudTitle}</span><span class="sp"></span>
          <span class="ib" style="width:22px;height:22px">${icon("pause", 11)}</span><span class="ib" style="width:22px;height:22px">${icon("stop", 11)}</span></div>
        <div class="num" style="font-size:34px;font-weight:600;letter-spacing:-.02em;margin-top:8px">42:10</div>
        <div class="row" style="gap:16px;margin-top:2px"><span class="cap"><b style="color:var(--t1);font-weight:500">31</b> ${t.ore}</span><span class="cap"><b class="g" style="font-weight:500">4g 27s</b>${t.perH}</span><span class="cap"><b class="okc" style="font-weight:500">+6</b> ${t.skill}</span></div>
        <div class="row" style="gap:6px;margin-top:10px"><span class="ico sm it-iron"></span><span class="ico sm it-ore"></span><span class="ico sm it-stone"></span><span class="ico sm it-gem"></span></div>
      </div>
      <div class="scene" style="width:400px;height:384px">
        <div style="position:absolute;left:40px;top:150px;width:130px;height:130px;border-radius:50%;background:radial-gradient(circle,rgba(224,149,94,.9),rgba(224,149,94,.25) 45%,transparent 70%)"></div>
        <div style="position:absolute;left:78px;top:194px;width:54px;height:42px;border-radius:12px 18px 8px 14px;background:linear-gradient(145deg,#8b8478,#3f3a33);box-shadow:inset 6px -4px 0 rgba(224,149,94,.55)"></div>
        <span class="cap" style="position:absolute;left:62px;top:282px;color:#f3e7c4;font-size:13px">Mithril Deposit</span>
        <div style="position:absolute;left:230px;top:80px;width:100px;height:100px;border-radius:50%;background:radial-gradient(circle,rgba(116,207,135,.8),rgba(116,207,135,.2) 45%,transparent 70%)"></div>
        <div style="position:absolute;left:263px;top:112px"><svg width="34" height="36" style="color:#7fd38f"><use href="#leaf"/></svg></div>
        <span class="cap" style="position:absolute;left:250px;top:180px;color:#f3e7c4;font-size:13px">Kingsblood</span>
        <div style="position:absolute;left:228px;top:248px;width:120px;height:100px;border-radius:50%;background:radial-gradient(circle,rgba(255,206,120,.85),rgba(255,176,77,.2) 45%,transparent 70%)"></div>
        <div style="position:absolute;left:266px;top:280px;color:#FFCE78"><svg width="44" height="38"><use href="#paw"/></svg></div>
        <span class="cap" style="position:absolute;left:236px;top:348px;color:#f3e7c4;font-size:13px">${t.skinnable}</span>
        <span class="ann" style="left:16px;top:16px"><b>${icon("spark", 10)}</b>${t.glowNote}</span>
      </div>
    </div>
  </div>`;
}

// ---------------------------------------------------------------- 5 · Directions

const routeStep = (glyph, title, caption, cur) => `
  <div class="st">
    <span class="ico" style="border-radius:50%;${cur ? "background:var(--gold);color:var(--on-gold);box-shadow:none" : "background:var(--s3);color:var(--t2)"}">${icon(glyph, 15)}</span>
    <div class="col"><span style="font-size:13.5px;font-weight:500">${title}</span><span class="cap">${caption}</span></div>
  </div>`;

const place = (name, zone, time, on) => `
  <div class="row" style="padding:10px 12px;border-radius:9px;${on ? "background:var(--s3)" : ""}">
    <span class="ico sm" style="background:var(--s2);color:var(--gold)">${icon("pin", 13)}</span>
    <div class="col"><span class="h3">${name}</span><span class="cap">${zone}</span></div>
    <span class="cap">${time}</span>${on ? `<span class="key" style="margin-left:6px">${icon("enter", 10)}</span>` : ""}
  </div>`;

function compRoutes(t) {
  return `
  <div class="scene" style="width:1100px;height:660px;border-radius:16px">
    <div style="position:absolute;left:50%;top:34px;transform:translateX(-50%);display:flex;align-items:center;gap:14px;padding:10px 18px 10px 14px;border-radius:16px;background:rgba(10,11,14,.92);box-shadow:0 0 0 1px var(--line2),0 14px 30px rgba(0,0,0,.5)">
      <span class="ico" style="background:var(--gold-soft);color:var(--gold);box-shadow:none">${icon("tram", 18)}</span>
      <svg width="22" height="22" style="color:var(--gold);transform:rotate(-35deg)"><use href="#arrow"/></svg>
      <div class="col"><span style="font-weight:600;font-size:14px">${t.pillTitle}</span><span class="cap">${t.pillSub}</span></div>
      <span class="ib" style="margin-left:8px">${icon("close", 13)}</span>
    </div>
    <span class="ann" style="left:742px;top:48px"><b>3</b>${t.ann3}</span>

    <div style="position:absolute;left:40px;top:150px;width:520px;border-radius:14px;background:rgba(14,15,19,.97);box-shadow:0 0 0 1px var(--line2),0 24px 50px rgba(0,0,0,.6)">
      <div class="row" style="padding:16px 18px;border-bottom:1px solid var(--line)"><span class="goldc">${icon("search", 17)}</span>
        <span style="font-size:17px">sto<span style="display:inline-block;width:2px;height:19px;background:var(--gold);vertical-align:-3px;margin-left:1px"></span></span><span class="sp"></span><span class="key">Esc</span></div>
      <div style="padding:10px 8px">
        <div class="over" style="padding:6px 12px">${t.go}</div>
        ${place("Stormwind City", "Elwynn Forest", "~4 " + t.min, true)}
        ${place("Stonard", "Swamp of Sorrows", "~11 " + t.min)}
        ${place("Stonetalon Peak", "Stonetalon Mountains", "~28 " + t.min)}
      </div>
      <div class="row cap" style="gap:6px;padding:12px 18px;border-top:1px solid var(--line)"><span class="key" style="margin:0">↑</span><span class="key" style="margin:0">↓</span>${t.choose}
        <span class="key" style="margin:0 0 0 14px">${icon("enter", 10)}</span>${t.directions}</div>
    </div>
    <span class="ann" style="left:56px;top:118px"><b>1</b>${t.ann1}</span>

    <div style="position:absolute;right:40px;top:150px;width:420px;border-radius:14px;padding:18px 20px;background:rgba(14,15,19,.97);box-shadow:0 0 0 1px var(--line2),0 24px 50px rgba(0,0,0,.6)">
      <div class="over">${t.routeOver}</div>
      <div class="h2" style="font-size:16px;margin-top:4px">Stormwind City</div>
      <div class="cap">${t.routeFrom}</div>
      <div class="tl" style="margin-top:10px">
        ${routeStep("walk", t.s1, t.s1c, true)}
        ${routeStep("tram", t.s2, t.s2c)}
        ${routeStep("walk", t.s3, t.s3c)}
      </div>
    </div>
    <span class="ann" style="left:640px;top:118px"><b>2</b>${t.ann2}</span>

    <div style="position:absolute;right:40px;top:466px;width:420px;height:160px" class="map">
      <span class="lbl" style="left:24px;top:22px;font-size:12px">ELWYNN FOREST</span>
      <svg width="420" height="170" style="position:absolute;inset:0"><path d="M60 120 C 140 60, 230 140, 300 78" fill="none" stroke="#F2B45C" stroke-width="3" stroke-dasharray="7 6" stroke-linecap="round"/></svg>
      <span class="p" style="left:60px;top:120px;background:var(--gold)"></span>
      <span style="position:absolute;left:300px;top:78px;width:16px;height:16px;border:2px solid #fff;border-radius:50%;transform:translate(-50%,-50%);box-shadow:0 0 0 2px rgba(0,0,0,.4)"></span>
      <div class="tip" style="position:absolute;left:196px;top:96px;width:auto;padding:7px 10px"><div style="font-weight:600">${t.mapClick}</div><div class="cap" style="color:var(--t2)">${t.mapClickSub}</div></div>
    </div>
  </div>`;
}

// ---------------------------------------------------------------- the five shots

const PROF_UI = {
  en: { tailoring: "Tailoring", mining: "Mining", rank: "JOURNEYMAN", tabGuide: "Guide", tabShopping: "Shopping",
    tabProfit: "Profit", tabQueue: "Queue", vendor: "vendor" },
  tr: { tailoring: "Terzilik", mining: "Madencilik", rank: "KALFA", tabGuide: "Rehber", tabShopping: "Alışveriş",
    tabProfit: "Kâr", tabQueue: "Kuyruk", vendor: "satıcı" },
};

const SHOTS = [
  {
    name: "guide", hue: "#A88BF5", comp: compGuide,
    copy: {
      en: { eyebrow: "Guide to 300", title: "Every profession<br>to <em>300</em>.<br>Step by step.",
        lede: "CraftBuddy works out the whole way from your skill now: what to craft, how many, what it costs, and when to visit a trainer.",
        points: ["The cheapest way, or the one where you gather it yourself", "Recipes an experienced crafter would pick", "Queue a step and craft it in one click"],
        chips: ["Free", "English & Türkçe", "Every feature can be turned off"] },
      tr: { eyebrow: "300'e rehber", title: "Her meslek <em>300</em>'e.<br>Adım adım.",
        lede: "CraftBuddy bulunduğun beceriden bütün yolu çıkarır: ne yapacağın, kaç tane, kaça mal olacağı ve ne zaman eğitmene gideceğin.",
        points: ["En ucuz yol ya da kendin topladığın yol", "Deneyimli bir zanaatkârın seçeceği tarifler", "Adımı kuyruğa ekle, tek tıkla yap"],
        chips: ["Ücretsiz", "Türkçe ve İngilizce", "Her özellik kapatılabilir"] },
    },
    ui: {
      en: { ...PROF_UI.en, search: "Search or go", myProf: "My professions", fishing: "Fishing", cooking: "Cooking",
        character: "Character", characters: "Characters", general: "General", conveniences: "QoL",
        navigation: "Navigation", layers: "Layers", settings: "Settings", summary: "142-300 · 14 steps · ≈",
        cheapest: "Cheapest", gather: "I gather", done: "1-142 · done", now: "Now · step 10 of 23",
        nowCaption: "yellow at 148", reagents: "reagents", queue: "Queue 8", showInWindow: "Show in the trade window",
        learnExpert: "Learn Expert at a trainer", learnCaption: "At 150 · a trainer in any capital teaches it",
        more: "10 more steps after these" },
      tr: { ...PROF_UI.tr, search: "Ara veya git", myProf: "Mesleklerim", fishing: "Balıkçılık", cooking: "Aşçılık",
        character: "Karakter", characters: "Karakterler", general: "Genel", conveniences: "Kolaylıklar",
        navigation: "Navigasyon", layers: "Katmanlar", settings: "Ayarlar", summary: "142-300 · 14 adım · ≈",
        cheapest: "En ucuz", gather: "Kendim toplarım", done: "1-142 · tamam", now: "Şimdi · adım 10 / 23",
        nowCaption: "148'de sarı", reagents: "malzeme", queue: "8 tanesini kuyruğa ekle", showInWindow: "Meslek penceresinde göster",
        learnExpert: "Bir eğitmenden Uzman öğren", learnCaption: "150 becerisinde · her başkentteki eğitmen öğretir",
        more: "Bunlardan sonra 10 adım daha" },
    },
  },
  {
    name: "profit", hue: "#6FD39A", comp: compProfit,
    copy: {
      en: { eyebrow: "Profit", title: "Craft what <em>sells</em>.",
        lede: "Every recipe you know, ranked by profit. Each reagent counts at its cheapest source: a vendor, the auction house or your own craft.",
        points: ["Auction prices from Auctionator", "See exactly where the cost comes from", "Queue the winner, craft it in one click"] },
      tr: { eyebrow: "Kâr", title: "<em>Kazandıranı</em> üret.",
        lede: "Bildiğin her tarif kâra göre sıralı. Her malzeme en ucuz kaynağından sayılır: satıcı, müzayede ya da kendi yapımın.",
        points: ["Müzayede fiyatları Auctionator'dan", "Maliyetin nereden geldiğini tek tek gör", "Kazandıranı kuyruğa ekle, tek tıkla yap"] },
    },
    ui: {
      en: { ...PROF_UI.en, alchemy: "Alchemy", profitSummary: "24 known recipes, the best first · prices 2 hours old",
        known: "I know", learnable: "I can learn", recipe: "Recipe", cost: "Cost", sells: "Sells for", profit: "Profit",
        r1: "14 on the AH · ~9 sell a day", r2: "41 on the AH", r3: "3 on the AH · price 3 days old", r4: "60 on the AH",
        r5: "none on the AH", noPrice: "no price", tipTitle: "Elixir of Agility · cost", ah: "AH", vendorShort: "vendor",
        why: "WHY THE VENDOR?", whyText: "Leaded Vial is 9s on the auction house, but a vendor sells it for 2s. The cheapest source counts.",
        formula: "Sale − 5% − cost", pct1: "+76s · 200%", pct2: "+38s · 73%", clear: "Clear", craftNext: "Craft Elixir of Agility ×10" },
      tr: { ...PROF_UI.tr, alchemy: "Simya", profitSummary: "Bildiğin 24 tarif, en iyisi önce · fiyatlar 2 saat önce",
        known: "Bildiklerim", learnable: "Öğrenebileceklerim", recipe: "Tarif", cost: "Maliyet", sells: "Satış", profit: "Kâr",
        r1: "AH'de 14 adet · günde ~9 satılır", r2: "AH'de 41 adet", r3: "AH'de 3 adet · fiyat 3 gün önce", r4: "AH'de 60 adet",
        r5: "AH'de yok", noPrice: "fiyat yok", tipTitle: "Elixir of Agility · maliyet", ah: "AH", vendorShort: "satıcı",
        why: "NEDEN SATICI?", whyText: "Leaded Vial müzayedede 9s ama satıcı 2s'ye satıyor. En ucuz kaynak sayılır.",
        formula: "Satış − %5 − maliyet", pct1: "+76s · %200", pct2: "+38s · %73", clear: "Temizle", craftNext: "Yap: Elixir of Agility ×10" },
    },
  },
  {
    name: "shopping", hue: "#F2B45C", comp: compShopping,
    copy: {
      en: { eyebrow: "Shopping list", title: "One list.<br><em>Every reagent.</em>",
        lede: "Every reagent your guide needs, checked against your bags, your bank and your other characters. Send what's missing to Auctionator in one click.",
        points: ["Counts your bank and your alts", "Tooltips tell what your guides still need", "…and which of your characters knows a recipe"] },
      tr: { eyebrow: "Alışveriş listesi", title: "Tek liste.<br><em>Her malzeme.</em>",
        lede: "Rehberinin istediği her malzeme; çantan, bankan ve diğer karakterlerinle karşılaştırılır. Eksikleri tek tıkla Auctionator'a gönder.",
        points: ["Bankanı ve diğer karakterlerini sayar", "Tooltip'ler rehberinin daha neye ihtiyacı olduğunu söyler", "…ve bir tarifi hangi karakterinin bildiğini"] },
    },
    ui: {
      en: { ...PROF_UI.en, shopSummary: "9 reagents for the whole way · 4 missing · ≈", gatherSrc: "gather", auction: "auction house",
        counted: "Counted: your bags and bank, and your other characters’ as they last logged out.", send: "Send to Auctionator",
        maxStack: "Max Stack: 20", sellPrice: "Sell Price:", needs: "Tailoring guide: 110 more needed",
        requires: "Requires Tailoring (145)", patternUse: "Use: Teaches you how to sew an Azure Silk Hood.",
        knownBy: "Known by Thorin", needsGuide: "Tailoring guide: step 12" },
      tr: { ...PROF_UI.tr, shopSummary: "Bütün yol için 9 malzeme · 4 eksik · ≈", gatherSrc: "topla", auction: "müzayede",
        counted: "Sayılan: çantaların ve bankan, diğer karakterlerininki de (son çıkışlarındaki haliyle).", send: "Auctionator'a gönder",
        maxStack: "Max Stack: 20", sellPrice: "Sell Price:", needs: "Terzilik rehberi: 110 tane daha gerekli",
        requires: "Requires Tailoring (145)", patternUse: "Use: Teaches you how to sew an Azure Silk Hood.",
        knownBy: "Bilen: Thorin", needsGuide: "Terzilik rehberi: adım 12" },
    },
  },
  {
    name: "gathering", hue: "#E0955E", comp: compGathering,
    copy: {
      en: { eyebrow: "Gathering", title: "Farm where<br>the <em>gold</em> is.",
        lede: "Sessions count every ore, herb, hide and fish with its worth. CraftBuddy learns which places pay the most per hour, and makes what's in front of you glow.",
        points: ["Gold per hour, by zone", "Glows on ore, herbs, quest objects and skinnable corpses", "Where to gather or fish at your skill, with a waypoint"] },
      tr: { eyebrow: "Toplama", title: "<em>Altının</em> olduğu<br>yerde topla.",
        lede: "Oturumlar her madeni, bitkiyi, deriyi ve balığı değeriyle sayar. CraftBuddy saatte en çok kazandıran yerleri öğrenir, önündekini parlatır.",
        points: ["Bölgeye göre saatlik kazanç", "Maden, bitki, görev nesnesi ve deri yüzülecek cesette ışıltı", "Becerine göre nerede toplanır, nerede balık tutulur; yol işaretiyle"] },
    },
    ui: {
      en: { ...PROF_UI.en, atCap: "At cap", tabSessions: "Sessions", tabAnalysis: "Analysis", tabTracking: "Tracking and glows",
        days30: "30 days", all: "All", sessions: "11 sessions · 6 h 12 min", best: "Your best place",
        bestCaption: "6 sessions · mostly Iron Ore and Mithril Ore", perHour: "per hour", byZone: "Per hour, by zone",
        worth: "Worth at the price on the day the session ended: Auctionator, else the vendor.", hudTitle: "Gathering session",
        ore: "ore", perH: "/h", skill: "skill", skinnable: "Plainstrider · skinnable", glowNote: "Only what's in front of you glows", nodes: "38 nodes remembered on this map.", nearest: "Waypoint to the nearest" },
      tr: { ...PROF_UI.tr, atCap: "Sınırda", tabSessions: "Oturumlar", tabAnalysis: "Analiz", tabTracking: "Takip ve ışıltılar",
        days30: "30 gün", all: "Hepsi", sessions: "11 oturum · 6 sa 12 dk", best: "En iyi yerin",
        bestCaption: "6 oturum · en çok Iron Ore ve Mithril Ore", perHour: "saatte", byZone: "Saatte, bölgeye göre",
        worth: "Değer, oturumun bittiği günkü fiyat: Auctionator, yoksa satıcı.", hudTitle: "Toplama oturumu",
        ore: "maden", perH: "/sa", skill: "beceri", skinnable: "Plainstrider · yüzülebilir", glowNote: "Sadece önündeki parlar", nodes: "Bu haritada 38 nokta hatırlanıyor.", nearest: "En yakına yol işareti" },
    },
  },
  {
    name: "directions", hue: "#52BCD2", comp: compRoutes,
    copy: {
      en: { eyebrow: "Directions", title: "Ask the way.<br><em>Get there.</em>",
        lede: "Type a town, or Shift + right-click the world map. You get the fastest route, step by step: on foot, by flight, boat, zeppelin or tram.",
        points: ["A direction pill points at every step", "Or TomTom's arrow, if you use it", "Trainers, vendors and gathering spots in your guides come with a waypoint"] },
      tr: { eyebrow: "Yol tarifi", title: "Yolu sor.<br><em>Oraya git.</em>",
        lede: "Bir şehir yaz ya da dünya haritasında Shift + sağ tık. En hızlı rota adım adım gelir: yürüyerek, uçuşla, gemiyle, zeplinle ya da tramvayla.",
        points: ["Yön oku her adımı gösterir", "TomTom kullanıyorsan onun okuyla da", "Rehberlerdeki eğitmen, satıcı ve toplama yerleri yol işaretiyle gelir"] },
    },
    ui: {
      en: { pillTitle: "1/3 · Tram: Stormwind City", pillSub: "Deeprun Tram: Ironforge · 180 yd", go: "Go", min: "min", choose: "choose", directions: "directions", routeOver: "Route · ~4 min",
        routeFrom: "From Ironforge", s1: "Go to the Deeprun Tram", s1c: "Ironforge · 180 yd · ~30 s", s2: "Take the Deeprun Tram",
        s2c: "Ironforge → Stormwind City · ~2 min", s3: "Walk", s3c: "Trade District · 260 yd · ~40 s",
        mapClick: "Shift + right-click", mapClickSub: "Directions to this spot",
        ann1: "Type a town", ann2: "The fastest route, step by step", ann3: "The pill points the way" },
      tr: { pillTitle: "1/3 · Tram: Stormwind City", pillSub: "Deeprun Tram: Ironforge · 180 yd", go: "Git", min: "dk", choose: "seç", directions: "yol tarifi", routeOver: "Rota · ~4 dk",
        routeFrom: "Ironforge'dan", s1: "Deeprun Tram'e git", s1c: "Ironforge · 180 yd · ~30 sn", s2: "Deeprun Tram'e bin",
        s2c: "Ironforge → Stormwind City · ~2 dk", s3: "Yürü", s3c: "Trade District · 260 yd · ~40 sn",
        mapClick: "Shift + sağ tık", mapClickSub: "Bu noktaya yol tarifi",
        ann1: "Bir şehir yaz", ann2: "En hızlı rota, adım adım", ann3: "Yön oku yolu gösterir" },
    },
  },
];

const COPY = {
  en: { preview: "Design preview · CraftBuddy's Modern theme with sample data" },
  tr: { preview: "Tasarım önizlemesi · CraftBuddy'nin Modern teması, örnek veriyle" },
};

// The frame around each shot; #shot covers the mockup page at 1920 × 1080.
const CSS = `
  #shot { position: fixed; left: 0; top: 0; width: 1920px; height: 1080px; z-index: 9999; overflow: hidden;
    font: 400 12.5px/1.4 InterL, Inter, system-ui, sans-serif; color: var(--t1);
    background:
      radial-gradient(900px 700px at 74% 50%, color-mix(in srgb, var(--hue) 20%, transparent), transparent 70%),
      radial-gradient(1300px 760px at 4% 0%, rgba(92,120,78,.34), transparent 62%),
      radial-gradient(1100px 760px at 100% 100%, rgba(70,78,120,.42), transparent 62%),
      linear-gradient(160deg, #171d15, #0e1013 55%, #13141b); }
  #shot::before { content: ""; position: absolute; inset: 0; pointer-events: none;
    background-image: radial-gradient(rgba(255,255,255,.05) 1px, transparent 1.2px); background-size: 26px 26px;
    -webkit-mask-image: radial-gradient(1100px 800px at 72% 50%, #000, transparent 75%); }
  #shot .copy { position: absolute; left: 88px; top: 0; bottom: 0; width: 520px; display: flex; flex-direction: column; justify-content: center; }
  #shot .brand2 { display: flex; align-items: center; gap: 12px; font-size: 24px; font-weight: 600; letter-spacing: -.01em; }
  #shot .brand2 .mark { width: 40px; height: 40px; border-radius: 11px; background: var(--gold); color: var(--on-gold); display: grid; place-items: center; }
  #shot .eyebrow { display: flex; align-items: center; gap: 12px; margin-top: 56px; font-size: 16px; font-weight: 600; letter-spacing: .14em; text-transform: uppercase; color: var(--hue); }
  #shot .eyebrow::before { content: ""; width: 28px; height: 2px; border-radius: 1px; background: var(--hue); }
  #shot .title { font-size: 64px; font-weight: 600; line-height: 1.06; letter-spacing: -.03em; margin-top: 18px; }
  #shot .title em { font-style: normal; color: var(--gold); }
  #shot .lede { font-size: 21px; line-height: 1.5; color: var(--t2); margin-top: 26px; }
  #shot .points { margin-top: 34px; display: flex; flex-direction: column; gap: 16px; }
  #shot .point { display: flex; gap: 14px; align-items: flex-start; font-size: 20px; line-height: 1.35; }
  #shot .point .ck { width: 28px; height: 28px; border-radius: 8px; background: var(--gold-soft); color: var(--gold); display: grid; place-items: center; flex: none; }
  #shot .chips { display: flex; gap: 10px; flex-wrap: wrap; margin-top: 44px; }
  #shot .chip { height: 36px; padding: 0 16px; border-radius: 18px; background: rgba(255,255,255,.06); box-shadow: inset 0 0 0 1px var(--line2); font-size: 16px; font-weight: 500; color: var(--t1); display: inline-flex; align-items: center; }
  #shot .preview { position: absolute; left: 88px; bottom: 34px; font-size: 13px; color: var(--t3); }
  #shot .area { position: absolute; left: 664px; right: 56px; top: 48px; bottom: 48px; display: flex; align-items: center; justify-content: center; }
  #shot .comp { flex: none; position: relative; }
  #shot .nv.on::before { content: ""; position: absolute; left: 0; top: 8px; bottom: 8px; width: 2px; border-radius: 1px; background: var(--gold); }
  #shot .comp .win { box-shadow: 0 0 0 1px var(--line2), 0 40px 90px rgba(0,0,0,.6); }
  #shot .comp .tip { box-shadow: 0 0 0 1px rgba(255,255,255,.18), 0 24px 50px rgba(0,0,0,.6); }
`;

module.exports = { SHOTS, COPY, CSS, icon };

// Refreshes the Forever client tables the routes and the fishing data come from (docs/22-FEATURE-ROUTES.md §Veri,
// docs/24-FEATURE-PROFESSIONS.md): a dump of the client tables (tools/build-data/forever/*.csv, only the rows and
// columns used) and the build they come from (tools/build-data/forever/build.lua).
//
//   node tools/build-data/forever-tables.js [--build <wowf build, default sources.json>] [--recipes]
//
// --recipes (P21-4b, docs/24-FEATURE-PROFESSIONS.md, ADR-043) dumps only the profession recipes instead:
// tools/build-data/forever/recipes/*.csv (SkillLineAbility of the professions, and the reagents, made items and
// names of those spells; TeachSpells.csv: the spells that teach them, which trainers sell; TeachItems.csv: the
// items that teach them, the recipe items, with their names). A column the build
// names differently is reported with the table's header, not fatal. Then lua tools/build-data/build-recipes.lua.
//
// Source: wago.tools (DB2 CSV export for the wowf build). Run it again when the client changes, then
// lua tools/build-data/build-travel.lua and lua tools/build-data/build-fishing.lua.
// Requests go through tools/build-data/http.js: a time limit, and retries on resets, timeouts, 5xx and 429.

const fs = require("fs");
const path = require("path");
// { status, body }; retried on network errors, 5xx and 429; a 404 comes back as is.
const { get } = require("./http.js");

const args = process.argv.slice(2);
// The build: --build, else the one tools/build-data/sources.json names (the data refresh keeps it, ADR-056).
const build = args.includes("--build") ? args[args.indexOf("--build") + 1]
  : JSON.parse(fs.readFileSync(path.join(__dirname, "sources.json"), "utf8")).forever.build;
const outDir = path.join(__dirname, "forever");

// table -> columns kept (the first is the key)
const TABLES = {
  Map: ["ID", "MapName_lang", "InstanceType", "LoadingScreenID", "AreaTableID"],
  // routes (docs/22-FEATURE-ROUTES.md, ADR-033): flight points, flights and the boats' and zeppelins' paths, and
  // the boxes that turn world positions into map positions
  TaxiNodes: ["ID", "Name_lang", "ContinentID", "Pos_0", "Pos_1", "MountCreatureID_0", "MountCreatureID_1"],
  TaxiPath: ["ID", "FromTaxiNode", "ToTaxiNode"],
  TaxiPathNode: ["ID", "PathID", "NodeIndex", "ContinentID", "Flags", "Loc_0", "Loc_1", "Delay"],
  UiMapAssignment: ["ID", "UiMapID", "MapID", "Region_0", "Region_1", "Region_3", "Region_4"],
  UiMap: ["ID", "Name_lang", "Type"],
};

// Columns written with fewer decimals (world yards): positions to 0.1 yd are plenty.
const ROUND = { TaxiPathNode: { Loc_0: 1, Loc_1: 1 }, TaxiNodes: { Pos_0: 1, Pos_1: 1 } };

// All records of a CSV text; quoted fields may hold commas, quotes ("") and line breaks.
function parseCsv(text) {
  const rows = [];
  let row = [], field = "", i = 0, quoted = false;
  while (i < text.length) {
    const c = text[i];
    if (quoted) {
      if (c === '"' && text[i + 1] === '"') { field += '"'; i += 2; continue; }
      if (c === '"') { quoted = false; i++; continue; }
      field += c; i++;
    } else if (c === '"') {
      quoted = true; i++;
    } else if (c === ",") {
      row.push(field); field = ""; i++;
    } else if (c === "\n" || c === "\r") {
      row.push(field); field = "";
      if (row.length > 1 || row[0] !== "") rows.push(row);
      row = [];
      i += c === "\r" && text[i + 1] === "\n" ? 2 : 1;
    } else {
      field += c; i++;
    }
  }
  if (field !== "" || row.length) { row.push(field); rows.push(row); }
  return rows;
}

function csvField(s) { return /[",\n]/.test(s) ? '"' + s.replace(/"/g, '""') + '"' : s; }

async function dumpTables() {
  const rows = {};
  for (const [name, cols] of Object.entries(TABLES)) {
    const r = await get(`https://wago.tools/db2/${name}/csv?build=${build}`);
    if (r.status !== 200) throw new Error(name + " -> " + r.status);
    const records = parseCsv(r.body.toString("utf8"));
    const header = records[0];
    const idx = cols.map((c) => { const k = header.indexOf(c); if (k < 0) throw new Error(name + " has no " + c); return k; });
    const out = [cols.join(",")];
    rows[name] = [];
    for (const f of records.slice(1)) {
      const rec = {};
      cols.forEach((c, k) => { rec[c] = f[idx[k]]; });
      rows[name].push(rec);
      const round = ROUND[name] || {};
      out.push(idx.map((k, c) => {
        const v = f[k] || "";
        const digits = round[cols[c]];
        return csvField(digits !== undefined && v !== "" ? String(Number(Number(v).toFixed(digits))) : v);
      }).join(","));
    }
    fs.writeFileSync(path.join(outDir, name + ".csv"), out.join("\n") + "\n");
    console.log(name, rows[name].length, "rows");
  }
  return rows;
}

// The profession skill lines (Data/Professions.lua): Alchemy, Blacksmithing, Enchanting, Engineering, Herbalism,
// Leatherworking, Mining, Skinning, Tailoring, Cooking, First Aid, Fishing.
const PROFESSION_LINES = new Set(["171", "164", "333", "202", "182", "165", "186", "393", "197", "185", "129", "356"]);
const REAGENT_COLS = [0, 1, 2, 3, 4, 5, 6, 7].flatMap((i) => ["Reagent_" + i, "ReagentCount_" + i]);
const RECIPE_TABLES = [
  // table, columns, key column filtered by the recipe spells (null: the table that defines them)
  ["SkillLineAbility", ["ID", "SkillLine", "Spell", "MinSkillLineRank", "TrivialSkillLineRankHigh",
    "TrivialSkillLineRankLow", "AcquireMethod", "SupercedesSpell", "NumSkillUps"], null],
  ["SpellReagents", ["ID", "SpellID"].concat(REAGENT_COLS), "SpellID"],
  ["SpellEffect", ["ID", "SpellID", "EffectIndex", "Effect", "EffectItemType", "EffectBasePointsF"], "SpellID"],
  ["SpellName", ["ID", "Name_lang"], "ID"],
];

async function dumpRecipes() {
  const dir = path.join(outDir, "recipes");
  fs.mkdirSync(dir, { recursive: true });
  const spells = new Set();
  for (const [name, cols, key] of RECIPE_TABLES) {
    const r = await get(`https://wago.tools/db2/${name}/csv?build=${build}`);
    if (r.status !== 200) throw new Error(name + " -> " + r.status);
    const records = parseCsv(r.body.toString("utf8"));
    const header = records[0];
    const missing = cols.filter((c) => header.indexOf(c) < 0);
    if (missing.length) console.warn(`${name}: no ${missing.join(", ")}; its columns: ${header.join(", ")}`);
    const kept = cols.filter((c) => header.indexOf(c) >= 0);
    const idx = kept.map((c) => header.indexOf(c));
    const out = [kept.join(",")];
    let count = 0;
    for (const f of records.slice(1)) {
      const rec = {};
      kept.forEach((c, k) => { rec[c] = f[idx[k]] || ""; });
      if (key === null) {
        if (!PROFESSION_LINES.has(rec.SkillLine)) continue;
        spells.add(rec.Spell);
      } else if (!spells.has(rec[key])) {
        continue;
      }
      out.push(idx.map((k) => csvField(f[k] || "")).join(","));
      count++;
    }
    fs.writeFileSync(path.join(dir, name + ".csv"), out.join("\n") + "\n");
    console.log(name, count, "rows");
  }
  // The spells that teach a recipe (Effect 36, LEARN_SPELL): what a trainer's list (CMaNGOS npc_trainer) holds.
  const r = await get(`https://wago.tools/db2/SpellEffect/csv?build=${build}`);
  if (r.status !== 200) throw new Error("SpellEffect -> " + r.status);
  const records = parseCsv(r.body.toString("utf8"));
  const header = records[0];
  const col = (c) => header.indexOf(c);
  const out = ["SpellID,EffectTriggerSpell"];
  for (const f of records.slice(1)) {
    if (f[col("Effect")] === "36" && spells.has(f[col("EffectTriggerSpell")])) {
      out.push(f[col("SpellID")] + "," + f[col("EffectTriggerSpell")]);
    }
  }
  fs.writeFileSync(path.join(dir, "TeachSpells.csv"), out.join("\n") + "\n");
  console.log("TeachSpells", out.length - 1, "rows");
  await dumpTeachItems(dir, spells);
}

// The items that teach a recipe (docs/03-DATA.md §5 Tarif eşyası istemciden, ADR-090): an ItemEffect with TriggerType 6 (LEARN_SPELL_ID) whose SpellID
// is the recipe, ItemXItemEffect gives its item, ItemSparse its name ("" when the client has no ItemSparse row: an
// item this client cannot show, e.g. Season of Discovery leftovers) and the skill line and rank it asks.
// build-recipes.lua picks among them.
async function dumpTeachItems(dir, spells) {
  const table = async (name) => {
    const r = await get(`https://wago.tools/db2/${name}/csv?build=${build}`);
    if (r.status !== 200) throw new Error(name + " -> " + r.status);
    const records = parseCsv(r.body.toString("utf8"));
    const header = records[0];
    const col = (c) => { const k = header.indexOf(c); if (k < 0) throw new Error(name + " has no " + c); return k; };
    return { records: records.slice(1), col };
  };
  const effects = await table("ItemEffect");
  const teaches = new Map(); // ItemEffect ID -> recipe spell
  for (const f of effects.records) {
    const spell = f[effects.col("SpellID")];
    if (f[effects.col("TriggerType")] === "6" && spells.has(spell)) teaches.set(f[effects.col("ID")], spell);
  }
  const links = await table("ItemXItemEffect");
  const pairs = [];
  for (const f of links.records) {
    const spell = teaches.get(f[links.col("ItemEffectID")]);
    if (spell) pairs.push([Number(spell), Number(f[links.col("ItemID")])]);
  }
  const wanted = new Set(pairs.map((p) => String(p[1])));
  const sparse = await table("ItemSparse");
  const items = new Map(); // item -> "skill line,rank,name"
  for (const f of sparse.records) {
    const id = f[sparse.col("ID")];
    if (wanted.has(id)) {
      items.set(id, [f[sparse.col("RequiredSkill")] || "0", f[sparse.col("RequiredSkillRank")] || "0",
        csvField(f[sparse.col("Display_lang")] || "")].join(","));
    }
  }
  pairs.sort((a, b) => a[0] - b[0] || a[1] - b[1]);
  const out = ["SpellID,ItemID,RequiredSkill,RequiredSkillRank,Name"];
  for (const [spell, item] of pairs) out.push(`${spell},${item},${items.get(String(item)) || "0,0,"}`);
  fs.writeFileSync(path.join(dir, "TeachItems.csv"), out.join("\n") + "\n");
  console.log("TeachItems", pairs.length, "rows");
}

async function main() {
  fs.mkdirSync(outDir, { recursive: true });
  if (args.includes("--recipes")) return dumpRecipes();
  await dumpTables();
  // Which client build the tables come from: build-travel.lua stamps its output with it, the data refresh keeps it.
  const lua = [
    "-- Generated by tools/build-data/forever-tables.js. Do not edit by hand.",
    "-- The Forever client build the tables in this folder were dumped from (wago.tools).",
    `return { build = "${build}" }`,
    "",
  ];
  fs.writeFileSync(path.join(outDir, "build.lua"), lua.join("\n"));
  console.log("wrote", path.join(outDir, "build.lua"));
}

main().catch((e) => {
  console.error(e.message || e);
  process.exit(1);
});

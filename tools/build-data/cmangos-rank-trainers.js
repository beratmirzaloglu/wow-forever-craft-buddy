// Who teaches a crafting profession's Expert and Artisan ranks, from a CMaNGOS classic-db dump (user report
// 2026-11-17: the guide said "a trainer in any capital teaches it" at 150; only a few teach Expert and Artisan, at
// character level 20 and 35). npc_trainer and npc_trainer_template (through creature_template.TrainerTemplateId) list
// the teaching spell; RANK_SPELLS names those of Expert and Artisan. Gathering ranks (most trainers teach them) and
// the secondary professions' (books and quests, Data/Recipes/Sources.lua) are left out.
// Writes CraftBuddy/Data/Recipes/RankTrainers.lua; the trainers' places come from Sources.lua's npcs (QuestieDB).
//
//   node tools/build-data/cmangos-rank-trainers.js --dump <classic-db>/Full_DB/ClassicDB_1_12_1_z2815.sql.gz
//       [--source "CMaNGOS classic-db 37eeeeb (z2815)"] [--out CraftBuddy/Data/Recipes/RankTrainers.lua]

const fs = require("fs");
const path = require("path");
const zlib = require("zlib");
const readline = require("readline");

const args = process.argv.slice(2);
const opt = (name, fallback) => (args.includes(name) ? args[args.indexOf(name) + 1] : fallback);
const dump = opt("--dump");
const out = opt("--out", path.join(__dirname, "..", "..", "CraftBuddy", "Data", "Recipes", "RankTrainers.lua"));
const source = opt("--source", "CMaNGOS classic-db " + (dump ? path.basename(dump).replace(/\.sql\.gz$/, "") : ""));
if (!dump) {
  console.error("usage: node tools/build-data/cmangos-rank-trainers.js --dump <ClassicDB_*.sql.gz> [--source text] [--out file]");
  process.exit(1);
}

const TABLES = new Set(["npc_trainer", "npc_trainer_template", "creature_template"]);
// teaching spell -> [skill line, the cap the rank opens]
const RANK_SPELLS = {
  3465: [171, 225], 11612: [171, 300], // Alchemy
  3539: [164, 225], 9786: [164, 300], // Blacksmithing
  3812: [165, 225], 10663: [165, 300], // Leatherworking
  3913: [197, 225], 12181: [197, 300], // Tailoring
  4041: [202, 225], 12657: [202, 300], // Engineering
  7416: [333, 225], 13921: [333, 300], // Enchanting
};

// The tuples of one INSERT line: arrays of strings (NULL stays "NULL").
function tuples(line, from) {
  const rows = [];
  let i = from;
  const n = line.length;
  while (i < n) {
    while (i < n && (line[i] === " " || line[i] === "," || line[i] === "\n")) i++;
    if (i >= n || line[i] === ";") break;
    if (line[i] !== "(") throw new Error("unexpected " + line.slice(i, i + 30));
    i++;
    const row = [];
    let field = "";
    let quoted = false;
    for (; i < n; i++) {
      const c = line[i];
      if (quoted) {
        if (c === "\\") { field += line[++i]; continue; }
        if (c === "'") { quoted = false; continue; }
        field += c;
      } else if (c === "'") {
        quoted = true;
      } else if (c === ",") {
        row.push(field); field = "";
      } else if (c === ")") {
        row.push(field); i++;
        break;
      } else {
        field += c;
      }
    }
    rows.push(row);
  }
  return rows;
}

async function main() {
  const columns = {};
  const rows = {};
  let current = null;
  const input = readline.createInterface({ input: fs.createReadStream(dump).pipe(zlib.createGunzip()), crlfDelay: Infinity });
  for await (const line of input) {
    const create = line.match(/^CREATE TABLE `([^`]+)`/);
    if (create) {
      current = TABLES.has(create[1]) ? create[1] : null;
      if (current) columns[current] = [];
      continue;
    }
    if (current) {
      const col = line.match(/^\s+`([^`]+)`/);
      if (col) columns[current].push(col[1]);
      else if (line.startsWith(")")) current = null;
      continue;
    }
    if (line.startsWith("INSERT INTO `")) {
      const table = line.slice(13, line.indexOf("`", 13));
      if (!TABLES.has(table)) continue;
      (rows[table] = rows[table] || []).push(...tuples(line, line.indexOf("VALUES") + 6));
    }
  }
  const col = (table, name) => {
    const k = columns[table].indexOf(name);
    if (k < 0) throw new Error(table + " has no " + name);
    return k;
  };
  // trainer template -> the creatures that use it
  const byTemplate = new Map();
  for (const r of rows.creature_template || []) {
    const t = Number(r[col("creature_template", "TrainerTemplateId")]);
    if (t) byTemplate.set(t, (byTemplate.get(t) || []).concat(Number(r[col("creature_template", "Entry")])));
  }
  // line -> cap -> { need, level, npcs }
  const ranks = {};
  for (const table of ["npc_trainer", "npc_trainer_template"]) {
    for (const r of rows[table] || []) {
      const rank = RANK_SPELLS[Number(r[col(table, "spell")])];
      if (!rank) continue;
      const [line, cap] = rank;
      const entry = Number(r[col(table, "entry")]);
      const npcs = table === "npc_trainer" ? [entry] : byTemplate.get(entry) || [];
      ranks[line] = ranks[line] || {};
      const e = (ranks[line][cap] = ranks[line][cap] || { need: Number(r[col(table, "reqskillvalue")]),
        level: Number(r[col(table, "reqlevel")]), npcs: new Set() });
      // the highest any of them asks (a trainer's row without a level is not the rule: Artisan wants 35)
      e.need = Math.max(e.need, Number(r[col(table, "reqskillvalue")]));
      e.level = Math.max(e.level, Number(r[col(table, "reqlevel")]));
      for (const id of npcs) e.npcs.add(id);
    }
  }
  const lines = [
    "-- Generated by tools/build-data/cmangos-rank-trainers.js. Do not edit by hand.",
    `-- ${source}: who teaches each crafting profession's Expert (up to 225) and Artisan (up to 300) rank.`,
    "-- RankTrainers[skill line] = { { max = the rank's cap, need = skill, level = character level, t = { npc } } }",
    "local _, ns = ...",
    "ns.Data = ns.Data or {}",
    "ns.Data.RankTrainers = {",
  ];
  for (const line of Object.keys(ranks).map(Number).sort((a, b) => a - b)) {
    const caps = Object.keys(ranks[line]).map(Number).sort((a, b) => a - b);
    const parts = caps.map((cap) => {
      const e = ranks[line][cap];
      return `{ max = ${cap}, need = ${e.need}, level = ${e.level}, t = { ${[...e.npcs].sort((a, b) => a - b).join(", ")} } }`;
    });
    lines.push(`  [${line}] = { ${parts.join(", ")} },`);
  }
  lines.push("}", "");
  fs.writeFileSync(out, lines.join("\n"));
  console.log(`rank trainers for ${Object.keys(ranks).length} professions -> ${out}`);
}

main().catch((e) => { console.error(e); process.exit(1); });

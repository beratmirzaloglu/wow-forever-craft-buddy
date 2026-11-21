// What a container caught while fishing is worth on average (user request 2026-11-21: "the trunks show no value in
// a session; if one holds 20-40 silver, say 30"), from a CMaNGOS classic-db dump: item_loot_template (through
// reference_loot_template) rolled the way CMaNGOS rolls it (a row outside groups on its own; a group gives at most one
// of its rows: one with a chance by that chance, else one of the rows without a chance, evenly; a reference rolls its
// chance once, then its table maxcount times), each item's count the middle of mincount … maxcount, at the vendor
// price (item_template SellPrice), and the money the container holds (minMoneyLoot … maxMoneyLoot, the middle).
// The containers: the items of CraftBuddy/Data/Fishing/Generated.lua (waters and fishing holes) that have loot.
// Writes CraftBuddy/Data/Containers.lua.
//
//   node tools/build-data/cmangos-containers.js --dump <classic-db>/Full_DB/ClassicDB_1_12_1_z2815.sql.gz
//       [--source "CMaNGOS classic-db 37eeeeb (z2815)"] [--out CraftBuddy/Data/Containers.lua]
//
// No database server needed: the dump's INSERT lines are read as text (gzip through Node's zlib).

const fs = require("fs");
const path = require("path");
const zlib = require("zlib");
const readline = require("readline");

const args = process.argv.slice(2);
const opt = (name, fallback) => (args.includes(name) ? args[args.indexOf(name) + 1] : fallback);
const dump = opt("--dump");
const root = path.join(__dirname, "..", "..");
const out = opt("--out", path.join(root, "CraftBuddy", "Data", "Containers.lua"));
const source = opt("--source", "CMaNGOS classic-db " + (dump ? path.basename(dump).replace(/\.sql\.gz$/, "") : ""));
if (!dump) {
  console.error("usage: node tools/build-data/cmangos-containers.js --dump <ClassicDB_*.sql.gz> [--source text] [--out file]");
  process.exit(1);
}

const TOP = 12; // contents kept by name, the most worth first: priced at the auction house in game when it knows them
const MIN_SHARE = 0.01; // ... and only those worth at least this share of the container

// The tuples of one INSERT line (cmangos-recipes.js's reader).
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

// The item IDs of the fishing data (loot lists of waters and holes: every other number of a { ... } list).
function fishingItems() {
  const text = fs.readFileSync(path.join(root, "CraftBuddy", "Data", "Fishing", "Generated.lua"), "utf8");
  const ids = new Set();
  const areas = text.slice(text.indexOf("areas = {"), text.indexOf("holes = {"));
  for (const m of areas.matchAll(/\{ \d+, -?\d+, \{ ([^}]*) \} \}/g)) {
    const nums = m[1].split(",").map((s) => Number(s.trim()));
    for (let i = 0; i < nums.length; i += 2) ids.add(nums[i]);
  }
  const holes = text.slice(text.indexOf("holes = {"), text.indexOf("items = {"));
  for (const m of holes.matchAll(/\{ "[^"]*", \{ ([^}]*) \}/g)) {
    const nums = m[1].split(",").map((s) => Number(s.trim()));
    for (let i = 0; i < nums.length; i += 2) ids.add(nums[i]);
  }
  return ids;
}

const TABLES = new Set(["item_template", "item_loot_template", "reference_loot_template"]);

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
      if (TABLES.has(table)) (rows[table] = rows[table] || []).push(...tuples(line, line.indexOf("VALUES") + 6));
    }
  }
  const col = (table, name) => {
    const k = columns[table].indexOf(name);
    if (k < 0) throw new Error(table + " has no " + name);
    return k;
  };

  const items = new Map(); // entry -> { name, sell, money }
  for (const r of rows.item_template) {
    items.set(Number(r[col("item_template", "entry")]), {
      name: r[col("item_template", "name")],
      sell: Number(r[col("item_template", "SellPrice")]) || 0,
      money: ((Number(r[col("item_template", "minMoneyLoot")]) || 0) + (Number(r[col("item_template", "maxMoneyLoot")]) || 0)) / 2,
    });
  }
  const index = (table) => {
    const by = new Map();
    for (const r of rows[table] || []) {
      const entry = Number(r[col(table, "entry")]);
      const ref = Number(r[col(table, "mincountOrRef")]);
      const row = {
        chance: Number(r[col(table, "ChanceOrQuestChance")]),
        group: Number(r[col(table, "groupid")]),
        max: Number(r[col(table, "maxcount")]) || 1,
      };
      if (ref < 0) row.ref = -ref;
      else {
        row.item = Number(r[col(table, "item")]);
        row.count = (Math.max(1, ref) + Math.max(1, ref, row.max)) / 2;
      }
      if (!by.has(entry)) by.set(entry, []);
      by.get(entry).push(row);
    }
    return by;
  };
  const loot = index("item_loot_template");
  const refs = index("reference_loot_template");

  // expected count of each item in one loot of these rows
  const cache = new Map();
  function expected(list, seen) {
    const out = new Map();
    const add = (item, n) => out.set(item, (out.get(item) || 0) + n);
    const addRow = (r, p) => {
      if (p <= 0) return;
      if (r.ref) {
        if (seen.has(r.ref)) return;
        let inner = cache.get(r.ref);
        if (!inner) {
          seen.add(r.ref);
          inner = expected(refs.get(r.ref) || [], seen);
          seen.delete(r.ref);
          cache.set(r.ref, inner);
        }
        for (const [item, n] of inner) add(item, p * r.max * n);
      } else {
        add(r.item, p * r.count);
      }
    };
    const groups = new Map();
    for (const r of list) {
      const c = Math.abs(r.chance) / 100;
      if (!r.group) addRow(r, Math.min(1, c));
      else {
        if (!groups.has(r.group)) groups.set(r.group, { explicit: [], equal: [] });
        (r.chance !== 0 ? groups.get(r.group).explicit : groups.get(r.group).equal).push(r);
      }
    }
    for (const g of groups.values()) {
      let used = 0;
      for (const r of g.explicit) {
        const c = Math.min(Math.abs(r.chance) / 100, Math.max(0, 1 - used));
        used += c;
        addRow(r, c);
      }
      if (g.equal.length) for (const r of g.equal) addRow(r, Math.max(0, 1 - used) / g.equal.length);
    }
    return out;
  }

  const result = [];
  for (const id of [...fishingItems()].sort((a, b) => a - b)) {
    if (!loot.has(id)) continue;
    const it = items.get(id) || { name: "?", money: 0 };
    const counts = expected(loot.get(id), new Set([id]));
    let vendor = it.money;
    const parts = [];
    for (const [item, n] of counts) {
      const sell = (items.get(item) || {}).sell || 0;
      vendor += n * sell;
      parts.push({ item, n, sell, worth: n * sell });
    }
    parts.sort((a, b) => b.worth - a.worth || a.item - b.item);
    const top = parts.filter((p) => p.worth > 0 && p.worth >= vendor * MIN_SHARE).slice(0, TOP);
    if (Math.round(vendor) > 0) result.push({ id, name: it.name, money: Math.round(it.money), vendor: Math.round(vendor), top });
  }

  const round3 = (x) => Math.round(x * 1000) / 1000;
  const lines = [
    "-- Generated by tools/build-data/cmangos-containers.js. Do not edit by hand.",
    `-- ${source}: what a container caught while fishing holds on average (${result.length} containers).`,
    "-- [item] = { money (copper, the middle), vendor (copper: money + every content at its vendor price),",
    "--   { content, expected count, its vendor price, ... } the contents worth most } (docs/24 §Toplama oturumu)",
    "local _, ns = ...",
    "ns.Data = ns.Data or {}",
    "ns.Data.Containers = {",
    ...result.map((c) => `  [${c.id}] = { ${c.money}, ${c.vendor}, { ${c.top.map((p) => `${p.item}, ${round3(p.n)}, ${p.sell}`).join(", ")} } }, -- ${c.name}`),
    "}",
    "",
  ];
  fs.writeFileSync(out, lines.join("\n"));
  for (const c of result) console.log(`${c.id} ${c.name}: money ${c.money}, vendor ${c.vendor}, ${c.top.length} named`);
}

main().catch((e) => { console.error(e); process.exit(1); });

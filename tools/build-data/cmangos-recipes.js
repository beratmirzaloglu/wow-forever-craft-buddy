// Where recipes are learned, from a CMaNGOS classic-db dump (P21-4b, docs/24-FEATURE-PROFESSIONS.md §Yol planı,
// ADR-053): the skill a trainer asks for a recipe and its price (npc_trainer, npc_trainer_template), and the recipe
// items with the skill they need (item_template, class 9). A trainer's list names the spell that teaches the
// recipe; spell_template's LEARN_SPELL effect (36) gives the recipe. Who teaches it: the creatures with the list
// (npc_trainer's entry, or creature_template.TrainerTemplateId for npc_trainer_template) that are spawned (creature);
// one only some trainers teach (user report 2026-11-21: Barbecued Buzzard Wing, only Slagg in Hammerfall) is not shown
// at every trainer. A recipe on lists of creatures that are not in the world has no trainer. Writes
// tools/build-data/cmangos/recipes.lua, which build-recipes.lua reads.
//
//   node tools/build-data/cmangos-recipes.js --dump <classic-db>/Full_DB/ClassicDB_1_12_1_z2815.sql.gz
//       [--source "CMaNGOS classic-db z2815"] [--out tools/build-data/cmangos/recipes.lua]
//
// No database server needed: the dump's INSERT lines are read as text (gzip through Node's zlib).

const fs = require("fs");
const path = require("path");
const zlib = require("zlib");
const readline = require("readline");

const args = process.argv.slice(2);
const opt = (name, fallback) => (args.includes(name) ? args[args.indexOf(name) + 1] : fallback);
const dump = opt("--dump");
const out = opt("--out", path.join(__dirname, "cmangos", "recipes.lua"));
const source = opt("--source", "CMaNGOS classic-db " + (dump ? path.basename(dump).replace(/\.sql\.gz$/, "") : ""));
if (!dump) {
  console.error("usage: node tools/build-data/cmangos-recipes.js --dump <ClassicDB_*.sql.gz> [--source text] [--out file]");
  process.exit(1);
}

// The profession skill lines (Data/Professions.lua).
const LINES = new Set([171, 164, 333, 202, 182, 165, 186, 393, 197, 185, 129, 356]);
const TABLES = new Set(["spell_template", "npc_trainer", "npc_trainer_template", "item_template", "creature_template",
  "creature"]);
const LEARN_SPELL = 36; // spell effect
const ITEM_LEARN = 6; // item spell trigger: learn
const ITEM_CLASS_RECIPE = 9;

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
  const columns = {}; // table -> [name]
  const rows = {}; // table -> [[...]]
  const spawned = new Set(); // creature ids with a spawn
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
      if (table === "creature") { // only which creatures are spawned: the id column (the table is large)
        const k = columns.creature.indexOf("id");
        for (const r of tuples(line, line.indexOf("VALUES") + 6)) spawned.add(Number(r[k]));
        continue;
      }
      (rows[table] = rows[table] || []).push(...tuples(line, line.indexOf("VALUES") + 6));
    }
  }
  const col = (table, name) => {
    const k = columns[table].indexOf(name);
    if (k < 0) throw new Error(table + " has no " + name);
    return k;
  };

  // teaching spell -> the spells it teaches (one can teach two: a recipe and its rank)
  const teaches = new Map();
  for (const r of rows.spell_template || []) {
    for (const e of [1, 2, 3]) {
      if (Number(r[col("spell_template", "Effect" + e)]) === LEARN_SPELL) {
        const taught = Number(r[col("spell_template", "EffectTriggerSpell" + e)]);
        const id = Number(r[col("spell_template", "Id")]);
        if (taught) teaches.set(id, (teaches.get(id) || []).concat(taught));
      }
    }
  }
  const taughtBy = (spell) => teaches.get(spell) || [spell];

  // trainer template -> the spawned creatures that use it
  const byTemplate = new Map();
  for (const r of rows.creature_template || []) {
    const tmpl = Number(r[col("creature_template", "TrainerTemplateId")]);
    const id = Number(r[col("creature_template", "Entry")]);
    if (tmpl && spawned.has(id)) byTemplate.set(tmpl, (byTemplate.get(tmpl) || []).concat(id));
  }

  // recipe spell -> { rank, cost, npcs }: the lowest skill and price any trainer asks, who teaches it
  const trainer = new Map();
  for (const table of ["npc_trainer", "npc_trainer_template"]) {
    for (const r of rows[table] || []) {
      // reqskill is often 0 (a recipe for skill 1); whether the spell is a recipe at all is build-recipes.lua's
      // question (the client's SkillLineAbility), so every row that teaches something is kept
      const line = Number(r[col(table, "reqskill")]);
      const spell = Number(r[col(table, "spell")]);
      if (!LINES.has(line) && !teaches.has(spell)) continue;
      const rank = Number(r[col(table, "reqskillvalue")]) || 1;
      const cost = Number(r[col(table, "spellcost")]) || 0;
      const entry = Number(r[col(table, "entry")]);
      const npcs = table === "npc_trainer" ? (spawned.has(entry) ? [entry] : []) : byTemplate.get(entry) || [];
      for (const recipe of taughtBy(spell)) {
        const had = trainer.get(recipe);
        if (!had) trainer.set(recipe, { rank, cost, line, npcs: new Set(npcs) });
        else {
          had.rank = Math.min(had.rank, rank);
          had.cost = Math.min(had.cost, cost);
          for (const id of npcs) had.npcs.add(id);
        }
      }
    }
  }

  // recipe spell -> { item, rank }: the recipe item that teaches it (the cheapest skill when there are several)
  const items = new Map();
  for (const r of rows.item_template || []) {
    if (Number(r[col("item_template", "class")]) !== ITEM_CLASS_RECIPE) continue;
    const line = Number(r[col("item_template", "RequiredSkill")]);
    if (!LINES.has(line)) continue;
    // 1.12 recipe items cast the teaching spell on use (trigger 0); later ones learn the recipe directly (6)
    let recipes = [];
    for (const k of [1, 2, 3, 4, 5]) {
      const spell = Number(r[col("item_template", "spellid_" + k)]);
      if (!spell) continue;
      if (teaches.has(spell)) recipes = recipes.concat(teaches.get(spell));
      else if (Number(r[col("item_template", "spelltrigger_" + k)]) === ITEM_LEARN) recipes.push(spell);
    }
    const entry = Number(r[col("item_template", "entry")]);
    const rank = Number(r[col("item_template", "RequiredSkillRank")]) || 1;
    for (const recipe of recipes) {
      const had = items.get(recipe);
      if (!had || rank < had.rank) items.set(recipe, { item: entry, rank, line });
    }
  }

  const sorted = (map) => [...map.entries()].sort((a, b) => a[0] - b[0]);
  const lines = [
    "-- Generated by tools/build-data/cmangos-recipes.js. Do not edit by hand.",
    `-- ${source}: ${trainer.size} trainer recipes, ${items.size} recipe items (P21-4b, ADR-053).`,
    "-- trainer[recipe spell] = { skill a trainer asks, price in copper, { spawned creatures that teach it } }",
    "-- items[recipe spell] = { item, skill }",
    "return {",
    `  source = ${JSON.stringify(source)},`,
    "  trainer = {",
    ...sorted(trainer).map(([spell, t]) =>
      `    [${spell}] = { ${t.rank}, ${t.cost}, { ${[...t.npcs].sort((a, b) => a - b).join(", ")} } },`),
    "  },",
    "  items = {",
    ...sorted(items).map(([spell, t]) => `    [${spell}] = { ${t.item}, ${t.rank} },`),
    "  },",
    "}",
    "",
  ];
  fs.mkdirSync(path.dirname(out), { recursive: true });
  fs.writeFileSync(out, lines.join("\n"));
  console.log(`teaching spells ${teaches.size}, trainer recipes ${trainer.size}, recipe items ${items.size} -> ${out}`);
}

main().catch((e) => { console.error(e); process.exit(1); });

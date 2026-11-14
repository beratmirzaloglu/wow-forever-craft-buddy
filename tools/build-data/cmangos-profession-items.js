// Items that make a profession easier (the Items tab of a profession, docs/24-FEATURE-PROFESSIONS.md §Meslek eşyaları,
// user request 2026-11-14): gear that raises a profession's skill while worn ("Equip: Increased Fishing +20", Nat
// Pagle's pole, the Goblin Mining Helmet, Finkle's Skinner), and lures that raise it for a while on use. From a CMaNGOS
// classic-db dump: item_template's spells (trigger 1: on equip, 0: on use) and spell_template's effects: aura 30
// (SPELL_AURA_MOD_SKILL) with the skill line as its misc value, and for lures effect 54 (enchant item temporary) with
// an enchantment whose skill bonus the client's SpellItemEnchantment table gives (ENCHANT_SKILL below). Writes
// tools/build-data/cmangos/profession_items.lua, which build-recipe-sources.lua reads (sources and places).
//
//   node tools/build-data/cmangos-profession-items.js --dump <classic-db>/Full_DB/ClassicDB_1_12_1_z2815.sql.gz
//       [--source "CMaNGOS classic-db z2815"] [--out tools/build-data/cmangos/profession_items.lua]
//
// No database server needed: the dump's INSERT lines are read as text (gzip through Node's zlib).

const fs = require("fs");
const path = require("path");
const zlib = require("zlib");
const readline = require("readline");

const args = process.argv.slice(2);
const opt = (name, fallback) => (args.includes(name) ? args[args.indexOf(name) + 1] : fallback);
const dump = opt("--dump");
const out = opt("--out", path.join(__dirname, "cmangos", "profession_items.lua"));
const source = opt("--source", "CMaNGOS classic-db " + (dump ? path.basename(dump).replace(/\.sql\.gz$/, "") : ""));
if (!dump) {
  console.error("usage: node tools/build-data/cmangos-profession-items.js --dump <ClassicDB_*.sql.gz> [--source text] [--out file]");
  process.exit(1);
}

// The profession skill lines (Data/Professions.lua).
const LINES = new Set([171, 164, 333, 202, 182, 165, 186, 393, 197, 185, 129, 356]);
const TABLES = new Set(["spell_template", "item_template"]);
const AURA_MOD_SKILL = 30;
const APPLY_AURA = 6;
const ENCHANT_TEMPORARY = 54;
const ENCHANT_PERMANENT = 53;
const TRIGGER_USE = 0;
const TRIGGER_EQUIP = 1;
// Enchantment -> { line, bonus }: the client's SpellItemEnchantment rows whose effect is an equip spell raising a
// skill (wago.tools, wowf 1.60.1.70753): the fishing lures. The dump has no enchantment table.
const ENCHANT_SKILL = {
  263: { line: 356, bonus: 25 }, 264: { line: 356, bonus: 50 }, 265: { line: 356, bonus: 75 }, 266: { line: 356, bonus: 100 },
};
// Enchantment -> { line, bonus }: the glove enchantments an enchanter puts on (Enchant Gloves - Mining, Advanced
// Herbalism...), the same client table. Their spells are written as kind "enchant" (the Enchanting recipe).
const GLOVE_ENCHANTS = {
  844: { line: 186, bonus: 2 }, 845: { line: 182, bonus: 2 }, 846: { line: 356, bonus: 2 }, 865: { line: 393, bonus: 5 },
  906: { line: 186, bonus: 5 }, 909: { line: 182, bonus: 5 },
};
// Test and placeholder items the dump keeps (names): never offered.
const SKIP = /^(Deprecated|Monster - |TEST|Test |QA|\[PH\]|OLD)/;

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

  // spell -> [{ line, bonus }]: what a spell adds to a profession's skill (an aura, or a lure's enchantment)
  const bonusOf = new Map();
  const enchants = []; // the glove enchantments' spells
  for (const r of rows.spell_template || []) {
    const id = Number(r[col("spell_template", "Id")]);
    for (const e of [1, 2, 3]) {
      const effect = Number(r[col("spell_template", "Effect" + e)]);
      const aura = Number(r[col("spell_template", "EffectApplyAuraName" + e)]);
      const misc = Number(r[col("spell_template", "EffectMiscValue" + e)]);
      const bonus = Number(r[col("spell_template", "EffectBasePoints" + e)]) + 1; // base points are one less
      let got = null;
      if (effect === APPLY_AURA && aura === AURA_MOD_SKILL && LINES.has(misc) && bonus > 0) got = { line: misc, bonus };
      else if (effect === ENCHANT_TEMPORARY && ENCHANT_SKILL[misc]) got = ENCHANT_SKILL[misc];
      if (got) bonusOf.set(id, (bonusOf.get(id) || []).concat(got));
      if (effect === ENCHANT_PERMANENT && GLOVE_ENCHANTS[misc] && !SKIP.test(r[col("spell_template", "SpellName")])) {
        const g = GLOVE_ENCHANTS[misc];
        enchants.push({ item: id, line: g.line, bonus: g.bonus, kind: "enchant", slot: 10, level: 0, quality: 1,
          name: r[col("spell_template", "SpellName")] });
      }
    }
  }

  // item -> { line, bonus, kind ("equip" | "use"), slot (InventoryType), level, quality, name }
  const found = [];
  for (const r of rows.item_template || []) {
    const name = r[col("item_template", "name")];
    if (SKIP.test(name)) continue;
    const entry = Number(r[col("item_template", "entry")]);
    for (const k of [1, 2, 3, 4, 5]) {
      const spell = Number(r[col("item_template", "spellid_" + k)]);
      const trigger = Number(r[col("item_template", "spelltrigger_" + k)]);
      if (!spell || (trigger !== TRIGGER_EQUIP && trigger !== TRIGGER_USE)) continue;
      for (const b of bonusOf.get(spell) || []) {
        // an aura on use is a potion or a lure's own aura: kept only for lures (their enchantment)
        if (trigger === TRIGGER_USE && !Object.values(ENCHANT_SKILL).includes(b)) continue;
        found.push({ item: entry, line: b.line, bonus: b.bonus, kind: trigger === TRIGGER_EQUIP ? "equip" : "use",
          slot: Number(r[col("item_template", "InventoryType")]), level: Number(r[col("item_template", "RequiredLevel")]),
          quality: Number(r[col("item_template", "Quality")]), name });
      }
    }
  }
  found.push(...enchants);
  found.sort((a, b) => a.line - b.line || b.bonus - a.bonus || a.item - b.item);

  const esc = (s) => JSON.stringify(s);
  const lines = [
    "-- Generated by tools/build-data/cmangos-profession-items.js. Do not edit by hand.",
    `-- ${source}: ${found.length} items that raise a profession's skill (docs/24 §Meslek eşyaları).`,
    "-- { item (an enchantment's spell for kind \"enchant\"), skill line, bonus, kind (\"equip\" | \"use\" | \"enchant\"),",
    "--   InventoryType, required level, quality, name }",
    "return {",
    `  source = ${esc(source)},`,
    "  items = {",
    ...found.map((f) => `    { ${f.item}, ${f.line}, ${f.bonus}, ${esc(f.kind)}, ${f.slot}, ${f.level}, ${f.quality}, ${esc(f.name)} },`),
    "  },",
    "}",
    "",
  ];
  fs.writeFileSync(out, lines.join("\n"));
  console.log(`${found.length} items -> ${out}`);
}

main().catch((e) => { console.error(e); process.exit(1); });

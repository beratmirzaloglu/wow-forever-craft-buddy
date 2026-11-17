// Data refresh, step 3 (docs/03-DATA.md §9, ADR-056): after run.sh, keeps only the files whose data changed and
// writes the pull request's description.
//
//   node tools/build-data/refresh/report.js --out <body.md> [--github-output]
//
// 1. A rebuilt file whose only differences are stamps (dates, source commits, QuestieDB versions, client builds) is
//    put back as it was, so the pull request only holds real data changes. The records of which client build the
//    dumped tables come from (RECORDS) stay with any other change, and sources.json too; with none they go back.
// 2. The description (Turkish, for the maintainer): the sources old -> new with links, every step's result, the
//    tests, and per data file the changed counts. The step logs and pipeline reports are in the run's
//    "data-refresh" artifact.
// With --github-output: has_changes=true|false, title=<pull request title>, failed=true|false.
"use strict";
const fs = require("fs");
const path = require("path");
const { execFileSync } = require("child_process");

const args = process.argv.slice(2);
const value = (name) => (args.includes(name) ? args[args.indexOf(name) + 1] : undefined);
const OUT = value("--out") || "tools/out/refresh/body.md";
const STATUS = "tools/out/refresh/status.tsv";
const SOURCES = "tools/build-data/sources.json";

const git = (...a) => execFileSync("git", a, { encoding: "utf8", maxBuffer: 64 << 20 });
const atHead = (file) => {
  try { return git("show", "HEAD:" + file); } catch { return null; }
};

const BINARY = /\.(tga|blp|png|jpg|gz|zip)$/i;
// Which client build the dumped tables come from: the builders stamp their output with it (forever/build.lua).
const RECORDS = ["tools/build-data/forever/build.lua"];

// The text with every stamp replaced: what is left changes only when the data does.
function unstamped(text) {
  return text
    .replace(/\d{4}-\d{2}-\d{2}/g, "<date>")
    .replace(/\b\d+\.\d+\.\d+\.\d+\b/g, "<build>")
    .replace(/QuestieDB \d+\.\d+\.\d+/g, "QuestieDB <version>")
    .replace(/\b(?=[0-9a-f]*[a-f])[0-9a-f]{7,40}\b/g, "<commit>");
}

// 1. Settle.
const modified = git("diff", "--name-only").split("\n").filter(Boolean);
const added = git("ls-files", "--others", "--exclude-standard", "--", "CraftBuddy", "tools/build-data").split("\n").filter(Boolean);
const reverted = [];
for (const file of modified) {
  if (file === SOURCES || RECORDS.includes(file) || BINARY.test(file)) continue;
  const before = atHead(file);
  if (before !== null && unstamped(before) === unstamped(fs.readFileSync(file, "utf8"))) {
    git("checkout", "--", file);
    reverted.push(file);
  }
}
let changed = git("diff", "--name-only").split("\n").filter((f) => f && f !== SOURCES).concat(added);
if (changed.every((f) => RECORDS.includes(f))) {
  for (const file of changed.concat(SOURCES)) {
    if (modified.includes(file)) git("checkout", "--", file);
  }
  for (const file of changed) {
    if (modified.includes(file)) reverted.push(file);
  }
  changed = [];
}

// 2. Describe.
const statusRows = fs.existsSync(STATUS)
  ? fs.readFileSync(STATUS, "utf8").split("\n").filter(Boolean).map((l) => {
    const [name, state, seconds] = l.split("\t");
    return { name, state, seconds: Number(seconds) };
  })
  : [];
const failedSteps = statusRows.filter((r) => r.state === "fail");

const STEPS = {
  "forever-tables": "Forever istemci tabloları (wago.tools)",
  "forever-recipes": "Forever tarif tabloları",
  "cmangos-fishing": "CMaNGOS balık verisi",
  "cmangos-recipes": "CMaNGOS tarif kaynakları",
  quests: "Görev hedefleri",
  fishing: "Nerede tutulur",
  travel: "Uçuş, gemi ve zeplin",
  recipes: "Beceri yol planı",
  "recipe-sources": "Eksik tariflerin kaynakları",
  tests: "Offline testler",
};
const ICON = { ok: "✅", fail: "❌", skip: "⏭️" };

const short = (s) => (/^[0-9a-f]{40}$/.test(s || "") ? s.slice(0, 7) : s);
const oldSources = JSON.parse(atHead(SOURCES) || "{}");
const newSources = JSON.parse(fs.readFileSync(SOURCES, "utf8"));
function sourceRow(name, key, field, link) {
  const a = (oldSources[key] || {})[field], b = (newSources[key] || {})[field];
  const same = a === b;
  const text = same ? `\`${short(b)}\`` : `\`${short(a)}\` → \`${short(b)}\``;
  return `| ${name} | ${text}${!same && link ? ` ([farklar](${link(a, b)}))` : ""} |`;
}

const lines = [];
const L = (s = "") => lines.push(s);
L("Haftalık veri tazeleme. Kaynaklardan biri yenilendi; veri hatları yeniden çalıştı ve aşağıdaki dosyalar değişti.");
L("Birleştirmeden önce değişen sayılara göz at; gerekirse oyunda kontrol et (`docs/03-DATA.md` §9).");
L();
L("## Kaynaklar");
L();
L("| Kaynak | Sürüm |");
L("|---|---|");
L(sourceRow("QuestieDB", "questiedb", "commit", (a, b) => `${newSources.questiedb.repo}/compare/${a}...${b}`));
L(sourceRow("CMaNGOS classic-db", "cmangos", "commit", (a, b) => `${newSources.cmangos.repo}/compare/${a}...${b}`));
L(sourceRow("Forever istemcisi (wago.tools)", "forever", "build"));
L();
L("## Adımlar");
L();
L("| Adım | Sonuç | Süre |");
L("|---|---|---|");
for (const r of statusRows) L(`| ${STEPS[r.name] || r.name} | ${ICON[r.state] || r.state} | ${r.state === "skip" ? "—" : r.seconds + " sn"} |`);
const testLog = "tools/out/refresh/tests.log";
if (fs.existsSync(testLog)) {
  const summary = (fs.readFileSync(testLog, "utf8").match(/(\d+) passed, (\d+) failed\s*$/) || []);
  if (summary[0]) L(`\nTestler: **${summary[1]} geçti, ${summary[2]} kaldı.**`);
}
if (failedSteps.length) {
  L();
  L(`> ⚠️ Başarısız adımlar: ${failedSteps.map((r) => STEPS[r.name] || r.name).join(", ")}. Bu adımların eski çıktısı yerinde kaldı; günlükler run'ın \`data-refresh\` dosyasında.`);
}

L();
L("## Değişen veri");
L();
if (changed.length === 0) {
  L("Veride değişiklik yok (sadece tarih ve sürüm damgaları değişti).");
} else {
  const numstat = {};
  for (const l of git("diff", "--numstat").split("\n").filter(Boolean)) {
    const [plus, minus, file] = l.split("\t");
    numstat[file] = plus === "-" ? "ikili" : `+${plus} −${minus}`;
  }
  L("| Dosya | Satır | Sayılar |");
  L("|---|---|---|");
  for (const file of changed) {
    const counts = metaChanges(atHead(file), fs.existsSync(file) && !BINARY.test(file) ? fs.readFileSync(file, "utf8") : null);
    L(`| \`${file}\` | ${numstat[file] || "yeni"} | ${counts || ""} |`);
  }
}
if (reverted.length) {
  L();
  L(`<details><summary>Sadece damgası değişen, geri alınan ${reverted.length} dosya</summary>\n\n${reverted.map((f) => "- `" + f + "`").join("\n")}\n</details>`);
}
const run = process.env.GITHUB_RUN_ID
  ? `${process.env.GITHUB_SERVER_URL}/${process.env.GITHUB_REPOSITORY}/actions/runs/${process.env.GITHUB_RUN_ID}`
  : null;
L();
L(run ? `Günlükler ve veri hattı raporları: [bu çalışmanın](${run}) \`data-refresh\` dosyası.` : "");
L();
L("---");
L("_`.github/workflows/data-refresh.yml` tarafından oluşturuldu._");

fs.mkdirSync(path.dirname(OUT), { recursive: true });
fs.writeFileSync(OUT, lines.join("\n") + "\n");
console.log("wrote", OUT, "-", changed.length, "changed files,", reverted.length, "put back,", failedSteps.length, "failed steps");

if (args.includes("--github-output")) {
  const parts = [];
  for (const [key, name] of [["questiedb", "QuestieDB"], ["cmangos", "classic-db"]]) {
    if (newSources[key] && (oldSources[key] || {}).commit !== newSources[key].commit) parts.push(`${name} ${short(newSources[key].commit)}`);
  }
  if ((oldSources.forever || {}).build !== newSources.forever.build) parts.push(`Forever ${newSources.forever.build}`);
  const title = `data: refresh from upstream${parts.length ? " (" + parts.join(", ") + ")" : ""}`;
  fs.appendFileSync(process.env.GITHUB_OUTPUT, `has_changes=${changed.length > 0}\ntitle=${title}\nfailed=${failedSteps.length > 0}\n`);
}

// "count 1361 → 1380, quests 1926 → 1930" from the meta lines (`… = { …, name = number, … }` holding built or
// source) of two versions of a data file.
function metaChanges(before, after) {
  if (!before || !after) return "";
  const meta = (text) => {
    const found = {};
    for (const line of text.split("\n")) {
      if (!/(meta|Meta) = \{/.test(line) && !/^\s*-- /.test(line)) continue;
      if (/^\s*-- /.test(line)) continue;
      for (const m of line.matchAll(/(\w+) = (\d+)/g)) found[m[1]] = Number(m[2]);
    }
    return found;
  };
  const a = meta(before), b = meta(after);
  return Object.keys(b).filter((k) => a[k] !== undefined && a[k] !== b[k]).map((k) => `${k} ${a[k]} → ${b[k]}`).join(", ");
}

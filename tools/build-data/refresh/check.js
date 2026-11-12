// Data refresh, step 1 (docs/03-DATA.md §9, ADR-056): are the upstream sources newer than the ones the data was built
// from? tools/build-data/sources.json keeps those: QuestieDB's and CMaNGOS classic-db's commits (their default branch,
// by git ls-remote) and the Forever client build (wago.tools, product wowf).
//
//   node tools/build-data/refresh/check.js [--github-output]
//       prints what changed; with --github-output also writes changed, questiedb, cmangos, forever, forever_changed
//       and summary to $GITHUB_OUTPUT (the data-refresh workflow)
//   node tools/build-data/refresh/check.js --write [--questiedb <sha>] [--cmangos <sha>] [--forever <build>]
//       writes those values (the ones a refresh was built from) to sources.json; a value left out is asked upstream
//
// Exit code 0 either way; 1 when an upstream cannot be asked.
"use strict";
const fs = require("fs");
const path = require("path");
const { execFileSync } = require("child_process");

const FILE = path.join(__dirname, "..", "sources.json");
const args = process.argv.slice(2);
const flag = (name) => args.includes(name);
const value = (name) => (args.includes(name) ? args[args.indexOf(name) + 1] : undefined);

const sleep = (ms) => new Promise((r) => setTimeout(r, ms));

async function retry(what, fn) {
  let last;
  for (let i = 0; i < 4; i++) {
    try {
      return await fn();
    } catch (e) {
      last = e;
      await sleep(2000 * 2 ** i);
    }
  }
  throw new Error(`${what}: ${last && last.message}`);
}

// The commit at the head of a repository's default branch.
function headCommit(repo) {
  return retry(repo, async () => {
    const out = execFileSync("git", ["ls-remote", repo, "HEAD"], { encoding: "utf8", timeout: 60000 });
    const sha = (out.match(/^([0-9a-f]{40})\s+HEAD$/m) || [])[1];
    if (!sha) throw new Error("no HEAD in " + JSON.stringify(out.slice(0, 200)));
    return sha;
  });
}

// The newest build of a wago.tools product ("wowf": World of Warcraft: Forever).
function latestBuild(product) {
  return retry("wago.tools " + product, async () => {
    const r = await fetch(`https://wago.tools/api/builds/${product}/latest`, { headers: { "User-Agent": "craftbuddy-data-refresh" } });
    if (!r.ok) throw new Error("HTTP " + r.status);
    const body = await r.json();
    if (!/^\d+\.\d+\.\d+\.\d+$/.test(body.version || "")) throw new Error("no version in " + JSON.stringify(body).slice(0, 200));
    return body.version;
  });
}

// "1.60.1.70532" < "1.60.1.70753"
function newerBuild(a, b) {
  const pa = a.split(".").map(Number), pb = b.split(".").map(Number);
  for (let i = 0; i < 4; i++) if (pa[i] !== pb[i]) return pb[i] > pa[i];
  return false;
}

async function main() {
  const sources = JSON.parse(fs.readFileSync(FILE, "utf8"));
  const latest = {
    questiedb: value("--questiedb") || (await headCommit(sources.questiedb.repo)),
    cmangos: value("--cmangos") || (await headCommit(sources.cmangos.repo)),
    forever: value("--forever") || (await latestBuild(sources.forever.product)),
  };

  if (flag("--write")) {
    sources.questiedb.commit = latest.questiedb;
    sources.cmangos.commit = latest.cmangos;
    sources.forever.build = latest.forever;
    fs.writeFileSync(FILE, JSON.stringify(sources, null, 2) + "\n");
    console.log("wrote", path.relative(process.cwd(), FILE), JSON.stringify(latest));
    return;
  }

  const rows = [
    { key: "questiedb", name: "QuestieDB", old: sources.questiedb.commit, now: latest.questiedb },
    { key: "cmangos", name: "CMaNGOS classic-db", old: sources.cmangos.commit, now: latest.cmangos },
    { key: "forever", name: "Forever client (wago.tools)", old: sources.forever.build, now: latest.forever },
  ];
  for (const r of rows) {
    // A Forever build only counts when it is newer: wago.tools can list an older one again for a while.
    r.changed = r.key === "forever" ? newerBuild(r.old, r.now) : r.old !== r.now;
    if (r.key === "forever" && !r.changed) r.now = r.old;
    const short = (s) => (/^[0-9a-f]{40}$/.test(s) ? s.slice(0, 7) : s);
    console.log(`${r.changed ? "CHANGED" : "same   "}  ${r.name}: ${short(r.old)}${r.changed ? " -> " + short(r.now) : ""}`);
  }
  const changed = rows.some((r) => r.changed);
  console.log(changed ? "Some source changed: the data needs a refresh." : "Every source is the one the data was built from.");

  if (flag("--github-output")) {
    const out = process.env.GITHUB_OUTPUT;
    if (!out) throw new Error("--github-output: GITHUB_OUTPUT is not set");
    const summary = rows.filter((r) => r.changed).map((r) => r.name).join(", ") || "none";
    fs.appendFileSync(out, [
      `changed=${changed}`,
      `questiedb=${rows[0].now}`,
      `cmangos=${rows[1].now}`,
      `forever=${rows[2].now}`,
      `forever_changed=${rows[2].changed}`,
      `summary=${summary}`,
      "",
    ].join("\n"));
  }
}

main().catch((e) => {
  console.error(e.message || e);
  process.exit(1);
});

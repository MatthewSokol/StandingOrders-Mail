// The release gate (wow-mod-dev): run after the game exits, reads what the game saved and says GREEN or
// RED for the build under test. Start it in the background before a test pass:
//   node ~/.claude/skills/wow-mod-dev/scripts/wow-env.js watch -- node tools/release-check.js [options]
// Options:
//   --steps smoke,acceptance,upgrade   which journal steps must be proven (default: smoke,acceptance)
//   --zip                              testing the release zip: skip the repo-vs-install comparison
//   --wow-root <path>                  the WoW folder (default: $WOW_ROOT or the usual install path)
//   --state <file>                     the checklist page's state (the JSON in its <script id="state">): its
//                                      Problem flags, triage and overrides
//   --issue <n>                        a release checklist issue: reads its Problem/Resolved/Override lines
//   --checklist <file>                 the same, from a local text file (offline, or to test the gate)
// Checks: the installed copy matches the repo; the test journal (StandingOrdersMailDB.journal) proves each step for
// the installed version, after the install (or the user overrode it); BugGrabber has no Standing Orders: Mail errors
// this session; and the checklist has no open problems (docs/RELEASE.md, "Problems and overrides").
const fs = require("fs"), path = require("path"), os = require("os"), { spawnSync } = require("child_process");
const arg = (name, dflt) => { const i = process.argv.indexOf(name); return i > 0 ? process.argv[i + 1] : dflt; };
const wowRoot = arg("--wow-root", process.env.WOW_ROOT || "C:\\Program Files (x86)\\World of Warcraft");
const client = path.join(wowRoot, "_forever_");
const installed = path.join(client, "Interface", "AddOns", "StandingOrders_Mail");

const STEPS = {
  smoke: ["selftest-loaded", "selftest-names", "selftest-mailapi", "smoke-selftest", "sm-chatlog", "sm-help", "sm-demo-guard", "sm-demo-tips", "sm-whatsnew"],
  acceptance: ["acc-send-marked", "acc-send-all", "acc-no-destination", "acc-not-mine-confirmed", "acc-autopilot", "acc-letter-failed", "acc-route-direct", "acc-route-forward",
    "acc-po-send", "acc-po-fill", "acc-po-auto"],
  upgrade: ["upg-migrate", "acc-whatsnew"],
};
const wanted = arg("--steps", "smoke,acceptance").split(",").flatMap((g) => STEPS[g] || [g]);
let green = true;
const fail = (msg) => { green = false; console.log("FAIL  " + msg); };

// The checklist's lines: "Problem: <row> - <note>", "Resolved: <row> - <how>", "Override: <row> - <note>".
// A row is named by its id (acc-send-marked) or its first words; matching ignores case.
function checklistText() {
  if (arg("--checklist")) return fs.readFileSync(arg("--checklist"), "utf8");
  if (!arg("--issue")) return null;
  const r = spawnSync("gh", ["issue", "view", arg("--issue"), "--json", "body,comments", "-q", ".body, .comments[].body"], { encoding: "utf8" });
  if (r.status !== 0) { fail("couldn't read issue #" + arg("--issue") + ": " + (r.stderr || "").trim()); return ""; }
  return r.stdout;
}
const marks = { Problem: [], Resolved: [], Override: [] };
let text = checklistText();
for (const line of (text || "").split(/\r?\n/)) {
  const m = line.match(/^\s*(Problem|Resolved|Override):\s*(.+?)\s+-\s+(.*)$/i);
  if (m) marks[m[1][0].toUpperCase() + m[1].slice(1).toLowerCase()].push({ row: m[2].toLowerCase(), note: m[3] });
}
// The checklist page: a flag is a Problem; it's resolved once its triage says fixed, or you override the row.
if (arg("--state")) {
  const st = JSON.parse(fs.readFileSync(arg("--state"), "utf8"));
  text = text || "";
  for (const [row, note] of Object.entries(st.flags || st.problems || {})) {
    marks.Problem.push({ row: row.toLowerCase(), note: String(note) });
    if ((st.triage && st.triage[row] && st.triage[row].fixed) || (st.overrides && st.overrides[row])) marks.Resolved.push({ row: row.toLowerCase(), note: "fixed or overridden" });
  }
  for (const [row, note] of Object.entries(st.overrides || {})) marks.Override.push({ row: row.toLowerCase(), note: String(note) });
}
// Rows are named by outline id ("2.2.1.7"); docs/RELEASE.md maps each id to the journal step on its row, written
// in brackets: "(`acc-autopilot`)". A row may be ticked ([x]) in a copy.
const rowStep = {};
for (const m of fs.readFileSync(path.join(__dirname, "..", "docs", "RELEASE.md"), "utf8").matchAll(/^- \[[ xX]\] ([\w.]+) .*?\(`((?:acc|upg|smoke|selftest)-[a-z-]+)`\)/gm)) rowStep[m[1]] = m[2];
const overridden = (step) => marks.Override.find((o) => o.row === step.toLowerCase() || rowStep[o.row] === step);

// 1. The installed copy, its version, and when it was installed.
if (!fs.existsSync(installed)) { console.log("Standing Orders: Mail isn't installed in " + installed); process.exit(1); }
const version = (fs.readFileSync(path.join(installed, "StandingOrders_Mail.toc"), "utf8").match(/^## Version:\s*(.+)$/m) || [])[1]?.trim();
const walk = (d) => fs.readdirSync(d, { withFileTypes: true }).flatMap((e) => e.isDirectory() ? walk(path.join(d, e.name)) : [path.join(d, e.name)]);
// When the build was installed, per file the later of its creation time and its modified time, ignoring a modified
// time in the future, then the newest over the files. A zip install (wow-env profile zip) keeps the zip's dates,
// local time with no zone, so 00:00 UTC dates can unpack hours ahead: its creation time is the unpack. An install
// over existing files keeps their old creation time: its modified time is the copy. (wow-mod-dev 1.18.1)
const installTime = Math.max(...walk(installed).map((f) => {
  const st = fs.statSync(f);
  return Math.max(st.birthtimeMs || 0, st.mtimeMs <= Date.now() ? st.mtimeMs : 0);
})) / 1000;
console.log(`Build under test: ${version}, installed ${new Date(installTime * 1000).toISOString().slice(0, 16)}Z`);
if (!process.argv.includes("--zip")) {
  const r = spawnSync("node", [path.join(__dirname, "verify-install.js"), "--wow-root", wowRoot], { encoding: "utf8" });
  if (r.status !== 0) fail("installed copy doesn't match the repo:\n" + r.stdout); else console.log("ok    installed copy matches the repo");
}

// 2. The journal, from every account's SavedVariables (account names stay masked).
const { lua, lauxlib, lualib, to_luastring } = require("fengari");
const entries = [];
const accounts = path.join(client, "WTF", "Account");
for (const acct of fs.existsSync(accounts) ? fs.readdirSync(accounts) : []) {
  const sv = path.join(accounts, acct, "SavedVariables", "StandingOrders_Mail.lua");
  if (!fs.existsSync(sv)) continue;
  const L = lauxlib.luaL_newstate(); lualib.luaL_openlibs(L);
  const src = fs.readFileSync(sv, "utf8") + `
    local out = {}
    for _, e in ipairs((StandingOrdersMailDB or {}).journal or {}) do
      out[#out + 1] = table.concat({ tostring(e.t), tostring(e.v), tostring(e.step), tostring(e.ok), tostring(e.info) }, "\\t")
    end
    __OUT = table.concat(out, "\\n")`;
  if (lauxlib.luaL_loadstring(L, to_luastring(src)) !== 0 || lua.lua_pcall(L, 0, 0, 0) !== 0) { fail("couldn't read an account's Standing Orders: Mail SavedVariables"); continue; }
  lua.lua_getglobal(L, to_luastring("__OUT"));
  for (const line of (lua.lua_tojsstring(L, -1) || "").split("\n").filter(Boolean)) {
    const [t, v, step, ok, info] = line.split("\t");
    entries.push({ t: Number(t), v, step, ok: ok === "true", info });
  }
}
const current = entries.filter((e) => e.v === version && e.t >= installTime - 1);
console.log(`journal: ${current.length} entries for this build (${entries.length} in all)`);
for (const step of wanted) {
  const hits = current.filter((e) => e.step === step);
  const okHit = hits.find((e) => e.ok);
  const ov = overridden(step);
  if (okHit) console.log(`ok    ${step}  ${okHit.info}`);
  else if (ov) console.log(`ok    ${step}  overridden: known issue - ${ov.note}`);
  else if (hits.length) fail(`${step}  failed: ${hits[hits.length - 1].info}`);
  else fail(`${step}  not proven (nothing in the journal for this build)`);
}

// 2b. Open problems: every Problem needs a matching Resolved (fixed and re-tested, deferred, or step fixed).
if (text === null) console.log("skip  problems: pass --state <page state> (the checklist page), --issue <n> or --checklist <file> to check them");
else {
  const open = marks.Problem.filter((p) => !marks.Resolved.some((r) => r.row === p.row));
  if (open.length) for (const p of open) fail(`open problem on "${p.row}": ${p.note}`);
  else console.log(`ok    no open problems (${marks.Problem.length} raised, all resolved)`);
  if (marks.Override.length) {
    console.log("Known issues for the release notes (overrides):");
    for (const o of marks.Override) console.log(`  - ${o.row}: ${o.note}`);
  }
}

// 3. Lua errors from Standing Orders: Mail this session (wow-mod-debug's reader, when the skill is installed).
const reader = path.join(os.homedir(), ".claude", "skills", "wow-mod-debug", "scripts", "read-errors.js");
if (fs.existsSync(reader)) {
  const r = spawnSync("node", [reader, "--addon", "StandingOrders_Mail", "--session", "last", "--client", "forever"], { encoding: "utf8" });
  if (/Nothing for StandingOrders_Mail/.test(r.stdout || "")) console.log("ok    no Standing Orders: Mail errors in BugGrabber this session");
  else fail("Standing Orders: Mail errors this session:\n" + (r.stdout || r.stderr));
} else console.log("skip  error check: the wow-mod-debug skill isn't installed");

console.log(green ? "\nGREEN" : "\nRED");
process.exit(green ? 0 : 1);

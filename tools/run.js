// StandingOrders_Mail's offline checks, the local stand-in for Mechanic's `mech` tools (which need Python).
//   node tools/run.js           everything: Lua syntax, specs, smoke scenarios. Ends with GREEN or RED.
//   node tools/run.js check     block/bracket balance of every Lua file (tools/check.js)
//   node tools/run.js specs     StandingOrders_Mail/Tests/**/*_spec.lua, busted style (what `mech call sandbox.test` runs)
//   node tools/run.js smoke     loads the addon in a Lua VM with stubbed WoW API and drives it (tools/smoke.lua)
// Setup once: (cd tools && npm install)
const fs = require("fs"), path = require("path"), { execFileSync } = require("child_process");
let fengari;
try { fengari = require("fengari"); } catch (e) { console.log("fengari missing: run (cd tools && npm install)"); process.exit(2); }
const { lua, lauxlib, lualib, to_luastring } = fengari;

const ROOT = path.join(__dirname, "..");
const ADDON = path.join(ROOT, "StandingOrders_Mail");
const what = process.argv[2] || "all";

function walk(dir, test) {
  const out = [];
  for (const e of fs.readdirSync(dir, { withFileTypes: true })) {
    const p = path.join(dir, e.name);
    if (e.isDirectory()) out.push(...walk(p, test)); else if (test(p)) out.push(p);
  }
  return out.sort();
}

// A fresh Lua VM. Returns run(src, name, ...stringArgs) -> error text or null, and getGlobal(name).
function vm() {
  const L = lauxlib.luaL_newstate(); lualib.luaL_openlibs(L);
  const run = (src, name, ...args) => {
    if (lauxlib.luaL_loadbuffer(L, to_luastring(src), null, to_luastring("@" + name)) !== 0) {
      const e = lua.lua_tojsstring(L, -1); lua.lua_pop(L, 1); return e;
    }
    for (const a of args) lua.lua_pushstring(L, to_luastring(a));
    if (lua.lua_pcall(L, args.length, 0, 0) !== 0) { const e = lua.lua_tojsstring(L, -1); lua.lua_pop(L, 1); return e; }
    return null;
  };
  const getString = (expr) => {
    run("__OUT = tostring(" + expr + ")", "get");
    lua.lua_getglobal(L, to_luastring("__OUT")); const s = lua.lua_tojsstring(L, -1); lua.lua_pop(L, 1); return s;
  };
  return { run, getString };
}

function check() {
  let ok = true;
  for (const f of walk(ROOT, (p) => p.endsWith(".lua") && !p.includes("node_modules"))) {
    try { execFileSync("node", [path.join(__dirname, "check.js"), f], { stdio: "pipe" }); }
    catch (e) { ok = false; console.log("FAIL  " + path.relative(ROOT, f) + "\n" + e.stdout); }
  }
  console.log(ok ? "check: all Lua files balance" : "check: FAILED");
  // Textures the addon ships (the .toc's IconTexture and the logo the Lua uses) must exist as .tga or .blp.
  const toc = fs.readFileSync(path.join(ADDON, "StandingOrders_Mail.toc"), "utf8");
  const icon = (toc.match(/^## IconTexture:\s*Interface\\AddOns\\StandingOrders_Mail\\(.+?)\s*$/m) || [])[1];
  const has = (rel) => [".tga", ".blp"].some((ext) => fs.existsSync(path.join(ADDON, ...rel.split("\\")) + ext));
  if (!icon || !has(icon)) { ok = false; console.log("FAIL  .toc IconTexture missing or not in the addon: " + (icon || "(none)")); }
  else if (!has("Media\\Icon")) { ok = false; console.log("FAIL  Media\\Icon.tga missing"); }
  else console.log("check: icon textures present");
  // Key bindings: each <Binding> in Bindings.xml has its BINDING_NAME_ (and its header's BINDING_HEADER_) in the Lua,
  // and its body calls a StandingOrdersMail method that exists.
  const bx = path.join(ADDON, "Bindings.xml");
  if (fs.existsSync(bx)) {
    const xml = fs.readFileSync(bx, "utf8"), main = fs.readFileSync(path.join(ADDON, "StandingOrders_Mail.lua"), "utf8");
    const binds = [...xml.matchAll(/<Binding\s+([^>]*)>([\s\S]*?)<\/Binding>/g)];
    const bad = binds.length === 0 ? ["no <Binding> elements"] : [];
    for (const [, attrs, body] of binds) {
      const name = (attrs.match(/name="([^"]+)"/) || [])[1], header = (attrs.match(/header="([^"]+)"/) || [])[1];
      if (!name || !new RegExp("^BINDING_NAME_" + name + " = ", "m").test(main)) bad.push("no BINDING_NAME_" + name);
      if (header && !new RegExp("^BINDING_HEADER_" + header + " = ", "m").test(main)) bad.push("no BINDING_HEADER_" + header);
      const m = body.match(/StandingOrdersMail:(\w+)\(/);
      if (!m || !new RegExp("^function MA:" + m[1] + "\\(", "m").test(main)) bad.push(name + " calls no MA method: " + body.trim());
    }
    if (bad.length) { ok = false; console.log("FAIL  Bindings.xml: " + bad.join("; ")); }
    else console.log("check: " + binds.length + " key bindings named and wired");
  }
  return ok;
}

function specs() {
  const modules = walk(path.join(ADDON, "Core"), (p) => p.endsWith(".lua"))
    .map((p) => [path.relative(ADDON, p).replace(/\.lua$/, "").split(path.sep).join("."), fs.readFileSync(p, "utf8")]);
  const files = walk(path.join(ADDON, "Tests"), (p) => p.endsWith("_spec.lua"));
  let passed = 0, failed = 0;
  for (const f of files) {
    const v = vm();
    v.run(fs.readFileSync(path.join(__dirname, "busted.lua"), "utf8"), "busted");
    v.run("MODULES = {}", "modules");
    for (const [name, src] of modules) v.run("MODULES[...] = select(2, ...)", "modules", name, src);
    const err = v.run(fs.readFileSync(f, "utf8"), path.relative(ROOT, f));
    v.run("__LINES = table.concat(RESULTS.lines, '\\n')", "out");
    const out = v.getString("__LINES");
    if (out) console.log(out);
    passed += Number(v.getString("RESULTS.passed")); failed += Number(v.getString("RESULTS.failed"));
    if (err) { failed++; console.log("FAIL  " + path.relative(ROOT, f) + " didn't load: " + err); }
  }
  console.log(`specs: ${passed} passed, ${failed} failed`);
  return failed === 0 && passed > 0;
}

function smoke() {
  const toc = fs.readFileSync(path.join(ADDON, "StandingOrders_Mail.toc"), "utf8").split(/\r?\n/)
    .map((l) => l.trim()).filter((l) => l && !l.startsWith("#"));
  const scenarios = ["custodian", "nocustodian", "mechanic", "fail", "oldtoc"];
  let ok = true;
  for (const sc of scenarios) {
    const v = vm(); const lines = [];
    const add = (e, what) => { if (e) lines.push("ERROR " + what + ": " + e); };
    add(v.run("SCENARIO = ...", "scenario", sc), "scenario");
    add(v.run(fs.readFileSync(path.join(__dirname, "wowstub.lua"), "utf8"), "wowstub"), "wowstub");
    // LOADFILE (wowstub.lua) runs each file like WoW does: with ("StandingOrders_Mail", the shared addon table).
    for (const f of toc) {
      // oldtoc: an update followed by only a /reload: the game still has the file list it read at start (no new files)
      if (sc === "oldtoc" && f === "LagLensReports.lua") continue;
      add(v.run("LOADFILE(...)", "load", fs.readFileSync(path.join(ADDON, ...f.split("\\")), "utf8"), "StandingOrders_Mail/" + f.replace(/\\/g, "/")), f);
    }
    add(v.run(fs.readFileSync(path.join(__dirname, "smoke.lua"), "utf8"), "smoke"), "smoke");
    v.run("__LOG = table.concat(LOG, '\\n')", "out");
    const log = v.getString("__LOG");
    const all = (log ? log.split("\n") : []).concat(lines);
    const bad = all.filter((l) => /^(ERROR|FAIL)/.test(l));
    console.log(`--- smoke: ${sc}` + (bad.length ? ` (${bad.length} problems)` : " (ok)"));
    for (const l of (process.env.VERBOSE ? all : bad)) console.log("  " + l);
    if (bad.length) ok = false;
  }
  console.log(ok ? "smoke: all scenarios ok" : "smoke: FAILED");
  return ok;
}

const steps = { check, specs, smoke };
const order = what === "all" ? ["check", "specs", "smoke"] : [what];
let green = true;
for (const s of order) {
  if (!steps[s]) { console.log("unknown step " + s); process.exit(2); }
  console.log(`== ${s}`);
  if (!steps[s]()) green = false;
}
if (what === "all") console.log(green ? "\nGREEN" : "\nRED");
process.exit(green ? 0 : 1);

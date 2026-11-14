// Checks that the installed copy in the game matches the repo's Standing Orders: Mail folder (the pipeline's verify
// stage). Ignores CRLF/LF, the .toc's Version line (install.ps1 fills it in) and Tests\ (not installed).
//   node tools/verify-install.js [--wow-root "C:\Program Files (x86)\World of Warcraft"]
const fs = require("fs"), path = require("path");
const i = process.argv.indexOf("--wow-root");
const wowRoot = i > 0 ? process.argv[i + 1] : (process.env.WOW_ROOT || "C:\\Program Files (x86)\\World of Warcraft");
const src = path.join(__dirname, "..", "StandingOrders_Mail");
const dst = path.join(wowRoot, "_forever_", "Interface", "AddOns", "StandingOrders_Mail");
if (!fs.existsSync(dst)) { console.log("not installed: " + dst); process.exit(1); }

function files(dir, base = dir) {
  return fs.readdirSync(dir, { withFileTypes: true }).flatMap((e) => {
    const p = path.join(dir, e.name), rel = path.relative(base, p);
    if (e.isDirectory()) return rel === "Tests" ? [] : files(p, base);
    return [rel];
  });
}
const norm = (f, text) => {
  text = text.replace(/\r\n/g, "\n");
  return f.endsWith(".toc") ? text.replace(/^## Version:.*$/m, "## Version:") : text;
};

let bad = 0;
const want = files(src), have = new Set(files(dst));
for (const f of want) {
  if (!have.has(f)) { console.log("missing  " + f); bad++; continue; }
  have.delete(f);
  if (norm(f, fs.readFileSync(path.join(src, f), "utf8")) !== norm(f, fs.readFileSync(path.join(dst, f), "utf8"))) {
    console.log("differs  " + f); bad++;
  }
}
for (const f of have) console.log("extra    " + f + " (only in the game folder; remove it by hand)");
const toc = fs.readFileSync(path.join(dst, "StandingOrders_Mail.toc"), "utf8").match(/^## Version:\s*(.*)$/m);
console.log(bad ? `installed copy: ${bad} problem(s)` : `installed copy matches (${want.length} files, version ${toc ? toc[1].trim() : "?"})`);
process.exit(bad ? 1 : 0);

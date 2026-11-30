// Prints one version's entry from CHANGELOG.md (its "## [x.y.z]" section, without the heading), for the CurseForge
// upload's changelog. Used by .github/workflows/release.yml:
//   node tools/changelog-entry.js 0.2.0 > dist/StandingOrders_Mail-0.2.0-changelog.md
const fs = require("fs"), path = require("path");
const version = process.argv[2];
if (!version) { console.error("usage: node tools/changelog-entry.js <x.y.z>"); process.exit(1); }
const lines = fs.readFileSync(path.join(__dirname, "..", "CHANGELOG.md"), "utf8").split(/\r?\n/);
const start = lines.findIndex((l) => l.startsWith(`## [${version}]`));
if (start < 0) { console.error(`changelog-entry: CHANGELOG.md has no "## [${version}]" entry`); process.exit(1); }
let end = lines.findIndex((l, i) => i > start && /^## \[/.test(l));
if (end < 0) end = lines.length;
const body = lines.slice(start + 1, end).join("\n").trim();
if (!body) { console.error(`changelog-entry: the ${version} entry is empty`); process.exit(1); }
process.stdout.write(`## ${version}\n\n${body}\n`);

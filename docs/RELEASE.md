# Releasing MailAll

The pipeline (the same for every addon):

1. You say you're ready to release.
2. Claude applies the lessons from earlier releases (`~/.claude/addon-release-lessons.md`).
3. Claude gives you the task list (below, filled in for the version).
4. Claude evaluates Mechanic's output, in the checklist and at the end.
5. Repeat until it's a **green run**: every automated check passes and every in-game item is ticked.
6. Claude writes the steps to publish on CurseForge (and any other site you choose).

## Green run

A green run means all of these, on the release commit:

| Check | How | Green when |
|---|---|---|
| Lua syntax | `node tools/run.js check` | "all Lua files balance" |
| Offline specs | `node tools/run.js specs`, or `mech call sandbox.test '{"addon": "MailAll"}'` | 0 failed |
| Smoke scenarios | `node tools/run.js smoke` (Faves, no Faves, Mechanic, failed letter) | "all scenarios ok" |
| TOC | `mech call addon.validate '{"addon": "MailAll"}'` (when the `mech` CLI is installed) | no errors |
| Lint | `mech call addon.lint '{"addon": "MailAll"}'` (when installed) | no errors; warnings reviewed |
| In-game tests | `/reload`, then `/mech tests`, or `mech call addon.output '{"agent_mode": true}'` | loaded, names, mailapi pass; faves and destination pass or warn as expected |
| In-game errors | Mechanic's Errors tab (or BugSack) after the checklist | no MailAll errors |
| Test journal and gate | `wow-env watch -- node tools/release-check.js --issue <n>` after a pass | GREEN: every step proven (or overridden) for the installed build, no MailAll errors, no open problems |
| Release checklist | below | every box ticked |

`node tools/run.js` runs the first three and prints **GREEN** or **RED**. It's the stand-in for the `mech`
tools, which need Python 3.10+ (see Mechanic's README to install them).

## Release checklist

Copy this into a GitHub issue per release. Row tags (dev-routine's checklist convention):

- **auto executed · <trigger>:** Claude runs the row, unasked, as soon as the trigger is met, and ticks it when it succeeds.
- **auto validated:** a check proves the row (the test journal, the gate, a script). Don't tick these yourself: Claude ticks them when the proof passes. If the proof fails or can't run, you can override it with a note (below), and it ships as a known issue.
- Both tags: rows Claude runs that prove themselves, like the gate. Untagged rows are yours: they need eyes in game.

`wow-env` is `node ~/.claude/skills/wow-mod-dev/scripts/wow-env.js`; the game must be closed for every `wow-env` command.

```
Build under test: <commit> (<git describe>)
Open problems: 0

Stage 1 - automated
- [ ] Candidate picked (pipeline.js candidates; default the newest); its CHANGELOG entry is right
- [ ] pipeline.js prep <version> passed (clean checkout: check, test, package, verify zip)   [auto executed · after the candidate is picked] [auto validated]
- [ ] mech validate and lint clean (if the mech CLI is installed)   [auto executed · after prep] [auto validated]
- [ ] Privacy: no real character, realm, guild or account names in files, history, screenshots   [auto executed · after prep]
- [ ] Terms: nothing in this release crosses the game's terms or the botting line (wow-mod-dev rules 1 and 2)   [auto executed · after prep]
- [ ] ## Interface: matches the current Forever build (/dump (select(4, GetBuildInfo())))

Stage 2 - smoke (_forever_)
- [ ] wow-env snapshot pre-<version>   [auto executed · game closed]
- [ ] Clean install: wow-env profile clean --addon MailAll; restart; self-test passes   [auto validated]
- [ ] Without dev addons: wow-env profile disable !Mechanic Mechanic; /reload; no errors   [auto validated]
- [ ] With no other addons: wow-env profile only MailAll !BugGrabber BugSack; /reload; works alone   [auto validated]
- [ ] Without Faves: wow-env profile disable Faves; restart; Faves mode greyed out, send warns
- [ ] wow-env restore; upgrade: wow-env profile upgrade --addon MailAll --from <last release>; destination kept   [auto validated]
- [ ] wow-env restore   [auto executed · after you say the pass is done]

Stage 2 - acceptance (_forever_, with Faves)
- [ ] Mailbox shows Mail All (n) and the gear; the count matches your Mail items
- [ ] acc-no-destination: no destination -> Mail All opens the settings window   [auto validated]
- [ ] Dropdown lists your alts on this realm and faction by full name, class colored, with level
- [ ] acc-send-faves: Faves mode sends only Mail items, 12 per letter; soulbound and Locked stay   [auto validated]
- [ ] acc-send-all: everything mode skips Confirm/Locked/Always on me and VendorFlip holds   [auto validated]
- [ ] acc-not-mine-confirmed: a name that isn't yours asks first and shows the orange warning   [auto validated]
- [ ] acc-autopilot: autopilot sends about a second after the mailbox opens; quiet on the bank character   [auto validated]
- [ ] acc-letter-failed: a wrong name fails, the items come back, the error says to check the name   [auto validated]
- [ ] No step is still flagged as a Problem   [auto validated]
- [ ] Gate: node tools/release-check.js --issue <this issue> is GREEN   [auto executed · when the game exits] [auto validated]

Stage 3 - deploy
- [ ] Release tag v<version> on the candidate's commit on main (pipeline.js released <version>; lightweight)   [auto executed · after the gate is GREEN]
- [ ] release.ps1 builds dist\MailAll-<version>.zip from the tag; tools/verify-zip.ps1 ok   [auto executed · after the tag] [auto validated]
- [ ] wow-env profile zip dist\MailAll-<version>.zip; log in once; self-test passes   [auto validated]
- [ ] Gate on the zip: node tools/release-check.js --zip --steps smoke --issue <this issue> is GREEN   [auto executed · when the game exits] [auto validated]
- [ ] wow-env restore   [auto executed · after the zip test]
- [ ] Screenshots current, every name blurred or made up (docs/screenshots)
- [ ] Go-ahead: Claude lists every overridden row and deferred problem with its note; you confirm them as the known issues that ship
- [ ] After your go-ahead: git push origin v<version> (by name, never --tags), then upload (Publishing)
```

When a fix lands: restamp the build, untick stage 1, the smoke rows and every row the fix touches, and
start again from stage 1. Candidate tags (`candidate/vX.Y.Z`) never leave the machine.

### Problems and overrides

Write these as comments on the release issue, one per line, naming the row by its id or its first words:

- `Problem: <row> - <what went wrong>` flags a row. A problem is a **failed test**. Claude triages every open one when you finish a pass or ask:
  - **Blocks the release (the default):** Claude adds a **Fix** row (find the cause with wow-mod-debug, fix it on a branch, restamp the build) and **Re-test** rows for you: that row, the smoke rows and every row the fix touched, unticked.
  - **Deferred, only on your word:** filed in `BACKLOG.md` or a GitHub issue with your note, and listed as a known issue in the release notes.
  - **The row's text was wrong:** Claude fixes the text and you re-check that row.

  Claude closes it with `Resolved: <row> - fixed | deferred | step fixed`. The flag clears only when the re-test passes.
- `Override: <row> - <note>` is only for an auto validated row whose proof failed or can't run, and only you write it: Claude never writes or edits an Override line. The gate counts that row as passed, lists it, and the note goes into the release notes' known issues. The gate can't tell who wrote a line, so the go-ahead lists every override and deferred problem for you to confirm, and an override you don't recognize there counts as an open problem.

The gate (`--issue <n>`) needs zero open problems: every `Problem:` line needs a matching `Resolved:` line.

## Publishing

CurseForge (manual upload, as for Waterboy Reimagined):
1. Create the project (first release only): category Mail / Inventory, game version WoW Forever (16001), license MIT, Faves as an **optional dependency**. Add `## X-Curse-Project-ID: <id>` to the .toc afterwards (in the next release commit).
2. Upload `dist\MailAll-<version>.zip`, release type Release, with the version's `CHANGELOG.md` entry as the notes.
3. Check the file page: version, game version and dependency are right.

Packager instead of uploads (later, optional): link the repo in CurseForge and keep `.pkgmeta` as it is. Then pushing `vX.Y.Z` is the upload, so check the project's packaging settings before the first push.

After publishing: confirm the version on the file page and in an addon manager. Other sites (WoWInterface, Wago, GitHub Releases) get their steps when you pick them; add `## X-Wago-ID:` / `## X-WoWI-ID:` once those projects exist.

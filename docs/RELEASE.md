# Releasing Standing Orders: Mail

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
| Offline specs | `node tools/run.js specs`, or `mech call sandbox.test '{"addon": "StandingOrders_Mail"}'` | 0 failed |
| Smoke scenarios | `node tools/run.js smoke` (Custodian, no Custodian, Mechanic, failed letter) | "all scenarios ok" |
| TOC | `mech call addon.validate '{"addon": "StandingOrders_Mail"}'` (when the `mech` CLI is installed) | no errors |
| Lint | `mech call addon.lint '{"addon": "StandingOrders_Mail"}'` (when installed) | no errors; warnings reviewed |
| In-game tests | `/reload`, then `/mech tests`, or `mech call addon.output '{"agent_mode": true}'` | loaded, names, mailapi pass; custodian and destination pass or warn as expected |
| In-game errors | Mechanic's Errors tab (or BugSack) after the checklist | no Standing Orders: Mail errors |
| Test journal and gate | `wow-env watch -- node tools/release-check.js --issue <n>` after a pass | GREEN: every step proven (or overridden) for the installed build, no Standing Orders: Mail errors, no open problems |
| Release checklist | below | every box ticked |

`node tools/run.js` runs the first three and prints **GREEN** or **RED**. It's the stand-in for the `mech`
tools, which need Python 3.10+ (see Mechanic's README to install them).

## Release checklist

This is the **standing** checklist: it fills as work happens, so you can cut a release when it gets too long (dev-routine, "The next-release checklist"). Copy it into the release's GitHub issue at release time.

- **Unit groups:** each unit of work since the last release gets its own group under acceptance (`2.2.n <title> (#PR)`), added when the unit starts and kept current as its PRs change. It's removed if the unit is dropped, and gets its candidate version in the header once it merges (`2.2.1 Standing Orders: Mail addon (#1) · 1.0.0`).
- **Standing rows:** setup, smoke, the gate and deploy stay across releases.
- **After a release ships:** remove the released groups, untick the standing rows, and reset the waiting count.

Every row starts with an outline id (`2.2.1.4`), so you can say "2.2.1.4 is in trouble"; ids only need to hold for the pass under way. Row tags (dev-routine's checklist convention):

- **auto executed · <trigger>:** Claude runs the row, unasked, as soon as the trigger is met, and ticks it when it succeeds.
- **auto validated:** a check proves the row (the test journal, the gate, a script). Don't tick these yourself: Claude ticks them when the proof passes. If the proof fails or can't run, you can override it with a note (below), and it ships as a known issue.
- Both tags: rows Claude runs that prove themselves, like the gate. Untagged rows are yours: they need eyes in game.

Each section collapses (`<details>`): its summary shows the id, title and done count (`7 / 12`), plus open problems if any. Keep finished sections closed and the rest `<details open>`; a section with an open problem, or with the row Claude is waiting on, stays open. `wow-env` is `node ~/.claude/skills/wow-mod-dev/scripts/wow-env.js`; the game must be closed for every `wow-env` command.

Waiting since the last release (none yet): **10 changes, 38 rows**

Build under test: {commit} ({git describe})

Open problems: 0

<details open><summary><b>1</b> Stage 1 - automated · 0 / 6</summary>

- [ ] 1.1 Candidate picked (pipeline.js candidates; default the newest); its CHANGELOG entry is right
- [ ] 1.2 pipeline.js prep {version} passed (clean checkout: check, test, package, verify zip)   [auto executed · after the candidate is picked] [auto validated]
- [ ] 1.3 mech validate and lint clean (if the mech CLI is installed)   [auto executed · after prep] [auto validated]
- [ ] 1.4 Privacy: no real character, realm, guild or account names in files, history, screenshots   [auto executed · after prep]
- [ ] 1.5 Terms: nothing in this release crosses the game's terms or the botting line (wow-mod-dev rules 1 and 2)   [auto executed · after prep]
- [ ] 1.6 ## Interface: matches the current Forever build (/dump (select(4, GetBuildInfo())))

</details>

<details open><summary><b>2.1</b> Stage 2 - smoke (<code>_forever_</code>) · 0 / 7</summary>

- [ ] 2.1.1 wow-env snapshot pre-{version}   [auto executed · game closed]
- [ ] 2.1.2 Clean install: wow-env profile clean --addon StandingOrders_Mail; restart; self-test passes   [auto validated]
- [ ] 2.1.3 Without dev addons: wow-env profile disable !Mechanic Mechanic; /reload; no errors   [auto validated]
- [ ] 2.1.4 With no other addons: wow-env profile only StandingOrders_Mail !BugGrabber BugSack; /reload; works alone   [auto validated]
- [ ] 2.1.5 Without Custodian: wow-env profile disable Custodian; restart; Custodian mode greyed out, send warns
- [ ] 2.1.6 wow-env restore; upgrade: wow-env profile upgrade --addon StandingOrders_Mail --from {last release}; destination kept   [auto validated]
- [ ] 2.1.7 wow-env restore   [auto executed · after you say the pass is done]

</details>

<b>2.2</b> Stage 2 - acceptance (<code>_forever_</code>, with Custodian): one group per unit of work since the last release.

<details open><summary><b>2.2.1</b> Standing Orders: Mail addon (#1) · 0 / 8</summary>

- [ ] 2.2.1.1 Mailbox shows Mail All (n) and the gear; the count matches your Mail items
- [ ] 2.2.1.2 acc-no-destination: no destination → Mail All opens the settings window   [auto validated]
- [ ] 2.2.1.3 Dropdown lists your alts on this realm and faction by full name, class colored, with level
- [ ] 2.2.1.4 acc-send-marked: Custodian mode sends only Mail items, 12 per letter; soulbound and Locked stay   [auto validated]
- [ ] 2.2.1.5 acc-send-all: everything mode skips Confirm/Locked/Always on me and VendorFlip holds   [auto validated]
- [ ] 2.2.1.6 acc-not-mine-confirmed: a name that isn't yours asks first and shows the orange warning   [auto validated]
- [ ] 2.2.1.7 acc-autopilot: autopilot sends about a second after the mailbox opens; quiet on the bank character   [auto validated]
- [ ] 2.2.1.8 acc-letter-failed: a wrong name fails, the items come back, the error says to check the name   [auto validated]

</details>

<details open><summary><b>2.2.2</b> Self-test and test journal (#5) · 0 / 2</summary>

- [ ] 2.2.2.1 smoke-selftest: at login (or /mech tests) loaded, names and mailapi pass; custodian and destination pass or warn as expected   [auto validated]
- [ ] 2.2.2.2 StandingOrdersMailDB.journal holds version, step, ok and counts only: no character, realm or guild names   [auto executed · when the game exits]

</details>

<details open><summary><b>2.2.3</b> Version from the tag, pipeline, release gate (#2, #4, #6) · 0 / 1</summary>

- [ ] 2.2.3.1 The installed .toc's Version is the build's git describe, not @project-version@ (verify-install)   [auto executed · after install] [auto validated]

The rest of this unit is proven by the standing rows 1.2, 2.3.2 and 3.2.

</details>

<details open><summary><b>2.2.4</b> CurseForge listing name and summary (#7) · 0 / 1</summary>

- [ ] 2.2.4.1 AddOn List tooltip is the one-sentence summary (the title is 2.2.5.1)

</details>

<details open><summary><b>2.2.5</b> New name: Standing Orders: Mail (#9) · 0 / 5</summary>

- [ ] 2.2.5.1 AddOn List shows "Standing Orders: Mail"; the tooltip starts "Send to alts"
- [ ] 2.2.5.2 /som help lists the commands; chat lines start with "Standing Orders: Mail"
- [ ] 2.2.5.3 Settings window, mailbox tooltips and Esc > Options > AddOns say Standing Orders: no MailAll or Faves left
- [ ] 2.2.5.4 Settings move over: your destination, mode and autopilot are the same after the update (MailAllDB moves to StandingOrdersMailDB once)
- [ ] 2.2.5.5 AddOns folder has only StandingOrders_Mail, no old MailAll folder; /som works and /mailall is gone

</details>

<details open><summary><b>2.2.6</b> Addon icon (#11) · 0 / 2</summary>

- [ ] 2.2.6.1 AddOn List shows the medallion icon next to Standing Orders: Mail (after a full restart)
- [ ] 2.2.6.2 The icon shows left of the settings window title, at the top of Esc > Options > AddOns > Standing Orders: Mail, and in the Mail All and gear tooltips; no green squares

</details>

<details open><summary><b>2.2.7</b> Routes to the point of use (#12) · 0 / 7</summary>

- [ ] 2.2.7.1 Routes... (settings window) and /som routes open the routes window; it names this realm, faction and bank
- [ ] 2.2.7.2 Use suggestions fills lockboxes with your rogue and cloth with your tailor (after each has logged in once)
- [ ] 2.2.7.3 Drop an item on the slot, pick a character: the item route shows in the list and wins over its category; x removes it
- [ ] 2.2.7.4 acc-route-direct: Direct model, on an alt: Mail All sends the lockbox to the rogue, the cloth to the tailor, the rest to the bank (one letter each)   [auto validated]
- [ ] 2.2.7.5 Through the bank, on an alt: routed items go to the bank with the rest
- [ ] 2.2.7.6 acc-route-forward: Through the bank, on the bank: Mail All (or the autopilot) forwards routed items to their characters and keeps the rest   [auto validated]
- [ ] 2.2.7.7 Direct model, on the bank: Mail All says the bank never sends; the autopilot stays quiet

</details>

<details open><summary><b>2.2.8</b> Profession roles: levelling and masters (#13) · 0 / 5</summary>

- [ ] 2.2.8.1 Open a profession window on a levelling character (below 300): /som routes lists "<profession> (levelling, rank): n materials"
- [ ] 2.2.8.2 On another character, Mail All sends that character a material from its orange or yellow recipes (through the bank: via the bank)
- [ ] 2.2.8.3 A grey recipe's material isn't sent to the levelling character: it goes to the bank, or to the category's master
- [ ] 2.2.8.4 Use suggestions picks a character at 300 for a profession category, never one still levelling
- [ ] 2.2.8.5 Untick "Levelling characters get..." in the Routes window: the levelling material goes the category's way instead

</details>

<details open><summary><b>2.2.9</b> Custodian, Quartermaster's new name (#14) · 0 / 3</summary>

- [ ] 2.2.9.1 With Standing Orders: Custodian installed (folder StandingOrders_Custodian), "Only items marked Mail" works and Mail All sends Custodian's Mail items
- [ ] 2.2.9.2 /som help ends "Mark items Mail in Standing Orders: Custodian: Alt+Click in your bags, or /soc mail <item>"; nothing in Mail says Quartermaster
- [ ] 2.2.9.3 With Custodian turned off: the warnings say "Standing Orders: Custodian isn't installed" with the standing-orders-custodian link

</details>

<details open><summary><b>2.2.10</b> Who gets a shared material (#15) · 0 / 4</summary>

- [ ] 2.2.10.1 Log in: no "Total time played" lines in chat, and typing /played still prints them
- [ ] 2.2.10.2 /som routes shows each levelling character's days played and idle days (after each has logged in once)
- [ ] 2.2.10.3 A material a tailor and a First Aid character both need goes to the tailor
- [ ] 2.2.10.4 A material two levelling characters of the same profession need goes to the active one, not the parked one (lots of /played at a low level)

</details>

<details open><summary><b>2.3</b> Stage 2 - gate · 0 / 2</summary>

- [ ] 2.3.1 No step is still flagged as a Problem   [auto validated]
- [ ] 2.3.2 Gate: node tools/release-check.js --issue {this issue} is GREEN   [auto executed · when the game exits] [auto validated]

</details>

<details open><summary><b>3</b> Stage 3 - deploy · 0 / 8</summary>

- [ ] 3.1 Release tag v{version} on the candidate's commit on main (pipeline.js released {version}; lightweight)   [auto executed · after the gate is GREEN]
- [ ] 3.2 release.ps1 builds dist\StandingOrders_Mail-{version}.zip from the tag; tools/verify-zip.ps1 ok   [auto executed · after the tag] [auto validated]
- [ ] 3.3 wow-env profile zip dist\StandingOrders_Mail-{version}.zip; log in once; self-test passes   [auto validated]
- [ ] 3.4 Gate on the zip: node tools/release-check.js --zip --steps smoke --issue {this issue} is GREEN   [auto executed · when the game exits] [auto validated]
- [ ] 3.5 wow-env restore   [auto executed · after the zip test]
- [ ] 3.6 Screenshots current, every name blurred or made up (docs/screenshots)
- [ ] 3.7 Go-ahead: Claude lists every overridden row and deferred problem with its note; you confirm them as the known issues that ship
- [ ] 3.8 After your go-ahead: git push origin v{version} (by name, never --tags), then upload (Publishing)

</details>

When a fix lands: restamp the build, untick stage 1, the smoke rows and every row the fix touches, and
start again from stage 1. Candidate tags (`candidate/vX.Y.Z`) never leave the machine.

### Problems and overrides

Write these as comments on the release issue, one per line, naming the row by its outline id (`2.2.1.4`):

- `Problem: <row> - <what went wrong>` flags a row. A problem is a **failed test**. Claude triages every open one when you finish a pass or ask:
  - **Blocks the release (the default):** Claude adds a **Fix** row under it (`2.2.1.4.fix`: find the cause with wow-mod-debug, fix it on a branch, restamp the build) and **Re-test** rows for you (`2.2.1.4.retest`): that row, the smoke rows and every row the fix touched, unticked.
  - **Deferred, only on your word:** filed in `BACKLOG.md` or a GitHub issue with your note, and listed as a known issue in the release notes.
  - **The row's text was wrong:** Claude fixes the text and you re-check that row.

  Claude closes it with `Resolved: <row> - fixed | deferred | step fixed`. The flag clears only when the re-test passes.
- `Override: <row> - <note>` is only for an auto validated row whose proof failed or can't run, and only you write it: Claude never writes or edits an Override line. The gate counts that row as passed, lists it, and the note goes into the release notes' known issues. The gate can't tell who wrote a line, so the go-ahead lists every override and deferred problem for you to confirm, and an override you don't recognize there counts as an open problem.

The gate (`--issue <n>`) needs zero open problems: every `Problem:` line needs a matching `Resolved:` line.

## Publishing

CurseForge (manual upload, as for Waterboy Reimagined):
1. Create the project (first release only): category Mail / Inventory, game version WoW Forever (16001), license MIT, Custodian as an **optional dependency**. Add `## X-Curse-Project-ID: <id>` to the .toc afterwards (in the next release commit).
2. Upload `dist\StandingOrders_Mail-<version>.zip`, release type Release, with the version's `CHANGELOG.md` entry as the notes.
3. Check the file page: version, game version and dependency are right.

Packager instead of uploads (later, optional): link the repo in CurseForge and keep `.pkgmeta` as it is. Then pushing `vX.Y.Z` is the upload, so check the project's packaging settings before the first push.

After publishing: confirm the version on the file page and in an addon manager. Other sites (WoWInterface, Wago, GitHub Releases) get their steps when you pick them; add `## X-Wago-ID:` / `## X-WoWI-ID:` once those projects exist.

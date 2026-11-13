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
| Test journal and gate | `wow-env watch -- node tools/release-check.js` after a pass | GREEN: every step proven for the installed build, no MailAll errors |
| Release checklist | below | every box ticked |

`node tools/run.js` runs the first three and prints **GREEN** or **RED**. It's the stand-in for the `mech`
tools, which need Python 3.10+ (see Mechanic's README to install them).

## Release checklist

Copy this into a GitHub issue (or an artifact) per release. Who ticks a row: **[Claude]** runs it,
**[journal]** / **[gate]** are proven by the test journal or `tools/release-check.js` after the game exits,
untagged rows need your eyes. `wow-env` is `node ~/.claude/skills/wow-mod-dev/scripts/wow-env.js`
(the game must be closed for every `wow-env` command).

```
Build under test: <commit> (<git describe>)

Stage 1 - automated                                                         [Claude]
- [ ] Candidate picked (pipeline.js candidates; default the newest); its CHANGELOG entry is right
- [ ] pipeline.js prep <version> passed (clean checkout: check, test, package, verify zip)
- [ ] mech validate and lint clean (if the mech CLI is installed)
- [ ] Privacy: no real character, realm, guild or account names in files, history, screenshots
- [ ] Terms: nothing in this release crosses the game's terms or the botting line (wow-mod-dev rules 1 and 2)
- [ ] ## Interface: matches the current Forever build (/dump (select(4, GetBuildInfo())))

Stage 2 - smoke (_forever_)
- [ ] wow-env snapshot pre-<version>                                         [Claude]
- [ ] Clean install: wow-env profile clean --addon MailAll; restart; self-test passes   [journal]
- [ ] Without dev addons: wow-env profile disable !Mechanic Mechanic; /reload; no errors   [gate]
- [ ] Without Faves: wow-env profile disable Faves; restart; Faves mode greyed out, send warns
- [ ] wow-env restore; upgrade: wow-env profile upgrade --addon MailAll --from <last release>; destination kept   [journal: upg-migrate if names moved]
- [ ] wow-env restore                                                        [Claude]

Stage 2 - acceptance (_forever_, with Faves)
- [ ] Mailbox shows Mail All (n) and the gear; the count matches your Mail items
- [ ] acc-no-destination: no destination -> Mail All opens the settings window      [journal]
- [ ] Dropdown lists your alts on this realm and faction by full name, class colored, with level
- [ ] acc-send-faves: Faves mode sends only Mail items, 12 per letter; soulbound and Locked stay   [journal]
- [ ] acc-send-all: everything mode skips Confirm/Locked/Always on me and VendorFlip holds   [journal]
- [ ] acc-not-mine-confirmed: a name that isn't yours asks first and shows the orange warning   [journal]
- [ ] acc-autopilot: autopilot sends about a second after the mailbox opens; quiet on the bank character   [journal]
- [ ] acc-letter-failed: a wrong name fails, the items come back, the error says to check the name   [journal]
- [ ] Gate: wow-env watch -- node tools/release-check.js is GREEN after you exit   [Claude]

Stage 3 - deploy
- [ ] Release tag v<version> on the candidate's commit on main (pipeline.js released <version>; lightweight)   [Claude]
- [ ] release.ps1 builds distMailAll-<version>.zip from the tag; tools/verify-zip.ps1 ok   [Claude]
- [ ] wow-env profile zip distMailAll-<version>.zip; log in once; self-test passes   [journal]
- [ ] Gate on the zip: node tools/release-check.js --zip --steps smoke is GREEN   [Claude]
- [ ] wow-env restore                                                        [Claude]
- [ ] Screenshots current, every name blurred or made up (docs/screenshots)
- [ ] After your go-ahead: git push origin v<version> (by name, never --tags), then upload (Publishing)
```

When a fix lands: restamp the build, untick stage 1, the smoke rows and every row the fix touches, and
start again from stage 1. Candidate tags (`candidate/vX.Y.Z`) never leave the machine.

## Publishing

CurseForge (manual upload, as for Waterboy Reimagined):
1. Create the project (first release only): category Mail / Inventory, game version WoW Forever (16001), license MIT, Faves as an **optional dependency**. Add `## X-Curse-Project-ID: <id>` to the .toc afterwards (in the next release commit).
2. Upload `dist\MailAll-<version>.zip`, release type Release, with the version's `CHANGELOG.md` entry as the notes.
3. Check the file page: version, game version and dependency are right.

Packager instead of uploads (later, optional): link the repo in CurseForge and keep `.pkgmeta` as it is. Then pushing `vX.Y.Z` is the upload, so check the project's packaging settings before the first push.

After publishing: confirm the version on the file page and in an addon manager. Other sites (WoWInterface, Wago, GitHub Releases) get their steps when you pick them; add `## X-Wago-ID:` / `## X-WoWI-ID:` once those projects exist.

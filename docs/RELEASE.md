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
| Manual checklist | below | every box ticked |

`node tools/run.js` runs the first three and prints **GREEN** or **RED**. It's the stand-in for the `mech`
tools, which need Python 3.10+ (see Mechanic's README to install them).

## Task list (per release)

- [ ] Candidate picked (dev-routine `pipeline.js candidates`; default the newest) and release prep passed. Its `## [<version>]` entry is already in `CHANGELOG.md`.
- [ ] `node tools/run.js` is GREEN
- [ ] `mech` validate and lint are clean (if installed)
- [ ] Installed with `install.ps1`, game restarted or `/reload`ed
- [ ] Mechanic Tests tab: all MailAll tests pass (destination may warn on the bank character)
- [ ] Manual checklist below done, no errors in Mechanic's Errors tab
- [ ] Release tag `v<version>` made on the candidate's commit on `main` (`pipeline.js released <version>`, a lightweight tag) and pushed by name (`git push origin v<version>`), after your go-ahead
- [ ] `powershell -File ./release.ps1` builds `dist\MailAll-<version>.zip` from the tag; it unpacks to one `MailAll\` folder with no `Tests\`, and its .toc shows the version
- [ ] Uploaded (see "Publishing")

## Manual checklist (in game)

With Faves:
- [ ] Mailbox shows **Mail All (n)** and the gear; the count matches your Mail items
- [ ] No destination: Mail All opens the settings window with the "Pick who should get..." message
- [ ] Dropdown lists your alts on this realm and faction by full name, class colored, with level
- [ ] Faves mode sends only Mail items, 12 per letter, to the full name; soulbound and Locked items stay
- [ ] Everything mode sends all unbound items except Confirm/Locked/Always on me and VendorFlip holds
- [ ] Typing a name that isn't yours asks for confirmation and shows the orange warning
- [ ] Autopilot sends about a second after the mailbox opens; quiet on the destination character
- [ ] A wrong name: the letter fails, items come back, the error says to check the name

Without Faves (disable it, restart):
- [ ] Loads with no errors; Faves mode is greyed out; sending warns that nothing is protected

Without Mechanic (disable it):
- [ ] Loads and works the same; no Mechanic errors

## Publishing

CurseForge (manual upload, as for Waterboy Reimagined):
1. Create the project (first release only): category Mail / Inventory, game version WoW Forever (16001), license MIT, Faves as an **optional dependency**. Add `## X-Curse-Project-ID: <id>` to the .toc afterwards (in the next release commit).
2. Upload `dist\MailAll-<version>.zip`, release type Release, with the version's `CHANGELOG.md` entry as the notes.
3. Check the file page: version, game version and dependency are right.

Other sites (WoWInterface, GitHub Releases, Wago) get their steps when you pick them.

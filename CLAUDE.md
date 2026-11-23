# Standing Orders: Mail

WoW **Forever** addon (interface 16001, modern `C_Container` APIs). The addon lives in `StandingOrders_Mail/`; `README.md` documents its features. It mails items to a bank character: either the ones marked **Mail** in Standing Orders: Custodian (folder `StandingOrders_Custodian`, global `StandingOrdersCustodian`, checked out at `C:\Users\Matt\code\Faves`; an optional dependency), or everything that isn't soulbound. It must keep working without Custodian: check `CUS` before using it. Sibling of SellAll (`C:\Users\Matt\code\SellAll`), whose style and structure it follows.

## Workflow after every edit (always, without being asked)

Pipeline: `.devroutine/pipeline.json`, run with the dev-routine skill (`pipeline.js loop` does steps 1 and 2: check, test, install, verify). wow-mod-dev and dev-routine cover the rest: small stacked PRs (about 100 lines), `CHANGELOG.md` lines under `[Unreleased]`, a candidate version per merged unit of work.

1. **Check:** `node tools/run.js` must end with **GREEN** (Lua balance, the offline specs in `StandingOrders_Mail/Tests`, and smoke scenarios with stubbed WoW API; `cd tools && npm install` once). Add specs for new `Core/` logic and smoke checks for new UI or events (`tools/smoke.lua`, `tools/wowstub.lua`). Only register events listed in `KNOWN_EVENTS`, after checking they exist on Forever.
2. **Install:** `powershell -ExecutionPolicy Bypass -File ./install.ps1` installs into `C:\Program Files (x86)\World of Warcraft\_forever_\Interface\AddOns\StandingOrders_Mail` (without `Tests\`). Then verify with `node tools/verify-install.js` (ignores line endings, the .toc's Version line that the install fills in, and `Tests\`).
3. **Commit** on a feature/fix branch (not `main`), push, and open a PR or add to the open one. Update the PR title and description when its scope grows.
4. **Don't merge** until the user has tested in game and says it's good. Then merge (fast-forward locally, see the global instructions), switch to `main`, pull, and confirm the installed copy matches.
5. **End every reply that changed the addon with "How to test"**: `/reload`, then concrete in-game steps and what should happen. Mention `/som status` and `/som debug` where they help.

## Layout (fits Mechanic's pipeline)

- `StandingOrders_Mail/Core/*.lua`: pure logic, no WoW API (names, item selection). Tested offline by `StandingOrders_Mail/Tests/Core/*_spec.lua`, busted style, which both `node tools/run.js specs` and Mechanic's `mech call sandbox.test '{"addon": "StandingOrders_Mail"}'` run.
- `StandingOrders_Mail/StandingOrders_Mail.lua`: the WoW side (events, sending, settings window, slash commands). `ns.Snapshot()` exposes state for tests.
- `StandingOrders_Mail/SelfTest.lua`: in-game self-tests, run at login into the test journal (`ns.Journal`, `StandingOrdersMailDB.journal`: version, step id, ok, counts only, never names) and from Mechanic's Tests tab. New features journal the checklist step they prove; add the step to `tools/release-check.js` and `docs/RELEASE.md`.
- `StandingOrders_Mail/Mechanic.lua`: optional MechanicLib integration (debug buffer, the self-tests). Mechanic is never a dependency: everything is guarded by `LibStub and LibStub("MechanicLib-1.0", true)`.
- Debug output goes through `Debug()` → `ns.Log` (Mechanic's console) and to chat with `/som debug`.

## Release

Follow `docs/RELEASE.md` (the pipeline, the green run, the task list and publishing steps). The checklist is ticked on the **Mail Release Checklist** page (https://claude.ai/artifact/G4Dn21v1NmNKQauTzvG5gn): `node tools/checklist-page.js <out.html> --state <state.json>` rebuilds it from `docs/RELEASE.md`, keeping the page's ticks (read the live page first and pass its `<script id="state">` JSON); republish it to the same URL whenever the checklist changes. The gate reads that state with `tools/release-check.js --state` and `~/.claude/addon-release-lessons.md`. The gate is `tools/release-check.js` (run by `wow-env.js watch` after each in-game pass); `tools/verify-zip.ps1` checks the zip. `release.ps1` builds `dist/StandingOrders_Mail-<version>.zip` from the release tag (`vX.Y.Z` on HEAD; the .toc says `@project-version@`). Versions follow the dev-routine skill: each merged change becomes its own candidate version (`candidate/vX.Y.Z`, kept local), and a release pushes one `vX.Y.Z` tag. wow-mod-dev covers the TOC token and deploying. `CHANGELOG.md` uses Mechanic's `## [version] - date` / `### Added` format.

## Notes

- `db.mode`: "marked" sends `StandingOrdersCustodian.GetLevel(id) == StandingOrdersCustodian.LEVELS.MAIL`; "all" sends everything unbound except VendorFlip's held items. Neither ever sends anything Custodian would guard (Confirm/Locked/Always on me).
- Marked Disenchant (`CUS.LEVELS.DISENCHANT`, Custodian 1.2.0): mailed like Mail through the "disenchant" route (suggested to the best enchanter at any rank); a character with Enchanting keeps it (`Select.KeepToDisenchant`).
- Routes (`Core/Route.lua`, `db.routes` and `db.model` per "realm|faction"): category or item -> one of your characters. "hub" (the default): every character sends routed items to the bank, which forwards them; "direct": straight to their character, and the bank never sends. A routed item goes even if it isn't marked Mail, never if `Select.Mailable` says no. Professions: `chars[..].profs[prof]` is the rank and `needs[prof]` the orange/yellow materials saved at the profession window; below `Route.MASTER` (300) a character is levelling and gets those (item route > need > category route). A shared need goes to a primary profession over a secondary one (`Route.SECONDARY`), then to the higher `Route.Activity` (level/60 + rank/300, over 1 + idle weeks; idle = `/played` beyond `Route.Expected(level)`). `/played` is asked once a session with the chat frames' `TIME_PLAYED_MSG` held back. A "main" role is in BACKLOG.md.
- Other mail addons: never issue a mail command while `C_Mail.IsCommandPending()` (`MailBusy`); a letter starts from an empty Send Mail page and `OnlyOurs` checks its attachments before `SendMail`; the autopilot (`StartAutopilot`) waits up to 30 s; the buttons live in `StandingOrdersMailBar`, docked under `MailFrame` while it's shown and opaque, else floating (TSM hides it, ForeverMail and Kerzo set alpha 0); `BAG_UPDATE_DELAYED` with new sendable items re-runs the autopilot (`arrivedBase`).
- Alts are only known once each has logged in with Standing Orders: Mail enabled (`StandingOrdersMailDB.chars[realm][name]`). On Forever `realm` is the ruleset ("PvP", "RP-PvE"..., from `C_GameRules`), since its realm name is empty or a per-character server name; `Names.Regroup` moves older realm-name keys at login.
- Custodian turns items taken from a player's mail back to Normal on the receiving character, so the bank character doesn't mail them on again.
- A brand-new addon folder needs a full game restart, not `/reload`.

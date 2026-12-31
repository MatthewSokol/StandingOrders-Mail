# Releasing Standing Orders: Mail

The pipeline (the same for every addon):

1. You say you're ready to release.
2. Claude applies the lessons from earlier releases (`~/.claude/addon-release-lessons.md`).
3. Claude gives you the task list: the release checklist below, on its checklist page.
4. Claude evaluates Mechanic's output, in the checklist and at the end.
5. Repeat until it's a **green run**: every automated check passes and every in-game row is ticked.
6. Claude writes the steps to publish on CurseForge (and any other site you choose).

**Beta, then promote:** every candidate ships as a CurseForge **Beta**, pushed by Claude once its [beta] rows pass (your standing OK, unless the check shows a blocking bug in core functionality, the upgrade or the new functionality). Pushing the `vX.Y.Z` tag (lightweight, on `main`, by name only) runs `.github/workflows/release.yml`: it tests, builds the zip with `release.ps1`, checks it, uploads it with that version's `CHANGELOG.md` entry (`tools/cf-upload.js`; release type `CF_RELEASE_TYPE`, default beta; game version `CF_GAME_VERSION`, default 1.60.1, WoW Forever), and makes a GitHub prerelease for the tag with the zip and a `CurseForge file: <id>` line, since CurseForge's API can't list a project's files. A Beta reaches only players who opt in to Beta files. **Promoting** a Beta to Release needs your go-ahead and keeps the same file and version: `gh workflow run promote.yml -f version=x.y.z -f dry_run=false` finds the id in the GitHub release, switches the CurseForge file to Release (`tools/cf-promote.js`) and marks the GitHub release as a full release; its default dry run only finds the id and checks the token. The `CF_API_KEY` secret is yours to add; CurseForge's own GitHub packaging must stay disconnected, so there's only one uploader.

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
| Test journal and gate | `<env> watch -- node tools/release-check.js --state <page state>` after a pass | GREEN: every step proven (or overridden) for the installed build, no Standing Orders: Mail errors, no open problems |
| Release checklist | below | every row ticked |

`node tools/run.js` runs the first three and prints **GREEN** or **RED**. It's the stand-in for the `mech`
tools, which need Python 3.10+ (see Mechanic's README to install them).

## Release checklist (step 3)

**Waiting since the last release (none yet): 25 changes, 103 rows.**

To tick rows off, use the **Mail Release Checklist** page (https://claude.ai/artifact/G4Dn21v1NmNKQauTzvG5gn, private to you): ticks, Problem and Override buttons, saved into the page. `node tools/checklist-page.js <out.html> --state <state.json>` builds it from this checklist, keeping the page's ticks; Claude republishes it whenever the checklist changes.

This is a standing checklist: it fills as work happens, so you can cut a release when it gets too long. When a unit of
work starts, Claude adds its group under 2.2 (`2.2.n <title> (#PR)`) with its rows, keeps them current as the PRs
change, removes the group if the work is dropped, writes the candidate version into its header once it merges, and
updates the count above (How to test mentions the new count). Smoke (2.1), the gate and deploy are standing rows. After
a release ships, the released groups are removed and the standing rows unticked.

Put the build under test at the top (`git describe --tags --always` and the commit). `<env>` is
`node ~/.claude/skills/wow-mod-dev/scripts/wow-env.js --client _forever_`; every `<env>` command needs the game
fully closed.

**Tiers** (wow-mod-dev 1.29.0, dev-routine "Betas"). **Levels** [P0]-[P5]: P1 only for the litmus of a candidate actually waiting: every test row in 2.1 and 2.2 says which bar it belongs to. **[beta]**: the litmus for a CurseForge Beta (it loads with no Lua errors, the new feature works once, and its first screenshot exists). **[release]**: the minimum for promoting that Beta to Release (clean install, upgrade from the last release, the new features' main rows), with no open problem and a few days in Beta without a new bug. **[backlog]**: everything else; it never blocks, and a failure becomes a fix and the next Beta. Feature ideas aren't test rows: they live in [BACKLOG.md](../BACKLOG.md), the feature backlog.

**Ids:** every row starts with an outline id (`2.4`), so you can say "2.4 is in trouble". With more than one client pass,
each pass gets a letter in front (`A.2.4`). Ids only need to hold for the pass under way. Each section folds open and
closed: its summary shows the id, title and done count (`7 / 12`, plus open problems); finished sections start closed,
and a section with an open problem or the row Claude is waiting on stays open.

**Who does each row** (dev-routine's convention; on a checklist page they're badges):
- **auto executed · \<trigger\>**: Claude runs the row unasked as soon as the trigger is met, and ticks it when it succeeds.
- **auto validated · \<proof\>**: a check proves it: the command's own output (a saved snapshot, `wow-env status`, a
  verified restore) or the **test journal**, the steps the addon saves in game (`acc-…`, `smoke-…`, in brackets on the
  row) that `tools/release-check.js` reads after the game exits. Your checkbox is disabled and Claude ticks it when the
  proof passes. If the proof fails or can't run, you can **Override** it with a note: the row shows "overridden: known
  issue" and the note goes into the release notes' known issues. Only you override.
- **Both** tags: rows Claude runs that prove themselves, like the gate.
- **Untagged**: yours to do and tick, because they need eyes in game.

<details open>
<summary><b>1 Automated</b> · 0 / 3</summary>

- [ ] 1.1 [P2] `node tools/run.js` is GREEN (Lua balance, specs, smoke scenarios), and `install.ps1` installed it (`node tools/verify-install.js`) `auto executed · after each change` `auto validated · run.js and verify-install.js`
- [ ] 1.2 [P2] Privacy and terms: no real character, realm, guild or account names in files, history or screenshots, and nothing crosses the game's terms or the botting line (every send starts at a mailbox you opened) `auto executed · after each change`
- [ ] 1.3 [P2] `## Interface:` matches the current Forever build: in game, `/dump (select(4, GetBuildInfo()))` says 16001

</details>

<details open>
<summary><b>2 Smoke, then acceptance</b> · 0 / 2 sections</summary>

<details open>
<summary><b>2.1 Smoke</b> (standing) · 0 / 8</summary>

- [ ] 2.1.1 [release] [P2] `<env> snapshot pre-<version>` `auto executed · game closed` `auto validated · snapshot saved`
- [ ] 2.1.2 [release] [P2] A new player's setup: `<env> profile clean --addon StandingOrders_Mail --addon !BugGrabber` (no saved data, and BugSack starts with no errors; restore brings the old ones back), then `<env> profile only StandingOrders_Mail !BugGrabber BugSack` (every other addon off) `auto executed · game closed` `auto validated · wow-env status`
- [ ] 2.1.3 [release] [P2] Start the game. At character select, open AddOns: only Standing Orders: Mail (with its medallion icon, not "Out of date"), !BugGrabber and BugSack are ticked
- [ ] 2.1.4 [beta] [P2] Log in: no Lua errors, and the self-test passes (`smoke-selftest`) `auto validated · test journal`
- [ ] 2.1.5 [release] [P2] Open a mailbox: the Mail buttons and the gear sit under the mail window; the settings window names your ruleset and faction, like "Send to (PvP, Horde):" (PvE, PvP, RP-PvE, RP-PvP or Hardcore; Forever has no realms), Mail marked is greyed out and can't be turned on (no Custodian), and the warning that nothing is protected shows under "Everything that isn't soulbound" and in Mail all's tooltip; close the mailbox or walk away: the Mail buttons and the gear go away with it
- [ ] 2.1.6 [release] [P2] Exit the game fully and tell Claude the clean install is done (closing the game restores nothing, so restart as often as you like)
- [ ] 2.1.7 [release] [P2] `<env> restore` puts your saved settings and every addon's on/off state back `auto executed · after you say the clean install is done` `auto validated · restore verified`
- [ ] 2.1.8 [release] [P2] Upgrade: start the game and log in with your own data and addons: your destination, mode and routes are back, and no Standing Orders: Mail errors `auto validated · test journal and BugGrabber`
- [ ] 2.1.9 [release] [P2] Chat logging: a fresh install starts at Off; your saved Basic or Verbose stays after updates (`/som log` names it); at Basic each letter adds a grey "Letter N sent" line, at Off only the "Mailed N stacks" summary shows; warnings and command replies show at every level (`sm-chatlog`) `auto validated · test journal`
- [ ] 2.1.10 [release] [P2] Help: `/som help` and `/som ?` list the commands (bare `/som` sends, and is listed first); `/som bogus` prints one line pointing to `/som help`, not the whole list (`sm-help`) `auto validated · test journal`

</details>

<details open>
<summary><b>2.2 Acceptance: changes since the last release</b> · 0 / 55</summary>

One group per unit of work, added when the work starts; the candidate version goes in its header once it merges. Start
with `/som debug` on, and keep BugSack (or Mechanic's `/mech errors`) open.

<details open>
<summary><b>2.2.1 Mail to a bank character: modes, destination, autopilot</b> (#1) · open · 0 / 8</summary>

- [ ] 2.2.1.1 [backlog] [P3] At a mailbox, **Mail marked (n)**, **Mail all (n)** and the gear sit under the mail window, and Mail marked's count matches your Mail items
- [ ] 2.2.1.2 [backlog] [P3] With no destination yet, Mail all opens the settings window instead of sending (`acc-no-destination`) `auto validated · test journal`
- [ ] 2.2.1.3 [backlog] [P3] The dropdown lists your alts on this realm and faction by full name, class colored, with their level
- [ ] 2.2.1.4 [backlog] [P3] Mail marked sends only items marked Mail, 12 per letter; soulbound and Locked items stay (`acc-send-marked`) `auto validated · test journal`
- [ ] 2.2.1.5 [backlog] [P3] Mail all (`/som all`): Junk, Locked and Always on me items and VendorFlip's held items stay (`acc-send-all`) `auto validated · test journal`
- [ ] 2.2.1.6 [backlog] [P3] A typed name that isn't yours asks first, then shows the orange warning (`acc-not-mine-confirmed`) `auto validated · test journal`
- [ ] 2.2.1.7 [backlog] [P3] With the autopilot on (Mail marked or Mail all), it sends about a second after the mailbox opens (`acc-autopilot`) `auto validated · test journal`
- [ ] 2.2.1.8 [backlog] [P3] A wrong name: the letter fails, the items come back, and the error says to check the name (`acc-letter-failed`) `auto validated · test journal`

</details>

<details open>
<summary><b>2.2.2 Self-test and test journal</b> (#5) · open · 0 / 2</summary>

- [ ] 2.2.2.1 [backlog] [P3] `/mech tests` (with Mechanic) or the login self-test: loaded, names and mailapi pass; custodian and destination pass or warn as expected (`smoke-selftest`) `auto validated · test journal`
- [ ] 2.2.2.2 [backlog] [P3] The test journal in `StandingOrdersMailDB` holds versions, step ids and counts only: no character, realm or guild names `auto executed · when the game exits`

</details>

<details open>
<summary><b>2.2.3 Version from the tag, pipeline, release gate</b> (#2, #4, #6) · open · 0 / 1</summary>

- [ ] 2.2.3.1 [backlog] [P3] The installed `.toc`'s Version is the build's `git describe`, not `@project-version@` `auto executed · after install` `auto validated · verify-install.js`

</details>

<details open>
<summary><b>2.2.4 CurseForge listing name and summary</b> (#7) · open · 0 / 1</summary>

- [ ] 2.2.4.1 [backlog] [P3] The AddOn List tooltip is the one-sentence summary ("Send to alts: mails the items you pick…")

</details>

<details open>
<summary><b>2.2.5 Renamed to Standing Orders: Mail</b> (#9) · open · 0 / 4</summary>

- [ ] 2.2.5.1 [backlog] [P3] After a full restart, the AddOn List shows **Standing Orders: Mail** once, and no MailAll (Claude moved the old folder to a backup)
- [ ] 2.2.5.2 [backlog] [P3] `/som help` lists the commands, chat lines start with "Standing Orders: Mail", and `/mailall` is gone (the game answers with its unknown-command line)
- [ ] 2.2.5.3 [backlog] [P3] The settings window, mailbox tooltips and Esc > Options > AddOns say Standing Orders, never MailAll or Faves
- [ ] 2.2.5.4 [backlog] [P3] Your destination, mode and autopilot are the same as before the update: Claude moved the saved data over from MailAll's file

</details>

<details open>
<summary><b>2.2.6 The medallion icon</b> (#10, #11) · open · 0 / 2</summary>

- [ ] 2.2.6.1 [backlog] [P3] The AddOn List shows the medallion icon next to Standing Orders: Mail
- [ ] 2.2.6.2 [backlog] [P3] The icon sits left of the settings window title, beside the title at Esc > Options > AddOns > Standing Orders: Mail, and at the start of the Mail buttons' and gear tooltips; no green squares

</details>

<details open>
<summary><b>2.2.7 Routes: send items to their point of use</b> (#12) · open · 0 / 7</summary>

- [ ] 2.2.7.1 [backlog] [P3] **Routes...** in the settings window and `/som routes` open the routes window; it names this realm, faction and bank
- [ ] 2.2.7.2 [backlog] [P3] **Use suggestions** routes Locked items to your rogue, and a profession category to a character at 300 in it (after each has logged in once)
- [ ] 2.2.7.3 [backlog] [P3] Pick up an item, click the slot, pick a character: the item shows in the list and wins over its category; **x** removes it
- [ ] 2.2.7.4 [backlog] [P3] Through the bank, on an alt: routed items go to the bank with the rest
- [ ] 2.2.7.5 [backlog] [P3] Through the bank, on the bank: Mail all (or the autopilot) forwards routed items to their characters and keeps the rest (`acc-route-forward`) `auto validated · test journal`
- [ ] 2.2.7.6 [backlog] [P3] Direct, on an alt: routed items go straight to their characters, one letter each, and the rest to the bank (`acc-route-direct`) `auto validated · test journal`
- [ ] 2.2.7.7 [backlog] [P3] Direct, on the bank: Mail all says the bank never sends, and the autopilot stays quiet

</details>

<details open>
<summary><b>2.2.9 Custodian, Quartermaster's new name</b> (#14) · open · 0 / 3</summary>

- [ ] 2.2.9.1 [backlog] [P3] With Standing Orders: Custodian loaded, Mail marked works and sends the items marked Mail in Custodian
- [ ] 2.2.9.2 [backlog] [P3] `/som help` ends with "...or /soc mail <item>", and nothing in Mail says Quartermaster
- [ ] 2.2.9.3 [backlog] [P3] With Custodian turned off, the warnings say "Standing Orders: Custodian isn't installed" with its CurseForge address

</details>

<details open>
<summary><b>2.2.11 Checklist page</b> (#8, #16) · open · 0 / 1</summary>

- [ ] 2.2.11.1 [backlog] [P4] On this page, rows tick, Problem and Override keep their notes, and your ticks are still there after reloading the page

</details>

<details open>
<summary><b>2.2.12 Works alongside other mail addons</b> (#17) · open · 0 / 11</summary>

- [ ] 2.2.12.1 [backlog] [P4] `<env> snapshot pre-mail-addons`, before you install anything `auto executed · game closed` `auto validated · snapshot saved`
- [ ] 2.2.12.2 [backlog] [P4] In WowUp, install TradeSkillMaster, Bulk Mail, Bulk Mail Inbox, Blackthornes Butler Forever (and Blackthornes Tradeskills Forever if it asks for it), Posty Forever, ForeverMail and Kerzo Postal Suite, then tell Claude (their folders: TradeSkillMaster, BulkMail2, BulkMail2Inbox, Blackthornes_Butler, Posty_Forever, ForeverMail, KerzoPostalEnhacer; each bundles its own libraries)
- [ ] 2.2.12.3 [backlog] [P4] TradeSkillMaster: `<env> profile only StandingOrders_Mail StandingOrders_Custodian TradeSkillMaster !BugGrabber BugSack`; full restart; open a mailbox: the Mail buttons and the gear sit on top of TSM's mail window at its right edge, move with it when you drag that window, and work (and move back under the default window if you switch TSM to it); TSM's Mailing tab still empties the mailbox and sends its operations; the two never send the same items twice; no errors from either `auto executed · game closed`
- [ ] 2.2.12.4 [backlog] [P4] Bulk Mail and Bulk Mail Inbox: `<env> profile only StandingOrders_Mail StandingOrders_Custodian BulkMail2 BulkMail2Inbox !BugGrabber BugSack`; full restart; give one item a Bulk Mail AutoSend rule and a Mail route: whichever sends first, the other skips it without errors; Bulk Mail Inbox still opens mail and its window doesn't cover Mail all `auto executed · game closed`
- [ ] 2.2.12.5 [backlog] [P4] Blackthornes Butler Forever (it fills mail through Blackthornes Tradeskills Forever: install that too): `<env> profile only StandingOrders_Mail StandingOrders_Custodian Blackthornes_Butler Blackthornes_TS !BugGrabber BugSack`; full restart; let Butler fill the Send Mail page: Mail all says the page already has items, Mail's autopilot waits, and both send normally once the page is clear; Butler doesn't fill a new letter after Mail's; no errors `auto executed · game closed`
- [ ] 2.2.12.6 [backlog] [P4] Posty Forever (Postal for Forever): `<env> profile only StandingOrders_Mail StandingOrders_Custodian Posty_Forever !BugGrabber BugSack`; full restart; Posty's Open All and select buttons don't overlap the Mail buttons and the gear; Mail all sends; Posty's contacts don't change Mail's destination; Alt+Click on a bag item with the Send Mail page open: Posty attaches it and Custodian also changes its level (Custodian's to fix; reported); no errors `auto executed · game closed`
- [ ] 2.2.12.7 [backlog] [P4] ForeverMail (replaces the mail window): `<env> profile only StandingOrders_Mail StandingOrders_Custodian ForeverMail !BugGrabber BugSack`; full restart; open a mailbox: the Mail buttons and the gear show on their own bar, not invisible under ForeverMail's window, and Mail all sends, and ForeverMail's own rules still work; no errors `auto executed · game closed`
- [ ] 2.2.12.8 [backlog] [P4] Kerzo Postal Suite (replaces the mail window): `<env> profile only StandingOrders_Mail StandingOrders_Custodian KerzoPostalEnhacer !BugGrabber BugSack`; full restart; the same as 2.2.12.7, with Kerzo's mail rules `auto executed · game closed`
- [ ] 2.2.12.9 [backlog] [P4] `<env> restore` puts your addons back as they were `auto executed · after the last pass` `auto validated · restore verified`
- [ ] 2.2.12.10 [backlog] [P4] Keep or remove: uninstall in WowUp the test addons you don't want. The ones you keep stay off for normal play: Claude turned all eight (with Blackthornes Tradeskills) off for every character, so each pass above turns on only its own, and a restore never turns them all back on `auto executed · after you say which to keep`
- [ ] 2.2.12.11 [backlog] [P4] Your usual addons that touch the mailbox (ArkInventory's mail actions, Auctioneer's BeanCounter, Altoholic and DataStore, Syndicator, CraftProfit, ForeverPlus, LootOptimizer Forever, ElvUI, Titan Mail): open a mailbox and send with Mail all: no errors, ArkInventory's mail actions don't send the same items, and Altoholic shows the mail on the receiving alt

</details>

<details open>
<summary><b>2.2.13 Takes turns with other mail addons</b> (#18) · open · 0 / 4</summary>

- [ ] 2.2.13.1 [backlog] [P3] With ForeverMail or Kerzo Postal Suite, the Mail buttons and the gear sit on a small bar of their own; drag it by the icon and it's there again next visit; with only the default mail window they sit under it as before
- [ ] 2.2.13.2 [backlog] [P3] With TradeSkillMaster's mail window, the bar sits on top of it; switch TSM to the default WoW mail window and they move back under it within a second
- [ ] 2.2.13.3 [backlog] [P3] Click Mail all while another addon is opening mail (Posty's Open All): it says the mailbox is busy, and works a moment later; a letter never carries another addon's items
- [ ] 2.2.13.4 [backlog] [P3] Autopilot on, on the bank (through the bank): open all mail with Posty or TSM: the routed items that arrive go on to their characters once the inbox is quiet, and the rest stays

</details>

<details open>
<summary><b>2.2.14 Works with these mail addons, in the settings window</b> (#19) · open · 0 / 2</summary>

- [ ] 2.2.14.1 [backlog] [P3] `/som config`: under "Works with these mail addons", in two columns, each of the seven shows: green with its own icon and a check when it's on, white with its icon when installed but off, gray with a gray dot when not installed; the line under the heading explains the colors
- [ ] 2.2.14.2 [backlog] [P3] Turn one of them off and `/reload`: it turns white, without the check

</details>

<details open>
<summary><b>2.2.15 Clean-install fixes, and Forever rulesets instead of realms</b> (#20, #21) · open · 0 / 4</summary>

- [ ] 2.2.15.1 [backlog] [P3] With TradeSkillMaster's mail window, the Mail buttons and the gear sit on top of it at its right edge and move with it (also in 2.2.12.3)
- [ ] 2.2.15.2 [backlog] [P3] Walk away from a mailbox, and close one with Escape: the Mail buttons and the gear go away each time
- [ ] 2.2.15.3 [backlog] [P3] Upgrade, with your own data (2.1.8): `/som status` lists your characters under their ruleset (PvP, PvE, RP-PvE, RP-PvP or Hardcore), not under an empty or server name, and your destination, routes and routing model are the same as before
- [ ] 2.2.15.4 [backlog] [P3] Log into each alt once: the dropdown lists every alt of your faction on that ruleset, and none from another ruleset

</details>

<details open>
<summary><b>2.2.16 Routes window: dropdowns, consumables, item links</b> (#22) · open · 0 / 4</summary>

- [ ] 2.2.16.1 [backlog] [P3] `/som routes`: each category's character is a dropdown with an arrow; clicking it lists your characters on this ruleset and faction, and No route (to the bank)
- [ ] 2.2.16.2 [backlog] [P3] The first category is called **Locked items**, and the list ends with **Consumables, level 60** and **Consumables, levelling**
- [ ] 2.2.16.3 [backlog] [P3] Route each consumables category to a different alt, then Mail all: a level 60 consumable (a flask, a Major potion, Elixir of the Mongoose) goes to the first, a lower one (a Lesser Healing Potion, a Linen Bandage) to the second
- [ ] 2.2.16.4 [backlog] [P3] Items: each routed item shows its icon and its link (never "item 2455"), and hovering the row shows the item's tooltip

- [ ] 2.3 [P2] No step is still flagged as a problem

<details open>
<summary><b>2.2.17 Radio buttons, When to send, minimum stack</b> (#23) · open · 0 / 6</summary>

- [ ] 2.2.17.1 [backlog] [P5] Superseded by 2.2.19: the "What to send" radio buttons became two mailbox buttons, each turned on or off; tick this when 2.2.19.1 passes
- [ ] 2.2.17.2 [backlog] [P5] Superseded by 2.2.19: the autopilot has its own heading (a dropdown since 2.2.38); tick this when 2.2.19.3 passes
- [ ] 2.2.17.3 [backlog] [P3] `/som routes`: Through the bank and Direct are radio buttons too
- [ ] 2.2.17.4 [release] [P2] The minimum stack slider starts at 50% ("Only mail an item once I hold 50% of a stack"); drag it to Any and to Full: the line above it follows, and the Mail all count changes with it
- [ ] 2.2.17.5 [backlog] [P3] With 5 of a 20 stack (for example Linen Cloth) and the slider at 50%, Mail all leaves it in your bags; with 12 it goes; `/som minstack 0` sends the 5 too
- [ ] 2.2.17.6 [backlog] [P3] With Custodian's wrap-around on (its build from Custodian PR #43), set the autopilot to Mail marked or Mail all (or `/som auto all`): Custodian's warning about Alt+Click taking an item to Mail shows in chat right away; with an older Custodian, nothing extra and no error
- [ ] 2.4 [P2] Gate: `<env> watch -- node tools/release-check.js --state <this page's state>` is GREEN `auto executed · when the game exits` `auto validated · release-check.js`


<details open>
<summary><b>2.2.18 Custodian 1.2.0 marks: per copy, and Disenchant as no mark</b> (#24) · open · 0 / 4</summary>

- [ ] 2.2.18.1 [backlog] [P3] With Custodian's Disenchant level (its 1.2.0 build) and Mail marked: mark a BoE item Disenchant; Mail marked doesn't count it and leaves it in your bags
- [ ] 2.2.18.2 [backlog] [P3] With Mail all: the same Disenchant item is counted and sent like any unbound item
- [ ] 2.2.18.3 [backlog] [P3] With Custodian's per-copy marks (its PR #53 build): mark only the copies with one enchant Mail (the item stays Normal); Mail marked sends that copy and leaves a copy without the enchant
- [ ] 2.2.18.4 [backlog] [P3] With Mail all: an item marked Junk stays in your bags (Mail all's count doesn't include it), and the note under the buttons says Junk is skipped; routing its category to an alt doesn't send it either

</details>

<details open>
<summary><b>2.2.19 Two mailbox buttons, and the autopilot off, marked or all</b> (#25) · open · 0 / 6</summary>

- [ ] 2.2.19.1 [beta] [P3] At a mailbox: **Mail marked (n)** and **Mail all (n)** sit left of the gear (stacked under the standard mail window since 2.2.23), each with its own count; Mail marked sends only your Mail items, Mail all everything unbound except Junk and protected items
- [ ] 2.2.19.2 [backlog] [P3] `/som config` → Mailbox buttons: untick Mail all and it disappears from the mailbox; tick it and it's back; the same for Mail marked (`/som button marked off` too)
- [ ] 2.2.19.3 [backlog] [P3] Autopilot is a choice of Off, Mail marked and Mail all (a dropdown since 2.2.38) under "Autopilot, when I open a mailbox"; with Mail marked it sends only Mail items a second after the mailbox opens, with Mail all everything unbound except Junk and protected items
- [ ] 2.2.19.4 [backlog] [P3] Turn both buttons off with the autopilot off: the settings window and chat say Mail does nothing
- [ ] 2.2.19.5 [backlog] [P3] Upgrade (2.1.8): with the autopilot on before, it's now set to the old mode (Mail marked or Mail all), and both buttons are on
- [ ] 2.2.19.6 [backlog] [P3] Without Custodian: Mail marked (the button and the autopilot choice) is greyed out and can't be picked, and only Mail all shows at the mailbox
</details>

<details open>
<summary><b>2.2.20 The characters window, and three ways to forget a character</b> (#26) · open · 0 / 4</summary>

- [ ] 2.2.20.1 [backlog] [P3] `/som config` → **Characters...** (beside the destination): a window lists this realm's characters, this one first, with level and faction, and the destination marked; `/som alts` lists them in chat and opens the same window
- [ ] 2.2.20.2 [backlog] [P3] In the characters window, click a character's **x**: it's gone from the list and from the destination dropdown, and chat says it comes back if it logs in again; this character has no x
- [ ] 2.2.20.3 [backlog] [P3] Destination dropdown → **Forget a character** → pick one: it's forgotten the same way
- [ ] 2.2.20.4 [backlog] [P3] `/som forget <name>` forgets one too; `/som forget` with this character's name refuses
</details>

<details open>
<summary><b>2.2.21 Key bindings for Mail marked and Mail all</b> (#27) · open · 0 / 3</summary>

- [ ] 2.2.21.1 [backlog] [P3] Esc → Options → Key Bindings → AddOns: **Standing Orders: Mail** lists **Mail marked** and **Mail all**; bind each to a key, with no error
- [ ] 2.2.21.2 [backlog] [P3] At a mailbox, press the Mail marked key: it sends like the Mail marked button; press the Mail all key: it sends like Mail all, even with the Mail all button turned off
- [ ] 2.2.21.3 [backlog] [P3] Away from a mailbox, press either key: chat says "Open a mailbox first." and nothing else happens
</details>

<details open>
<summary><b>2.2.22 Chat logging: off, basic or verbose</b> (#28) · open · 0 / 2</summary>

- [ ] 2.2.22.1 [backlog] [P3] `/som config` → **Chat logging**: a dropdown of Off, Basic and Verbose (Verbose only on a build from the repo, or once chosen); picking one says so in chat and `/som status` shows it; on this first load your install, which had no saved level, keeps Basic
- [ ] 2.2.22.2 [backlog] [P3] `/som log off|basic|verbose` sets it, `/som log loud` is refused; `/som debug` turns Verbose on, and again goes back to the level you had (Basic stays Basic)
</details>

<details open>
<summary><b>2.2.23 The mailbox buttons stack under the standard mail window</b> (#29) · open · 0 / 2</summary>

- [ ] 2.2.23.1 [backlog] [P3] Standard mail window: **Mail marked** sits above **Mail all**, with the gear beside Mail marked, all right-aligned under the window; the Inbox and Send Mail tabs are uncovered and clickable; turn one button off and the other moves up
- [ ] 2.2.23.2 [backlog] [P3] With TradeSkillMaster (on top of its window) or ForeverMail/Kerzo (the floating bar), the buttons stay side by side as before
</details>

<details open>
<summary><b>2.2.24 Send PO: Standing Orders: Professional's crafting materials</b> (#34, #35, #36, #37) · open · 0 / 10</summary>

Needs Standing Orders: Professional's mail hand-off build (its PR #17) and a crafting list on one of your characters (an alt that needs materials this character holds).

- [ ] 2.2.24.1 [backlog] [P2] Log in and open a mailbox: Professional's own "Mail n to ..." and "Fill letter" buttons are gone; right of the mail window a **Send PO** panel shows **Send PO (n)** and **Send to...**; hover Send PO: it lists each crafter and what they'd get, and says Custodian's marks go first
- [ ] 2.2.24.2 [backlog] [P2] Click **Send PO**: your crafter gets one letter per 12 stacks with exactly the missing counts (a stack split when it holds more); the subject starts `PO:` and ends `[SOP:...]`, the body lists the materials; chat says what went to whom; Professional counts it as on the way (`acc-po-send`)
- [ ] 2.2.24.3 [backlog] [P2] Items marked Mail in Custodian stay in your bags with Send PO (marks first) and go to the bank with Mail marked; `/som po order 2` then Send PO sends them to your crafter instead, and Mail marked leaves them
- [ ] 2.2.24.4 [backlog] [P2] On a crafter whose own list needs Linen: Mail marked, Mail all and Send PO leave that much Linen in its bags
- [ ] 2.2.24.5 [backlog] [P2] With a guild member's or friend's shared list (Professional's "use shared lists" on): **Send to...** → their crafter fills a letter you check and send, and Professional counts it when you click Send (`acc-po-fill`); **Send PO** to everyone sends theirs without stopping
- [ ] 2.2.24.6 [backlog] [P2] `/som integrations` (or **Standing Orders...** in the settings): Custodian and Professional ticked; untick Custodian: Mail marked is gone and `/som marked` says the marks are off; untick Professional: the Send PO panel is gone (Professional's buttons come back after `/reload`); tick both again
- [ ] 2.2.24.7 [backlog] [P2] Tick **Autopilot: Send PO to my own characters**, reopen the mailbox: your crafter's letter goes by itself, before or after Mail marked's autopilot as the marks' place says, and never one to another player (`acc-po-auto`)
- [ ] 2.2.24.8 [backlog] [P2] **Show advanced options**: the marks' dropdown offers each tier; review, crafter rows and the six tiers show; untick **Others in your guild**: Send PO to everyone skips them, **Send to...** them still sends
- [ ] 2.2.24.9 [backlog] [P2] Key binding **Send PO** (Options → Key Bindings → AddOns → Standing Orders: Mail) sends like the button; `/som po list` shows what would go; `/som help` lists the `/som po` commands
- [ ] 2.2.24.10 [backlog] [P2] `/som routes`: the categories heading says its materials go "marked Mail or not"
</details>

<details open>
<summary><b>2.2.48 Demo tour, and the welcome and What's new popups</b> (#48, #49, #50, #51, #52) · open · 0 / 4</summary>

- [ ] 2.2.48.1 [beta] [P3] Away from a mailbox, `/som demo` and click **Next** through **Finish**: each step opens its window (the floating mailbox bar, settings, characters, routes, the Standing Orders window) with the tour panel beside it and **DEMO** above it, and repeats its lines in chat; click **Mail all** on the bar: chat says "Not in the demo" and nothing is mailed (`sm-demo-guard`)
- [ ] 2.2.48.2 [beta] [P3] First login on this build: a **What's new** popup lists 0.3.0's lines; **Take the tour** starts the tour at step 1; after a `/reload` it doesn't show again; `/som whatsnew` shows it any time (`acc-whatsnew`)
- [ ] 2.2.48.3 [backlog] [P2] During the tour, open a mailbox: chat says the demo ended, the buttons count your own bags and your own bank alt is back; `/som demo off` (or End tour) also brings your settings back unchanged
- [ ] 2.2.48.4 [backlog] [P2] `/som demo shots` (dev builds only) hides the DEMO marker and the panel, and again brings them back; `/som demo list` names the steps, `/som demo routes` jumps to one
</details>

<details open>
<summary><b>2.2.55 Demo tooltips hold no real item; a warning step</b> (#55) · open · 0 / 2</summary>

- [ ] 2.2.55.1 [backlog] [P2] `/som demo routes`, hover the Superior Healing Potion row: its name in its quality color and an orange "Demo: a made-up route" line, with no counts, characters or other lines from other addons (`sm-demo-tips`)
- [ ] 2.2.55.2 [backlog] [P2] `/som demo warning`: the settings window sends to Sample Stranger and shows the orange warning; **Next**: the warning is gone and Demo Bank is back
</details>

<details open>
<summary><b>2.2.38 The autopilot is a dropdown</b> (#38) · open · 0 / 3</summary>

- [ ] 2.2.38.1 [backlog] [P2] `/som config` → Autopilot: a dropdown showing Off, Mail marked or Mail all; pick each in turn: the button shows it, `/som status` agrees, and hovering an option (or the button) says what it does
- [ ] 2.2.38.2 [backlog] [P2] Without Custodian (or with one that has no Mail level): Mail marked is greyed out in the dropdown and can't be picked; Off and Mail all still work
- [ ] 2.2.38.3 [backlog] [P2] `/som integrations`: untick Custodian's marks; the autopilot dropdown greys out Mail marked, and its tooltip says the marks are turned off; tick them again and it's back
</details>

<details open>
<summary><b>2.2.57 Levelling routes move to Standing Orders: Professional</b> (#57) · open · 0 / 3</summary>

- [ ] 2.2.57.1 [backlog] [P2] Open a profession window (Tailoring, Alchemy...): no error; `/som routes` lists no levelling characters, and the routes window has no "Levelling characters" checkbox
- [ ] 2.2.57.2 [backlog] [P2] At a mailbox with a category routed to a master (300): Mail all still sends that category's materials there, and nothing goes to a character just because it's levelling
- [ ] 2.2.57.3 [backlog] [P2] After logging in, no "Total time played" request is made by Mail (typing `/played` still works as usual)
</details>

<details open>
<summary><b>2.2.60 LagLens reports</b> (#60) · open · 0 / 4</summary>

- [ ] 2.2.60.1 [beta] [P1] With LagLens on, log in (no Lua errors), open a mailbox and click Mail all, then `/laglens api`: StandingOrders_Mail is listed with its state (mailOpen, sending, autopilot) and bagscan, refresh and letter counts, and no character or recipient name anywhere. If it says "no counts in the last N s" or has no letter count, LagLens took a snapshot after the send: `/laglens` shows the counts in that snapshot's StandingOrders_Mail line
- [ ] 2.2.60.2 [release] [P2] After a few days of normal play, LagLens's watch log for StandingOrders_Mail shows no slow frames and a worst frame like before (about 1 ms), and Mail never tops a snapshot's CPU list
- [ ] 2.2.60.3 [backlog] [P3] With LagLens turned off in the AddOn List, Mail works as before, with no errors
- [ ] 2.2.60.4 [backlog] [P3] Update Mail while the game runs and only `/reload` (no restart): Mail all still sends, with no errors (LagLens reports wait for the restart)
</details>

<details open>
<summary><b>2.2.61 The buttons say when no bank character is set</b> (#61) · open · 0 / 2</summary>

- [ ] 2.2.61.1 [beta] [P1] On a character whose ruleset and faction have no bank character (`/som to clear` makes one), open a mailbox: the buttons say "Mail marked (no bank)" and "Mail all (no bank)", fit their text and stay clear of the Send Mail tab; the tooltip says no bank character is set; a click opens the settings
- [ ] 2.2.61.2 [release] [P2] Pick a bank character there: both buttons go back to their counts at once
</details>

<details open>
<summary><b>2.2.62 Conjured items are never counted</b> (#62) · open · 0 / 1</summary>

- [ ] 2.2.62.1 [beta] [P1] On a mage with conjured food or water in the bags (marked Mail or not), at a mailbox: neither button counts it, and Mail all sends the rest with no "couldn't attach" line for it
</details>

<details open>
<summary><b>2.2.63 Says what the minimum stack holds back</b> (#63) · open · 0 / 3</summary>

- [ ] 2.2.63.1 [beta] [P1] With marked items under the minimum stack, click Mail marked three times at a mailbox: each click says how many stacks weren't sent and why; the third asks whether to ignore minimum stack sizes; Send anyway mails them and the slider hasn't moved
- [ ] 2.2.63.2 [release] [P2] Cancel the prompt: nothing is sent; walking away from the mailbox closes it, and the clicks start over at the next visit
- [ ] 2.2.63.3 [release] [P2] The button's tooltip says how many more stacks the minimum holds back
</details>

<details open>
<summary><b>2.2.64 Mail marked sends only marked items</b> (#64) · open · 0 / 2</summary>

- [ ] 2.2.64.1 [beta] [P1] Direct routes, with an unmarked potion or scroll (consumables routed) and marked meat or herbs in the bags: Mail marked sends the marked ones to their characters and leaves the unmarked ones
- [ ] 2.2.64.2 [release] [P2] Through the bank, on the bank: Mail marked still forwards routed items to their characters
</details>

<details open>
<summary><b>2.2.65 Slow clicks explain themselves</b> (#65) · open · 0 / 1</summary>

- [ ] 2.2.65.1 [beta] [P1] With LagLens on, within 15 seconds of the letters of 2.2.67.1 (a snapshot shows no more), press Escape once (the keyboard is in "To:") and type `/laglens snap mail`: it has a mark like "letter 150ms in 12 frames, worst 14: pickup 90, attach 60", with worst below 50. Claude reads it after a `/reload` and passes it to Perf Tuning
</details>

<details open>
<summary><b>2.2.66 Letters keep to their own send, and your cursor to you</b> (#66) · open · 0 / 2</summary>

- [ ] 2.2.66.1 [release] [P2] With 13 or more stacks ready, click Mail marked and pick up another item while the first letter goes: it stays on your cursor, and the rest goes once you put it down (within 15 seconds)
- [ ] 2.2.66.2 [release] [P2] Click Mail marked and close the mailbox at once: a red line says that sending stopped. Open it and click again: everything goes once, with no error after that click
</details>

<details open>
<summary><b>2.2.67 One item per frame</b> (#67) · open · 0 / 2</summary>

- [ ] 2.2.67.1 [beta] [P1] Autopilot off, 13 or more marked stacks, the Send Mail tab open: click Mail marked. The items go on one after the other without a freeze, two letters go, everything arrives, no Lua errors
- [ ] 2.2.67.2 [release] [P2] An item you add to the letter by hand while it fills is refused: Mail clears the letter, says another addon put items on the page, and nothing is mailed (5 to 10 stacks; the time is short, about 0.4 seconds)
</details>

<details open>
<summary><b>2.2.68 Send PO: one stack per frame</b> (#68) · open · 0 / 1</summary>

- [ ] 2.2.68.1 [beta] [P1] Send PO to one of your own crafters whose count needs a split stack: exactly the missing count arrives, and the rest of the stack stays
</details>

<details open>
<summary><b>3 Deploy</b> · 0 / 20</summary>

- [ ] 3.1 [P2] The CurseForge project ID is in the `.toc` (`## X-Curse-Project-ID`) `auto executed · when you send the ID`
- [ ] 3.2 [P2] SEO tuned with the wow-mod-seo skill: `docs/listing.md` refreshed (name, summary, categories, the README as the description, screenshot captions), and `node ~/.claude/skills/wow-mod-seo/scripts/lint-listing.js docs/listing.md --toc StandingOrders_Mail/StandingOrders_Mail.toc --readme README.md` is clean `auto executed · before prep` `auto validated · lint-listing.js`
- [ ] 3.3.1 [P2] Shot `mailbox`: in a quiet spot (no players near, or face a wall), the mail window with Mail marked (n), Mail all (n) and the gear under it
- [ ] 3.3.2 [P2] Shot `settings`: `/som config` beside the mailbox, with a destination picked
- [ ] 3.3.3 [P2] Shot `routes`: `/som routes` with a few category routes (lockboxes, cloth) and one item route
- [ ] 3.3.4 [P2] Shot `warning`: type a name that isn't yours, and capture the popup asking first
- [ ] 3.3.5 [P2] Claude takes the new files from `_forever_\Screenshots`, crops them, hides every name, saves them as `docs/screenshots/<shot>.png` and adds them to `docs/listing.md`; you check each picture `auto executed · when you say the shots are done`
- [ ] 3.3 [P2] You review the listing: name, summary, first lines of the description, categories and screenshots, side by side with two or three similar addons, with every character name hidden, and say it's good
- [ ] 3.4 [P2] The open PRs merged in order (fast-forward) and each unit's candidate cut (`pipeline.js candidate`) `auto executed · when you say the tests pass` `auto validated · git log`
- [ ] 3.5 [P2] Candidate picked (`pipeline.js candidates`; default the newest) and `pipeline.js prep <version>` passed in a clean checkout `auto executed · when you say you're ready` `auto validated · prep`
- [ ] 3.6 [P2] `pipeline.js released <version>` tags the candidate's commit on `main` (lightweight, local) `auto executed · after prep passes` `auto validated · git tag`
- [ ] 3.7 [P2] `powershell -ExecutionPolicy Bypass -File ./release.ps1` builds `dist/StandingOrders_Mail-<version>.zip`, and `tools/verify-zip.ps1` passes `auto executed · after the tag` `auto validated · verify-zip.ps1`
- [ ] 3.8 [P2] Zip under test: `<env> profile zip dist\StandingOrders_Mail-<version>.zip`; log in once; the addon list shows the version, and the self-test passes (`smoke-selftest`) `auto validated · test journal`
- [ ] 3.9 [P2] `<env> restore` `auto executed · after the zip test` `auto validated · restore verified`
- [ ] 3.10 [P2] Go-ahead: Claude lists every overridden row and deferred problem with its note, and you confirm them as the known issues that ship
- [ ] 3.11 [P2] After your go-ahead: `git push origin v<version>` (only that tag), then the CurseForge steps 3.11.1–3.11.4
- [ ] 3.11.1 [P2] CurseForge → your project → Description: set the editor to Markdown, select everything in it, and paste the README up to "For developers"
- [ ] 3.11.2 [P2] Images → Upload: the four screenshots with their captions from `docs/listing.md`, in the order above; star (feature) only `mailbox`
- [ ] 3.11.3 [P2] Files → Upload File: `<repo>\dist\StandingOrders_Mail-<version>.zip`; display name `Standing Orders: Mail <version>`; release type Release; game version WoW Forever (Interface 16001); Standing Orders: Custodian as an optional dependency; the version's `CHANGELOG.md` entry as the changelog, in Markdown
- [ ] 3.11.4 [P2] When CurseForge approves the file (minutes to hours), install it from the CurseForge app on a clean profile, `/reload` once and check the addon list shows the version

</details>

<details open>
<summary><b>4 First release: 0.1.0</b> · 0 / 7</summary>

Your call (2026-11-29): 0.1.0 ships as is, uploaded to CurseForge as a Beta file, with screenshots; the rows still open above are its known gaps, for testers to cover before 1.0.0.

- [ ] 4.1 [P2] The open PRs fast-forward into `main` in order, candidate 0.1.0 is cut (`pipeline.js candidate 0.1.0`), and `pipeline.js prep 0.1.0` passes in a clean checkout `auto executed · when you say ship` `auto validated · git log and prep`
- [ ] 4.2 [P2] `pipeline.js released 0.1.0` tags `v0.1.0` on the candidate commit (lightweight, local); `release.ps1` builds `dist/StandingOrders_Mail-0.1.0.zip` and `tools/verify-zip.ps1` passes `auto executed · after 4.1` `auto validated · verify-zip.ps1`
- [ ] 4.3 [P2] Screenshots: 3.3.1–3.3.4, then Claude crops them and hides every name (3.3.5), and you check each picture
- [ ] 4.4 [P2] You create the CurseForge project (name, summary and categories from `docs/listing.md`) and send Claude its ID; Claude adds `## X-Curse-Project-ID` to the `.toc` in the next commit (3.1) `auto executed · when you send the ID`
- [ ] 4.5 [P2] CurseForge: 3.11.1 (description) and 3.11.2 (screenshots)
- [ ] 4.6 [P2] CurseForge → Files → Upload File: `dist\StandingOrders_Mail-0.1.0.zip`, display name `Standing Orders: Mail 0.1.0`, release type **Beta**, game version WoW Forever (16001), Standing Orders: Custodian as an optional dependency, the 0.1.0 changelog in Markdown
- [ ] 4.7 [P2] `git push origin v0.1.0` (only that tag; no packager is linked, so it publishes nothing), and 3.11.4 once CurseForge approves the file

</details>

A fix sends the build back to stage 1: restamp it, and untick the smoke rows and every row the fix touches. Candidate
tags (`candidate/vX.Y.Z`) never leave the machine.

**Problems.** A problem you note on a row (the Problem button on the checklist page) is a failed test. Claude triages
every open one the next time it reads the page (when you finish a pass, or ask):
- **Blocks the release** (the default): Claude adds a **Fix** row under it (`<id>.fix`: find the cause with
  wow-mod-debug, fix on a branch, restamp the build) and **Re-test** rows for you (`<id>.retest`): that step, the smoke
  rows, and every row the fix touches. The flag clears only when the re-test passes.
- **Deferred**, only on your word ("not this release"): filed in `BACKLOG.md` or an issue with your note, and listed
  as a known issue in the release notes.
- **The step was wrong**, not the code: Claude fixes the row's text and you re-check that row.

The gate needs zero open problems. It reads the page's state (`--state`: its flags, triage and overrides); `--checklist
<file>` and `--issue <n>` still read `Problem:`, `Resolved:` and `Override:` lines from a file or a GitHub issue.

## Publishing

CurseForge (manual upload, as for Waterboy Reimagined): the deploy rows 3.11.1–3.11.3 above. The project is created
once, before the first release: category Mail, additional Bags & Inventory, game version WoW Forever (16001), license
MIT, Standing Orders: Custodian as an **optional dependency**; then its ID goes in the `.toc` (row 3.1).

Packager instead of uploads (later, optional): link the repo in CurseForge and keep `.pkgmeta` as it is. Then pushing
`vX.Y.Z` is the upload, so check the project's packaging settings before the first push.

After publishing: confirm the version on the file page and in an addon manager. Other sites (WoWInterface, Wago, GitHub
Releases) get their steps when you pick them; add `## X-Wago-ID:` / `## X-WoWI-ID:` once those projects exist.

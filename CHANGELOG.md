# Changelog

All notable changes to Standing Orders: Mail (formerly MailAll). The format is the one Mechanic's `changelog.add` writes: `## [version] - date`,
then `### Added / Changed / Deprecated / Removed / Fixed / Security`. The date is set when the version is released, and the version
comes from git tags: changes go under `## [Unreleased]` until they're merged, when they get their own version.

## [Unreleased]

### Added

- **LagLens reports:** with LagLens installed, Mail tells it how often it scans your bags, refreshes its windows and sends letters, marks when a send starts and ends, and says at each lag snapshot whether the mailbox is open and a send is running. Never a name or a letter's text. Without LagLens nothing changes.
- **Slow clicks explain themselves:** with LagLens installed, a Mail marked or Mail all click that takes 20 ms or more marks which parts of it took longest, in LagLens's timeline. A letter marks what all its items took together, over how many frames, and the longest of them.
- **Held back by the minimum stack:** after you click Mail marked or Mail all, Mail says how many stacks weren't sent because they don't meet your minimum stack size, and the button's tooltip shows it too. The third click in a row that ends that way asks whether to ignore the minimum and send them anyway, just that once.

### Changed

- **Letters fill one item per frame:** Mail marked, Mail all and Send PO put the items on one after the other instead of up to 12 at once, which could stop the game for a moment. A full letter leaves about 0.2 seconds later than before (at 60 frames a second). Mail looks at each slot again right before it takes the item, in case you moved, swapped or marked something. If you pick something up, the letter goes with what it has, and the rest follows once your cursor is free. A letter you check and send yourself (for another player's crafter) stays open with what it has, and nothing follows by itself.

### Fixed

- **What you hold stays on your cursor:** Mail marked, Mail all and Send PO used to drop it at the start of every letter. Now they wait until your cursor is free (up to 15 seconds), on the autopilot too. Only your own click on the button puts back what you hold, as before.
- **Closing and reopening the mailbox while Mail sends:** clicking again right away could end in "Couldn't attach any items to the letter" although they had gone.
- **A last look at every letter:** when a finished letter has to wait for another addon's mail command, Mail checks it again before it sends, so nothing that was added meanwhile goes along. Send PO waits for such a command now too; it used to send right into it.
- **No bank character set:** the mailbox buttons say "(no bank)" instead of "(0)", which looked like nothing was marked. Their tooltip names the ruleset and faction, and a click lets you pick one.
- **Conjured food and water:** never counted or picked for a letter, since the game refuses to mail them. A marked stack used to stay in the count forever.
- **Mail marked sends only marked items:** it used to send unmarked ones too when their category or item had a route (potions and scrolls with a consumables route, for one). A route now only decides who gets a marked item. Mail all still sends every routed item, and the bank still forwards them with either button.

## [1.0.0] - 2026-12-19

### Known issues

- Shipped without these being played in game on this build (they pass the offline tests and are next in testing): Send PO's exact counts per letter and its autopilot; Custodian's Mail marks with Send PO; a crafter keeping its own list's materials; the Standing Orders window's switches; the autopilot dropdown's three choices; opening a mailbox during the tour; the demo's route tooltips and warning step; no levelling and no error at a profession window; masters still getting their category's materials.

### Removed

- **Levelling routes:** Mail no longer reads levelling materials from the profession window (on Forever it saved none, so they never went). Levelling a profession is Standing Orders: Professional's: put the recipes on its crafting list and Send PO mails the materials. Routes by category and by item, and masters, work as before. The routes window's "Levelling characters" checkbox and the hidden `/played` query are gone.

### Fixed

- **Send PO reads every bag:** items in a reagent bag (bag 5, where the client has one) count for Send PO and the mailbox buttons, and `/som po list` says for each needed item why it isn't going: none in your bags, in a bag Send PO doesn't read, protected or soulbound, marked Mail so it goes to the bank first, or kept for this character's own list.
- **Demo tooltips:** in the demo, a routed item's tooltip is built by Mail itself, so other addons can't add your real counts or characters to it.

### Added

- **Demo warning step:** `/som demo warning` shows the orange warning for a name that isn't one of your characters.

### Changed

- **Autopilot dropdown:** the autopilot (Off, Mail marked or Mail all) is a dropdown in the settings window, like the destination and chat logging, with a tooltip on each choice; Mail marked is greyed out without Custodian's marks.

## [0.3.0] - 2026-12-12

### Added

- **Demo tour:** `/som demo` walks you through every feature in the real windows with made-up alts, routes and bags, with a tour panel (Back, Next, End tour). It never mails anything, and opening a mailbox ends it.
- **Welcome and What's new:** a small popup after you install or update, with what's new and a button for the tour; `/som whatsnew` shows it again.

## [0.2.0] - 2026-12-01

### Added

- **Send PO, for Standing Orders: Professional:** beside the mail window, **Send PO (n)** mails every crafter exactly what their crafting list still needs from your bags, in Professional's order, stacks split to the count, each letter saying what it's for. **Send to...** picks your characters, guild members, friends, one tier or one crafter; another player's crafter gets a filled letter you check and send. Mail takes over Professional's own mail buttons. Also `/som po`, `/som po list` and a key binding.
- **The Standing Orders window** (`/som integrations`, or **Standing Orders...** in the settings): turn Custodian's marks and Professional's Send PO on or off for Mail, give Send PO its own autopilot (your characters only, never other players), and put Custodian's marks first (the default), last, or between Professional's tiers. Advanced options: review, a row per crafter, and which tiers Send PO to everyone includes.
- **Crafters keep their own materials:** Mail marked, Mail all, routes and Send PO leave what a character's own Professional list needs, so the bank no longer mails it straight back.

### Changed

- **Help:** `/som help` and `/som ?` list every command, bare `/som` (send) first; a mistyped command gets one line pointing to `/som help` instead of the whole list.
- **Routes say what they send:** the Routes window's levelling checkbox and categories now say their materials go marked Mail or not.

## [0.1.1] - 2026-11-29

### Changed

- **CurseForge project ID in the .toc:** addon managers such as the CurseForge app and WowUp recognise an installed copy and offer its updates.

## [0.1.0] - 2026-11-29

### Added

- **Stacked mailbox buttons:** under the standard mail window, Mail marked sits above Mail all, so the buttons no longer cover the Inbox and Send Mail tabs. On TradeSkillMaster's window and the floating bar they stay side by side.
- **Chat logging levels:** Off, Basic or Verbose, from the settings window or `/som log off|basic|verbose`. What was mailed, warnings and replies to commands always show; Basic adds a line per letter and other routine steps, Verbose debugging detail. Off by default on every build, and your choice is kept through updates (an install from the repo that was logging at Basic keeps Basic). `/som debug` now switches Verbose on, then back to your level.
- **Key bindings:** Mail marked and Mail all can each have a key (Options → Key Bindings → AddOns → Standing Orders: Mail), which works even with that button turned off.
- **Characters window:** **Characters...** in the settings window (or `/som alts`) lists the characters Mail knows here, with an x to forget one you deleted; the destination dropdown has **Forget a character** too.
- **Two mailbox buttons:** **Mail marked** (items marked Mail) and **Mail all** (everything unbound except Junk and protected items) sit side by side, each turned on or off in the settings window or with `/som button marked|all on|off`; `/som marked` and `/som all` send. The "What to send" choice is gone.
- **Autopilot off, marked or all:** the autopilot picks its own way to send (`/som auto off|marked|all`); an autopilot that was on keeps the old mode. With both buttons and the autopilot off, Mail says it does nothing.
- **Mail all skips Junk:** "Everything that isn't soulbound" no longer sends items marked Junk in Standing Orders (they're for selling here), and no route sends them either.
- **Custodian 1.2.0 marks:** Mail reads each bag slot's own mark (a copy marked by its enchant counts over the item's mark), and treats the new Disenchant mark as no mark: "Only items marked Mail" leaves those items, "Everything that isn't soulbound" sends them like any unbound item.
- **Minimum stack:** an item is mailed only once you hold at least 50% of a full stack of it (counting all of it in your bags); a slider in the settings window and `/som minstack <0-100>` change it, and 0 mails any amount.
- **Custodian is optional:** without it only Mail all works, with a warning that nothing is protected.
- **Destination per realm and faction:** pick one of your alts from a dropdown, a guild member, or type any name. A clear warning and a confirmation when it isn't one of your characters.
- **Forever full names:** characters are saved and mailed by first name and surname.
- **Settings pop up** when you try to send with no destination.
- **Its own icon** in the AddOn List, the settings window, the options page and the mailbox tooltips.

- **Routes:** send items to the character that uses them (lockboxes to your rogue, cloth to your tailor), by category or by item, with suggestions from your characters' classes and professions. The Routes... window sets them; `/som route` and `/som routes` too.
- **Works with these mail addons:** the settings window lists the seven, green with a check when one is on.
- **Works with other mail addons:** Mail waits its turn while another addon opens or sends mail, never sends another addon's items in its letters, moves its buttons onto TradeSkillMaster's mail window, or to a small bar you can drag when another addon replaces the mail window (ForeverMail, Kerzo Postal Suite), and with the autopilot on sends what an Open All brings in.
- **Masters:** a character at 300 in a profession can take its category's materials through a category route; category suggestions only pick masters (300).
- **Through the bank or direct:** routed items either go to the bank, which forwards them when it opens a mailbox, or straight to their character. Per realm and faction; `/som model hub|direct`.

### Changed

- **Works with Standing Orders: Custodian**, Quartermaster's new name: it reads Custodian's Mail marks and protections (`/soc mail <item>` marks an item).
- **New name: Standing Orders: Mail**, part of the Standing Orders suite (Faves is now Standing Orders: Custodian). The command is `/som` (`/mailall` is gone), and `/som mode faves` is now `/som mode marked`. The addon folder is now `StandingOrders_Mail`: delete the old `MailAll` folder. Your settings move over the first time it loads.

### Fixed

- **Mailbox buttons:** Mail All and the gear now go away when you walk away from the mailbox or close it, instead of staying at the top of the screen.
- **Forever rulesets:** Forever has no realms, so your characters, destination and routes are now kept per ruleset (PvE, PvP, RP-PvE, RP-PvP or Hardcore) and faction, and the windows name the ruleset instead of an empty realm. What earlier versions saved under a realm name moves over as each character logs in.
- **Settings window:** greys out "Only items marked Mail" when Standing Orders: Custodian isn't installed.
- **Autopilot and Custodian's wrap-around:** turning the autopilot on shows Custodian's warning when its Alt+Click wrap-around could take an item to Mail (needs a Custodian with that warning).
- **Settings window:** "What to send" is a pair of radio buttons, the autopilot sits under its own "When to send" heading, and the routes window's Through the bank and Direct are radio buttons too.
- **Routes window:** each category is a dropdown, lockboxes and junkboxes are called Locked items, two new categories hold consumables (level 60 ones and levelling ones), and routed items show their icon and link instead of an item number.

### Developers

- **Mechanic support** for developers: debug lines and in-game tests show in Mechanic when it's installed. Players don't need it.

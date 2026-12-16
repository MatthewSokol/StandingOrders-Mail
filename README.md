# Standing Orders: Mail (Send to Alts)

Send to alts from any mailbox in one click: it mails everything you picked to your bank alt, 12 items per letter. Pick what goes with the Mail mark from Standing Orders: Custodian, or send everything that isn't soulbound. Part of the Standing Orders suite, made for WoW Forever.

![Mail marked and Mail all under the mailbox](docs/screenshots/mailbox.png)

## What makes this alt mailer different

- **You decide once, in your bags:** it sends what you marked Mail in Standing Orders, and never what you protected. No item lists to keep up to date.
- **Materials go where they're used:** a levelling tailor gets the cloth its orange and yellow recipes still need; a master gets its whole category, and a parked alt loses to an active one.
- **Through your bank, or straight there:** every alt mails the bank, which forwards routed items, or each alt mails the right character directly.
- **Made for Forever:** full names with surnames, and your characters grouped by ruleset and faction.
- **Plays well with other mail addons:** it waits its turn at the mailbox and never sends another addon's items along.

## Features

- **One click at the mailbox:** **Mail marked** sends the items you marked Mail in Standing Orders, **Mail all** sends everything unbound you haven't decided otherwise about, letter after letter, checking postage first. Turn either button off if you don't use it.
- **Nothing protected leaves:** items Standing Orders protects (Confirm, Locked, Always on me) and Junk (for selling here) never go.
- **Your alts in a dropdown:** your characters on this realm and faction, by full name. Guild members and typed names work too, with a warning when they aren't yours.
- **Routes to the point of use:** lockboxes to your rogue, cloth to your tailor. Either through the bank, which forwards them, or straight to their character.
- **Optional autopilot:** off, Mail marked or Mail all, a second after you open a mailbox. Off by default.
- **Send PO for crafters:** with Standing Orders: Professional, one click mails every crafter exactly the materials their crafting list still needs, yours and your guild's and friends' alike.
- **Asks when it should:** no destination yet? The settings window opens instead of guessing.

## How to use it

1. Log into each of your characters once, so Standing Orders: Mail knows them.
2. Open a mailbox and click **Mail marked** or **Mail all**. The first time, pick your bank alt in the window that opens.
3. Click it again. `/som config` opens the settings any time; `/som help` lists the commands.

New here? Type `/som demo` for a two-minute tour of every feature, with made-up alts and bags (it never sends anything).

## Game versions and the rules

WoW Forever (interface 16001). Standing Orders: Mail only sends mail from a mailbox you opened yourself, and stops when you close it: it never plays for you.

Standing Orders: Custodian is optional, and recommended: without it, Standing Orders: Mail can only send everything that isn't soulbound, and nothing is protected.

## What it sends

Two ways to send, each with its own button under the mailbox (`/som marked`, `/som all`):

| Button | Sends |
|---|---|
| **Mail marked** | Items you've marked **Mail** in **Standing Orders: Custodian**. It also marks new unbound BoE greens and blues Mail for you |
| **Mail all** | Every unbound item in your bags that you haven't decided otherwise about, Mail and Disenchant included. Skips Standing Orders Junk (that's for selling here), Confirm, Locked and Always on me items, and what **VendorFlip** is holding |

Standing Orders: Custodian is optional. Without it only Mail all works, and nothing is protected: every unbound item goes. Standing Orders: Mail warns you each time it sends.
**Minimum stack** (50% by default): an item is mailed only once you hold at least that much of a full stack of it, counting all of it in your bags. 12 Linen Cloth of a 20 stack is 60%, so it goes; 5 is 25%, so it waits. Items that don't stack always go. Set it with the slider in the settings window, or `/som minstack <0-100>` (0 mails any amount).

## Mailbox buttons

Under the mail window, stacked so they leave its tabs clear (side by side on the bar another mail addon gets):

| Button | Does |
|---|---|
| **Mail marked (*n*)** | Mails the items marked Mail (*n* stacks), 12 to a letter. Right-click opens the settings |
| **Mail all (*n*)** | Mails everything unbound except Junk and protected items (*n* stacks) |
| ⚙ | Opens the settings |

Each can have a key too: Options → Key Bindings → AddOns → Standing Orders: Mail. Turn either button off in the settings window (or `/som button marked|all on|off`) and it disappears; its key still works. With both off and the autopilot off, Standing Orders: Mail does nothing, and the settings window says so.

Soulbound items can't be mailed and are skipped. Anything Standing Orders protects (Confirm, Locked, Always on me) is never sent, by either button. Postage is checked before each letter.

If no destination is set yet, clicking either button (or the autopilot finding something to send) opens the settings window instead.

## Destination

One destination per realm and faction, shared by all your characters there. Pick it in the settings window (`/som config`):

- **Your characters:** a dropdown of your alts on this realm and faction. An alt is listed once it has logged in with Standing Orders: Mail enabled. **Characters...** beside it (or `/som alts`) lists every character Mail knows here; forget one you deleted with its x, the dropdown's **Forget a character**, or `/som forget <name>`.
- **Guild member:** any member of your guild (a guild bank character, say).
- **Type a name:** anyone, including `Name-Realm`.

Forever names have a surname, and mail needs the full name ("Bob Smith"). Standing Orders: Mail stores and sends full names.

When the destination isn't one of your characters, Standing Orders: Mail asks you to confirm, and warns you in the settings window, the button's tooltip and chat every time it sends: items mailed to them are theirs.

The destination character itself never sends (its autopilot stays quiet). Standing Orders: Custodian turns items taken from your alts' mail back to Normal on the receiving character, so they aren't mailed on again.

## Routes

Routes send items to the character that uses them: lockboxes to your rogue, felcloth to your tailor. Set them in the **Routes...** window (from the settings window, or `/som routes`):

- **Categories:** locked items (lockboxes and junkboxes), cloth, leather, metal and stone, herbs, meat and fish, enchanting materials, engineering parts, and consumables split in two: level 60 ones (item level 50 and up: flasks, Major potions, Mongoose) and levelling ones. Each is a dropdown: pick one of your characters, or No route (to the bank).
- **Items:** drop an item on the slot and pick its character. The list shows each item's icon and link (hover it for the tooltip). An item route wins over its category.
- **Use suggestions** fills the empty categories: a rogue for lockboxes, and for the rest a character at 300 in the profession (a master holds everything of its kind). A character's professions are known once it has logged in with Standing Orders: Mail.

Professions work two ways:

- **Levelling (below 300):** when a character opens a profession window, Mail saves the materials of the recipes that still give it skill (orange and yellow). Those go to it; grey recipes' materials stay with the bank, or with the category's master. When two characters need the same material, a primary profession beats a secondary one (Tailoring gets the cloth before First Aid), then the more active character gets it. Activity weighs the profession rank, the character's level and `/played`, where `/played` beyond what the level usually needs counts as idle: a level 20 with 100 days played is parked (a bank or auction alt) and loses to a level 20 with 3 days. Mail asks for `/played` once a session, quietly; `/som routes` shows each levelling character's days played and idle. Turn this off with the checkbox in the Routes window.
- **Master (300):** gets its category's materials through a category route.

An item route wins over a levelling need, and a levelling need wins over a category route.

A routed item is sent even when it isn't marked Mail, but never when it's soulbound, protected in Standing Orders (Confirm, Locked, Always on me) or held by VendorFlip. Items routed to the character you're on stay in its bags.

Pick how routed items travel, per realm and faction:

| Model | What happens |
|---|---|
| **Through the bank** (the default) | Every character mails everything to the bank, routed items too. When the bank opens a mailbox, it forwards routed items to their characters (with the autopilot on, by itself). One place to see all your stock; costs a second letter |
| **Direct** | Each character mails routed items straight to their character, and the rest to the bank. The bank never forwards anything. One letter, no bank login needed |

## Send PO (Standing Orders: Professional)

With Standing Orders: Professional installed, its crafting lists say what each crafter still needs, and Mail sends it: your purchase orders, like a crafting guild's. Mail shows these buttons instead of Professional's own, beside the mail window:

- **Send PO (n):** mails every crafter their share of your bags, letter after letter, in Professional's order: your characters in this guild, your other characters, friends in your guild, friends, the guild leader and guild crafters, then others in your guild. Counts are exact (a stack is split when it holds more), and each letter says what it's for, with the tag Professional counts it by.
- **Send to...:** your characters, guild members, friends, one tier or one crafter. One guild member's or friend's crafter gets a filled letter you check and send.
- **This character keeps its own materials:** what its own crafting list needs never leaves, with Send PO, Mail marked, Mail all or a route.
- **Standing Orders window** (`/som integrations`, or **Standing Orders...** in the settings): turn Custodian's marks or Send PO off for Mail; Send PO's autopilot (your own characters only, never other players); and where Custodian's marks go: **first** (the default: items you mark Mail go to the bank, and Send PO leaves them), last, or (advanced) between two tiers. Advanced options also leave tiers out of Send PO to everyone, turn the review off, and show a row per crafter.
- Also `/som po` (everyone), `/som po own|guild|friends|<crafter>`, `/som po list`, and a key binding.

## Autopilot

Off by default. Set it to **Mail marked** or **Mail all** in the settings window, or with `/som auto off|marked|all`: when you open a mailbox, Standing Orders: Mail sends that way after a second. Mail all empties your bags of every unbound item that isn't Junk or protected, so mark what you want to keep Locked in Standing Orders first.

## With other mail addons

Standing Orders: Mail takes turns at the mailbox and never mixes its letters with another addon's:

- **It waits its turn.** While another addon is opening or sending mail (TradeSkillMaster, Posty, Bulk Mail Inbox, Kerzo Postal Suite and ForeverMail all take turns the same way), the buttons wait, and the autopilot waits up to 30 seconds.
- **Its letters carry only its items.** A letter starts from an empty Send Mail page. If another addon puts items there (Blackthornes Butler fills it for you, for one), Mail stops and says so instead of sending them along.
- **It stays where you can click it.** When another addon replaces the mail window (TradeSkillMaster hides it; ForeverMail and Kerzo Postal Suite make it invisible), the buttons and the gear move to a small bar of their own. Drag it by its icon; it stays where you leave it.
- **It shows which it works with.** The settings window lists them (TradeSkillMaster, Bulk Mail, Bulk Mail Inbox, Blackthornes Butler, Posty, ForeverMail, Kerzo Postal Suite): green with a check when one is on and Mail is working alongside it, white when it's installed but off, gray when it isn't installed.
- **It forwards what Open All brings in.** With the autopilot on, items taken from the inbox by any addon's Open All are sent once the mailbox is quiet. On the bank (through the bank), that forwards routed items to their characters.

## Chat logging

What was mailed, warnings and replies to your commands always show in chat. How much else Standing Orders: Mail logs is up to you, in the settings window or with `/som log off|basic|verbose`: **Off** (the default) adds nothing, **Basic** adds a line per letter and other routine steps.

## Commands

`/som` (send), `/som marked`, `/som all`, `/som settings`, `/som button marked|all on|off`, `/som to <name>|clear`, `/som auto off|marked|all`, `/som minstack <0-100>`, `/som model hub|direct`, `/som route <category|item> <character>|clear`, `/som routes`, `/som alts`, `/som forget <name>`, `/som log off|basic|verbose`, `/som status`, `/som debug`, `/som help` (or `/som ?`).

<!-- feature-status:start -->
## Feature status

### In Beta

In the Beta version. To get Betas in the CurseForge app, right-click the addon and set its release type to Beta.

- **Demo tour:** `/som demo` walks you through every feature in the real windows with made-up alts, routes and bags, with a tour panel (Back, Next, End tour). It never mails anything, and opening a mailbox ends it.
- **Welcome and What's new:** a small popup after you install or update, with what's new and a button for the tour; `/som whatsnew` shows it again.
- **Send PO, for Standing Orders: Professional:** beside the mail window, **Send PO (n)** mails every crafter exactly what their crafting list still needs from your bags, in Professional's order, stacks split to the count, each letter saying what it's for. **Send to...** picks your characters, guild members, friends, one tier or one crafter; another player's crafter gets a filled letter you check and send. Mail takes over Professional's own mail buttons. Also `/som po`, `/som po list` and a key binding.
- **The Standing Orders window** (`/som integrations`, or **Standing Orders...** in the settings): turn Custodian's marks and Professional's Send PO on or off for Mail, give Send PO its own autopilot (your characters only, never other players), and put Custodian's marks first (the default), last, or between Professional's tiers. Advanced options: review, a row per crafter, and which tiers Send PO to everyone includes.
- **Crafters keep their own materials:** Mail marked, Mail all, routes and Send PO leave what a character's own Professional list needs, so the bank no longer mails it straight back.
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
- **Shared materials:** when two levelling characters need the same material, a primary profession beats a secondary one, then the more active character wins, by profession rank, level and idle time from `/played` (asked once a session, without the chat lines).
- **Works with these mail addons:** the settings window lists the seven, green with a check when one is on.
- **Works with other mail addons:** Mail waits its turn while another addon opens or sends mail, never sends another addon's items in its letters, moves its buttons onto TradeSkillMaster's mail window, or to a small bar you can drag when another addon replaces the mail window (ForeverMail, Kerzo Postal Suite), and with the autopilot on sends what an Open All brings in.
- **Levelling and masters:** a character below 300 in a profession gets the materials of its orange and yellow recipes, read from its profession window; category suggestions only pick masters (300).
- **Through the bank or direct:** routed items either go to the bank, which forwards them when it opens a mailbox, or straight to their character. Per realm and faction; `/som model hub|direct`.

### In development

Done, not released yet.

- **Demo warning step:** `/som demo warning` shows the orange warning for a name that isn't one of your characters.

<!-- feature-status:end -->

## Support

Report bugs and ideas in the CurseForge comments. Standing Orders: Mail is MIT licensed.

## For developers

Standing Orders: Mail works with [Mechanic](https://github.com/Falkicon/Mechanic) when it's installed (it's never required): debug lines go to Mechanic's console and its Tests tab runs StandingOrders_Mail's in-game checks. The logic in `StandingOrders_Mail/Core` is covered by offline specs in `StandingOrders_Mail/Tests`: run `node tools/run.js` (after `cd tools && npm install`), or `mech call sandbox.test '{"addon": "StandingOrders_Mail"}'`. Releases follow [docs/RELEASE.md](docs/RELEASE.md).

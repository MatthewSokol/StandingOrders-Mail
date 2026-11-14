# MailAll (Send to Alts)

Send to alts from any mailbox in one click: MailAll mails everything you picked to your bank alt, 12 items per letter. Pick what goes with the Faves addon's Mail mark, or send everything that isn't soulbound. Made for WoW Forever.

## Features

- **One click at the mailbox:** a Mail All button under the mail window sends every chosen item, letter after letter, and checks postage first.
- **You choose what goes:** only items marked Mail in Faves, or everything unbound. Items Faves protects (Confirm, Locked, Always on me) never leave your bags.
- **Your alts in a dropdown:** your characters on this realm and faction, by full name. Guild members and typed names work too, with a warning when they aren't yours.
- **Optional autopilot:** sends a second after you open a mailbox. Off by default.
- **Asks when it should:** no destination yet? The settings window opens instead of guessing.

## How to use it

1. Log into each of your characters once, so MailAll knows them.
2. Open a mailbox and click **Mail All**. The first time, pick your bank alt in the window that opens.
3. Click **Mail All** again. `/mailall config` opens the settings any time; `/mailall help` lists the commands.

## Game versions and the rules

WoW Forever (interface 16001). MailAll only sends mail from a mailbox you opened yourself, and stops when you close it: it never plays for you.

Faves is optional, and recommended: without it, MailAll can only send everything that isn't soulbound, and nothing is protected.

## What it sends

Pick one of two modes in the settings window, or with `/mailall mode faves|all`:

| Mode | Sends |
|---|---|
| **Only items marked Mail in Faves** (the default) | Items you've marked **Mail** in **Faves**. Faves also marks new unbound BoE greens and blues Mail for you |
| **Everything that isn't soulbound** | Every unbound item in your bags, Junk and Mail included. Still skips Faves Confirm, Locked and Always on me items, and what **VendorFlip** is holding |

Faves is optional. Without it only the second mode works, and nothing is protected: every unbound item goes. MailAll warns you each time it sends.

## Mailbox buttons

Two buttons sit under the mail window:

| Button | Does |
|---|---|
| **Mail All (*n*)** | Mails what the mode picks (*n* stacks), 12 to a letter. Right-click opens the settings |
| ⚙ | Opens the settings |

Soulbound items can't be mailed and are skipped. Anything Faves protects (Confirm, Locked, Always on me) is never sent, in either mode. Postage is checked before each letter.

If no destination is set yet, clicking Mail All (or the autopilot finding something to send) opens the settings window instead.

## Destination

One destination per realm and faction, shared by all your characters there. Pick it in the settings window (`/mailall config`):

- **Your characters:** a dropdown of your alts on this realm and faction. An alt is listed once it has logged in with MailAll enabled.
- **Guild member:** any member of your guild (a guild bank character, say).
- **Type a name:** anyone, including `Name-Realm`.

Forever names have a surname, and mail needs the full name ("Bob Smith"). MailAll stores and sends full names.

When the destination isn't one of your characters, MailAll asks you to confirm, and warns you in the settings window, the button's tooltip and chat every time it sends: items mailed to them are theirs.

The destination character itself never sends (its autopilot stays quiet). Faves turns items taken from your alts' mail back to Normal on the receiving character, so they aren't mailed on again.

## Autopilot

Off by default. Turn it on in the settings window or with `/mailall auto on`: when you open a mailbox, MailAll sends after a second. In "everything" mode that empties your bags of every unbound item, so mark what you want to keep Locked in Faves first.

## Commands

`/mailall` (send), `/mailall config`, `/mailall mode faves|all`, `/mailall to <name>|clear`, `/mailall auto on|off`, `/mailall alts`, `/mailall forget <name>`, `/mailall status`, `/mailall debug`, `/mailall help`.

## Support

Report bugs and ideas in the CurseForge comments. MailAll is MIT licensed.

## For developers

MailAll works with [Mechanic](https://github.com/Falkicon/Mechanic) when it's installed (it's never required): debug lines go to Mechanic's console and its Tests tab runs MailAll's in-game checks. The logic in `MailAll/Core` is covered by offline specs in `MailAll/Tests`: run `node tools/run.js` (after `cd tools && npm install`), or `mech call sandbox.test '{"addon": "MailAll"}'`. Releases follow [docs/RELEASE.md](docs/RELEASE.md).

# MailAll

A World of Warcraft **Forever** addon (interface 16001). It mails every item you've marked **Mail** in **[Faves](https://github.com/MatthewSokol/Faves)** to your bank character, with one click or automatically when you open a mailbox. Faves is required: its Mail marks are what MailAll sends.

## Mailbox buttons

Two buttons sit under the mail window:

| Button | Does |
|---|---|
| **Mail All (*n*)** | Mails every Mail item in your bags (*n* stacks), 12 to a letter. Right-click opens the settings |
| ⚙ | Opens the settings |

Soulbound items can't be mailed and are skipped. Anything Faves protects (Confirm, Locked, Always on me) is never sent. Postage is checked before each letter.

If no destination is set yet, clicking Mail All (or the autopilot finding Mail items) opens the settings window instead.

## Destination

One destination per realm and faction, shared by all your characters there. Pick it in the settings window (`/mailall config`):

- **Your characters:** a dropdown of your alts on this realm and faction. An alt is listed once it has logged in with MailAll enabled.
- **Guild member:** any member of your guild (a guild bank character, say).
- **Type a name:** anyone, including `Name-Realm`.

When the destination isn't one of your characters, MailAll asks you to confirm, and warns you in the settings window, the button's tooltip and chat every time it sends: items mailed to them are theirs.

The destination character itself never sends (its autopilot stays quiet). Faves turns items taken from your alts' mail back to Normal on the receiving character, so they aren't mailed on again.

## Autopilot

Off by default. Turn it on in the settings window or with `/mailall auto on`: when you open a mailbox, MailAll sends your Mail items after a second.

## Commands

`/mailall` (send), `/mailall config`, `/mailall to <name>|clear`, `/mailall auto on|off`, `/mailall alts`, `/mailall forget <name>`, `/mailall status`, `/mailall debug`, `/mailall help`.

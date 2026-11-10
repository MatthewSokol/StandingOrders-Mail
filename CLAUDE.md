# MailAll

WoW **Forever** addon (interface 16001, modern `C_Container` APIs). The addon lives in `MailAll/`; `README.md` documents its features. It mails items to a bank character: either the ones marked **Mail** in the Faves addon (`C:\Users\Matt\code\Faves`, an optional dependency), or everything that isn't soulbound. It must keep working without Faves: check `KS` before using it. Sibling of SellAll (`C:\Users\Matt\code\SellAll`), whose style and structure it follows.

## Workflow after every edit (always, without being asked)

1. **Check** (there's no Lua interpreter on this machine): at minimum verify blocks and brackets balance with `node tools/check.js MailAll/MailAll.lua`.
2. **Install:** `powershell -ExecutionPolicy Bypass -File ./install.ps1` installs into `C:\Program Files (x86)\World of Warcraft\_forever_\Interface\AddOns\MailAll`. Then verify each installed file with `diff --strip-trailing-cr -q`.
3. **Commit** on a feature/fix branch (not `main`), push, and open a PR or add to the open one. Update the PR title and description when its scope grows.
4. **Don't merge** until the user has tested in game and says it's good. Then merge (fast-forward locally, see the global instructions), switch to `main`, pull, and confirm the installed copy matches.
5. **End every reply that changed the addon with "How to test"**: `/reload`, then concrete in-game steps and what should happen. Mention `/mailall status` and `/mailall debug` where they help.

## Notes

- `db.mode`: "faves" sends `Faves.GetLevel(id) == Faves.LEVELS.MAIL`; "all" sends everything unbound except VendorFlip's held items. Neither ever sends anything Faves would guard (Confirm/Locked/Always on me).
- Alts are only known once each has logged in with MailAll enabled (`MailAllDB.chars[realm][name]`).
- Faves turns items taken from a player's mail back to Normal on the receiving character, so the bank character doesn't mail them on again.
- A brand-new addon folder needs a full game restart, not `/reload`.

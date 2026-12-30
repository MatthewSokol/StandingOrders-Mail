# Backlog

Work to pick from. One line per item: `- [ ] P3 **Title:** what and why (source; level)`, with a priority P0-P5 (untagged counts as P3).

## Inbox

## Next

- [ ] P1 **Screenshot sitting, Friday 2027-01-01, 9:00 AM:** `integrations.png` (the Standing Orders window, shipped in 0.2.0) and the minimum-stack prompt, the first picture the 1.0.1 Beta waits for. Checklist page: https://claude.ai/artifact/PxVbAnmSrsnKP8jhvqM1tc (the user, 2026-12-30)
## Later

- [ ] P3 **The slow Mail click (100-148 ms):** fix it once the timing marks (2.2.65.1) show which part is slow; Perf Tuning plans the fix from the split (2026-12-24)
- [ ] P4 **Self-tests scan the bags 73 times at login:** count stacks only in the destination test, and have Mechanic's getResult return the last RunAll result (Perf Tuning, 2026-12-24; level patch)
- [ ] P4 **One refresh per burst of bag updates:** coalesce BAG_UPDATE_DELAYED's RefreshUI (0.2 s), keeping the autopilot check and the direct refreshes (Perf Tuning, 2026-12-24; level patch)
- [ ] P4 **Cache Send PO's needs and shares per frame:** every bag scan recomputes them while Custodian's slot is above 0; drop the cache on bag, roster, friends, list and setting changes (Perf Tuning, 2026-12-24; level patch)
- [ ] P4 **Demo slider at the default:** the demo copies your own saved minimum-stack value, so screenshots drift between sittings (30% and 60% in 1.0.0's set); pin it to 50% in Demo.lua (screenshot scan, 2026-12-18)
- [ ] P3 **Send PO per request:** target one request, not just a crafter, and the "Direct requests to you" tier (a friend crafts you a bag; you send its materials). Needs Professional's `GetRequests()` (its priority list with key, group, crafter, items, give) and `Letter(keys)` (subject and body naming the requests, so its receiving side counts the right one) (user's notes, 2026-11-29; level minor)
- [ ] P4 **Coin for vendor materials:** pay a request's thread and other vendor reagents in coin when you don't have the item (item preferred). Needs a buy price (the game only gives sell prices: Standing Orders: Vendor could record buy prices at merchants) and Professional counting a letter's money against the request (user's notes, 2026-11-29; level minor)
- [ ] P4 **Send PO in Professional's exact order within a tier:** today crafters in one tier go by name; `GetRequests()` would give Professional's own order (dragged and LIFO/FIFO) (2026-11-29; level patch)
- [ ] P4 **Professional's GetKeep:** Mail works out a crafter's own needs from `GetEntries` (gross reagents, sub-recipes included); Professional's own number would be exact. Professional's own button can also bounce materials between two crafters that each hold part of a shared need (filed with its session) (2026-11-29; level patch)
- [ ] P4 **Undo the hand-off:** turning Send PO off in Mail brings Professional's buttons back only after a /reload; a `HandOffMail(nil)` in Professional would make it immediate (2026-11-29; level patch)

- [ ] P5 **Mains who craft on request:** a master who is also your main (or seriously played) gets no materials unless it asks. It marks items as planned for crafting, and they keep auto-mailing to it until it has enough. Mail would add a "main" role that suggestions and category routes skip, plus request routes; the planning belongs in a new addon, Standing Orders: Professional (user profession case 3, 2026-11-21; level minor)
- [ ] P5 **Mechanic CLI:** install Python 3.10+ and mech so validate, lint and sandbox.test join the pipeline (user declined for now; level none)
- [ ] P5 **Suite:** Custodian as the parent settings entry for SellAll and Standing Orders: Mail, shared titles, one download (discussed; level minor)

## Done

- [x] **Screenshots:** the main features in docs/screenshots and the README, names made up (shipped with 1.0.0)
- [x] **CurseForge project:** created (1806477), X-Curse-Project-ID in the .toc (shipped with 0.1.0)

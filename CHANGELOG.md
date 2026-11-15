# Changelog

All notable changes to Standing Orders: Mail (formerly MailAll). The format is the one Mechanic's `changelog.add` writes: `## [version] - date`,
then `### Added / Changed / Deprecated / Removed / Fixed / Security`. The date is set when the version is released, and the version
comes from git tags: changes go under `## [Unreleased]` until they're merged, when they get their own version.

## [Unreleased]

### Added

- **Mail All button** under the mailbox: mails items 12 to a letter, skipping soulbound items.
- **Two modes:** only items marked Mail in Standing Orders: Quartermaster, or everything that isn't soulbound (still skipping Quartermaster's Confirm, Locked and Always on me items, and VendorFlip's held items).
- **Quartermaster is optional:** without it only "everything" mode works, with a warning that nothing is protected.
- **Destination per realm and faction:** pick one of your alts from a dropdown, a guild member, or type any name. A clear warning and a confirmation when it isn't one of your characters.
- **Forever full names:** characters are saved and mailed by first name and surname.
- **Settings pop up** when you try to send with no destination.
- **Autopilot** (off by default): sends when a mailbox opens.
- **Its own icon** in the AddOn List, the settings window, the options page and the mailbox tooltips.
- **Mechanic support** for developers: debug lines and in-game tests show in Mechanic when it's installed. Players don't need it.

### Changed

- **New name: Standing Orders: Mail**, part of the Standing Orders suite (Faves is now Standing Orders: Quartermaster). The command is `/som` (`/mailall` is gone), and `/som mode faves` is now `/som mode marked`. The addon folder is now `StandingOrders_Mail`: delete the old `MailAll` folder. Your settings move over the first time it loads.

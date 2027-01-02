# CurseForge audit

Every change made to this project's CurseForge pages through the browser: the plan, the backup, the approvals, what was done and the review. Append only; entries are kept at least 2 weeks (wow-mod-seo `references/curseforge-ui.md` §5).

## 2026-12-19: gallery, description and listing settings (plan section 12)

- **Plan:** CurseForge update plan page, section 12 (project 1806477):
  - 12.1.1 delete gallery image `mailbox-png.png`
  - 12.1.2 delete gallery image `settings-png.png`
  - 12.1.3 delete gallery image `routes-png.png`
  - 12.1.4 delete gallery image `warning-png.png`
  - 12.2.1 upload `01 - mailbox.png`: title "Mail marked and Mail all", caption "Mail marked or Mail all: one click under the mailbox mails what you picked.", featured
  - 12.2.2 upload `02 - settings.png`: title "Settings", caption "Pick the bank alt from your own characters on this realm."
  - 12.2.3 upload `03 - routes.png`: title "Routes", caption "Route lockboxes, cloth and more straight to the alt who uses them."
  - 12.2.4 upload `04 - characters.png`: title "Your characters", caption "Every character Mail knows on this ruleset, with the bank alt marked; forget one you deleted."
  - 12.2.5 upload `05 - send-po.png`: title "Send PO", caption "Send PO: mail each crafter exactly what their Standing Orders: Professional list still needs."
  - 12.2.6 upload `06 - tour.gif`: title "The demo tour", caption "Settings, your characters, the not-your-alt warning and routes, from /som demo (made-up names)."
  - 12.2.7 upload `07 - warning.png`: title "Not your alt? A warning first", caption "A clear warning before you send to someone who isn't your alt."
  - 12.4.1 Relations: add Optional dependency Standing Orders: Custodian (project 1806484)
  - 12.4.2 Relations: add Optional dependency Standing Orders: Professional (project 1840688)
- **Approved:** 13 of 13 rows ticked on the plan page and "Proceed with UI driven update" clicked 2026-12-19 19:00 UTC (ticked content matched each row's hash). Then every row of sections 3-15 was approved in chat: "Ok all are approved, run them all then give me the validation page".
- **Backup:** `docs/curseforge-backup/2026-12-19/`: the live description, gallery (images, titles, captions, featured), relations and general settings as read at 19:52 UTC, before any change.
- **Done (2026-12-19, after the backup above; finished by 20:10 UTC):** signed in and on project 1806477 checked first; then:
  - 12.1.1-12.1.4 deleted 4
  - 12.2.1-12.2.7 uploaded 7; titles, captions, featured read back
  - 12.4.1-12.4.2 Custodian and Professional as Optional Dependencies; reload lists both
- **Not done:** nothing skipped.
- **Validation:** pending: the validation page, checked in incognito.

## 2026-12-20: GitHub social link and source (plan section 16)

- **Plan:** CurseForge update plan page, section 16 "GitHub links" (project 1806477): General → Social Links → Add Socials → Github: https://github.com/MatthewSokol/StandingOrders-Mail; Source → Source Code: GitHub, https://github.com/MatthewSokol/StandingOrders-Mail; Automatic Packaging stays "No automatic packaging". The repo was already public.
- **Approved:** all 15 rows of section 16 ticked and "Proceed with UI driven update" clicked 2026-12-20 17:58 UTC (ticked content matched each row's hash).
- **Backup:** `docs/curseforge-backup/2026-12-20/links.json`: social links and source settings as read at 17:58 UTC, before the change (no social links; source not public).
- **Done (2026-12-20, finished by 18:07 UTC):** sign-in checked first; social link added and General saved ("Changes saved successfully"); source set to GitHub with the repo URL and saved. Read back: social link GitHub (type 13) https://github.com/MatthewSokol/StandingOrders-Mail; source host GitHub, https://github.com/MatthewSokol/StandingOrders-Mail, no automatic packaging.
- **Not done:** nothing.
- **Validation:** pending: the validation page, checked in incognito.

## 2027-01-02: description and file relations (project 1806477)

- **Plan:** https://claude.ai/artifact/7HSTQCUjorZvWipuGTATEA, rows 3.1, 3.2, 3.3:
  - 3.1 replace the description
  - 3.2 Standing Orders: Custodian (1806484) as an Optional Dependency on file 1.0.0 (10428584)
  - 3.3 Standing Orders: Professional (1840688) the same way
- **Approved:** every row ticked and "Proceed with UI driven update" clicked 2027-01-02 02:16:09 UTC; what was ticked matched each row.
- **Backup:** `docs/curseforge-backup/2027-01-02/`: description, summary, relations and newest files, read 02:16:59 UTC, before any change.
- **Done (project id and sign-in checked first):**
  - 3.1 description saved and read back 02:25:29 UTC: 2974 words the same as `docs/curseforge-description.md` at c5561b5, 17 headings, no missing links.
  - 3.2 submitted and read back 02:26:42 UTC. Submitting the form re-saved its notes as HTML instead of Markdown; the words are unchanged.
  - 3.3 in the same save.
- **Not done:** nothing.
- **Public pages:** at 02:32 UTC, signed out, the description matched word for word and the relations page listed the new ones.
- **Validation:** https://claude.ai/artifact/PixM95DRUgK2aeUt25GbRp, section 4, pending the user's check.

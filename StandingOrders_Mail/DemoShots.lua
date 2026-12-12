-- Screenshot mode for the demo, development builds only: the TOC loads this file inside a
-- #@do-not-package@ block, release.ps1 and the packager leave it out, and tools/verify-zip.ps1 fails a zip
-- that has it. /som demo shots hides the DEMO marker and the tour panel for listing screenshots
-- (/som demo next still steps through). Players never see a demo without its marker.

local _, ns = ...

function ns.DemoShots()
  if not ns.demo then return ns.M.Print("Start the demo first (/som demo), then /som demo shots.") end
  ns.demoShots = not ns.demoShots
  if StandingOrdersMailTour then StandingOrdersMailTour:SetShown(not ns.demoShots) end
  ns.DemoMarks()
  ns.M.Print("Screenshot mode %s: the DEMO marker and tour panel are %s. Hide names before sharing a screenshot.",
    ns.demoShots and "on" or "off", ns.demoShots and "hidden" or "back")
end

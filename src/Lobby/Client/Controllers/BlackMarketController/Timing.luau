-- The lair's shows as the clock has them, for the pieces that must agree on them: Lair plays them, the screen stands
-- its cards aside for them, the controller times its camera and sounds by them.
local Timing = {}

-- A sale: she hauls the cocoon in for HAUL, then crosses her blades, which land CUT_AFTER into that clip (its Impact
-- marker); the weapon hangs in its light for SHOW and flies to its buyer over FLY.
Timing.HAUL = 1.15
Timing.CUT_AFTER = 0.85
Timing.SHOW = 1.25
Timing.FLY = 0.45
-- When, into a sale, the cocoon is cut open, and how long the whole of it runs.
Timing.CUT_AT = Timing.HAUL + Timing.CUT_AFTER
Timing.SALE = Timing.CUT_AT + Timing.SHOW + Timing.FLY

-- A restock: each old cocoon is reeled up REEL_GAP after the one before, over REEL; the new come down from DROP_AT
-- (her spit, the clip's marker), DROP_GAP apart, over DROP.
Timing.REEL_GAP = 0.11
Timing.REEL = 0.75
Timing.DROP_AT = 1.74
Timing.DROP_GAP = 0.16
Timing.DROP = 0.62
Timing.SPIN = Timing.DROP_AT + Timing.DROP_GAP * 5 + Timing.DROP + 0.4

return table.freeze(Timing)

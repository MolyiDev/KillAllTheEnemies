-- The market's shows as the clock has them, for the pieces that must agree on them: Lair plays them, Visit sends the
-- camera in and out by them, the screen stands its cards aside for them, the controller times its sounds by them.
local Timing = {}

-- Her clips and the held body's are made to these numbers (Assets/models/Bosses/Spider/anim/held_clips.json): change
-- both together.

-- In: her two pulls on a thread, her second pair shut on the body (GRAB), and the clip's end. A body that walks into the
-- mist is on her thread from the clip's start; one called in from the weapons screen is caught already flying, from
-- CALLED_FROM. The screen comes up a beat after the grab.
Timing.PULL = 0.1
Timing.PULL_AGAIN = 0.62
Timing.GRAB = 1.2
Timing.SNATCH = 3.1
Timing.CALLED_FROM = 0.5
Timing.SCREEN_AT = 1.45

-- An Offer: her blade has the line, and the stretch she holds it out over, again and again.
Timing.TOUCH = 0.36
Timing.HOLD_FROM = 0.9
Timing.HOLD_TO = 3.3

-- A sale: she hauls the cocoon up beside her face for HAUL and cuts it open at CUT_AT; the weapon rises in its light,
-- falls from FALL_AT into the body's hands at CATCH, goes up over its head, and is put away at AWAY_AT.
Timing.HAUL = 1.15
Timing.CUT_AT = 2
Timing.FALL_AT = 2.4
Timing.CATCH = 2.82
Timing.AWAY_AT = 3.95
Timing.SALE = 4.7
-- When the cards come back: the weapon has been held up.
Timing.SOLD = 4.2

-- A restock: the old cocoons go up with her blades from REEL_AT (the clip's Fling), REEL_GAP apart, over REEL; the new
-- come down from DROP_AT (her heave, its Drop), DROP_GAP apart, over DROP, each landing as a blade passes over it.
Timing.REEL_AT = 0.3
Timing.REEL_GAP = 0.05
Timing.REEL = 0.75
Timing.DROP_AT = 1.74
Timing.DROP_GAP = 0.16
Timing.DROP = 0.62
Timing.SPIN = Timing.DROP_AT + Timing.DROP_GAP * 5 + Timing.DROP + 0.4
-- The screen's new cards are dealt as the new cocoons come down, the old having left as theirs went up (REEL_AT).
Timing.DEALT = Timing.SPIN - 0.9

-- Out with nothing: weighed, thrown, down on the plaza. Out with a weapon: her line spat, the body off down it, down on
-- its feet. Each clip's length is Seconds. Both are played from From (her wind-up before it is cut: the camera backs out
-- of the door as she throws, and the body follows it out) at Speed, blended in from her Hold over SEND_BLEND (done before
-- her throw), and the body gets up from Done over Rise: off the floor leaning onto its feet, or out of its landing with
-- its weapon put away (STOW) as it does. BlackMarketService's FLING and SLIDE are these in its own seconds: change both
-- together.
Timing.SEND_BLEND = 0.4
Timing.FLING = table.freeze({ Go = 1.42, Land = 2.37, Seconds = 3, From = 0.95, Done = 2.85, Speed = 1, Rise = 0.75 })
Timing.SLIDE = table.freeze({
	Spit = 0.34,
	Go = 1.2,
	Land = 2.5,
	Seconds = 3.5,
	From = 0.3,
	Done = 3.05,
	Speed = 1.2,
	Rise = 0.6,
})
Timing.STOW = 0.5

return table.freeze(Timing)

--!nonstrict
-- How a small thing that is there on one page or pick and not on the next (a ?) comes and goes, 0 to 1 for its UIScale:
-- it grows in and shrinks out on the screens' own curves and seconds (ScreenMotion), never in a cut. Turned round half
-- way, it goes on from the size it has. What holds it hides it only once this is back at 0.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local vide = require(ReplicatedStorage.Packages.vide)
local Motion = require(script.Parent.Motion)
local ScreenMotion = require(script.Parent.ScreenMotion)
local UiClock = require(script.Parent.UiClock)

local Presence = {}

-- `isUp` whether it is there, `now` its screen's UI clock and `stir` what keeps that running for some seconds; it starts
-- in `delay` after `isUp` turns true. Gone as it is built, so one there from the start grows in too.
function Presence.Of(
	isUp: () -> boolean,
	now: () -> number,
	stir: (seconds: number) -> (),
	delay: number?
): () -> number
	local lead = delay or 0
	local gesture = vide.source({ IsIn = false, From = 0, At = -math.huge })
	local grown = vide.derive(function(): number
		local current = gesture()
		local seconds = if current.IsIn then ScreenMotion.Timing.DEAL else ScreenMotion.Timing.OUT
		local t = Motion.Progress(now(), current.At, seconds, if current.IsIn then lead else 0)
		if current.IsIn then return Motion.Lerp(current.From, 1, Motion.Decelerate(t)) end
		return current.From * (1 - Motion.Accelerate(t))
	end)
	vide.effect(function()
		local isIn = isUp()
		vide.untrack(function()
			if gesture().IsIn == isIn then return end
			gesture({ IsIn = isIn, From = grown(), At = UiClock.Now() })
			stir(lead + ScreenMotion.Timing.DEAL + 0.1)
		end)
	end)

	return grown
end

return Presence

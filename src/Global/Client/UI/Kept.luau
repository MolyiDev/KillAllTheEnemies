-- A big screen's content, built the first time it comes up and kept from then on: its ScreenGui is switched off while it
-- is shut (Enabled = isDrawn, the owner's). Built again on every open, the shop's 6,400 objects were a 140 ms frame as it
-- opened and two of 60 as it shut, on a PC (performance/bench). Only for a screen whose pieces read when it opened off
-- its state (ToggledAt, IsOpen) and whose clocks stop while it is shut; what it must decide anew on each open it does in
-- an effect on IsOpen, never as it is built.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local vide = require(ReplicatedStorage.Packages.vide)
local UiClock = require(script.Parent.UiClock)

local source = vide.source

local Kept = {}

-- The content `build` returns (a list of pieces), for a frame's children. `version`, read as the screen comes up: what
-- it was built for, and once it is another (the shop's offers changed) the content is built again.
function Kept.Show(isDrawn: () -> boolean, build: () -> { any }, version: (() -> any)?): () -> any
	-- Which of the switch's two builds is up: the same content, in turns.
	local turn = source(nil :: number?)
	local wasDrawn = false
	local builtFor: any = nil
	vide.effect(function()
		local isUp = isDrawn()
		vide.untrack(function()
			local isComing = isUp and not wasDrawn
			wasDrawn = isUp
			if not isComing then return end
			local wanted = if version then version() else nil
			local last = turn()
			if last and wanted == builtFor then return end
			builtFor = wanted
			turn(if last == 1 then 2 else 1)
		end)
	end)

	local function made(): { any }
		local pieces = build()
		-- vide unparents what a branch returned after its cleanup, and a destroyed instance's Parent is locked.
		vide.cleanup(function()
			for _, piece in pieces do
				if typeof(piece) == "Instance" then task.defer(piece.Destroy, piece) end
			end
		end)
		return pieces
	end

	return vide.switch(turn)({ made, made })
end

-- How long after the last one asked for the pieces put off start being built: a screen's way in is over.
local SOON_SECONDS = 0.35
-- The pieces put off, built one a UI step in the order they were asked for.
local waiting: { () -> () } = {}
local startsAt = -math.huge

local function buildNext(now: number): boolean
	if now >= startsAt then
		local build = table.remove(waiting, 1)
		if build then build() end
	end

	return #waiting > 0
end

-- A piece out of sight as its screen comes up (a card below the window, a tab not picked), for a frame's children:
-- built a moment later, so the open's frame builds only what it shows, or at once when `isWanted`.
function Kept.Soon(build: () -> any, isWanted: () -> boolean): () -> any
	local isBuilt = source(false)
	vide.effect(function()
		if not isWanted() then return end
		vide.untrack(function()
			isBuilt(true)
		end)
	end)
	if not vide.untrack(isBuilt) then
		startsAt = UiClock.Now() + SOON_SECONDS
		table.insert(waiting, function()
			isBuilt(true)
		end)
		if #waiting == 1 then UiClock.Wake(buildNext) end
	end

	return vide.show(isBuilt, build)
end

return Kept

-- A big screen's content, built the first time it comes up and kept from then on: its ScreenGui is switched off while it
-- is shut (Enabled = isDrawn, the owner's). Built again on every open, the shop's 6,400 objects were a 140 ms frame as it
-- opened and two of 60 as it shut, on a PC (performance/bench). Only for a screen whose pieces read when it opened off
-- its state (ToggledAt, IsOpen) and whose clocks stop while it is shut; what it must decide anew on each open it does in
-- an effect on IsOpen, never as it is built.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local vide = require(ReplicatedStorage.Packages.vide)
local LoadingGate = require(script.Parent.LoadingGate)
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

-- How long after the loading screen starts lifting the shut screens start being built, and the least time left between
-- two of them. A slow device is left longer: AHEAD_GAP_SHARE times what the last one held its frame.
local AHEAD_SECONDS = 1.5
local AHEAD_GAP_SECONDS = 0.2
local AHEAD_GAP_SHARE = 2
-- The pieces of shut screens not built yet, in the order they were asked for.
local ahead: { { IsBuilt: (boolean?) -> boolean } } = {}
local nextAheadAt = math.huge

local function buildAhead(now: number): boolean
	if now < nextAheadAt then return true end
	while #ahead > 0 do
		local piece = table.remove(ahead, 1) :: { IsBuilt: (boolean?) -> boolean }
		-- Opened meanwhile: built already, and no turn is spent on it.
		if vide.untrack(piece.IsBuilt) then continue end
		local from = os.clock()
		piece.IsBuilt(true)
		nextAheadAt = UiClock.Now() + math.max(AHEAD_GAP_SECONDS, (os.clock() - from) * AHEAD_GAP_SHARE)
		break
	end

	return #ahead > 0
end

LoadingGate.OnLifted(function()
	nextAheadAt = UiClock.Now() + AHEAD_SECONDS
	if #ahead > 0 then UiClock.Wake(buildAhead) end
end)

-- Whether a piece has been wanted yet, for good from then on: what is seldom opened (the settings, ORDERS), or a row a
-- list has not scrolled to, is never built for a player who never comes to it.
function Kept.Opened(isWanted: () -> boolean): vide.Source<boolean>
	local isBuilt = source(false)
	vide.effect(function()
		if not isWanted() then return end
		vide.untrack(function()
			isBuilt(true)
		end)
	end)

	return isBuilt
end

-- Whether a shut screen's piece is due: as it is first wanted, or on its turn once the loading screen has lifted. Never
-- while it is up: every shut screen built at the join held a phone's loading screen (UI.md, "The loading screen").
function Kept.Due(isWanted: () -> boolean): () -> boolean
	local isBuilt = Kept.Opened(isWanted)
	if not vide.untrack(isBuilt) then
		table.insert(ahead, { IsBuilt = isBuilt })
		if #ahead == 1 and LoadingGate.IsLifted then UiClock.Wake(buildAhead) end
	end

	return isBuilt
end

-- A shut screen's piece, for a frame's children, built when it is due and kept from then on.
function Kept.Later(build: () -> any, isWanted: () -> boolean): () -> any
	return vide.show(Kept.Due(isWanted), build)
end

-- A shut screen whole, its ScreenGui with it: `vide.mount` as it is due. What the build hands its controller (a glyph
-- to fly Gems to, a payout's layer) is nil until then. `isOnOpen`: only as it is first opened, never on a turn.
function Kept.Mount(build: () -> any, parent: Instance, isWanted: () -> boolean, isOnOpen: boolean?)
	vide.root(function()
		local isDue = if isOnOpen then Kept.Opened(isWanted) else Kept.Due(isWanted)
		vide.effect(function()
			if not isDue() then return end
			vide.untrack(function()
				vide.mount(build, parent)
			end)
		end)
	end)
end

return Kept

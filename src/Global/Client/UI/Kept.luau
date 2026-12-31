-- A big screen's content, built the first time it comes up and kept from then on: its ScreenGui is switched off while it
-- is shut (Enabled = isDrawn, the owner's). Built again on every open, the shop's 6,400 objects were a 140 ms frame as it
-- opened and two of 60 as it shut, on a PC (performance/bench). Only for a screen whose pieces read when it opened off
-- its state (ToggledAt, IsOpen) and whose clocks stop while it is shut; what it must decide anew on each open it does in
-- an effect on IsOpen, never as it is built.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local vide = require(ReplicatedStorage.Packages.vide)
local Breath = require(script.Parent.Breath)
local LoadingGate = require(script.Parent.LoadingGate)
local UiClock = require(script.Parent.UiClock)
local frameLabel = require(script.Parent.Parent.Utils.frameLabel)

local source = vide.source

local Kept = {}

local queueAhead: (isBuilt: (boolean?) -> boolean, isFirst: boolean?, isSliced: boolean?) -> ()
local finish: () -> ()

-- The content `build` returns (a list of pieces), for a frame's children. `version`, read as the screen comes up: what
-- it was built for, and once it is another (the shop's offers changed) the content is built again. `isAhead`: built on
-- its turn once the loading screen has lifted (Kept.Due), if it has not come up before, and again while it is shut as its
-- version changes, never in the frame it opens: for a screen most open. A source in its place: not ahead until it is true,
-- for a version still waiting on an answer (the shop's prices), or what was built would be thrown away as it comes.
function Kept.Show(
	isDrawn: () -> boolean,
	build: () -> { any },
	version: (() -> any)?,
	isAhead: (boolean | () -> boolean)?
): () -> any
	-- Which of the switch's two builds is up: the same content, in turns.
	local turn = source(nil :: number?)
	local wasDrawn = false
	local builtFor: any = nil
	vide.effect(function()
		local isUp = isDrawn()
		if isUp then finish() end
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
	if isAhead then
		-- On its turn, from outside every effect: one that built it would run again half way through (Breath).
		local function buildNow(isTurn: boolean?): boolean
			if not isTurn or isDrawn() then return false end
			local wanted = if version then version() else nil
			local last = turn()
			if last and wanted == builtFor then return false end
			builtFor = wanted
			turn(if last == 1 then 2 else 1)
			return true
		end
		vide.effect(function()
			if version then version() end
			if type(isAhead) == "function" and not isAhead() then return end
			vide.untrack(function()
				queueAhead(buildNow, true, true)
			end)
		end)
	end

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

-- How much of a frame the pieces built in turn may take, past the first of them.
local TURN_SECONDS = 0.005
-- And under the loading screen, whose frames are few and long (0.6 s each on a phone, a card 30 ms): a card a frame, what
-- the lobby opens on came up to 3 s after it had lifted.
local LOADING_TURN_SECONDS = 0.1
type TTurn = {
	IsBuilt: (boolean?) -> boolean,
	IsWanted: () -> boolean,
	IsWaiting: boolean,
	IsAhead: boolean,
	-- Built a few milliseconds a frame (Breath): only where nothing but `build` hangs on its turn.
	IsSliced: boolean?,
}
-- The pieces waiting their turn, in the order they were asked for.
local turns: { TTurn } = {}
local inTurn: (isWanted: (() -> boolean)?, isSliced: boolean?) -> () -> boolean
local turning: RBXScriptConnection? = nil
-- A screen is up: the shut ones wait (Kept.Hold).
local isHeld = false
-- A shut screen is being built ahead of its open: the pieces it is made with (IsAhead) are taken a gap apart while no
-- screen is up, TURN_GAP_SHARE times what the last held its frame. One every frame, they were 20 ms of a phone's frames
-- for the lobby's first half minute.
local isBuildingAhead = false
local TURN_GAP_SHARE = 4
local nextTurnAt = 0
-- The piece half built (Breath), and what takes it on every frame until it is done.
local halfBuilt: any = nil
local goingOn: RBXScriptConnection? = nil

local function goOn()
	isBuildingAhead = true
	local isFine, isDone = pcall(Breath.GoOn)
	isBuildingAhead = false
	if isFine and not isDone then return end
	halfBuilt = nil
	if goingOn then goingOn:Disconnect() end
	goingOn = nil
	if not isFine then error(isDone, 0) end
end

-- Builds a shut screen's piece, or starts to: whether it is done.
local function buildShut(piece: { IsBuilt: (boolean?) -> boolean, IsSliced: boolean? }): boolean
	isBuildingAhead = true
	local isFine, isDone = pcall(function(): boolean
		if not piece.IsSliced or isHeld then
			piece.IsBuilt(true)
			return true
		end
		return Breath.Start(function()
			piece.IsBuilt(true)
		end)
	end)
	isBuildingAhead = false
	if not isFine then error(isDone, 0) end
	if not isDone then
		halfBuilt = piece
		goingOn = goingOn or RunService.PreRender:Connect(frameLabel("Kept.GoOn", goOn))
	end
	return isDone
end

-- The rest of the piece half built, now: whatever is wanted at once, or about to be destroyed, may be it.
function finish()
	if halfBuilt == nil then return end
	halfBuilt = nil
	if goingOn then goingOn:Disconnect() end
	goingOn = nil
	local wasAhead = isBuildingAhead
	isBuildingAhead = true
	local isFine, problem = pcall(Breath.Finish)
	isBuildingAhead = wasAhead
	if not isFine then error(problem, 0) end
end

-- The place in line of the piece to build now: what is on show passes what is not.
local function nextTurn(isGapOver: boolean): number?
	if isHeld or isGapOver then return if turns[1] then 1 else nil end
	for index, piece in turns do
		if not piece.IsAhead then return index end
	end
	return nil
end

local function buildTurns()
	local from = os.clock()
	-- One is half built: a shut screen's next waits for it.
	local isGapOver = from >= nextTurnAt and not halfBuilt
	local share = if LoadingGate.IsLifted then TURN_SECONDS else LOADING_TURN_SECONDS
	while os.clock() - from < share do
		local at = nextTurn(isGapOver)
		if not at then break end
		local piece = table.remove(turns, at) :: TTurn
		piece.IsWaiting = false
		-- Scrolled past before its turn: asked for again as it comes back.
		if not vide.untrack(piece.IsWanted) then continue end
		if not piece.IsAhead then
			piece.IsBuilt(true)
		elseif not buildShut(piece) then
			break
		end
	end
	if isGapOver then
		local now = os.clock()
		nextTurnAt = now + (now - from) * TURN_GAP_SHARE
	end
	if #turns > 0 or not turning then return end
	turning:Disconnect()
	turning = nil
end

-- Whether one of many alike (a page's cards, a list's rows) has had its turn to be built: those wanted at once are built
-- a few a frame, in the order they were made, where a whole page of cards held a phone for a second. `isWanted`: only
-- once it is (a row near its window), and always when left out.
function Kept.InTurn(isWanted: (() -> boolean)?): () -> boolean
	return inTurn(isWanted, nil)
end

function inTurn(isWanted: (() -> boolean)?, isSliced: boolean?): () -> boolean
	local isBuilt = source(false)
	local piece: TTurn = {
		IsBuilt = isBuilt,
		IsWanted = isWanted or function(): boolean
			return true
		end,
		IsWaiting = false,
		IsAhead = isBuildingAhead,
		IsSliced = isSliced,
	}
	vide.effect(function()
		if not piece.IsWanted() or piece.IsWaiting or vide.untrack(isBuilt) then return end
		piece.IsWaiting = true
		table.insert(turns, piece)
		turning = turning or RunService.PreRender:Connect(frameLabel("Kept.InTurn", buildTurns))
	end)
	-- Its page gone before its turn came.
	vide.cleanup(function()
		if halfBuilt == piece then finish() end
		local at = if piece.IsWaiting then table.find(turns, piece) else nil
		if at then table.remove(turns, at) end
	end)

	return isBuilt
end

-- A part of a page built as it is picked (a class's panel), for a frame's children: on its turn, in the order they are
-- given, the first in the same frame. Whole, such a panel was a 320 ms frame on a phone at every pick. What comes in on
-- a wave is given in the wave's order; a part read by others (a list it fills) is asked for only once it is there.
-- `isWanted`: not before it is, for what may wait for the rest.
function Kept.Part(build: () -> any, isWanted: (() -> boolean)?): () -> any
	return vide.show(inTurn(isWanted, true), build)
end

-- How long after the loading screen starts lifting the shut screens start being built, and the least time left between
-- two turns. A slow device is left longer: AHEAD_GAP_SHARE times what the last turn held its frame. Small pieces share a
-- turn, AHEAD_TURN_SECONDS of them; a large one has its own, so a heavy screen is given to the line in parts.
local AHEAD_SECONDS = 1.5
local AHEAD_GAP_SECONDS = 0.2
local AHEAD_GAP_SHARE = 2
local AHEAD_TURN_SECONDS = 0.003
-- The pieces of shut screens not built yet, in the order they were asked for.
type TAhead = { IsBuilt: (boolean?) -> boolean, IsSliced: boolean? }
local ahead: { TAhead } = {}
local nextAheadAt = math.huge
-- How many at the head of them are there before the rest: the pieces of a screen most players open.
local firstCount = 0

local function buildAhead(now: number): boolean
	if isHeld then return false end
	if now < nextAheadAt or halfBuilt then return true end
	local from = os.clock()
	while #ahead > 0 and os.clock() - from < AHEAD_TURN_SECONDS do
		local piece = table.remove(ahead, 1) :: TAhead
		firstCount = math.max(firstCount - 1, 0)
		-- One opened meanwhile is built already.
		if not vide.untrack(piece.IsBuilt) and not buildShut(piece) then break end
	end
	nextAheadAt = UiClock.Now() + math.max(AHEAD_GAP_SECONDS, (os.clock() - from) * AHEAD_GAP_SHARE)

	return #ahead > 0
end

LoadingGate.OnLifted(function()
	nextAheadAt = UiClock.Now() + AHEAD_SECONDS
	if #ahead > 0 then UiClock.Wake(buildAhead) end
end)

-- The shut screens' pieces wait while a screen is up, and go on a moment after it shuts: a phone's first screen opened
-- against them, 80 to 160 ms of every fourth frame (2026-12-25, phone-r5-open1). What it wants itself is never held.
function Kept.Hold(isOn: boolean)
	if isHeld == isOn then return end
	isHeld = isOn
	if isOn then finish() end
	if isOn or #ahead == 0 or not LoadingGate.IsLifted then return end
	nextAheadAt = UiClock.Now() + AHEAD_SECONDS
	UiClock.Wake(buildAhead)
end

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

-- Puts a piece last in the line of those built once the loading screen has lifted, or (`isFirst`) before all but others
-- asked for so.
function queueAhead(isBuilt: (boolean?) -> boolean, isFirst: boolean?, isSliced: boolean?)
	local piece: TAhead = { IsBuilt = isBuilt, IsSliced = isSliced }
	if isFirst then
		firstCount += 1
		table.insert(ahead, firstCount, piece)
	else
		table.insert(ahead, piece)
	end
	-- Its screen built again before its turn came (the shop's cards, as its prices arrive).
	vide.cleanup(function()
		if halfBuilt == piece then finish() end
		local at = table.find(ahead, piece)
		if not at then return end
		table.remove(ahead, at)
		if at <= firstCount then
			firstCount -= 1
		end
	end)
	if #ahead == 1 and LoadingGate.IsLifted then UiClock.Wake(buildAhead) end
end

-- Whether a shut screen's piece is due: as it is first wanted, or on its turn once the loading screen has lifted. Never
-- while it is up: every shut screen built at the join held a phone's loading screen (UI.md, "The loading screen").
function Kept.Due(isWanted: () -> boolean, isFirst: boolean?): () -> boolean
	return due(isWanted, isFirst, nil)
end

function due(isWanted: () -> boolean, isFirst: boolean?, isSliced: boolean?): () -> boolean
	local isBuilt = Kept.Opened(isWanted)
	if not vide.untrack(isBuilt) then queueAhead(isBuilt, isFirst, isSliced) end

	return isBuilt
end

-- A shut screen's piece, for a frame's children, built when it is due and kept from then on.
function Kept.Later(build: () -> any, isWanted: () -> boolean): () -> any
	return vide.show(due(isWanted, false, true), build)
end

-- One of a kept screen's many pieces (the shop's cards), for a frame's children: built on its turn once the loading
-- screen has lifted, as Later's are, but those wanted before it (in the window as the screen opens) a few a frame.
function Kept.LaterInTurn(build: () -> any, isWanted: () -> boolean): () -> any
	local isBuilt = inTurn(isWanted, true)
	queueAhead(isBuilt :: any, true, true)

	return vide.show(isBuilt, build)
end

-- A shut screen whole, its ScreenGui with it: `vide.mount` as it is due. What the build hands its controller (a glyph
-- to fly Gems to, a payout's layer) is nil until then. `isOnOpen`: only as it is first opened, never on a turn.
function Kept.Mount(build: () -> any, parent: Instance, isWanted: () -> boolean, isOnOpen: boolean?)
	vide.root(function()
		local isDue = if isOnOpen then Kept.Opened(isWanted) else due(isWanted, false, true)
		vide.effect(function()
			if not isDue() then return end
			vide.untrack(function()
				vide.mount(build, parent)
			end)
		end)
	end)
end

return Kept

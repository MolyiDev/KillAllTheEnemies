-- The cosmetic boxes on this client (BoxesCore; BoxesService draws and pays): the big one in the plaza (Stand), the
-- player's own box and the camera on it (Stage), and the screen over that (Screen). A press asks for the opening, and
-- everything it plays is worked out from the answer (Plan).
--
-- The server's answer comes in the frame of the profile it changed: the counters, what is owned and the bar stay as
-- they were until the show gets there, and what is paid back is let through a Gem at a time as each lands.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterPlayer = game:GetService("StarterPlayer")
local Workspace = game:GetService("Workspace")
local Ignis = require(ReplicatedStorage.Packages.Ignis)
local vide = require(ReplicatedStorage.Packages.vide)
local NetworkMeta = require(StarterPlayer.StarterPlayerScripts.GlobalClient.NetworkMeta)
-- Through PlayerScripts, the copy that runs: requiring the StarterPlayer one would load a second controller.
local GamepadController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.GamepadController)
local ProfileController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.ProfileController)
local PromptController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.PromptController)
local EquipmentController = require(script.Parent.EquipmentController)
local LobbyController = require(script.Parent.LobbyController)
local ShopController = require(script.Parent.ShopController)
local Kept = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Kept)
local Motion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Motion)
local Reveal = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Reveal)
local Theme = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Theme)
local UiClock = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.UiClock)
local BoxesCore = require(ReplicatedStorage.GlobalShared.Core.BoxesCore)
local DataCore = require(ReplicatedStorage.GlobalShared.Core.DataCore)
local EquipmentCore = require(ReplicatedStorage.GlobalShared.Core.EquipmentCore)
local SoundsCore = require(ReplicatedStorage.GlobalShared.Core.SoundsCore)
local TData = require(ReplicatedStorage.Types.TData)
local TProfile = require(ReplicatedStorage.Types.TProfile)
local Crowd = require(script.Crowd)
local Items = require(script.Items)
local Mythic = require(script.Mythic)
local Plan = require(script.Plan)
local Screen = require(script.Screen)
local Stage = require(script.Stage)
local Stand = require(script.Stand)
local Types = require(script.Types)
local boxShow = require(script.Parent.Parent.Utils.cosmeticBox.boxShow)
local boxSnack = require(script.Parent.Parent.Utils.cosmeticBox.boxSnack)
local cosmeticBox = require(script.Parent.Parent.Utils.cosmeticBox)
local frameLabel = require(StarterPlayer.StarterPlayerScripts.GlobalClient.Utils.frameLabel)
local uiSounds = require(StarterPlayer.StarterPlayerScripts.GlobalClient.Utils.uiSounds)
local warmAssets = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.warmAssets)

local ServerNetworkBoxes = NetworkMeta.Server.Boxes
local ClientNetworkBoxes = NetworkMeta.Client.Boxes
local ClientNetworkEquipment = NetworkMeta.Client.Equipment
local LocalPlayer = Players.LocalPlayer
local source = vide.source

local Tune = table.freeze({
	DESIGN = Vector2.new(1920, 1080),
	DISPLAY_ORDER = 5,
	-- An opening the server never answered is given up after this long.
	ANSWER_TIMEOUT = 6,
	-- EXIT takes no press for this long after it is back: the last of a run of presses on SKIP never leaves the box.
	EXIT_GUARD = 0.5,
	-- SKIP on what is still inside does nothing this close to the best one's coming, nor on a prize not read for this
	-- long.
	CUT_LEAST = 0.2,
	READ_LEAST = 0.35,
	-- The Gems paid leave the counter over this long.
	SPEND = 0.7,
	-- While it waits it grumbles this often (seconds).
	IDLE_MIN = 7,
	IDLE_MAX = 13,
	-- Landings closer than this are one sound.
	LAND_GAP = 0.05,
	-- The counters are the profile's own again this long after the last Gem landed.
	PAID_OVER = 0.5,
})
-- Offers of the shop's (ShopCore).
local SKIP_PASS = "BoxSkip"
local FIRST_PACK = "Snacks3"
local SOUNDS = "Lobby.MonsterBox"
-- The cue that is the prize's own reward, by its rarity.
local REWARD = "Reward"
-- The box's moments heard by their number, each its own take; those by a rarity or as they are, and those that are the
-- game's own.
local NUMBERED =
	table.freeze({ Bite = true, Land = true, Chew = true, Tosses = true, Down = true, BoneLand = true, Thump = true })
local BY_RARITY = table.freeze({ Hic = true, Hold = true, Spit = true })
local HIGHER =
	table.freeze({ Common = 1, Rare = 1.06, Epic = 1.12, Legendary = 1.18, Mythic = 1.24 } :: { [string]: number })

local BoxesController = {}

local state: Types.TBoxesState = {
	Scale = source(1),
	Now = source(UiClock.Now()),
	IsOpen = source(false),
	ToggledAt = source(-math.huge),
	IsIn = source(false),
	InAt = source(math.huge),
	Gems = source(0),
	Snacks = source(0),
	Owned = source({} :: { [number]: boolean }),
	Save = source(BoxesCore.Empty()),
	Chances = source({} :: { number }),
	IsComplete = source(false),
	IsRestricted = source(true),
	Count = source(1),
	IsMenuOpen = source(false),
	MenuAt = source(-math.huge),
	Opening = source(nil :: Types.TOpening?),
	IsAsking = source(false),
	RefusedAt = source(-math.huge),
	HasSkip = source(false),
	SkipPrice = function(): number
		return ShopController.PriceOf(SKIP_PASS)
	end,
	IsSkipSold = function(): boolean
		return ShopController.IsOffering(SKIP_PASS)
	end,
	IsSkipOn = source(false),
	IsSnackSold = function(): boolean
		return ShopController.IsShowing(FIRST_PACK)
	end,
	WornAt = source(-math.huge),
}

local stir = UiClock.Motion(state.Now)
local random = Random.new()

-- The box on the stand, how its screen draws it, and what the server last said this player holds.
local box: TData.TBox? = nil
local looks: { { string } } = {}
local told: { Free: number, Bought: number, Saves: { [number]: TProfile.TBoxSave } } =
	{ Free = 0, Bought = 0, Saves = {} }
local askedAt = math.huge
-- The opening's own sounds past the box's (cards, rewards), in order, and the next of them; the Gems landed and heard.
local cues: { { At: number, Sound: string } } = {}
local nextCue = 1
local heardLanded, heardLandAt = 0, 0
-- Whether what the show held back is let through.
local isSettled = true
local idleAt = math.huge
-- The shop was opened from here: its EXIT comes back.
local isShopping = false

-- What the server says this player holds, put on the screen: outside an opening, or once its show gets there.
local function settle()
	local shown = box
	if not shown then return end
	local owned: { [string]: boolean } = {}
	local whole: { [number]: boolean } = {}
	for index, prize in shown.Prizes do
		local missing = 0
		for _, name in prize.Looks do
			if EquipmentController.Owns(EquipmentCore.LookByName[name]) then
				owned[name] = true
			else
				missing += 1
			end
		end
		if missing == 0 then whole[index] = true end
	end
	local save = told.Saves[shown.Id] or BoxesCore.Empty()
	vide.batch(function()
		state.Owned(whole)
		state.Save(save)
		state.Chances(BoxesCore.Chances(shown, looks, save, owned))
		state.IsComplete(BoxesCore.IsComplete(looks, owned))
	end)
end

-- The Gems as the lobby counts them: a prize not flown into its counter yet is held back here too, never below 0 (more
-- can be held than is left after a purchase).
local function shownGems(): number
	return math.max(ProfileController.Gems - LobbyController.State.GemsHeld(), 0)
end

local function heldSnacks(): number
	return BoxesCore.SnacksOf(told, state.IsRestricted())
end

-- ============================== What is heard ==============================

-- The bag and the name of a box's cue.
local function cueOf(what: string, which: (string | number)?): (string, string)
	if what == "Land" and which == 5 then return SOUNDS, "LandMythic" end
	if NUMBERED[what] and which then return `{SOUNDS}.{what}`, `{what}{which}` end
	if BY_RARITY[what] then return SOUNDS, `{what}{which}` end
	return SOUNDS, what
end

boxShow.Cue = function(from: any, what: string, which: (string | number)?)
	-- Another player's, out in the plaza.
	local isTheirs = Crowd.IsTheirs(from)
	if isTheirs then
		if what == "Feed" then return end
		local group, name = cueOf(what, which)
		SoundsCore.PlayWorldNamed(group, name, from.At.Position)
		return
	end

	if not state.IsOpen() then return end
	if what == "Feed" then
		uiSounds.Play("GemBurst")
		return
	end
	local group, name = cueOf(what, which)
	SoundsCore.PlayUINamed(group, name, if what == "Pop" then HIGHER[which :: string] else nil)
end

-- The game's own sounds for what comes out of the box: a card landing, the prize's reward, the Mythic's stamp and
-- pieces.
local function writeCues(opening: Types.TOpening)
	table.clear(cues)
	local function add(at: number, sound: string)
		table.insert(cues, { At = at, Sound = sound })
	end
	local outAt = opening.Beats.OutAt
	if opening.IsSkipped then
		-- (All of them land at once: three are heard as many.)
		for index = 0, math.min(#opening.Draws, 3) - 1 do
			add(outAt + Plan.DEALT + 0.12 * index, "Deal")
		end
		add(outAt + Plan.DEALT, REWARD)
	else
		for _, at in if opening.IsDealt then opening.Beats.Spits else {} do
			add(at + Plan.DEALT, "Deal")
		end
		add(Reveal.Times(outAt, opening.Best.Item.Rarity).ArriveAt, REWARD)
	end
	if opening.IsSet then
		local struckAt = Reveal.Times(outAt, opening.Best.Item.Rarity).ArriveAt
		local At = Mythic.At
		add(struckAt + At.STAMP, "Stamp")
		for index in opening.Best.Looks do
			add(struckAt + At.PIECE + At.PIECE_STEP * (index - 1) + At.PIECE_FLY, "Deal")
		end
	end
	if opening.IsBroken then add(opening.HomeAt + 0.05, "GemBurst") end
	table.sort(cues, function(a, b): boolean
		return a.At < b.At
	end)

	-- Written again by SKIP: what is past was heard.
	local t = UiClock.Now() - opening.PressedAt
	nextCue = 1
	while cues[nextCue] and cues[nextCue].At < t do
		nextCue += 1
	end
end

-- The cues due by `t`.
local function hearCues(opening: Types.TOpening, t: number)
	while cues[nextCue] and cues[nextCue].At <= t do
		local sound = cues[nextCue].Sound
		nextCue += 1
		if sound == REWARD then
			uiSounds.Reward(opening.Best.Item.Rarity :: any)
		else
			uiSounds.Play(sound :: any)
		end
	end
end

-- ============================== An opening ==============================

local function refuse()
	state.RefusedAt(UiClock.Now())
	uiSounds.Play("Back")
end

-- The Gems and snacks as the show has them at `t`.
local function count(opening: Types.TOpening, t: number)
	local gone = Motion.Out(Motion.Progress(t, 0.02, Tune.SPEND))
	state.Gems(opening.GemsBefore - math.round(opening.Gems * gone) + Plan.PaidBack(opening, t))
	if opening.Snacks == 0 then return end
	local thrown = if t >= 0 then opening.Snacks else 0
	local feast = opening.Beats.Feast
	if feast then
		thrown = 0
		for _, inAt in feast.Ins do
			if t >= inAt - boxSnack.Tune.DROP then
				thrown += 1
			end
		end
		thrown = math.round(opening.Snacks * thrown / #feast.Ins)
	end
	state.Snacks(opening.SnacksBefore - thrown)
end

local function hearGems(opening: Types.TOpening, t: number, now: number)
	local landed = 0
	for index, draw in opening.Draws do
		if draw.Back > 0 then
			landed += Plan.Landed(opening, index, t)
		end
	end
	if landed <= heardLanded or now - heardLandAt < Tune.LAND_GAP then return end
	heardLanded = landed
	heardLandAt = now
	uiSounds.Land("GemLand", math.min(landed, 12) - 1)
end

local function isOver(opening: Types.TOpening, now: number): boolean
	return now - opening.PressedAt >= opening.BackAt
end

local function show(opening: Types.TOpening)
	Plan.Fill(opening, if opening.Snacks > 0 then #opening.Draws else 0)
	writeCues(opening)
	state.Opening(opening)
end

local function answer(results: { any }, snacks: number, gems: number)
	state.IsAsking(false)
	askedAt = math.huge
	local shown = box
	if not shown or not state.IsOpen() then return end
	if #results == 0 then
		refuse()
		return
	end

	local draws: { Types.TDraw } = {}
	local won: { EquipmentCore.TLook } = {}
	for index, result in results do
		local prize = shown.Prizes[result.Prize]
		local ids = {}
		for place, look in result.Looks do
			local got = EquipmentCore.LookByName[prize.Looks[look]]
			ids[place] = got.Id
			table.insert(won, got)
		end
		local given = if prize.IsOneLook and result.Looks[1] then prize.Looks[result.Looks[1]] else nil
		draws[index] = {
			Place = result.Prize,
			Item = Items.Of(prize, given),
			IsNew = #ids > 0,
			Back = result.Back,
			Looks = ids,
		}
	end
	-- Here by the time WEAR IT can be pressed.
	warmAssets.Animals(won)
	Plan.Order(draws)
	local best = draws[#draws].Item.Rarity
	local opening = {
		PressedAt = UiClock.Now(),
		Draws = draws,
		Snacks = snacks,
		Gems = gems,
		GemsBefore = state.Gems(),
		SnacksBefore = state.Snacks(),
		Before = state.Save(),
		After = told.Saves[shown.Id] or BoxesCore.Empty(),
		-- A Legendary has its whole moment even with AUTO SKIP on.
		IsSkipped = state.HasSkip() and state.IsSkipOn() and best ~= "Legendary" and best ~= "Mythic",
	} :: any
	isSettled = false
	heardLanded, heardLandAt = 0, 0
	idleAt = math.huge
	show(opening)
end

local function feed()
	local shown = box
	local now = UiClock.Now()
	local last = state.Opening()
	if not shown or not state.IsIn() or state.IsAsking() or (last and not isOver(last, now)) then return end
	state.IsMenuOpen(false)
	if state.IsComplete() then
		refuse()
		return
	end
	-- Asked here first only to answer at once: the server asks it again.
	local cost = BoxesCore.CostOf(shown, state.Count(), heldSnacks(), ProfileController.Gems, state.IsRestricted())
	if not cost then
		refuse()
		return
	end
	state.IsAsking(true)
	askedAt = now
	ClientNetworkBoxes.Open.Fire(shown.Id, state.Count())
end

-- What the server would answer with the prizes at `places` (the box's own), one given as below 0 owned already.
local function answerOf(shown: TData.TBox, places: { number }): { any }
	local results = table.create(#places)
	for index, place in places do
		local prize = shown.Prizes[math.abs(place)]
		local given = {}
		for look in if place > 0 then prize.Looks else {} do
			if look == 1 or not prize.IsOneLook then table.insert(given, look) end
		end
		results[index] = {
			Prize = math.abs(place),
			Looks = given,
			Back = if place > 0 then 0 else BoxesCore.BACK[prize.Rarity],
		}
	end
	return results
end

-- For the benchmark and the probes: the screen shows an opening of the prizes at `places`, fed `snacks` or paid `gems`,
-- with nothing opened or paid.
function BoxesController.BenchOpen(places: { number }, snacks: number, gems: number)
	local shown = box
	if not shown then return end
	local results = answerOf(shown, places)
	vide.batch(function()
		answer(results, snacks, gems)
	end)
end

-- What is still inside comes out at once; pressed on the prize being shown, that is put away.
local function skip()
	local opening = state.Opening()
	if not opening then return end
	if not state.HasSkip() then
		-- The show goes on behind Roblox's dialog; bought, it works from the next press.
		ShopController.Buy(SKIP_PASS)
		return
	end
	local t = UiClock.Now() - opening.PressedAt
	local outAt = opening.Beats.OutAt
	local cut = table.clone(opening)
	if t < outAt - Tune.CUT_LEAST and not opening.CutAt then
		cut.CutAt = t
	elseif t > outAt + Tune.READ_LEAST and t < opening.HomeAt then
		cut.ReadAt = t
	else
		return
	end
	show(cut)
end

local function wear()
	local opening = state.Opening()
	if not opening or #opening.Best.Looks == 0 or state.WornAt() > opening.PressedAt then return end
	state.WornAt(UiClock.Now())
	ClientNetworkEquipment.PutOn.Fire(opening.Best.Looks)
	uiSounds.Equip(EquipmentCore.LookById[opening.Best.Looks[1]].Material)
end

-- ============================== The screen ==============================

-- Whether the screen is up. Reads a vide source.
function BoxesController.IsOpen(): boolean
	return state.IsOpen()
end

function BoxesController.Open()
	if state.IsOpen() or not box then return end
	local now = UiClock.Now()
	vide.batch(function()
		state.IsOpen(true)
		state.ToggledAt(now)
		state.IsIn(false)
		state.InAt(math.huge)
		state.Opening(nil)
		state.IsAsking(false)
		state.IsRestricted(ShopController.IsRandomRestricted())
		state.Gems(shownGems())
		state.Snacks(heldSnacks())
	end)
	Stand.SetBehind(true)
	Crowd.SetBehind(true)
	isSettled = true
	settle()
	idleAt = now + random:NextNumber(Tune.IDLE_MIN, Tune.IDLE_MAX)
	Stage.Enter(state.Opening, function()
		if not state.IsOpen() then return end
		vide.batch(function()
			state.IsIn(true)
			state.InAt(UiClock.Now())
		end)
	end)
end

function BoxesController.Close()
	if not state.IsOpen() then return end
	vide.batch(function()
		state.IsOpen(false)
		state.ToggledAt(UiClock.Now())
		state.IsMenuOpen(false)
	end)
	stir(UiClock.Now() + 1)
	Stand.SetBehind(false)
	Crowd.SetBehind(false)
	Stage.Leave()
end

local function leave()
	local opening = state.Opening()
	if opening and UiClock.Now() - opening.PressedAt < opening.BackAt + Tune.EXIT_GUARD then return end
	BoxesController.Close()
end

local actions: Types.TBoxesActions = {
	Feed = feed,
	Skip = skip,
	TurnSkip = function()
		if state.HasSkip() then
			state.IsSkipOn(not state.IsSkipOn())
		else
			ShopController.Buy(SKIP_PASS)
		end
	end,
	SetMenu = function(isOpen: boolean)
		vide.batch(function()
			state.IsMenuOpen(isOpen)
			state.MenuAt(UiClock.Now())
		end)
	end,
	Pick = function(many: number)
		vide.batch(function()
			state.Count(many)
			state.IsMenuOpen(false)
			state.MenuAt(UiClock.Now())
		end)
	end,
	Wear = wear,
	Shop = function(isSnacks: boolean)
		local opening = state.Opening()
		if opening and not isOver(opening, UiClock.Now()) then return end
		isShopping = true
		LobbyController.SwapTo(function()
			ShopController.Open(if isSnacks then "Snacks" else "Gems")
		end, ShopController.IsOpen)
	end,
	Close = leave,
}

-- Each frame the screen is up.
local function step(now: number)
	stir(now + 1)
	if now - askedAt > Tune.ANSWER_TIMEOUT then answer({}, 0, 0) end

	local opening = state.Opening()
	local t = if opening then now - opening.PressedAt else math.huge
	if opening then
		hearCues(opening, t)
		if t <= opening.PaidAt + Tune.PAID_OVER then
			count(opening, t)
			hearGems(opening, t, now)
		end
		if not isSettled and t >= opening.DoneAt then
			isSettled = true
			idleAt = now + random:NextNumber(Tune.IDLE_MIN, Tune.IDLE_MAX)
			settle()
		end
	end
	if not opening or t > opening.PaidAt + Tune.PAID_OVER then
		local gems = shownGems()
		if state.Gems() ~= gems then state.Gems(gems) end
		local held = heldSnacks()
		if state.Snacks() ~= held then state.Snacks(held) end
	end
	if now >= idleAt then
		idleAt = now + random:NextNumber(Tune.IDLE_MIN, Tune.IDLE_MAX)
		SoundsCore.PlayUINamed(SOUNDS, "Idle")
	end
end

local function updateScale()
	local viewport = Workspace.CurrentCamera.ViewportSize
	state.Scale(math.max(math.min(viewport.Y / Tune.DESIGN.Y, viewport.X / Tune.DESIGN.X), 0.01))
end

BoxesController.OnStart = function()
	-- One box stands in the plaza: the first that is out.
	for _, one in DataCore.Boxes.Every do
		if not BoxesCore.IsOut(one) then continue end
		box = one
		break
	end
	local shown = box
	if not shown then return end
	looks = BoxesCore.LooksOf(shown)
	local drawn = Items.View(shown)
	-- Trying a box out before it is out, the pass is had. Bought or held, it is on until it is turned off.
	vide.mount(function()
		vide.effect(function()
			local hasSkip = not shown.Enabled or ShopController.Owns(SKIP_PASS)
			vide.untrack(function()
				if state.HasSkip() == hasSkip then return end
				state.HasSkip(hasSkip)
				state.IsSkipOn(hasSkip and shown.Enabled)
			end)
		end)
		return nil :: any
	end)

	LobbyController.AddScreen({
		IsOpen = BoxesController.IsOpen,
		Close = BoxesController.Close,
		-- The box's own counters stand where the HUD's pill does.
		IsBare = BoxesController.IsOpen,
	})
	GamepadController.Screen({
		IsOpen = BoxesController.IsOpen,
		Close = leave,
		First = GamepadController.FirstIn("Boxes", { "Feed", "Wear", "Exit" }),
		Gui = "Boxes",
		Root = GamepadController.RootOf("Boxes"),
		Keys = {
			{ Key = Enum.KeyCode.ButtonX, Button = { "SkipNow" }, Press = skip },
		},
	})
	Kept.Mount(function()
		-- What it owns changes as its looks arrive, after the answer they came with.
		vide.effect(function()
			for _, prize in shown.Prizes do
				for _, name in prize.Looks do
					EquipmentController.Owns(EquipmentCore.LookByName[name])
				end
			end
			vide.untrack(function()
				if isSettled then settle() end
			end)
		end)
		local isDrawn = vide.derive(function(): boolean
			return state.IsIn() and (state.IsOpen() or state.Now() - state.ToggledAt() < Screen.LEAVE_SECONDS)
		end)
		return vide.create("ScreenGui")({
			Name = "Boxes",
			ResetOnSpawn = false,
			IgnoreGuiInset = true,
			ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets,
			ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
			DisplayOrder = Tune.DISPLAY_ORDER,
			Enabled = isDrawn,
			Screen.Build(state, actions, drawn),
		})
	end, LocalPlayer:WaitForChild("PlayerGui"), state.IsOpen)

	-- Back from the shop its counters opened.
	vide.mount(function()
		vide.effect(function()
			local isUp = ShopController.IsOpen()
			vide.untrack(function()
				if isUp or not isShopping or state.IsOpen() then return end
				isShopping = false
				LobbyController.SwapTo(BoxesController.Open, BoxesController.IsOpen)
			end)
		end)
		return nil :: any
	end)

	PromptController.Draw(Stand.PROMPT, Stand.PICTURE)
	if cosmeticBox.IsHere() then
		Stand.Build(shown.Name, function()
			LobbyController.SwapTo(BoxesController.Open, BoxesController.IsOpen)
		end)
	end
	local clock = 0
	RunService.PreRender:Connect(frameLabel("BoxesController", function(dt: number)
		clock += dt
		local capped = math.min(dt, UiClock.MAX_STEP)
		Stand.Step(clock, capped)
		Crowd.Step(clock, capped)
		if not state.IsOpen() then return end
		vide.batch(function()
			step(UiClock.Now())
		end)
	end))
	Theme.OnScreenChanged(updateScale)
	updateScale()
end

ServerNetworkBoxes.State.On(function(free: number, bought: number, saves: { any })
	told.Free, told.Bought = free, bought
	table.clear(told.Saves)
	for _, save in saves do
		told.Saves[save.Box] = { Openings = save.Openings, Fill = save.Fill, Stars = save.Stars }
	end
	if isSettled then settle() end
end)

ServerNetworkBoxes.Opened.On(function(_: number, snacks: number, gems: number, results: { any })
	vide.batch(function()
		answer(results, snacks, gems)
	end)
end)

-- `opener`'s opening out in the plaza, as everybody else sees it.
local function showTheirs(opener: Player, shown: TData.TBox, results: { any }, snacks: number, isHurried: boolean)
	local prizes = table.create(#results)
	for index, result in results do
		local prize = shown.Prizes[result.Prize]
		local given = if prize.IsOneLook and result.Looks[1] then prize.Looks[result.Looks[1]] else nil
		prizes[index] = { Item = Items.Of(prize, given), IsNew = #result.Looks > 0 }
	end
	Crowd.Show(opener, prizes, snacks, isHurried)
end

-- For the benchmark and the probes: an opening of the player's own as the others would see it, with nothing opened.
function BoxesController.BenchCrowd(places: { number }, snacks: number)
	local shown = box
	if shown then showTheirs(Players.LocalPlayer, shown, answerOf(shown, places), snacks, false) end
end

ServerNetworkBoxes.Shown.On(
	function(userId: number, boxId: number, results: { any }, snacks: number, isHurried: boolean)
		local shown = DataCore.Boxes.ById[boxId]
		local opener = Players:GetPlayerByUserId(userId)
		if not shown or not opener or #results == 0 or not cosmeticBox.IsHere() then return end
		showTheirs(opener, shown, results, snacks, isHurried)
	end
)

-- A great prize, in this lobby or another's.
ServerNetworkBoxes.Announced.On(function(name: string, boxId: number, place: number)
	local shown = DataCore.Boxes.ById[boxId]
	local prize = if shown then shown.Prizes[place] else nil
	if shown and prize then Crowd.Tell(name, Items.Of(prize), shown.Name) end
end)

return Ignis.Register(BoxesController)

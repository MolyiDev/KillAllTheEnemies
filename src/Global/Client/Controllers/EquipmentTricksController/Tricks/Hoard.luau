-- Dragon's Hoard drawn (the server's Tricks/Hoard decides): the coin of each monster that pays its wearer flies out of it into the gap
-- under the chest's lid, which clinks and fills; near full it sparks. Full, it draws a breath, is thrown open and throws its coins, each
-- on its own monster; spent, it smokes and drops shut. Out of play it flies full and calm.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")
local Bodies = require(script.Parent.Parent.Parent.AbilityController.Bodies)
local EquipmentWearController = require(script.Parent.Parent.Parent.EquipmentWearController)
local dragonHoardFx = require(script.Parent.Parent.Parent.Parent.Utils.dragonHoardFx)
local heldFx = require(script.Parent.Parent.Parent.Parent.Utils.heldFx)
local Local = require(script.Parent.Parent.Local)
local TricksCore = require(ReplicatedStorage.GlobalShared.Core.TricksCore)

local HOARD = TricksCore.TRICKS.Hoard
local FIRED = TricksCore.FIRED
local UP = Vector3.yAxis

local Tune = table.freeze({
	CHEST = 2.6,
	-- Sparks from this full on.
	SPARKS_FROM = 0.6,
	-- A jackpot's coins leave one after another.
	JACKPOT_GAP = 0.07,
	-- Felt as { magnitude, seconds }, the wearer's own.
	BURST_SHAKE = { 2, 0.4 },
	SHUT_SHAKE = { 0.4, 0.14 },
	-- It keeps its middle OVER the tallest head within NEAR of it, at most RISE over where it flies with nobody about (its wearer's own view
	-- holds it whole up to there); its middle stands MIDDLE over its wearer's root. Looked at every LOOK.
	OVER = 1.6,
	-- (and this much more once it is nearly full: its burst kicks it down)
	KICKS = 0.9,
	KICKS_FROM = 0.75,
	NEAR = 5.5,
	RISE = 3,
	MIDDLE = 3,
	LOOK = 0.12,
	-- It smokes this long after it is shut.
	SMOKES = 0.9,
	-- What is heard: a coin going in, at IN_LOW of its own pitch and IN_CLIMBS more with it full; the lid's rattle from this full on, louder
	-- (bent by RATTLE_BENDS) and quicker as it fills, following it at RATTLE_EASE, let go over RATTLE_OUT seconds (asked for again every
	-- RATTLE_ASK while it is not there or not let in); and wing beats this near, but not the one in its burst's own sound (WINGS_OFF).
	IN_LOW = 0.92,
	IN_CLIMBS = 0.22,
	RATTLE_FROM = 0.55,
	RATTLE_EASE = 7,
	RATTLE_BENDS = 0.7,
	RATTLE_SLOW = 0.85,
	RATTLE_QUICKENS = 0.4,
	RATTLE_OUT = 0.08,
	RATTLE_ASK = 1,
	WINGS_NEAR = 30,
	WINGS_OFF = 0.35,
})

-- A chest as it is drawn: the fill told (-1: out of play) and the coins in since; when it drew breath and was thrown open, whether it is open, the coins it
-- has thrown, since when it is spent; and the jackpot's coins still to leave.
type TChest = {
	Root: BasePart,
	LookAt: number,
	IsFlash: boolean,
	Told: number,
	Caught: number,
	GatherAt: number?,
	OpenedAt: number,
	IsOpen: boolean,
	Thrown: number,
	SpentAt: number?,
	Coming: { { At: number, From: Vector3 } },
	-- The lid's loop with its own loudness, how full it is heard to be and as it was last written; when it may be asked for; the wing
	-- beats so far.
	Rattle: Sound?,
	RattleFull: number,
	RattleShare: number,
	RattleShown: number,
	RattleAt: number,
	Flaps: number,
}

local Hoard = {}

-- The place's bodies as the abilities have them: the match's monsters, the range's dummies.
dragonHoardFx.BodyOf = function(id: number): CFrame?
	return Bodies.GetCFrame(id)
end
dragonHoardFx.ShapeOf = function(id: number): vector?
	local shape = Bodies.Shape(id)
	return shape
end
dragonHoardFx.HeadsNear = function(at: Vector3, radius: number): number?
	local top: number? = nil
	for _, id in Bodies.IdsNear(at, radius) do
		local frame, shape = Bodies.GetCFrame(id), Bodies.Shape(id)
		if not frame or not shape then continue end
		local head = frame.Position.Y + shape.y
		if not top or head > top then top = head end
	end
	return top
end

local chests: { [Model]: TChest } = {}
local clock = 0

local function chestOf(character: Model, root: BasePart): TChest
	local chest = chests[character]
	if not chest then
		chest = {
			Root = root,
			LookAt = 0,
			IsFlash = false,
			Told = -1,
			Caught = 0,
			GatherAt = nil,
			OpenedAt = -math.huge,
			IsOpen = false,
			Thrown = 0,
			SpentAt = nil,
			Coming = {},
			Rattle = nil,
			RattleFull = 0,
			RattleShare = 0,
			RattleShown = 0,
			RattleAt = 0,
			Flaps = 0,
		}
		chests[character] = chest
	end
	return chest
end

local function fillOf(chest: TChest): number
	if chest.IsOpen then return math.max(1 - chest.Thrown / HOARD.COINS, 0) end
	if chest.GatherAt or chest.Told < 0 then return 1 end
	return math.min(chest.Told + chest.Caught / HOARD.FULL, 1)
end

-- `name` on the chest itself: it flies on while it is heard.
local function play(character: Model, name: string): Sound?
	local part = EquipmentWearController.HoardPart(character)
	return if part then dragonHoardFx.Play(name, part, character == Players.LocalPlayer.Character) else nil
end

local function hush(chest: TChest)
	local sound = chest.Rattle
	if not sound then return end
	chest.Rattle = nil
	local tween = TweenService:Create(sound, TweenInfo.new(Tune.RATTLE_OUT), { Volume = 0 })
	tween.Completed:Once(function()
		sound:Destroy()
	end)
	tween:Play()
end

-- The lid's rattle, as loud and as quick as it is full; none open, holding its breath or out of play.
local function rattle(character: Model, chest: TChest, dt: number)
	local full = (fillOf(chest) - Tune.RATTLE_FROM) / (1 - Tune.RATTLE_FROM)
	if chest.IsOpen or chest.GatherAt or chest.Told < 0 or full <= 0 then
		chest.RattleShare = 0
		hush(chest)
		return
	end
	chest.RattleShare += (full - chest.RattleShare) * (1 - math.exp(-Tune.RATTLE_EASE * dt))
	local sound = chest.Rattle
	-- (its handle taken off took it along)
	if not sound or not sound.Parent then
		chest.Rattle = nil
		if clock < chest.RattleAt then return end
		chest.RattleAt = clock + Tune.RATTLE_ASK
		local made = play(character, "Rattle")
		if not made then return end
		chest.Rattle, chest.RattleFull, chest.RattleShown = made, made.Volume, -1
		sound = made
	end
	local shown = math.round(chest.RattleShare * 40) / 40
	if shown == chest.RattleShown or not sound then return end
	chest.RattleShown = shown
	sound.Volume = chest.RattleFull * shown ^ Tune.RATTLE_BENDS
	sound.PlaybackSpeed = Tune.RATTLE_SLOW + Tune.RATTLE_QUICKENS * shown
end

local function hearWings(character: Model, chest: TChest, at: Vector3)
	local flaps = EquipmentWearController.HoardFlaps(character)
	if flaps == chest.Flaps then return end
	local isNew = flaps > chest.Flaps
	chest.Flaps = flaps
	if not isNew or (chest.Told < 0 and not chest.IsOpen) or clock - chest.OpenedAt < Tune.WINGS_OFF then return end
	if (at - Workspace.CurrentCamera.CFrame.Position).Magnitude < Tune.WINGS_NEAR then play(character, "WingBeat") end
end

local function coin(character: Model, chest: TChest, from: Vector3)
	dragonHoardFx.Coin(from, function(): Vector3?
		if not character.Parent then return nil end
		local gap = EquipmentWearController.HoardPoints(character)
		return gap
	end, function()
		if chest.IsOpen then return end
		chest.Caught += 1
		EquipmentWearController.HoardFill(character, fillOf(chest), true)
		EquipmentWearController.HoardCaught(character)
		local sound = play(character, "CoinIn")
		if sound then
			sound.PlaybackSpeed *= Tune.IN_LOW + Tune.IN_CLIMBS * fillOf(chest)
		end
	end, Local.IsFirstPerson(character))
end

function Hoard.Fired(what: number, character: Model, root: BasePart, at: Vector3, isSelf: boolean, body: number?)
	local chest = chestOf(character, root)
	local isClose = isSelf and Local.IsFirstPerson(character)
	if what == FIRED.HoardCoin then
		coin(character, chest, at + UP * Tune.CHEST)
	elseif what == FIRED.HoardJackpot then
		for index = 1, HOARD.JACKPOT do
			local turn = index * 2.4
			table.insert(chest.Coming, {
				At = clock + (index - 1) * Tune.JACKPOT_GAP,
				From = at + UP * Tune.CHEST + Vector3.new(math.cos(turn), 0.3, math.sin(turn)) * 0.7,
			})
		end
	elseif what == FIRED.HoardGather then
		chest.GatherAt = clock
		EquipmentWearController.HoardFill(character, 1, true)
		EquipmentWearController.HoardGather(character)
		play(character, "Breath")
	elseif what == FIRED.HoardBurst then
		chest.GatherAt, chest.IsOpen, chest.Thrown, chest.SpentAt = nil, true, 0, nil
		chest.Told, chest.Caught, chest.OpenedAt = 0, 0, clock
		EquipmentWearController.HoardOpen(character, true)
		local _, mouth = EquipmentWearController.HoardPoints(character)
		if not mouth then return end
		dragonHoardFx.Release(mouth.Position, isClose)
		play(character, "Open")
		chest.IsFlash = true
		dragonHoardFx.Spout(function(): Vector3?
			if not character.Parent then return nil end
			local _, now = EquipmentWearController.HoardPoints(character)
			return if now then now.Position else nil
		end)
		Local.Shake(mouth.Position, Tune.BURST_SHAKE, if isSelf then 1 else 0.35)
	elseif what == FIRED.HoardThrow then
		chest.Thrown += 1
		EquipmentWearController.HoardThrew(character)
		EquipmentWearController.HoardFill(character, fillOf(chest), true)
		if chest.Thrown >= HOARD.COINS then chest.SpentAt = clock end
		local _, mouth = EquipmentWearController.HoardPoints(character)
		if not mouth then return end
		dragonHoardFx.Throw(mouth.Position, at, body, isClose, isSelf)
		play(character, "CoinOut")
	elseif what == FIRED.HoardFill then
		if chest.IsOpen and at.X >= 0 and isSelf then
			local gap = EquipmentWearController.HoardPoints(character)
			if gap then Local.Shake(gap, Tune.SHUT_SHAKE) end
		end
		-- (its smoke, the lid's fall and its landing are one sound: it starts as the lid lets go)
		if chest.IsOpen and at.X >= 0 then play(character, "LidDrop") end
		chest.IsOpen, chest.GatherAt = false, nil
		chest.Told, chest.Caught = at.X, 0
		EquipmentWearController.HoardOpen(character, false)
		EquipmentWearController.HoardFill(character, fillOf(chest), chest.Told >= 0)
	end
end

-- Over the heads round it, never through them.
local function keepOver(character: Model, chest: TChest, at: Vector3)
	if clock < chest.LookAt then return end
	chest.LookAt = clock + Tune.LOOK
	local headsNear = dragonHoardFx.HeadsNear
	local top = if headsNear then headsNear(at, Tune.NEAR) else nil
	local isDue = chest.GatherAt ~= nil or chest.IsOpen or (chest.Told >= 0 and fillOf(chest) >= Tune.KICKS_FROM)
	local room = if isDue then Tune.KICKS else 0
	local rise = if top then top + Tune.OVER + room - (chest.Root.Position.Y + Tune.MIDDLE) else 0
	EquipmentWearController.HoardRise(character, math.clamp(rise, 0, Tune.RISE))
end

-- `dt` is the frame's: in a stopped match its coins hang where they are.
function Hoard.Step(dt: number)
	dt *= heldFx.Scale()
	clock += dt
	for character, chest in chests do
		if not character.Parent then
			dragonHoardFx.Forget(character)
			hush(chest)
			chests[character] = nil
			continue
		end
		local coming = chest.Coming[1]
		if coming and clock >= coming.At then
			table.remove(chest.Coming, 1)
			coin(character, chest, coming.From)
		end
		local gap, mouth = EquipmentWearController.HoardPoints(character)
		if not gap or not mouth then
			hush(chest)
			continue
		end
		keepOver(character, chest, gap)
		rattle(character, chest, dt)
		hearWings(character, chest, gap)
		local spentFor = chest.SpentAt
		dragonHoardFx.Light(
			character,
			mouth.Position,
			if chest.IsOpen and not spentFor then 1 else 0,
			chest.IsFlash,
			dt
		)
		chest.IsFlash = false
		local isClose = Local.IsFirstPerson(character)
		local gatherAt = chest.GatherAt
		if gatherAt then dragonHoardFx.Breath(gap, math.min((clock - gatherAt) / 0.2, 1), isClose, dt) end
		if isClose then continue end
		local spentAt = chest.SpentAt
		local spent = if spentAt then clock - spentAt else math.huge
		local fill = fillOf(chest)
		dragonHoardFx.Vent(
			character,
			if chest.IsOpen then mouth.Position else gap,
			if chest.IsOpen then mouth.UpVector else (UP + mouth.LookVector * 0.6).Unit,
			if chest.IsOpen or chest.Told < 0
				then 0
				else math.clamp((fill - Tune.SPARKS_FROM) / (1 - Tune.SPARKS_FROM), 0, 1),
			if chest.IsOpen and not spentAt then 1 else 0,
			if spent < Tune.SMOKES then 1 - spent / Tune.SMOKES else 0,
			dt
		)
	end
	dragonHoardFx.Step(dt)
end

return Hoard

-- The Trophy Belt drawn: as a skull is taken (every few melee kills), it is torn off the body cut down in a spray of
-- bone and flies tumbling onto its hook on the wearer's hip, trailing embers, hooked on with a clink of light, popping
-- and swinging there, its eyes and the bull's flaring; the bull's eyes heat as the next skull nears and burn once it
-- is due. A blow on the wearer sends the last skull hung leaping off its hook toward it and shattering, bone flung
-- that way and the rest swinging, and its burst rolls out round the feet: a shock of bone to its reach and chips of
-- bone thrown out all round, what it kills thrown out of it. The belt full, embers are thrown up round the waist. Out
-- of play (the lobby past the range) every skull is shown.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EquipmentWearController = require(script.Parent.Parent.Parent.EquipmentWearController)
local blasts = require(script.Parent.Parent.Parent.Parent.Utils.blasts)
local trophyFx = require(script.Parent.Parent.Parent.Parent.Utils.trophyFx)
local Local = require(script.Parent.Parent.Local)
local SoundsCore = require(ReplicatedStorage.GlobalShared.Core.SoundsCore)
local TricksCore = require(ReplicatedStorage.GlobalShared.Core.TricksCore)

local TROPHIES = TricksCore.TRICKS.Trophies
local FIRED = TricksCore.FIRED
local UP = Vector3.yAxis

local Tune = table.freeze({
	-- Where its sounds live (Sounds.Equipment.Minotaur). A hang plays its skull's own bag (Hang1 to Hang6), its chime a
	-- step higher each skull, so the belt filling is heard.
	SOUNDS = "Equipment.Minotaur",
	-- A body's head over its feet: where its skull is torn off.
	HEAD = 3.6,
	-- The waist under the root: where the belt is; the feet under it, where a broken skull's burst is round.
	WAIST = 1,
	FEET = 3,
	-- The glow (its mask's strength, every eye on the belt): at rest, rising to DUE as the next skull nears and held
	-- there pulsing DUE_PULSE once it is due; a flare as a skull is hooked on and as one breaks.
	REST = 0.4,
	DUE = 2.2,
	DUE_PULSE = 0.7,
	HANG_FLARE = 5,
	HANG_SECONDS = 0.5,
	BREAK_FLARE = 7,
	BREAK_SECONDS = 0.4,
	-- Felt as { magnitude, seconds }: a skull hooked on, a skull broken (the wearer's own).
	HANG_SHAKE = { 0.35, 0.12 },
	BREAK_SHAKE = { 1.6, 0.3 },
})

-- A body's belt as it is drawn: the skulls hung on it (-1: out of play, every one), those still flying to it, and the
-- share of the way to the next.
type TBelt = { Hung: number, Flying: number, Toward: number }

local Trophies = {}

local belts: { [Model]: TBelt } = {}

local function beltOf(character: Model): TBelt
	local belt = belts[character]
	if not belt then
		belt = { Hung = -1, Flying = 0, Toward = 0 }
		belts[character] = belt
	end
	return belt
end

local function play(name: string, at: Vector3)
	SoundsCore.PlayWorldNamed(Tune.SOUNDS, name, at)
end

-- The eyes' glow: heating as the next skull nears, burning once it is due; at rest out of play.
local function hold(character: Model, belt: TBelt)
	if belt.Hung < 0 or belt.Toward <= 0 then
		Local.Hold(character, "Trophies", nil)
		return
	end
	local share = belt.Toward
	Local.Hold(
		character,
		"Trophies",
		Tune.REST + (Tune.DUE - Tune.REST) * share,
		if share >= 1 then Tune.DUE_PULSE else Tune.DUE_PULSE * share * 0.3
	)
end

local function hung(character: Model, belt: TBelt, index: number, isSelf: boolean)
	belt.Flying = math.max(belt.Flying - 1, 0)
	belt.Hung = math.max(belt.Hung, index)
	EquipmentWearController.TrophyHang(character, index)
	Local.Flare(character, "Trophies", Tune.HANG_FLARE, Tune.HANG_SECONDS, os.clock())
	local hook = EquipmentWearController.TrophyHook(character, index)
	local at = if hook then hook.Position else nil
	if not at then return end
	if isSelf then Local.Shake(at, Tune.HANG_SHAKE) end
	play(`Hang{index}`, at)
	if index < TROPHIES.MOST then return end
	local root = character:FindFirstChild("HumanoidRootPart")
	local waist = if root and root:IsA("BasePart") then root.Position - UP * Tune.WAIST else at
	trophyFx.Full(waist, isSelf and Local.IsFirstPerson(character))
	play("Full", waist)
end

-- A skull torn off the body whose feet are at `at`, flown onto the next free hook.
local function taken(character: Model, at: Vector3, isSelf: boolean)
	local belt = beltOf(character)
	if belt.Hung < 0 then belt.Hung = 0 end
	local index = math.min(belt.Hung + belt.Flying + 1, TROPHIES.MOST)
	belt.Flying += 1
	local head = at + UP * Tune.HEAD
	play("Rip", head)
	local _, skull = EquipmentWearController.TrophyHook(character, index)
	if not skull then
		hung(character, belt, index, isSelf)
		return
	end
	trophyFx.Take(head, skull, function(): CFrame?
		if not character.Parent then return nil end
		local hook = EquipmentWearController.TrophyHook(character, index)
		return hook
	end, function()
		hung(character, belt, index, isSelf)
	end, isSelf and Local.IsFirstPerson(character))
end

-- A blow broke the last skull hung: it leaps toward the blow and shatters, and its burst rolls out round the feet,
-- throwing what it kills out of it (the server dealt it as the blow landed).
local function broke(character: Model, root: BasePart, from: Vector3, isSelf: boolean)
	local feet = root.Position - UP * Tune.FEET
	trophyFx.Quake(feet, isSelf and Local.IsFirstPerson(character))
	blasts.Add(feet, TROPHIES.RADIUS + TricksCore.GRACE)
	play("Quake", feet)
	local belt = beltOf(character)
	local index = belt.Hung
	if index <= 0 then return end
	belt.Hung = index - 1
	local hook, skull = EquipmentWearController.TrophyHook(character, index)
	if skull then trophyFx.Break(skull, from, isSelf and Local.IsFirstPerson(character)) end
	EquipmentWearController.TrophyBreak(character, index)
	Local.Flare(character, "Trophies", Tune.BREAK_FLARE, Tune.BREAK_SECONDS, os.clock())
	local at = if hook then hook.Position else from
	Local.Shake(at, Tune.BREAK_SHAKE, if isSelf then 1 else 0.4)
	play("Break", at)
end

-- The belt told how many skulls it has (`count`, -1 out of play) and the share of the way to the next.
local function told(character: Model, count: number, toward: number)
	local belt = beltOf(character)
	belt.Toward = if count < 0 then 0 else toward
	if count < 0 then
		belt.Hung = -1
		belt.Flying = 0
		EquipmentWearController.TrophiesShown(character, -1)
	else
		-- Those still flying land on their own.
		local shown = math.max(count - belt.Flying, 0)
		if shown ~= belt.Hung then
			belt.Hung = shown
			EquipmentWearController.TrophiesShown(character, shown)
		end
	end
	hold(character, belt)
end

function Trophies.Fired(what: number, character: Model, root: BasePart, at: Vector3, isSelf: boolean)
	if what == FIRED.TrophyTaken then
		taken(character, at, isSelf)
	elseif what == FIRED.TrophyBroke then
		broke(character, root, at, isSelf)
	elseif what == FIRED.Trophies then
		told(character, math.round(at.X), at.Y)
	end
end

function Trophies.Step(_dt: number, _now: number)
	for character in belts do
		if not character.Parent then belts[character] = nil end
	end
	trophyFx.Step()
end

return Trophies

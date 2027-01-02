-- The Spider Legs drawn. A stab: the leg the reach map holds clear for the body cocks its blade up and back and drives
-- it into the body's chest (EquipmentWearController's Brood), and on the beat the server lands it
-- (TricksCore.TRICKS.Impale.STRIKE) sparks fly off its steel. The impale: every leg rears (the blades
-- glinting at its top, the egg on the chest flaring, a rumble), trembles, and slams on the beat the blow lands
-- (WINDUP): her landing sized to the reach, a cut out of every blade, the floor stabbed up all over it, a wave, what it
-- kills thrown out of it. The hunger shows on every wearer: the egg's red
-- glows brighter and beats as kills feed the legs, the legs twitch more often and tremble near full.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local blasts = require(script.Parent.Parent.Parent.Parent.Utils.blasts)
local spiderFx = require(script.Parent.Parent.Parent.Parent.Utils.spiderFx)
local trexFx = require(script.Parent.Parent.Parent.Parent.Utils.trexFx)
local Local = require(script.Parent.Parent.Local)
local TricksCore = require(ReplicatedStorage.GlobalShared.Core.TricksCore)

local IMPALE = TricksCore.TRICKS.Impale
local FIRED = TricksCore.FIRED
local UP = Vector3.yAxis

local Tune = table.freeze({
	-- The floor is looked for from this far over a point.
	FLOOR_LOOK = 1.5,
	-- The legs' red (the egg's crack, the knees): a flick on every stab; on the rear a flare that rises to the slam and
	-- a bigger one on it.
	STAB_FLARE = 1.2,
	STAB_FLARE_SECONDS = 0.2,
	REAR_FLARE = 4,
	SLAM_FLARE = 10,
	SLAM_FLARE_SECONDS = 0.8,
	-- The hunger held on the red: this dim fed nothing, this bright about to rear, pulsing this much of it either side.
	HUNGER_DIM = 0.25,
	HUNGER_FULL = 2.6,
	HUNGER_PULSE = 0.3,
	-- Felt as { magnitude, seconds }; the rear's a rumble, the slam's a blow.
	REAR_SHAKE = { 0.5, 0.35 },
	SLAM_SHAKE = { 2.6, 0.5 },
	-- The raised blades glint this long into the rear (at its top, Brood's IMPALE_REAR).
	GLINT_AT = 0.26,
	-- What it kills is thrown out of a blast this far over the floor.
	BLAST_RISE = 1.5,
	-- What a first slam throws is built a piece this often, from when the legs are first seen worn.
	WARM_EVERY = 0.1,
})

local Impale = {}

-- A blade on its way into a body: when it lands, where, coming in along what.
-- `Glow`: the colour the stabbing legs' neon is painted (nil: its own), as it stabbed.
type THit = { At: number, Point: Vector3, Into: Vector3, Glow: Color3? }
type TRear = { Character: Model, SlamAt: number, Feet: Vector3 }

local hits: { THit } = {}
local rears: { TRear } = {}
-- Reared blades waiting to glint at their top.
type TGlint = { At: number, Character: Model }
local glints: { TGlint } = {}
local blades: { Vector3 } = {}
-- How much of its first slam each wearer has built (math.huge: all), and when the next piece is due.
local warmSteps: { [Model]: number } = {}
local warmAt = 0
local wearing: { Model } = {}

local function floorAt(at: Vector3): (Vector3, Vector3, Color3)
	local floor, normal, color = trexFx.FloorUnder(at + UP * Tune.FLOOR_LOOK)
	return floor or at, normal, color
end

local function stab(character: Model, root: BasePart, at: Vector3, now: number)
	Local.Stab(character, at)
	local into = at - root.Position
	into = if into.Magnitude > 1e-3 then into.Unit else root.CFrame.LookVector
	table.insert(hits, { At = now + IMPALE.STRIKE, Point = at, Into = into, Glow = Local.GlowOf(character, "Impale") })
	Local.Flare(character, "Impale", Tune.STAB_FLARE, Tune.STAB_FLARE_SECONDS, now)
	Local.PlayBrood("Stab", at)
end

local function rear(character: Model, at: Vector3, isSelf: boolean, now: number)
	Local.Impale(character)
	local floor = floorAt(at)
	table.insert(glints, { At = now + Tune.GLINT_AT, Character = character })
	Local.Flare(character, "Impale", Tune.REAR_FLARE, IMPALE.WINDUP, now)
	Local.Shake(floor, Tune.REAR_SHAKE, if isSelf then 1 else 0.6)
	Local.PlayBrood("Rear", floor)
	table.insert(rears, { Character = character, SlamAt = now + IMPALE.WINDUP, Feet = at })
end

local function slam(rearing: TRear, now: number)
	local character = rearing.Character
	local root = character:FindFirstChild("HumanoidRootPart")
	local feet = if root and root:IsA("BasePart") then root.Position - UP * 3 else rearing.Feet
	local floor, normal, color = floorAt(feet)
	local reach = IMPALE.RADIUS + TricksCore.GRACE
	-- In the colour the legs' neon is painted.
	spiderFx.Painted(Local.GlowOf(character, "Impale"), function()
		spiderFx.WornImpale(floor, normal, color, reach, Local.Blades(character, blades))
	end)
	blasts.Add(floor + UP * Tune.BLAST_RISE, reach)
	Local.Flare(character, "Impale", Tune.SLAM_FLARE, Tune.SLAM_FLARE_SECONDS, now)
	Local.Shake(floor, Tune.SLAM_SHAKE, if character == Players.LocalPlayer.Character then 1 else 0.7)
	Local.PlayBrood("Impale", floor)
end

-- The hunger on `character`'s legs: the red held brighter and the legs restless as it fills.
local function hunger(character: Model, share: number)
	Local.Hunger(character, share)
	local level = Tune.HUNGER_DIM + (Tune.HUNGER_FULL - Tune.HUNGER_DIM) * share * share
	Local.Hold(character, "Impale", level, level * Tune.HUNGER_PULSE * share)
end

function Impale.Fired(what: number, character: Model, root: BasePart, at: Vector3, isSelf: boolean)
	local now = os.clock()
	if what == FIRED.Stab then
		stab(character, root, at, now)
	elseif what == FIRED.Impale then
		rear(character, at, isSelf, now)
	elseif what == FIRED.Hunger then
		hunger(character, math.clamp(at.X, 0, 1))
	end
end

-- Builds one thing the next slam throws, for a wearer who has not slammed yet.
local function warm()
	for character in warmSteps do
		if not character.Parent then warmSteps[character] = nil end
	end
	for _, character in Local.Wearing("Impale", wearing) do
		local built = warmSteps[character] or 0
		if built == math.huge then continue end
		spiderFx.Painted(Local.GlowOf(character, "Impale"), function()
			warmSteps[character] = spiderFx.WarmImpale(built, IMPALE.RADIUS + TricksCore.GRACE)
		end)
		return
	end
end

function Impale.Step(_dt: number, now: number)
	if now >= warmAt then
		warmAt = now + Tune.WARM_EVERY
		warm()
	end
	for index = #hits, 1, -1 do
		local hit = hits[index]
		if now < hit.At then continue end
		spiderFx.Painted(hit.Glow, function()
			spiderFx.WornHit(hit.Point, hit.Into)
		end)
		hits[index] = hits[#hits]
		hits[#hits] = nil
	end
	for index = #glints, 1, -1 do
		local due = glints[index]
		if now < due.At then continue end
		glints[index] = glints[#glints]
		glints[#glints] = nil
		if due.Character.Parent then
			spiderFx.Painted(Local.GlowOf(due.Character, "Impale"), function()
				spiderFx.WornGlint(Local.Blades(due.Character, blades))
			end)
		end
	end
	for index = #rears, 1, -1 do
		local rearing = rears[index]
		if now < rearing.SlamAt then continue end
		rears[index] = rears[#rears]
		rears[#rears] = nil
		if rearing.Character.Parent then slam(rearing, now) end
	end
end

return Impale

-- The Mini GOOBER drawn (EquipmentWearController's MiniGoober moves him): his lights fill with his wearer's kills and
-- beat once they are due; told to serve, his act makes the thing and holds it over his head, and it leaves for its wearer
-- (a med kit, a bag) or the floor beside them (a bomb), landing as the server deals it. An act nobody sees him make (his
-- wearer's first person, far off) still throws, from where he floats, and is heard: his sounds (Sounds.Equipment.Goober,
-- Assets/sounds/Review/MiniGoober) play on this module's clock, never on the drawing's. Out of play (the lobby past the
-- range) he is calm.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EquipmentWearController = require(script.Parent.Parent.Parent.EquipmentWearController)
local MiniGoober = require(script.Parent.Parent.Parent.EquipmentWearController.MiniGoober)
local blasts = require(script.Parent.Parent.Parent.Parent.Utils.blasts)
local gooberFx = require(script.Parent.Parent.Parent.Parent.Utils.gooberFx)
local Local = require(script.Parent.Parent.Local)
local SoundsCore = require(ReplicatedStorage.GlobalShared.Core.SoundsCore)
local TricksCore = require(ReplicatedStorage.GlobalShared.Core.TricksCore)

type TGood = TricksCore.TGood

local SERVICE = TricksCore.TRICKS.Service
local FIRED = TricksCore.FIRED
local ACT = MiniGoober.Act
local UP = Vector3.yAxis

local Tune = table.freeze({
	-- His lights (their mask's strength) with no kill in and full; from DUE full on they beat, PULSE either side when
	-- full, and what they saved up goes out in a flare as the thing pops up.
	EMPTY = 0.25,
	FULL = 1.6,
	DUE = 0.8,
	PULSE = 0.5,
	POP_FLARE = 2.4,
	POP_SECONDS = 0.9,
	-- The wearer's chest over their root, where a kit lands; over them, a little ahead, where the bag bursts (the
	-- server's Service pays it there).
	CHEST = 0.4,
	BAG_HIGH = 4.6,
	BAG_AHEAD = 1.2,
	-- Where a thing leaves from when he was not seen making it, from the root: over where he floats.
	UNSEEN = CFrame.new(-3.3, 4.5, 0),
	-- Felt as { magnitude, seconds }: the bomb.
	BOMB_SHAKE = { 1.8, 0.3 },
	-- Where his sounds live: his face as he is told and as his wearer is hurt (Voice.<face>), the cap popped off, the
	-- throw from its wind-up (Throw.<good>), and what each thing does as it lands.
	SOUNDS = "Equipment.Goober",
	VOICES = "Equipment.Goober.Voice",
	THROWS = "Equipment.Goober.Throw",
	LANDS = { MedKit = "Kit", Bomb = "Bomb", GoldBag = "Bag" } :: { [string]: string },
	-- A beat this late (a body stepped again after a while out of sight) is not heard.
	LATE = 0.15,
})

-- A throw on its way: when it began, who it is for, and the last of its sounds (BEATS) played.
type TServing = { Good: TGood, Root: BasePart, Target: () -> Vector3, At: number, IsSelf: boolean, Beat: number }

local GOOD_OF: { [number]: TGood } = {}
for good, what in TricksCore.SERVED do
	GOOD_OF[what] = good
end

-- The act's beats heard after his face (as he is told), in order: the cap popped off, the wind-up leading into the
-- throw. `Name` nil: the throw's, by what is thrown.
type TBeat = { At: number, Group: string, Name: string? }
local BEATS: { TBeat } = table.freeze({
	{ At = ACT.POP, Group = Tune.SOUNDS, Name = "Pop" },
	{ At = ACT.WIND, Group = Tune.THROWS },
} :: { TBeat })

local Service = {}

local servings: { [Model]: TServing } = {}
-- Whether each wearer was last told hurt: only a change to hurt is heard, never the first word (a late joiner's).
local wasHurt: { [Model]: boolean } = setmetatable({}, { __mode = "k" }) :: any

-- Where `good` is thrown, asked each frame: it follows the wearer, a bomb along the floor it was aimed at.
local function targetOf(good: TGood, root: BasePart, bombFrom: Vector3): () -> Vector3
	if good == "MedKit" then
		return function(): Vector3
			return root.Position + UP * Tune.CHEST
		end
	elseif good == "GoldBag" then
		return function(): Vector3
			return root.Position + UP * Tune.BAG_HIGH + root.CFrame.LookVector * Tune.BAG_AHEAD
		end
	end

	local floor = root.Position.Y + bombFrom.Y
	return function(): Vector3
		local at = root.Position
		return Vector3.new(at.X + bombFrom.X, floor, at.Z + bombFrom.Z)
	end
end

local function serve(character: Model, root: BasePart, good: TGood, bombFrom: Vector3, isSelf: boolean)
	local target = targetOf(good, root, bombFrom)
	servings[character] = { Good = good, Root = root, Target = target, At = os.clock(), IsSelf = isSelf, Beat = 0 }
	SoundsCore.PlayNamedOnPart(Tune.VOICES, MiniGoober.Faces[good].Making, root)
	EquipmentWearController.GooberThrow(character, good, target(), {
		OnPop = function(crown: CFrame)
			gooberFx.Painted(Local.GlowOf(character, "Service"), function()
				gooberFx.Pop(crown)
			end)
			Local.Flare(character, "Service", Tune.POP_FLARE, Tune.POP_SECONDS, os.clock())
		end,
		OnHeld = function(at: CFrame, scale: number)
			gooberFx.Hold(character, good, at, scale)
		end,
		OnClink = gooberFx.Clink,
	})
end

-- The thing leaves his head.
local function launch(character: Model, serving: TServing)
	local unseen = serving.Root.CFrame * Tune.UNSEEN
	gooberFx.Throw(character, serving.Good, unseen, serving.Target, function(at: Vector3)
		SoundsCore.PlayWorldNamed(Tune.SOUNDS, Tune.LANDS[serving.Good], at)
		if serving.Good ~= "Bomb" then return end
		blasts.Add(at, SERVICE.RADIUS + TricksCore.GRACE)
		Local.Shake(at, Tune.BOMB_SHAKE, if serving.IsSelf then 1 else 0.5)
	end)
end

-- The kills toward the next throw told (under 0: out of play), and whether the wearer is hurt.
local function told(character: Model, root: BasePart, fill: number, isHurt: boolean)
	EquipmentWearController.GooberFret(character, isHurt)
	if isHurt and wasHurt[character] == false and fill >= 0 then
		SoundsCore.PlayNamedOnPart(Tune.VOICES, "Worried", root)
	end
	wasHurt[character] = isHurt
	if fill < 0 then
		Local.Hold(character, "Service", nil)
		return
	end
	local due = math.max(fill - Tune.DUE, 0) / (1 - Tune.DUE)
	Local.Hold(character, "Service", Tune.EMPTY + (Tune.FULL - Tune.EMPTY) * fill, Tune.PULSE * due)
end

-- The act's BEATS as `age` passes them.
local function sound(serving: TServing, age: number)
	while serving.Beat < #BEATS and age >= BEATS[serving.Beat + 1].At do
		serving.Beat += 1
		local beat = BEATS[serving.Beat]
		if age - beat.At < Tune.LATE then
			SoundsCore.PlayNamedOnPart(beat.Group, beat.Name or serving.Good, serving.Root)
		end
	end
end

function Service.Fired(what: number, character: Model, root: BasePart, at: Vector3, isSelf: boolean)
	if what == FIRED.ServiceFill then
		told(character, root, at.X, at.Y > 0)
	else
		serve(character, root, GOOD_OF[what], at, isSelf)
	end
end

function Service.Step(dt: number, now: number)
	for character, serving in servings do
		if not character.Parent then
			servings[character] = nil
			gooberFx.Drop(character)
		elseif now - serving.At >= SERVICE.THROW then
			servings[character] = nil
			launch(character, serving)
		else
			sound(serving, now - serving.At)
		end
	end
	gooberFx.Step(dt)
end

return Service

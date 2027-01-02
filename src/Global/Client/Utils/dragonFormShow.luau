-- One Dragon Form as it is drawn, whoever's it is: the player's own body in the change's poses, the wings, tail and chest they
-- wear swelling as it goes (copies of them, so a caster who wears none has them too), each handed over to the dragon's
-- own (dragonBody) with a glow that cools, then the dragon on its feet, and the way back. The change's poses are the approved
-- film's own numbers (dragonFormClip; the dragon's flight is its live one with the change laid over it, as the film's was);
-- the way back's are curves (dragonFormBack), its fire dragonBackFx's.
-- What it throws is dragonFormFx's. It moves nobody: it is told where the body is and says how the body wants to go
-- (AbilityController/Kinds/DragonForm flies it).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local dragonBody = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.dragonBody)
local dragonFireFx = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.dragonFireFx)
local dragonWorn = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.dragonWorn)
local dragonBackFx = require(script.Parent.dragonBackFx)
local dragonFormBack = require(script.Parent.dragonFormBack)
local dragonFormClip = require(script.Parent.dragonFormClip)
local dragonFormFx = require(script.Parent.dragonFormFx)
local hiddenBodies = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.hiddenBodies)
local wornLooks = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.wornLooks)
local DragonFormCore = require(ReplicatedStorage.GlobalShared.Core.DragonFormCore)

local dragonFormShow = {}

local UP = Vector3.yAxis
local WHITE = Color3.new(1, 1, 1)
local Beats = DragonFormCore.Beats
local Back = DragonFormCore.Back
local FormTune = DragonFormCore.Tune
local soft, smooth = DragonFormCore.Soft, DragonFormCore.Smooth
local IX = dragonBody.IX
-- What it hides the player's own body by (hiddenBodies): a scene may have hidden it too, and is not undone.
local HIDER = "DragonForm"

local Tune = table.freeze({
	MODELS = table.freeze({ "DragonWings", "DragonTail", "DragonChest" }) :: { string },
	-- The clip's pieces are named after what was drawn; these are the served model's names for them.
	NAMES = table.freeze({ Spade = "Blades" }) :: { [string]: string },
	-- Its middle is this far ahead of the place it turns about while it flies: the player's place is its chest's there, and its
	-- middle's on the floor.
	LEAD = 2.65,
	LEAD_SECONDS = 1,
	-- A piece of the dragon comes glowing and cools: this bright, over this long, in this many steps; and the player's own
	-- body goes up in the fire before it is gone.
	HOT = 0.5,
	HOT_SECONDS = 0.34,
	HOT_STEPS = 9,
	-- What the fire's painting is seen through as it goes: near enough the scales' own red to be changed for them.
	HOT_COLD = Color3.fromRGB(196, 58, 62),
	SHELL = Color3.fromRGB(236, 120, 34),
	SHELL_FROM = Beats.BODY - 0.2,
	SHELL_SECONDS = 0.14,
	-- The held tool and what is worn in its place are gone over this long.
	PUT_BY = 0.1,
	-- On its way back it runs out over this long; the player's own body is alight as it comes out and cools over SHELL_COOL
	-- from COOL_FROM; the worn pieces that take over are as hot as what they take over from and cool over HEAT_SECONDS.
	BACK_BRAKE = 0.4,
	COOL_FROM = 1.02,
	SHELL_COOL = 0.6,
	HEAT_SECONDS = 0.7,
	HEAT_STEPS = 14,
	-- Cut short: no further than this from the body it goes into, and how large what they wear is as it begins.
	SHORT_REACH = 60,
	-- Their body is seen from here on (it is inside it then): what they wear has its size by that time.
	SHORT_HELD = 0.05,
	SHORT_WORN = 0.3,
	-- What the fire's paintings are seen through to be as dark as the pieces' own on the whole, so nothing jumps as one is
	-- changed for the other: the beast's as it takes fire, the worn ones' as they have cooled.
	HOT_FROM = Color3.fromRGB(140, 72, 84),
	WORN_COLD = table.freeze({
		HotDragonWings = Color3.fromRGB(92, 50, 72),
		HotDragonTail = Color3.fromRGB(140, 98, 112),
	}) :: { [string]: Color3 },
	-- Its breath on the ground and in the pass: the flame's length and width.
	PASS_REACH = 66,
	PASS_WIDTH = 24,
	-- From here on nothing of the change is seen on it, though it eases on until FREE.
	FREE_LEAST = 2.35,
	-- A tornado's beat: raised, beaten and folded again by these (seconds), its wings this far up and down (degrees). The
	-- tornado goes as they come down (DragonFireCore.Tornado.SPIN_UP).
	RAISE = 0.24,
	BEATEN = 0.5,
	FOLD = 0.6,
	WINGS_UP = 62,
	WINGS_DOWN = -24,
	-- The flame is on the floor this long after it leaves the jaws.
	FLIGHT = 0.2,
	-- The pass's own height is the clips' own.
	CLIP_HIGH = FormTune.HIGH,
	-- Read ahead (Warm), a clip is read this many groups of four letters a frame.
	WARM_GROUPS = 1024,
})

-- What a dragon is asked this frame.
export type TInput = {
	-- The floor under the player's root (what the body really stands over), and how high over it the root is flown.
	Place: Vector3,
	-- 1 in the open, less under a roof (DragonFormCore.LiftUnder).
	Lift: number,
	-- The stick, flat in the world, 0 to 1; the way the player looks, a unit.
	Stick: Vector3,
	Look: Vector3,
	IsFiring: boolean,
	IsFlying: boolean,
	FloorAt: (x: number, z: number, fromY: number) -> number?,
	-- Another player's: the way theirs faces (radians), nil for one's own.
	Facing: number?,
	-- On the way back: the way their root faces, and whether they walk.
	Heading: number?,
	IsGoing: boolean?,
}

type TClipBlock = { Width: number, Frames: number, Data: string }
type TPiece = {
	Handle: BasePart,
	-- Where it lies on the torso at rest, its size there, which column of the clip is its, and which of the dragon's takes its
	-- place.
	Rest: CFrame,
	Size: Vector3,
	Column: number,
	Kind: "Wings" | "Tail" | "Chest",
	IsShown: boolean,
	Grown: number,
}
type THot = { Look: SurfaceAppearance, Own: SurfaceAppearance, Part: BasePart, At: number, Step: number }
export type TStage = "Change" | "Dragon" | "Back" | "Short" | "Done"
export type TShow = {
	Model: Model,
	Folder: Folder,
	Stage: TStage,
	-- Seconds in its stage's own clock: from the press, or from its time being up; and at the last step.
	Age: number,
	Last: number,
	-- The flat way it leapt and the floor it was pressed on.
	Way: Vector3,
	Base: CFrame,
	Body: any,
	Fx: dragonFormFx.TFx,
	Pieces: { TPiece },
	Shells: { [string]: BasePart },
	Hots: { [string]: THot },
	-- The pieces that have come: each is lit once.
	Kindled: { [string]: boolean },
	-- The way it faces (radians) and how far it leans; where its middle is, how grown it is and how fast it goes: what a
	-- lens and a light are put on.
	Facing: number,
	Bank: number,
	At: Vector3,
	Velocity: Vector3,
	Grown: number,
	-- What the body wants its root to do.
	Wants: Vector3,
	Lead: number,
	-- The player's own joints this frame, from the floor under them (nil: the body is not posed).
	Limbs: { [string]: CFrame }?,
	-- The torso as it is drawn, for what is worn.
	IsBodyHidden: boolean,
	PutBy: { [Instance]: true },
	-- What the held tool is drawn with, for the tool and the fade it was looked up at.
	Held: { Tool: Tool, Amount: number, Items: { Instance } }?,
	Shadows: { BasePart },
	WornFrames: number,
	PutAway: number,
	IsBreathing: boolean,
	FlameSince: number,
	-- What its wings were last asked for (dragonWorn), and how long ago.
	Cue: dragonWorn.TAsk?,
	CueAge: number,
	-- Its jaws and its bones as its fire asks for them, made once.
	Mouth: (() -> CFrame)?,
	BoneAt: ((name: string) -> CFrame?)?,
	-- What it was asked at last: how high it may fly, and its floor.
	Lift: number,
	FloorY: number,
	HasCaught: boolean,
	-- What its way back begins from.
	FaceYaw: number,
	Ran: Vector3,
	Way2: dragonFormBack.TState?,
	Return: dragonWorn.TReturn,
	Laid: dragonWorn.TLaid,
	IsOver: boolean,
	-- The worn pieces that are to take over, kept out of sight until then; and those that have, each under a skin of heat that cools.
	Heirs: { TWorn },
	Heats: { { Part: BasePart, Look: SurfaceAppearance, Own: SurfaceAppearance, Cold: Color3 } },
	HeatStep: number,
	-- How much of the player's body is posed here (1: all of it), and how far they have walked off with it.
	Pose: number,
	Going: number,
	-- How faint the player's own body is drawn as the lens goes into its head (whoever has the lens says).
	Fade: number,
	FadeShown: number,
	Fading: { any }?,
	-- The lens goes (or went) into that head: the show of a player in first person, on their own screen.
	IsLensIn: boolean,
	OnFootfall: ((at: Vector3, weight: number, isHand: boolean) -> ())?,
	OnBeat: ((at: Vector3, size: number) -> ())?,
	OnLand: ((at: Vector3, isWhole: boolean) -> ())?,
	OnFlame: ((isOn: boolean, mouth: CFrame) -> ())?,
}
-- One of the Dragon's worn pieces, and the kit's look it is hot in.
type TWorn = { Part: BasePart, Hot: string }

-- ============================== The clips ==============================

local decoded: { [string]: buffer } = {}
-- Those being read ahead: what is made of each, where the next bytes go in it and the letter it is at.
type TReading = { Made: buffer, At: number, Letter: number }
local readings: { [string]: TReading } = {}

-- Base64, once a clip: the numbers as they were packed.
local VALUES: { [number]: number } = {}
for index, code in
	{ string.byte("ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/", 1, 64) } :: { number }
do
	VALUES[code] = index - 1
end

-- `most` more groups of clip `name` (all that is left with none said).
local function read(name: string, block: TClipBlock, most: number?)
	local text = block.Data
	local size = block.Width * block.Frames * 2
	local reading = readings[name]
	if not reading then
		-- (three bytes a group of four letters, a whole group past the end)
		reading = { Made = buffer.create(size + 4), At = 0, Letter = 1 }
		readings[name] = reading
	end
	local made, at = reading.Made, reading.At
	local last = if most then math.min(reading.Letter + most * 4 - 1, #text) else #text
	for index = reading.Letter, last, 4 do
		local a, b, c, d = string.byte(text, index, index + 3)
		local bits = VALUES[a] * 262144 + VALUES[b] * 4096 + (VALUES[c] or 0) * 64 + (VALUES[d] or 0)
		buffer.writeu8(made, at, bits // 65536)
		buffer.writeu8(made, at + 1, bits // 256 % 256)
		buffer.writeu8(made, at + 2, bits % 256)
		at = math.min(at + 3, size)
	end
	reading.At, reading.Letter = at, last + 1
	if last < #text then return end
	decoded[name] = made
	readings[name] = nil
end

local function clip(name: string): (buffer, TClipBlock)
	local block = (dragonFormClip :: any)[name] :: TClipBlock
	if not decoded[name] then read(name, block) end
	return decoded[name], block
end

-- Reads every clip ahead of the first press, so the press never waits for it: a little a frame, as every client does. Yields.
function dragonFormShow.Warm()
	for _, name in { "ChangeLimbs", "ChangeWorn" } do
		while not decoded[name] do
			read(name, (dragonFormClip :: any)[name], Tune.WARM_GROUPS)
			task.wait()
		end
	end
end

local SCALE, TURN, GROW = dragonFormClip.SCALE, dragonFormClip.TURN, dragonFormClip.GROW

local function frameAt(data: buffer, byte: number): CFrame
	return CFrame.new(
		buffer.readi16(data, byte) / SCALE,
		buffer.readi16(data, byte + 2) / SCALE,
		buffer.readi16(data, byte + 4) / SCALE,
		buffer.readi16(data, byte + 6) / TURN,
		buffer.readi16(data, byte + 8) / TURN,
		buffer.readi16(data, byte + 10) / TURN,
		buffer.readi16(data, byte + 12) / TURN
	)
end

-- The clip's frame at `seconds` and the share of the way to the next.
local function spotOf(block: TClipBlock, seconds: number): (number, number)
	local x = math.clamp(seconds * dragonFormClip.PER_SECOND, 0, block.Frames - 1)
	local index = math.min(math.floor(x), block.Frames - 2)
	return index, x - index
end

-- Column `column` (a place and a turn, `wide` numbers each) of clip `name` at `seconds`; and the number after it.
local function placed(name: string, seconds: number, column: number, wide: number): (CFrame, number)
	local data, block = clip(name)
	local index, share = spotOf(block, seconds)
	local a = (index * block.Width + column * wide) * 2
	local b = a + block.Width * 2
	local frame = frameAt(data, a):Lerp(frameAt(data, b), share)
	if wide < 8 then return frame, 1 end
	local from, to = buffer.readi16(data, a + 14) / GROW, buffer.readi16(data, b + 14) / GROW
	return frame, from + (to - from) * share
end

-- ============================== What is worn ==============================

local function modelsFolder(): Instance?
	local models = ReplicatedStorage:FindFirstChild("Models")
	return if models then models:FindFirstChild("Equipment") else nil
end

local WAIST = CFrame.new(0, -1, 0)

-- Copies of the wings, the tail and the chest, standing by themselves: placed by hand from the torso every frame.
local function dress(show: TShow)
	local equipment = modelsFolder()
	if not equipment then return end
	local columns: { [string]: number } = {}
	for index, name in dragonFormClip.PIECES do
		columns[Tune.NAMES[name] or name] = index - 1
	end
	for _, modelName in Tune.MODELS do
		local model = equipment:FindFirstChild(modelName)
		if not model then continue end
		for _, accessory in model:GetChildren() do
			local source = accessory:FindFirstChild("Handle")
			local column = columns[accessory.Name]
			if not source or not source:IsA("BasePart") or not column then continue end
			local worn = source:FindFirstChildOfClass("Attachment")
			for _, child in source:GetChildren() do
				if child:IsA("Attachment") and child.Name ~= "Pivot" then worn = child end
			end
			if not worn then continue end
			local handle = source:Clone()
			handle.Name = accessory.Name
			handle.Anchored = true
			handle.CanCollide, handle.CanQuery, handle.CanTouch = false, false, false
			for _, child in handle:GetChildren() do
				if not child:IsA("SurfaceAppearance") then child:Destroy() end
			end
			table.insert(show.Pieces, {
				Handle = handle,
				Rest = WAIST * worn.CFrame:Inverse(),
				Size = source.Size,
				Column = column,
				Kind = if modelName == "DragonWings"
					then "Wings"
					elseif modelName == "DragonTail" then "Tail"
					else "Chest",
				IsShown = false,
				Grown = 1,
			})
		end
	end
end

local function placeWorn(show: TShow, torso: CFrame, name: string, seconds: number, isOn: { [string]: boolean })
	for _, piece in show.Pieces do
		local isShown = isOn[piece.Kind]
		if isShown ~= piece.IsShown then
			piece.IsShown = isShown
			piece.Handle.Parent = if isShown then show.Folder else nil
		end
		if not isShown then continue end
		local moved, grown = placed(name, seconds, piece.Column, 8)
		local rest = piece.Rest
		if math.abs(grown - piece.Grown) > 0.01 then
			piece.Grown = grown
			piece.Handle.Size = piece.Size * grown
		end
		piece.Handle.CFrame = torso * moved * CFrame.new(rest.Position * piece.Grown) * rest.Rotation
	end
end

-- A hidden body still throws its shadow, a square one under the dragon: off with it, and back.
local function unshade(show: TShow)
	for _, part in show.Model:GetDescendants() do
		if part:IsA("BasePart") and part.CastShadow then
			part.CastShadow = false
			table.insert(show.Shadows, part)
		end
	end
end

local function shadeAgain(show: TShow)
	for _, part in show.Shadows do
		part.CastShadow = true
	end
	table.clear(show.Shadows)
end

-- What the player really wears where the copies are drawn, and what they hold, out of the picture over PUT_BY.
local function putBy(show: TShow, share: number, isHeldAlone: boolean?)
	local model = show.Model
	local amount = math.round(share * 4) / 4
	local tool = model:FindFirstChildOfClass("Tool")
	if tool then
		local held = show.Held
		if not held or held.Tool ~= tool or held.Amount ~= amount then
			local items = {}
			for _, item in wornLooks.ToolDescendants(tool) do
				if not item:IsA("BasePart") and not item:IsA("Decal") then continue end
				table.insert(items, item)
				show.PutBy[item] = true
			end
			held = { Tool = tool, Amount = amount, Items = items }
			show.Held = held
		end
		for _, item in held.Items do
			if (item :: any).LocalTransparencyModifier ~= amount then
				(item :: any).LocalTransparencyModifier = amount
			end
		end
	end
	local folder = wornLooks.Of(model)
	if isHeldAlone or not folder or #show.Pieces == 0 then return end
	for _, piece in show.Pieces do
		-- (at once: its copy is in its place)
		local accessory = folder:FindFirstChild(piece.Handle.Name)
		local handle = if accessory then accessory:FindFirstChild("Handle") else nil
		if not handle or not handle:IsA("BasePart") then continue end
		if handle.LocalTransparencyModifier ~= 1 then handle.LocalTransparencyModifier = 1 end
		show.PutBy[handle] = true
	end
end

local function giveBack(show: TShow)
	show.Held = nil
	if next(show.PutBy) == nil then return end
	for item in show.PutBy do
		if item.Parent then (item :: any).LocalTransparencyModifier = 0 end
	end
	table.clear(show.PutBy)
	-- (hidden by a scene, or still by this: not seen for that)
	hiddenBodies.Keep(show.Model)
end

-- ============================== The heat ==============================

-- The player's own body in the fire that takes it: a shell a hair larger than each part, seen `lit` (0 to 1).
local function burn(show: TShow, lit: number)
	local model = show.Model
	if lit <= 0.02 then
		for name, shell in show.Shells do
			show.Shells[name] = nil
			shell:Destroy()
		end
		return
	end
	for _, name in dragonFormClip.LIMBS do
		local part = model:FindFirstChild(name)
		if not part or not part:IsA("BasePart") then continue end
		local shell = show.Shells[name]
		if not shell then
			shell = Instance.new("Part")
			shell.Name = `{name}Fire`
			shell.Anchored = true
			shell.CanCollide, shell.CanQuery, shell.CanTouch, shell.CastShadow = false, false, false, false
			shell.Material = Enum.Material.Neon
			shell.Color = Tune.SHELL
			shell.Transparency = 1
			local size = if name == "Head" then Vector3.one * 1.3 * part.Size.Y else part.Size + Vector3.one * 0.08
			shell.Size = size
			if name == "Head" then (shell :: any).Shape = Enum.PartType.Ball end
			shell.Parent = show.Folder
			show.Shells[name] = shell
		end
		shell.CFrame = part.CFrame
		local see = 1 - math.round(lit * 0.92 * 10) / 10
		if shell.Transparency ~= see then shell.Transparency = see end
	end
end

-- A piece of the dragon just come, glowing all over: its own look with its picture for its glow, taken off as it cools.
local function kindle(show: TShow, name: string, strength: number)
	if show.Kindled[name] then return end
	show.Kindled[name] = true
	local skins = show.Body.Skins
	local part = if skins then skins[name] else nil
	local own = if part then part:FindFirstChildOfClass("SurfaceAppearance") else nil
	local template = dragonFormFx.Template("Hot")
	if not part or not own or not template then return end
	local look = template:Clone() :: SurfaceAppearance
	look.EmissiveStrength = strength
	if strength <= 0 then look.Color = Tune.HOT_FROM end
	own.Parent = nil
	look.Parent = part
	show.Hots[name] = { Look = look, Own = own, Part = part, At = show.Age, Step = 0 }
end

local function cool(show: TShow, isDone: boolean)
	for name, hot in show.Hots do
		local share = (show.Age - hot.At) / Tune.HOT_SECONDS
		if isDone or share >= 1 then
			show.Hots[name] = nil
			hot.Look:Destroy()
			if hot.Part.Parent then hot.Own.Parent = hot.Part end
			continue
		end
		local step = math.floor(share * Tune.HOT_STEPS)
		if step == hot.Step then continue end
		hot.Step = step
		local gone = step / Tune.HOT_STEPS
		hot.Look.EmissiveStrength = Tune.HOT * (1 - gone) ^ 1.6
		hot.Look.Color = WHITE:Lerp(Tune.HOT_COLD, gone * gone)
	end
end

-- ============================== The dragon in the air of its change ==============================

local WINGS = table.freeze({ "up", "fwd", "elbow", "over", "off", "fan", "bend", "roll" })
-- Where each of those is in a row, left and right, and how the worn wings have it.
local WING_ROWS: { { Left: number, Right: number, Worn: number, IsUp: boolean } } = {}
for index, name in WINGS do
	WING_ROWS[index] = {
		Left = IX[`L{name}`],
		Right = IX[`R{name}`],
		Worn = (dragonFormClip.FIT :: any)[name],
		IsUp = name == "up",
	}
end
local COIL: { [number]: number } =
	table.freeze({ [IX.n1] = 14, [IX.n2] = 22, [IX.n3] = 6, [IX.n4] = -20, [IX.aim] = 6 })
local TAIL_UP = table.freeze({ -7, -8, -6, -3, 1, 4 })
local TAIL_ROWS = table.freeze({ IX.t1, IX.t2, IX.t3, IX.t4, IX.t5, IX.t6 })

-- The change laid over the flight's row (flow.py's overlay): up out of the worn wings' own pose into its beat, its body
-- pitched as its climb asks, its neck uncoiling, its tail out behind.
local function overlay(row: { number }, age: number)
	local rise = DragonFormCore.RiseUp(age)
	rise = dragonFormClip.FIT_UP + (rise - dragonFormClip.FIT_UP) * soft((age - Beats.WINGS) / 0.3)
	local base = row[IX.hips] + row[IX.spine] + row[IX.chest]
	local add = rise - base * (1 - smooth((age - 1.75) / 1))
	row[IX.hips] += add * 0.55
	row[IX.spine] += add * 0.2
	row[IX.chest] += add * 0.25
	-- The left a moment after the right: never the two as one.
	local late, share = soft((age - 0.012 - Beats.WINGS) / 0.42), soft((age - Beats.WINGS) / 0.42)
	for _, wing in WING_ROWS do
		local left, right, worn = wing.Left, wing.Right, wing.Worn
		row[left] = worn * (1 - late) + row[left] * late
		row[right] = worn * (1 - share) + row[right] * share
	end
	local coil = 1 - soft((age - Beats.NECK) / 0.42)
	for index, much in COIL do
		row[index] += much * coil
	end
	for index, much in TAIL_UP do
		late = age - 0.03 * (index - 1)
		row[TAIL_ROWS[index]] += much * soft((late - 0.8) / 0.4) * (1 - soft((late - 1.4) / 0.5))
	end
end

local function facingOf(yaw: number): CFrame
	return CFrame.Angles(0, yaw, 0)
end

local function wayOf(yaw: number): Vector3
	return Vector3.new(-math.sin(yaw), 0, -math.cos(yaw))
end

-- A place in the kit's axes (right, ahead, up) turned with the body.
local function turned(yaw: number, x: number, ahead: number, up: number): Vector3
	return facingOf(yaw):VectorToWorldSpace(Vector3.new(x, up, -ahead))
end

local sizes = { All = 1, Wings = 1, Tail = 1, Neck = 1, Body = 1, Lengths = { Neck = 1, Tail = 1, Limbs = 1 } }
local whole = table.freeze({
	All = 1,
	Wings = 1,
	Tail = 1,
	Neck = 1,
	Body = 1,
	Lengths = table.freeze({ Neck = 1, Tail = 1, Limbs = 1 }),
})
local bodyInput: { [string]: any } = {}
local poseOptions: { [string]: any } = {}

local function stepBody(
	show: TShow,
	dt: number,
	input: TInput,
	place: Vector3,
	height: number,
	isChange: boolean,
	isHeldBack: boolean?
)
	local age = show.Age
	table.clear(bodyInput)
	bodyInput.Place = place
	bodyInput.Height = height
	bodyInput.Stick = input.Stick
	bodyInput.Look = input.Look
	bodyInput.IsFiring = input.IsFiring
	bodyInput.IsFlying = input.IsFlying
	bodyInput.FloorAt = input.FloorAt
	bodyInput.Facing = input.Facing
	-- (in its change it is laid by hand each frame, never eased or stepped less)
	bodyInput.IsRemote = input.Facing ~= nil and not isChange
	if isHeldBack then bodyInput.IsHeldBack = true end
	if isChange then
		bodyInput.IsHeldBack = true
		bodyInput.IsFlying = true
		bodyInput.IsFiring = age >= Beats.BREATH
		bodyInput.Pace = DragonFormCore.Pace(age)
		bodyInput.Beat = DragonFormCore.BEAT_SECONDS * DragonFormCore.Phase(math.max(age, 0.8))
		bodyInput.Hand = smooth((age - Beats.HAND) / 0.5)
	elseif input.Facing == nil and dragonFormShow.IsAloft(show) then
		-- Its caster's client slows it for a wall (easeOf): read back off where it got to, each frame would slow it again.
		bodyInput.Pace = DragonFormCore.Tune.PACE
	end
	local velocity, facing = show.Body:Step(dt, bodyInput)
	show.Wants = velocity
	show.Facing = math.atan2(-facing.X, -facing.Z)
end

local function stepChange(show: TShow, dt: number, input: TInput)
	local age, lift = show.Age, input.Lift
	local floor = input.Place
	local height = DragonFormCore.Height(age, lift)
	-- (the clip carries its own height; under a roof it is lowered whole)
	local lowered = height - DragonFormCore.Height(age, 1)
	local own = soft((age - Beats.HAND) / 0.9)
	show.Lead = Tune.LEAD * own
	stepBody(show, dt, input, floor - wayOf(show.Facing) * show.Lead, height - Tune.CLIP_HIGH, true)

	local ground = CFrame.new(floor) * facingOf(show.Facing)
	if age < Beats.BODY then
		local limbs = show.Limbs or {}
		show.Limbs = limbs
		for index, name in dragonFormClip.LIMBS do
			local frame = placed("ChangeLimbs", age, index - 1, 7)
			limbs[name] = ground * (frame + UP * lowered)
		end
	else
		show.Limbs = nil
	end

	-- The middle of it all, one path: the torso's, then the dragon's chest, which is swung to where the torso was.
	local row = show.Body.Row
	local chest = show.Body:ChestOf(row) :: Vector3
	local heave = (chest.Z - Tune.CLIP_HIGH) * soft((age - Beats.WINGS) / 1.5)
	local middle = floor + UP * (height + heave) + turned(show.Facing, chest.X * own, (chest.Y - Tune.LEAD) * own, 0)
	local fit = dragonFormClip.FIT_CHEST
	local off = facingOf(show.Facing):VectorToWorldSpace(Vector3.new(fit[1], fit[2], fit[3]))
	local left = 1 - soft((age - Beats.WINGS) / 0.5)
	show.At = middle + off * (soft((age - Beats.WINGS + 0.3) / 0.3) * left)
	local size = DragonFormCore.Size(age)
	show.Grown = math.clamp((size - DragonFormCore.SMALLEST) / (1 - DragonFormCore.SMALLEST), 0, 1)
	show.Bank = -math.rad(row[IX.bank] or 0) * smooth((age - Beats.HAND) / 0.8)
	if age < Beats.WINGS then return end

	overlay(row, age)
	sizes.All = size
	sizes.Wings = 1
	sizes.Tail = if age >= Beats.TAIL then 1 else 0
	sizes.Body = if age >= Beats.BODY then 1 else 0
	sizes.Neck = sizes.Body
	sizes.Lengths.Neck = DragonFormCore.NeckOut(age)
	sizes.Lengths.Tail = DragonFormCore.TailOut(age)
	sizes.Lengths.Limbs = DragonFormCore.LimbsOut(age)
	show.Body:SetSizes(sizes)
	table.clear(poseOptions)
	poseOptions.Dt = dt
	poseOptions.TailRate = 9.5
	poseOptions.TailDamp = 0.95
	poseOptions.IsTailFree = true
	poseOptions.HeaveBy = (height - Tune.CLIP_HIGH) * 0.6
	poseOptions.ChestAt = middle + off * left
	show.Body:Pose(row, poseOptions)
end

-- ============================== The dragon, and the way back ==============================

-- On its feet it raises a Fire Tornado with its own wings: thrown up and open, then beaten down and forward, and folded
-- again. `age` seconds from the press. False once it is over.
local function beatWings(row: { number }, age: number): boolean
	local share = soft(age / Tune.RAISE) * (1 - soft((age - Tune.BEATEN) / Tune.FOLD))
	if share <= 0 and age > Tune.BEATEN then return false end
	local up = Tune.WINGS_UP + (Tune.WINGS_DOWN - Tune.WINGS_UP) * soft((age - Tune.RAISE) / (Tune.BEATEN - Tune.RAISE))
	for _, wing in WING_ROWS do
		local open = if wing.IsUp then up else wing.Worn
		local left, right = wing.Left, wing.Right
		row[left] += (open - row[left]) * share
		row[right] += (open - row[right]) * share
	end
	-- Out of the fold it holds them in as it stands.
	row[IX.Lfurl] *= 1 - share
	row[IX.Rfurl] *= 1 - share
	return true
end

local function stepDragon(show: TShow, dt: number, input: TInput)
	local body = show.Body
	local floor = input.Place
	local state = body.State
	local isUp = state == "air" or state == "off"
	-- On the floor the player's place is its middle, in the air its chest: from one to the other as it comes down.
	local lead = if isUp then Tune.LEAD else 0
	local step = Tune.LEAD / Tune.LEAD_SECONDS * dt
	show.Lead += math.clamp(lead - show.Lead, -step, step)
	local height = 0
	if isUp then
		height = DragonFormCore.Height(show.Age, input.Lift) - Tune.CLIP_HIGH
	elseif state == "land" then
		height = (DragonFormCore.Height(show.Age, input.Lift) - Tune.CLIP_HIGH) * (1 - smooth(body.StateAt / 0.95))
	end
	local cue = if state == "ground" then dragonWorn.CueOf(show.Model) else nil
	if cue ~= show.Cue then
		show.Cue = cue
		-- (one that was asked before it stood here is over)
		show.CueAge = if cue and cue.Cue == "Tornado" then 0 else math.huge
	end
	show.CueAge += dt
	local cueAge = show.CueAge
	local isBeating = cueAge < Tune.BEATEN + Tune.FOLD
	stepBody(show, dt, input, floor - wayOf(show.Facing) * show.Lead, height, false, isBeating)
	local row = body.Row
	if isBeating then
		beatWings(row, cueAge)
		table.clear(poseOptions)
		poseOptions.Dt = dt
		body:Pose(row, poseOptions)
	end
	local chest = body:ChestOf(row) :: Vector3
	show.At = floor + UP * (chest.Z + height) + turned(show.Facing, chest.X, chest.Y - show.Lead, 0)
	show.Grown = 1
	show.Bank = if isUp then -math.rad(row[IX.bank] or 0) else 0
	show.Limbs = nil
end

-- The kit's look for each of the Dragon's worn pieces, by what its name begins with.
local WORN_AS = table.freeze({
	Wing = "HotDragonWings",
	Hand = "HotDragonWings",
	Web = "HotDragonWings",
	Finger = "HotDragonWings",
	Tip = "HotDragonWings",
	Tail = "HotDragonTail",
	Blades = "HotDragonTail",
}) :: { [string]: string }

-- What a body wears that takes over from the beast's: the handles of the Dragon's own wings and tail (named so by nobody
-- else's: a Gargoyle's wings have no hands, no other tail ends in blades), with the kit's look they are hot in.
local function heirsOf(model: Model): { TWorn }
	local heirs: { TWorn } = {}
	local folder = wornLooks.Of(model)
	if not folder then return heirs end
	local hasWings, hasTail = folder:FindFirstChild("HandRight") ~= nil, folder:FindFirstChild("Blades") ~= nil
	if not hasWings and not hasTail then return heirs end
	for _, accessory in folder:GetChildren() do
		local hot = WORN_AS[string.match(accessory.Name, "^%a[a-z]+") or ""]
		if not hot or not (if hot == "HotDragonTail" then hasTail else hasWings) then continue end
		local part = accessory:FindFirstChild("Handle")
		if part and part:IsA("BasePart") then table.insert(heirs, { Part = part, Hot = hot }) end
	end
	return heirs
end

-- The way back begins: from whatever it was doing.
local function turnBack(show: TShow, room: number?)
	show.Stage = "Back"
	show.Age, show.Last = 0, -1 / 60
	show.FaceYaw = show.Facing
	show.Ran = show.Wants
	table.clear(show.Kindled)
	show.Way2 = dragonFormBack.New(show.Body.Row, show.Body:Chest().Position, room)
	-- What they wear grows out of them as the beast goes in: said ahead, so none of it is seen whole before.
	dragonWorn.Return(show.Model, show.Return)
	dragonWorn.Lay(show.Model, show.Laid)
	show.Heirs = heirsOf(show.Model)
end

local function stepBack(show: TShow, dt: number, input: TInput)
	local state = show.Way2 :: dragonFormBack.TState
	local age = show.Age
	-- Once the body is its player's again it is posed over where they turn and go.
	local yaw = show.FaceYaw
	local heading = input.Heading
	if heading and age > Back.FREE - 0.1 then
		yaw += DragonFormCore.Wrap(heading - yaw) * (1 - math.exp(-14 * dt))
		show.FaceYaw = yaw
	end
	local ground = CFrame.new(input.Place) * facingOf(yaw)
	show.Base = ground
	-- What it was running at is run out.
	show.Wants = show.Ran * (1 - smooth(age / Tune.BACK_BRAKE))
	dragonFormBack.Step(state, show.Body, age, dt, ground, nil)
	local torso = state.Torso.Position
	show.At = if age < Back.GONE then (show.Body:Chest().Position):Lerp(torso, soft((age - 0.4) / 0.5)) else torso
	-- The lens comes home ahead of the last of it.
	show.Grown = 1 - soft((age - 0.35) / 0.95)
	show.Bank = 0
	show.Facing = yaw
	show.Limbs = if age >= Back.SHOWN - 0.05 then state.Limbs else nil
	-- Their own motion comes back under it, sooner if they walk off.
	show.Pose = 1 - soft((age - Back.FREE - 0.1) / (Back.END - Back.FREE - 0.15))
	if input.IsGoing then show.Going = math.min(show.Going + dt / 0.22, 1) end
	show.Pose *= 1 - smooth(show.Going)
end

-- ============================== One of them ==============================

-- `model`'s Dragon Form begins on the floor `floor`, leaping along the flat unit `way`. `isGrown`: it was one already when
-- this client came to see it.
function dragonFormShow.New(model: Model, floor: Vector3, way: Vector3, isGrown: boolean): TShow
	local folder = Instance.new("Folder")
	folder.Name = "DragonForm"
	folder.Parent = Workspace
	local yaw = math.atan2(-way.X, -way.Z)
	local body = dragonBody.New(folder)
	local show: TShow = {
		Model = model,
		Folder = folder,
		Stage = if isGrown then "Dragon" else "Change",
		Age = if isGrown then 60 else 0,
		Last = if isGrown then 60 else -1 / 60,
		Way = way,
		Base = CFrame.lookAlong(floor, way),
		Body = body,
		Fx = dragonFormFx.New(),
		Pieces = {},
		Shells = {},
		Hots = {},
		Kindled = {},
		Facing = yaw,
		Bank = 0,
		At = floor + UP * 3,
		Velocity = Vector3.zero,
		Grown = if isGrown then 1 else 0,
		Wants = Vector3.zero,
		Lead = 0,
		Limbs = nil,
		IsBodyHidden = false,
		PutBy = {},
		Held = nil,
		Shadows = {},
		WornFrames = 0,
		PutAway = 0,
		IsBreathing = false,
		FlameSince = 0,
		Cue = dragonWorn.CueOf(model),
		CueAge = math.huge,
		Mouth = nil,
		BoneAt = nil,
		Lift = 1,
		FloorY = floor.Y,
		HasCaught = isGrown,
		FaceYaw = yaw,
		Ran = Vector3.zero,
		Way2 = nil,
		Return = { Wings = 1.5, Tail = 1.35, Chest = 1, Back = 0.02, Body = 0.6, IsHeld = true },
		Laid = { Pose = table.create(9, 0), Share = 1 },
		IsOver = false,
		Heirs = {},
		Heats = {},
		HeatStep = -1,
		Pose = 1,
		Going = 0,
		Fade = 0,
		FadeShown = 0,
		Fading = nil,
		IsLensIn = false,
		OnFootfall = nil,
		OnBeat = nil,
		OnLand = nil,
		OnFlame = nil,
	}
	if isGrown then
		body:Write({ State = "ground", Facing = yaw, Place = floor })
		body:SetSizes(whole)
	else
		body:Write({ State = "air", Pace = 40, Beat = 0, Thrust = 1, Facing = yaw, Place = floor })
		dress(show)
	end
	body.OnFootfall = function(at: Vector3, size: number, isHand: boolean)
		dragonFormFx.Footfall(at, size)
		if show.OnFootfall then show.OnFootfall(at, size, isHand) end
	end
	body.OnBeat = function(at: Vector3, size: number)
		-- (the change's own stroke has its own air)
		if show.Age < Beats.FLAME or show.Stage == "Back" then return end
		dragonFormFx.Beat(show.At, math.min(size, 1))
		if show.OnBeat then show.OnBeat(at, size) end
	end
	body.OnLand = function(at: Vector3, _: number, which: string)
		if show.OnLand then show.OnLand(at, which == "Fore") end
	end
	return show
end

-- The change is let go of before its own end (a wall or the map's edge ends the pass): false while it is still being made.
function dragonFormShow.EndChange(show: TShow): boolean
	if show.Stage ~= "Change" then return show.Stage == "Dragon" end
	if show.Age < Tune.FREE_LEAST then return false end
	show.Stage = "Dragon"
	show.Body:SetSizes(whole)
	cool(show, true)
	return true
end

-- If it lets go of the air `late` seconds from now: the seconds until it starts to come down (its fire dies away first, and it
-- waits for its beat), and how far it goes from there to where it stands.
function dragonFormShow.ComesDown(show: TShow, late: number): (number, number)
	local mind = show.Body.Mind
	if mind.State ~= "air" then return 0, if mind.State == "land" then dragonBody.SlideLeft(mind.At) else 0 end
	local age = show.Age
	local quiet = dragonBody.QuietIn(mind.Fire, late, Beats.BREATH - age)
	local phase = if show.Stage == "Change"
		then DragonFormCore.Phase(age + quiet) + math.max(age + quiet - Beats.FREE, 0) / DragonFormCore.BEAT_SECONDS
		else (mind.Beat + quiet) / DragonFormCore.BEAT_SECONDS
	return quiet + dragonBody.BeatIn(phase), dragonBody.SlideLeft(0)
end

-- The soonest it can let go of the air, seconds from now.
function dragonFormShow.FreeIn(show: TShow): number
	return if show.Stage == "Change" then math.max(Tune.FREE_LEAST - show.Age, 0) else 0
end

dragonFormShow.AirTurning = dragonBody.AirTurning

-- Whether it flies: in its change, its pass, or coming down out of it (not on its feet yet).
function dragonFormShow.IsAloft(show: TShow): boolean
	return show.Stage == "Change" or (show.Stage == "Dragon" and show.Body.State ~= "ground")
end

-- Its time is up: the way back from here on. `room`: studs from the floor to the roof over it (nil: none).
function dragonFormShow.TurnBack(show: TShow, room: number?)
	if show.Stage == "Back" or show.Stage == "Done" then return end
	turnBack(show, room)
end

-- The jaws, as its flame leaves them: along its head on its feet; flown, down to where the server burns (FootAt).
local function mouthOf(show: TShow): CFrame
	local mouth = show.Body:Mouth() :: CFrame
	if not dragonFormShow.IsAloft(show) then return mouth end
	local look = mouth.LookVector
	local gaze = Vector3.new(look.X, 0, look.Z)
	local way = if gaze.Magnitude > 0.05 then gaze.Unit else wayOf(show.Facing)
	local ahead = DragonFormCore.FootAt(show.Age - Beats.FLAME, show.Lift)
	local foot = Vector3.new(show.At.X, show.FloorY, show.At.Z) + way * ahead
	return CFrame.lookAt(mouth.Position, foot)
end

local function stepFlame(show: TShow, dt: number)
	local isOn = show.Stage ~= "Back" and show.Body.Fire > 0.05
	local isPass = isOn and dragonFormShow.IsAloft(show)
	if isOn ~= show.IsBreathing then
		show.IsBreathing = isOn
		show.FlameSince = 0
		if isOn then
			dragonFormFx.Belch(mouthOf(show), if isPass then 1 else 0.55)
		else
			dragonFireFx.BreathEnd(show)
		end
		if show.OnFlame then show.OnFlame(isOn, mouthOf(show)) end
	end
	show.FlameSince += dt
	if isOn then
		local mouth = show.Mouth
		if not mouth then
			mouth = function(): CFrame
				return mouthOf(show)
			end
			show.Mouth = mouth
		end
		dragonFireFx.Breath(
			show,
			mouth,
			if isPass then Tune.PASS_REACH else FormTune.BREATH_REACH,
			if isPass then Tune.PASS_WIDTH else FormTune.BREATH_WIDTH
		)
	end
	local foot: Vector3? = nil
	if isPass and show.FlameSince > Tune.FLIGHT then
		local _, ends = dragonFireFx.IsBreathing(show)
		foot = if ends then dragonFireFx.FloorUnder(ends, 4, 14) else nil
		if foot and not show.HasCaught then
			show.HasCaught = true
			dragonFormFx.Caught(foot)
		end
	end
	dragonFormFx.Road(show.Fx, foot, wayOf(show.Facing), dt)
end

local isWorn: { [string]: boolean } = {}

-- One frame: `dt` seconds of the match's clock on. Draws the dragon and says, in the show, where it is and what it wants; the
-- player's own body is posed by whoever has its joints (Limbs) and hidden here.
function dragonFormShow.Step(show: TShow, dt: number, input: TInput)
	if show.Stage == "Done" then return end
	local before = show.At
	show.Lift, show.FloorY = input.Lift, input.Place.Y
	show.Last = show.Age
	show.Age += dt
	if show.Stage == "Change" and show.Age >= Beats.FREE then
		show.Stage = "Dragon"
		show.Body:SetSizes(whole)
		cool(show, true)
	end
	if show.Stage == "Change" then
		stepChange(show, dt, input)
	elseif show.Stage == "Dragon" then
		stepDragon(show, dt, input)
	else
		stepBack(show, dt, input)
		-- (what is left of it is drawn on their body: with a scene having that out of the picture it is over)
		local isUnseen = show.Age >= Back.SHOWN and hiddenBodies.Is(show.Model, HIDER)
		if show.Age >= Back.END or isUnseen then show.Stage = "Done" end
	end
	if dt > 0 then show.Velocity = (show.At - before) / dt end
end

local warmth: { string } = { "Wings", "Tail", "Body", "Neck" }
-- When each part of it takes fire on the way back, and over how long.
local HEAT_AT = table.freeze({ Tail = 0.44, Wings = 0.6, Body = 0.5, Neck = 0.52 }) :: { [string]: number }
local HEAT_OVER = 0.36

-- A piece of it taking fire, `step` of HOT_STEPS hot.
local function lightUp(hot: THot, step: number)
	if step == hot.Step then return end
	hot.Step = step
	hot.Look.EmissiveStrength = Tune.HOT * step / Tune.HOT_STEPS
	hot.Look.Color = WHITE:Lerp(Tune.HOT_FROM, (1 - step / Tune.HOT_STEPS) ^ 1.5)
end

-- The beast lights up from within before it goes in.
local function heatUp(show: TShow)
	for _, name in warmth do
		local share = (show.Age - HEAT_AT[name]) / HEAT_OVER
		if share <= 0 then continue end
		kindle(show, name, 0)
		local hot = show.Hots[name]
		if not hot then continue end
		lightUp(hot, math.floor(math.min(share, 1) * Tune.HOT_STEPS))
	end
end

-- Each of those glows as what it takes over from does, its own painting as fire (the kit's), which cools into its own.
local function heatWorn(show: TShow)
	for _, heir in heirsOf(show.Model) do
		local part, name = heir.Part, heir.Hot
		local own = part:FindFirstChildOfClass("SurfaceAppearance")
		local template = dragonFormFx.Template(name)
		if not own or not template then continue end
		local look = template:Clone() :: SurfaceAppearance
		look.EmissiveStrength = Tune.HOT
		own.Parent = nil
		look.Parent = part
		table.insert(show.Heats, { Part = part, Look = look, Own = own, Cold = Tune.WORN_COLD[name] })
	end
end

local function coolWorn(show: TShow, isDone: boolean)
	if #show.Heats == 0 then return end
	local gone = (show.Age - Back.OVER) / Tune.HEAT_SECONDS
	if isDone or gone >= 1 then
		for _, heat in show.Heats do
			heat.Look:Destroy()
			-- (one painted meanwhile has its new look already)
			if heat.Part.Parent and not heat.Part:FindFirstChildOfClass("SurfaceAppearance") then
				heat.Own.Parent = heat.Part
			end
		end
		table.clear(show.Heats)
		return
	end
	local step = math.floor(math.max(gone, 0) * Tune.HEAT_STEPS)
	if step == show.HeatStep then return end
	show.HeatStep = step
	local share = step / Tune.HEAT_STEPS
	for _, heat in show.Heats do
		heat.Look.EmissiveStrength = Tune.HOT * (1 - share) ^ 1.6
		heat.Look.Color = WHITE:Lerp(heat.Cold, share ^ 1.2)
	end
end

-- The rest of a frame of the way back.
local function dressBack(show: TShow, dt: number)
	local model = show.Model
	local age = show.Age
	local state = show.Way2 :: dragonFormBack.TState
	local isHidden = age < Back.SHOWN
	if show.IsBodyHidden and not isHidden then
		show.IsBodyHidden = false
		hiddenBodies.Show(model, HIDER)
		dragonWorn.Show(model)
		shadeAgain(show)
	elseif isHidden then
		show.IsBodyHidden = true
		hiddenBodies.Hide(model, HIDER)
	end

	local to = show.Return
	dragonFormBack.Worn(age, to)
	-- The worn wings are held on the beast's from before they are seen: a joint is drawn a frame after it is written.
	dragonFormBack.WornPose(age, show.Laid.Pose)
	show.Laid.Share = 1 - soft((age - Back.OVER - 0.35) / 0.5)
	to.IsHeld = age < Back.OVER
	if to.IsHeld then
		for _, heir in show.Heirs do
			if heir.Part.LocalTransparencyModifier ~= 1 then heir.Part.LocalTransparencyModifier = 1 end
		end
	elseif not show.IsOver then
		show.IsOver = true
		heatWorn(show)
	end
	coolWorn(show, false)
	-- What they hold is in their hand again as that is theirs.
	if not isHidden then
		if age < Back.FREE + Tune.PUT_BY then
			putBy(show, 1 - math.clamp((age - Back.FREE) / Tune.PUT_BY, 0, 1), true)
		else
			giveBack(show)
		end
	end
	local fade = math.round(show.Fade * 12) / 12
	burn(show, if isHidden then 0 else (1 - smooth((age - Tune.COOL_FROM) / Tune.SHELL_COOL)) * (1 - fade))
	if fade > 0 or show.FadeShown > 0 then
		-- (every frame: what writes a body's fade by the zoom puts it back)
		show.FadeShown = fade
		local fading = show.Fading
		if not fading then
			fading = {}
			for _, part in wornLooks.Parts(model, model:GetDescendants()) do
				if part:IsA("BasePart") or part:IsA("Decal") then table.insert(fading, part) end
			end
		end
		show.Fading = if fade > 0 then fading else nil
		for _, part in fading do
			if part.LocalTransparencyModifier ~= fade then part.LocalTransparencyModifier = fade end
		end
	end
	if age < Back.GONE then heatUp(show) end
	dragonBackFx.Step(show.Fx, show.Body, state, age, show.Last, dt, show.Base, 1 - fade, show.IsLensIn)
end

-- It is cut short, wherever it is: the player's own body is there again, whoever poses it, and all of the dragon is drawn into
-- it (StepShort, by itself from here on). False where there is nothing to draw in, or nobody to
-- see it (the lens is back in that body's head at once): it is only to be destroyed.
function dragonFormShow.CutShort(show: TShow): boolean
	local torso = show.Model:FindFirstChild("Torso")
	local isDragon = show.Stage == "Dragon"
		or (show.Stage == "Change" and show.Age > Beats.BODY)
		or (show.Stage == "Back" and show.Age < Back.SHOWN - 0.1)
	-- (nor with their body out of the picture: a scene has it)
	if hiddenBodies.Is(show.Model, HIDER) then return false end
	if show.IsLensIn or not isDragon or not torso or not torso:IsA("BasePart") or not show.Model.Parent then
		return false
	end
	local chest = show.Body:Chest().Position
	if (torso.Position - chest).Magnitude > Tune.SHORT_REACH then return false end
	dragonFireFx.BreathEnd(show)
	cool(show, true)
	burn(show, 0)
	show.Stage = "Short"
	show.Age, show.Last = 0, 0
	table.clear(show.Kindled)
	local was = show.Way2
	local state = dragonFormBack.New(if was then was.Row else show.Body.Row, chest, nil)
	if was then state.Whole = table.clone(was.Drawn) end
	show.Way2 = state
	show.Return.IsHeld = false
	show.Return.Wings, show.Return.Tail = Tune.SHORT_WORN, Tune.SHORT_WORN
	show.Return.Back, show.Return.Body = Tune.SHORT_WORN, 1
	dragonWorn.Return(show.Model, show.Return)
	giveBack(show)
	return true
end

-- One frame of that. False once it is in, or the body it goes into is gone.
function dragonFormShow.StepShort(show: TShow, dt: number): boolean
	local state = show.Way2
	local torso = show.Model:FindFirstChild("Torso")
	if show.Stage ~= "Short" or not state or not torso or not torso:IsA("BasePart") then return false end
	if hiddenBodies.Is(show.Model, HIDER) then return false end
	show.Last = show.Age
	show.Age += dt
	if show.IsBodyHidden then
		if show.Age < Tune.SHORT_HELD then
			hiddenBodies.Hide(show.Model, HIDER)
		else
			show.IsBodyHidden = false
			hiddenBodies.Show(show.Model, HIDER)
			dragonWorn.Show(show.Model)
			shadeAgain(show)
		end
	end
	local share = show.Age / Back.SHORT
	if dragonFormBack.Short(state, show.Body, show.Age, dt, torso.CFrame) then return false end
	local grown = Tune.SHORT_WORN + (1 - Tune.SHORT_WORN) * smooth((share - 0.3) / 0.7)
	show.Return.Wings, show.Return.Tail, show.Return.Back = grown, grown, grown
	for _, name in warmth do
		kindle(show, name, 0)
		local hot = show.Hots[name]
		if hot then lightUp(hot, math.floor(math.min(share / 0.6, 1) * Tune.HOT_STEPS)) end
	end
	dragonBackFx.Short(show.Fx, show.Body, state, show.Age / Back.SHORT, show.Last / Back.SHORT, dt)
	return true
end

-- What dragonFormFx is told of a frame of the change, written over each time.
local fxState: any = {}

-- The rest of the frame, once the body is where it goes: what is worn, hidden, alight and thrown.
function dragonFormShow.Dress(show: TShow, dt: number)
	local model = show.Model
	local age = show.Age
	if show.Stage == "Back" or show.Stage == "Done" then
		if show.Stage == "Back" then dressBack(show, dt) end
		stepFlame(show, dt)
		return
	end
	local isHidden = show.Stage == "Dragon" or age >= Beats.BODY
	local torso = model:FindFirstChild("Torso")
	local torsoFrame = if torso and torso:IsA("BasePart") then torso.CFrame else nil
	-- What is worn goes two frames before the body does: its owner keeps what was on before hiddenBodies puts it out, or an
	-- aura would come back dark.
	if isHidden or age >= Beats.BODY - 0.05 then
		if show.WornFrames == 0 then dragonWorn.Hide(model) end
		show.WornFrames += 1
		isHidden = isHidden and show.WornFrames > 2
	end
	if show.IsBodyHidden and not isHidden then
		show.IsBodyHidden = false
		hiddenBodies.Show(model, HIDER)
		dragonWorn.Show(model)
		show.WornFrames = 0
		shadeAgain(show)
		giveBack(show)
	end
	if isHidden then
		if not show.IsBodyHidden then unshade(show) end
		show.IsBodyHidden = true
		-- Again every frame: what writes a body's fade puts it back.
		hiddenBodies.Hide(model, HIDER)
		isWorn.Wings, isWorn.Tail, isWorn.Chest = false, false, false
		if show.Pieces[1] and torsoFrame then placeWorn(show, torsoFrame, "ChangeWorn", age, isWorn) end
	elseif torsoFrame then
		putBy(show, math.clamp(age / Tune.PUT_BY, 0, 1))
		isWorn.Wings = age < Beats.WINGS
		isWorn.Tail = age < Beats.TAIL
		isWorn.Chest = true
		placeWorn(show, torsoFrame, "ChangeWorn", age, isWorn)
	end
	burn(show, if isHidden then 0 else smooth((age - Tune.SHELL_FROM) / Tune.SHELL_SECONDS))

	if show.Stage == "Change" and age >= Beats.WINGS then
		kindle(show, "Wings", Tune.HOT)
		if age >= Beats.TAIL then kindle(show, "Tail", Tune.HOT) end
		if age >= Beats.BODY then
			kindle(show, "Body", Tune.HOT)
			kindle(show, "Neck", Tune.HOT)
		end
		cool(show, false)
	end
	stepFlame(show, dt)

	if age >= Beats.FREE + 0.1 then return end
	local hasDragon = age >= Beats.WINGS
	local boneAt = show.BoneAt
	if hasDragon and not boneAt then
		boneAt = function(name: string): CFrame?
			return show.Body:BoneAt(name)
		end
		show.BoneAt = boneAt
	end
	fxState.Age, fxState.Last, fxState.Dt = age, show.Last, dt
	fxState.At = show.At
	fxState.Base = CFrame.lookAlong(show.Base.Position, show.Way)
	fxState.Size = if hasDragon then sizes.All else 1
	fxState.Torso = if isHidden then nil else torsoFrame
	fxState.BoneAt = if hasDragon then boneAt else nil
	dragonFormFx.Step(show.Fx, fxState)
end

-- Everything of it gone and the player's own body as it was. `isAtOnce`: it was cut short, and goes in a breath of embers.
function dragonFormShow.Destroy(show: TShow, isAtOnce: boolean)
	if isAtOnce and show.Grown > 0.2 then
		if show.IsLensIn then
			-- (its fire would stand right before the lens)
			dragonFormFx.Throw("Burst", { Embers = 10 }, show.At, nil, 0.7)
		else
			dragonFormFx.Vanish(show.At)
		end
	end
	show.Stage = "Done"
	dragonFireFx.BreathEnd(show)
	cool(show, true)
	burn(show, 0)
	coolWorn(show, true)
	dragonWorn.Show(show.Model)
	dragonWorn.Return(show.Model, nil)
	dragonWorn.Lay(show.Model, nil)
	if show.IsBodyHidden then
		show.IsBodyHidden = false
		hiddenBodies.Show(show.Model, HIDER)
		shadeAgain(show)
	end
	giveBack(show)
	show.Body:Destroy()
	dragonFormFx.Free(show.Fx)
	for _, piece in show.Pieces do
		piece.Handle:Destroy()
	end
	table.clear(show.Pieces)
	show.Folder:Destroy()
end

return dragonFormShow

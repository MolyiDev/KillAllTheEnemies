-- What the Mini GOOBER throws, as it is drawn (Effects.GooberFx, Assets/effects/minigoober): the pop as a thing comes up
-- out of his head, the thing over his head and then in the air, tumbling and shedding its own light, and how each one
-- lands: the med kit broken open on its wearer's chest, the bomb on the floor in a blast as wide as the blow
-- it deals, the bag burst open over its wearer. EquipmentTricksController's Service says when; the coins are the
-- match's own (CoinsController).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local fxBudget = require(script.Parent.fxBudget)
local fxPaint = require(script.Parent.fxPaint)
local kitLayers = require(script.Parent.kitLayers)
local TricksCore = require(ReplicatedStorage.GlobalShared.Core.TricksCore)

local gooberFx = {}

type TGood = TricksCore.TGood

local FLIGHT = TricksCore.TRICKS.Service.FLIGHT

local UP = Vector3.yAxis
-- His light's own cyan: what a painted Light's colour takes the place of (Painted).
local KEY = Color3.fromRGB(62, 214, 240)

local Tune = table.freeze({
	POP = { Core = 1, Glow = 1, Pixels = 11, Shade = 5 },
	CLINK = { Core = 1, Pixels = 5 },
	BLAST = {
		Core = 1,
		Bars = 5,
		DarkBars = 3,
		Rays = 12,
		Sparks = 16,
		Molten = 9,
		Shade = 10,
		Afterglow = 1,
		Ring = 1,
		Echo = 1,
		Pops = 6,
		Glints = 14,
		Smoke = 6,
		Scorch = 1,
	},
	MEND = { Core = 1, Glow = 1, Ring = 1, Pixels = 17, Shade = 6, Glints = 7 },
	SPILL = { Core = 1, Glow = 1, Bars = 5, Pixels = 24, Shade = 9, Glints = 9 },
	-- The blast's dust: this many puffs, each its own way along the floor.
	DUST = 10,
	-- The thing in the air: how far over the straight way it goes, its turns end over end, and what it sheds a second.
	ARCS = { MedKit = 2.2, Bomb = 3.4, GoldBag = 1.2 } :: { [string]: number },
	TURNS = { MedKit = 1, Bomb = 1.75, GoldBag = 1 } :: { [string]: number },
	SHED = { MedKit = 46, Bomb = 62, GoldBag = 50 } :: { [string]: number },
	TAILS = { MedKit = "KitTail", Bomb = "BombTail", GoldBag = "GoldTail" } :: { [string]: string },
	-- The light a blow throws (VFX.md 86): a flash, spreading as it dies.
	FLASH = {
		Bomb = { Color = Color3.fromRGB(255, 170, 80), Brightness = 0.7, Range = 28 },
		GoldBag = { Color = Color3.fromRGB(255, 205, 90), Brightness = 0.4, Range = 18 },
	} :: { [string]: { Color: Color3, Brightness: number, Range: number } },
	FLASH_SECONDS = 0.4,
	FLASH_SPREAD = 0.45,
	-- A thing landed is kept unseen this long: the longest life of what it shed.
	LINGER = 0.45,
	-- Over the floor, so a flat ring never fights it for depth.
	LIFT = 0.1,
	-- A thing coming up out of the head is sized in this many steps: each write of a mesh's Size rebuilds it.
	GROW_STEPS = 10,
})

type TFlight = {
	Good: TGood,
	Part: BasePart,
	From: CFrame,
	Target: () -> Vector3,
	At: number,
	OnLanded: (Vector3) -> (),
	-- When it landed (nil: still flying): unseen from then, kept while what it shed fades where it hangs.
	LandedAt: number?,
}
type TFlash = { Holder: Attachment, Light: PointLight, Brightness: number, Range: number, At: number }

local kit = kitLayers.New({ Ring = true, Echo = true, Scorch = true })
local flights: { TFlight } = {}
local flashes: { TFlash } = {}
-- What each body's GOOBER holds over his head, by the body.
local held: { [Model]: { Part: BasePart, Size: Vector3 } } = {}
local clock = 0

local function template(name: string): Instance?
	if not kit.Templates then
		local effects = ReplicatedStorage:FindFirstChild("Effects")
		kit.Templates = if effects then effects:FindFirstChild("GooberFx") else nil
	end
	local templates = kit.Templates
	return if templates then templates:FindFirstChild(name) else nil
end

local function throw(name: string, counts: { [string]: number }, at: Vector3, up: Vector3?)
	if not template(name) then return end
	local layers = kitLayers.Place(kit, name, at, up)
	for layer, count in counts do
		local emitter = layers.Emitters[layer]
		if emitter then fxBudget.Emit(emitter, count) end
	end
end

local function goodOf(good: TGood): BasePart?
	local models = ReplicatedStorage:FindFirstChild("Models")
	local equipment = if models then models:FindFirstChild("Equipment") else nil
	local goods = if equipment then equipment:FindFirstChild("MiniGooberGoods") else nil
	local found = if goods then goods:FindFirstChild(good) else nil
	return if found and found:IsA("BasePart") then found:Clone() else nil
end

local function flash(good: string, at: Vector3)
	local tune = Tune.FLASH[good]
	if not tune then return end
	local holder = Instance.new("Attachment")
	holder.Name = "GooberFlash"
	holder.Position = at
	local light = Instance.new("PointLight")
	light.Color = tune.Color
	light.Brightness = tune.Brightness
	light.Range = tune.Range
	light.Parent = holder
	holder.Parent = Workspace.Terrain
	table.insert(
		flashes,
		{ Holder = holder, Light = light, Brightness = tune.Brightness, Range = tune.Range, At = clock }
	)
end

-- Runs `run`, what it throws in his light drawn in the colour that is painted (`color`, nil for its own).
function gooberFx.Painted(color: Color3?, run: () -> ())
	kitLayers.Painted(kit, fxPaint.Of(KEY, color), run)
end

-- The thing coming up out of the head open at `crown`.
function gooberFx.Pop(crown: CFrame)
	throw("Pop", Tune.POP, crown.Position, crown.UpVector)
end

-- The cap back on its seat.
function gooberFx.Clink(crown: CFrame)
	throw("Clink", Tune.CLINK, crown.Position, crown.UpVector)
end

-- What `character`'s GOOBER has over his head, at `at` and `scale` of its size this frame.
function gooberFx.Hold(character: Model, good: TGood, at: CFrame, scale: number)
	local holding = held[character]
	if not holding then
		local part = goodOf(good)
		if not part then return end
		holding = { Part = part, Size = part.Size }
		held[character] = holding
		part.Parent = Workspace
	end
	local size = holding.Size * math.round(scale * Tune.GROW_STEPS) / Tune.GROW_STEPS
	if holding.Part.Size ~= size then holding.Part.Size = size end
	holding.Part.CFrame = at
end

-- Drops what `character`'s GOOBER holds (his wearer is gone).
function gooberFx.Drop(character: Model)
	local holding = held[character]
	held[character] = nil
	if holding then holding.Part:Destroy() end
end

-- What `character`'s GOOBER holds leaves for `target` (asked each frame, so it follows who it is for), there in its
-- FLIGHT; `onLanded` is told where. Holding nothing (his act was out of sight), a `good` leaves from `from`.
function gooberFx.Throw(character: Model, good: TGood, from: CFrame, target: () -> Vector3, onLanded: (Vector3) -> ())
	local holding = held[character]
	held[character] = nil
	local part = if holding then holding.Part else goodOf(good)
	if not part then return end
	if holding then
		from = part.CFrame
		part.Size = holding.Size
	end
	part.CFrame = from
	local source = template(Tune.TAILS[good])
	if source then
		local copy = source:Clone() :: Attachment
		for _, emitter in copy:GetChildren() do
			if emitter:IsA("ParticleEmitter") then
				emitter.Rate = Tune.SHED[good]
				emitter.Enabled = true
			end
		end
		-- The bomb sheds off its fuse, wherever it has tumbled to.
		local fuse = part:FindFirstChild("Fuse")
		if fuse and fuse:IsA("Attachment") then copy.CFrame = fuse.CFrame end
		copy.Parent = part
	end
	part.Parent = Workspace
	table.insert(flights, {
		Good = good,
		Part = part,
		From = from,
		Target = target,
		At = clock,
		OnLanded = onLanded,
		LandedAt = nil,
	})
end

local function landed(flight: TFlight, at: Vector3)
	if flight.Good == "Bomb" then
		local floor = at + UP * Tune.LIFT
		throw("Blast", Tune.BLAST, floor, UP)
		local turn = math.random() * math.pi * 2
		for i = 1, Tune.DUST do
			local angle = turn + i / Tune.DUST * math.pi * 2
			throw("Dust", { Dust = 1 }, floor, Vector3.new(math.cos(angle), 0.05, math.sin(angle)).Unit)
		end
		flash("Bomb", floor + UP * 3)
	elseif flight.Good == "MedKit" then
		throw("Mend", Tune.MEND, at, UP)
	elseif flight.Good == "GoldBag" then
		throw("Spill", Tune.SPILL, at, UP)
		flash("GoldBag", at)
	end
	flight.OnLanded(at)
end

local function hide(part: BasePart)
	part.Transparency = 1
	for _, child in part:GetDescendants() do
		if child:IsA("ParticleEmitter") then child.Enabled = false end
	end
end

-- One frame of a thing in the air; true once it is over.
local function stepFlight(flight: TFlight): boolean
	local landedAt = flight.LandedAt
	if landedAt then
		if clock - landedAt < Tune.LINGER then return false end
		flight.Part:Destroy()
		return true
	end

	local good = flight.Good
	local u = (clock - flight.At) / FLIGHT[good]
	local target = flight.Target()
	if u >= 1 then
		flight.LandedAt = clock
		hide(flight.Part)
		landed(flight, target)
		return false
	end

	local from = flight.From.Position
	local at = from:Lerp(target, u) + UP * (Tune.ARCS[good] * 4 * u * (1 - u))
	-- Tumbling the way it goes, about its middle.
	local way = Vector3.new(target.X - from.X, 0, target.Z - from.Z)
	local axis = if way.Magnitude > 0.1 then UP:Cross(way.Unit) else Vector3.xAxis
	local spin = CFrame.fromAxisAngle(axis, Tune.TURNS[good] * math.pi * 2 * u)
	flight.Part.CFrame = CFrame.new(at) * spin * flight.From.Rotation
	return false
end

-- One frame of a flash; true once it is out.
local function stepFlash(lit: TFlash): boolean
	local u = (clock - lit.At) / Tune.FLASH_SECONDS
	if u >= 1 then
		lit.Holder:Destroy()
		return true
	end
	lit.Light.Brightness = lit.Brightness * (1 - u) ^ 2
	lit.Light.Range = lit.Range * (1 + Tune.FLASH_SPREAD * u)
	return false
end

local function stepAll<T>(list: { T }, step: (T) -> boolean)
	for index = #list, 1, -1 do
		if not step(list[index]) then continue end
		list[index] = list[#list]
		list[#list] = nil
	end
end

-- Once a frame, after whoever throws has moved.
function gooberFx.Step(dt: number)
	clock += dt
	stepAll(flights, stepFlight)
	stepAll(flashes, stepFlash)
	kitLayers.EndFrame(kit)
end

return gooberFx

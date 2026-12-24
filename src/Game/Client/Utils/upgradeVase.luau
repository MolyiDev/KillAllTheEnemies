-- An upgrade in the trader's vase as the upgrade pod holds it out (upgradePodShow): the stall's own models
-- (ReplicatedStorage.Models.StallGoods: `Vase`, `Glass`, `Light` and each upgrade's passive), SCALE times the stall's
-- size, riding an unseen carrier the pod moves. It comes out dark, its upgrade a silhouette in smoked glass, and is lit
-- in its rarity. Every piece is on a Motor6D off the carrier: a squash moves each by its Transform and resizes it in
-- steps; a colour is written only as it changes.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local vaseOpen = require(script.Parent.vaseOpen)
local DataCore = require(ReplicatedStorage.GlobalShared.Core.DataCore)

local upgradeVase = {}

local WHITE = Color3.new(1, 1, 1)

local Tune = table.freeze({
	SCALE = 1.35,
	-- What is in a vase stands this far over its foot, the vase this wide and this tall to its jewel's tip (the stall's
	-- models as they are, Assets/models/TraderRobot/goods/round5/vase/Vase.py).
	MIDDLE = 1.625,
	WIDE = 2.46,
	TALL = 3.78,
	-- Written in steps: a squash's sizes, a colour's light and its flash.
	SIZE_STEP = 1 / 50,
	LIGHT_STEP = 1 / 12,
	-- Unlit: its glass this colour, its upgrade this much of its paint.
	DARK = Color3.fromRGB(46, 50, 66),
	SHADE = 0.1,
	-- A flash takes its tinted pieces this far to white and its upgrade's glow this many times brighter.
	FLASH_WHITE = 0.65,
	FLASH_GLOW = 2.5,
	-- Its glass is this clear over what it was made: its upgrade is read from afar, against its own lit bay.
	GLASS_CLEAR = 0.1,
})

-- Its pieces' names (a vase whose lid comes off has it as a `Cap` and its `Jewel`: one that has not is drawn without),
-- and the ones in its rarity's colour.
local SHELL = table.freeze({ "Vase", "Glass", "Light", "Cap", "Jewel" })
local TINTED: { [string]: boolean } = table.freeze({ Glass = true, Light = true, Jewel = true })

-- As the pod draws it: its size, and how far its jewel's tip stands over its middle (the upgrade's) and its foot under.
upgradeVase.SCALE = Tune.SCALE
upgradeVase.DARK = Tune.DARK
upgradeVase.BOX = table.freeze({
	Size = Vector3.new(Tune.WIDE, Tune.TALL, Tune.WIDE) * Tune.SCALE,
	Top = (Tune.TALL - Tune.MIDDLE) * Tune.SCALE,
	Under = Tune.MIDDLE * Tune.SCALE,
})

-- A piece riding the carrier: its joint, its place off the carrier's middle and its size, at the pod's scale.
type TPiece = {
	Part: BasePart,
	Joint: Motor6D,
	Offset: Vector3,
	Size: Vector3,
	-- The size last written (an upgrade's).
	Written: Vector3,
	Look: SurfaceAppearance?,
	Transparency: number,
}

export type TVase = {
	Carrier: BasePart,
	-- The vase, its glass, its lid and its tinted lamps.
	Shell: { TPiece },
	Tinted: { SurfaceAppearance },
	-- The upgrades it has held by name, each made once, and the one in it.
	Goods: { [string]: TPiece },
	Good: TPiece?,
	IsShown: boolean,
	-- Its shell again, standing free, for its opening (vaseOpen), once it has been opened.
	Stand: { vaseOpen.TPart }?,
	-- What was last written.
	Stretch: Vector3,
	GoodScale: number,
	GoodTurn: CFrame,
	Tint: Color3,
	Shade: number,
	Glow: number,
}

local function templateOf(name: string): BasePart?
	local models = ReplicatedStorage:FindFirstChild("Models")
	local goods = if models then models:FindFirstChild("StallGoods") else nil
	local found = if goods then goods:FindFirstChild(name) else nil
	return if found and found:IsA("BasePart") then found else nil
end

-- What upgrade `upgradeId`'s passive is named in StallGoods.
local function nameOf(upgradeId: number): string
	local upgrade = DataCore.Upgrades.ById[upgradeId]
	return if upgrade then (string.gsub(upgrade.Name, " ", "")) else ""
end

-- A copy of StallGoods' `name`; a block of glass without it (a bare place).
local function copyOf(name: string): BasePart
	local template = templateOf(name)
	local part: BasePart
	if template then
		part = template:Clone()
	else
		part = Instance.new("Part")
		part.Name = name
		part.Size = Vector3.one
		part.CFrame = CFrame.new(0, Tune.MIDDLE, 0)
		part.Material = Enum.Material.Glass
	end
	part.Anchored = false
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Massless = true
	return part
end

local function pieceOf(vase: TVase, name: string): TPiece
	local part = copyOf(name)
	local offset = (part.Position - Vector3.yAxis * Tune.MIDDLE) * Tune.SCALE
	local size = part.Size * Tune.SCALE
	part.Size = size
	local joint = Instance.new("Motor6D")
	joint.Name = name
	joint.Part0 = vase.Carrier
	joint.Part1 = part
	joint.Transform = CFrame.new(offset)
	joint.Parent = part
	local transparency = part.Transparency
	part.Transparency = 1
	part.Parent = vase.Carrier
	return {
		Part = part,
		Joint = joint,
		Offset = offset,
		Size = size,
		Written = size,
		Look = part:FindFirstChildWhichIsA("SurfaceAppearance"),
		Transparency = transparency,
	}
end

local function stepped(value: number, step: number): number
	return math.round(value / step) * step
end

-- What is drawn of it now.
local function writeShown(vase: TVase)
	for _, piece in vase.Shell do
		piece.Part.Transparency = if vase.IsShown then piece.Transparency else 1
	end
	local good = vase.Good
	if good then good.Part.Transparency = if vase.IsShown then good.Transparency else 1 end
end

local function writeGood(vase: TVase)
	local good = vase.Good
	if not good then return end
	good.Joint.Transform = CFrame.new(good.Offset * vase.Stretch) * vase.GoodTurn
	local size = good.Size * vase.Stretch * vase.GoodScale
	if size == good.Written then return end
	good.Written = size
	good.Part.Size = size
end

local function writeGoodLight(vase: TVase)
	local look = if vase.Good then vase.Good.Look else nil
	if not look then return end
	look.Color = Color3.new(vase.Shade, vase.Shade, vase.Shade)
	look.EmissiveStrength = vase.Glow
end

-- A vase on `carrier` (an unseen part as big as it, its middle the upgrade's), empty, dark and not shown.
function upgradeVase.New(carrier: BasePart): TVase
	local vase: TVase = {
		Carrier = carrier,
		Shell = {},
		Tinted = {},
		Goods = {},
		Good = nil,
		IsShown = false,
		Stand = nil,
		Stretch = Vector3.one,
		GoodScale = 1,
		GoodTurn = CFrame.identity,
		Tint = WHITE,
		Shade = Tune.SHADE,
		Glow = 0,
	}
	for _, name in SHELL do
		if not templateOf(name) then continue end
		local piece = pieceOf(vase, name)
		table.insert(vase.Shell, piece)
		if name == "Glass" then piece.Transparency = math.min(piece.Transparency + Tune.GLASS_CLEAR, 0.9) end
		if TINTED[name] and piece.Look then table.insert(vase.Tinted, piece.Look) end
	end
	upgradeVase.Light(vase, WHITE, 0, 0)
	return vase
end

-- Puts upgrade `upgradeId` in it.
function upgradeVase.Hold(vase: TVase, upgradeId: number)
	local name = nameOf(upgradeId)
	local good = vase.Goods[name]
	if not good then
		good = pieceOf(vase, name)
		vase.Goods[name] = good
	end
	if vase.Good == good then return end
	if vase.Good then vase.Good.Part.Transparency = 1 end
	vase.Good = good
	writeGood(vase)
	writeGoodLight(vase)
	writeShown(vase)
end

-- Takes out what is in it.
function upgradeVase.Empty(vase: TVase)
	local good = vase.Good
	if not good then return end
	good.Part.Transparency = 1
	vase.Good = nil
end

function upgradeVase.Show(vase: TVase, isShown: boolean)
	if vase.IsShown == isShown then return end
	vase.IsShown = isShown
	writeShown(vase)
end

-- Its size about its middle: `wide` and `tall` of its own (a squash is wider and lower). What is in it `goodScale` of its
-- size and turned `goodTurn`.
function upgradeVase.Pose(vase: TVase, wide: number, tall: number, goodScale: number, goodTurn: CFrame)
	local across = math.max(stepped(wide, Tune.SIZE_STEP), Tune.SIZE_STEP)
	local stretch = Vector3.new(across, math.max(stepped(tall, Tune.SIZE_STEP), Tune.SIZE_STEP), across)
	local isStretched = stretch ~= vase.Stretch
	vase.Stretch = stretch
	vase.GoodScale = math.max(stepped(goodScale, Tune.SIZE_STEP), Tune.SIZE_STEP)
	vase.GoodTurn = goodTurn
	if isStretched then
		for _, piece in vase.Shell do
			piece.Joint.Transform = CFrame.new(piece.Offset * stretch)
			piece.Part.Size = piece.Size * stretch
		end
	end
	writeGood(vase)
end

-- Its glass and lamps in `color` and its upgrade in its paint by `lit` (0 dark, 1 lit), whitened by `flash` (0 to 1).
function upgradeVase.Light(vase: TVase, color: Color3, lit: number, flash: number)
	local level, white = stepped(lit, Tune.LIGHT_STEP), stepped(flash, Tune.LIGHT_STEP)
	local tint = Tune.DARK:Lerp(color, level):Lerp(WHITE, white * Tune.FLASH_WHITE)
	if tint ~= vase.Tint then
		vase.Tint = tint
		for _, look in vase.Tinted do
			look.Color = tint
		end
	end
	local shade = Tune.SHADE + (1 - Tune.SHADE) * level
	local glow = level + Tune.FLASH_GLOW * white
	if shade == vase.Shade and glow == vase.Glow then return end
	vase.Shade, vase.Glow = shade, glow
	writeGoodLight(vase)
end

-- A copy of `piece` standing free in `parent`, at its own size.
local function freed(piece: TPiece, parent: Instance): BasePart
	local part = piece.Part:Clone()
	local joint = part:FindFirstChildWhichIsA("Motor6D")
	if joint then joint:Destroy() end
	part.Anchored = true
	part.Transparency = piece.Transparency
	part.Size = piece.Size
	part.Parent = parent
	return part
end

-- Its shell standing free in `parent`, as its opening moves it (vaseOpen.TPart: placed over its foot).
function upgradeVase.Stand(vase: TVase, parent: Instance): { vaseOpen.TPart }
	local stand = vase.Stand
	if not stand then
		local made = table.create(#vase.Shell)
		for index, piece in vase.Shell do
			made[index] = {
				Part = freed(piece, parent),
				Offset = CFrame.new(piece.Offset + Vector3.yAxis * upgradeVase.BOX.Under),
				Size = piece.Size,
				Transparency = piece.Transparency,
			}
		end
		vase.Stand = made
		return made
	end
	for _, piece in stand do
		piece.Part.Parent = parent
	end
	return stand
end

-- Its shell's free copy put away.
function upgradeVase.PutAway(vase: TVase)
	for _, piece in vase.Stand or {} do
		piece.Part.Parent = nil
	end
end

-- What is in it, standing free in `parent` and lit in its paint (its owner destroys it), nil with nothing in it.
function upgradeVase.Free(vase: TVase, parent: Instance): BasePart?
	local good = vase.Good
	if not good then return nil end
	local part = freed(good, parent)
	local look = part:FindFirstChildWhichIsA("SurfaceAppearance")
	if look then
		look.Color = WHITE
		look.EmissiveStrength = 1
	end
	return part
end

return upgradeVase

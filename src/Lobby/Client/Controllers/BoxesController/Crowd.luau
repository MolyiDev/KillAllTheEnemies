-- What the rest of the lobby sees of somebody's opening (PlanCosmeticBoxes.md 7, "before everybody"): the big box spits
-- out a little one for them, it is fed and gives as theirs does, what comes out floats up over its owner, and the best is
-- held over their head by how rare it is, a Legendary or a Mythic under a pillar of its light. Nobody's body is moved by
-- it. A prize owned already is only shown. The great ones are told of in the chat (Tell).
--
-- All of it is drawn by each client from one message, and only while the corner is near enough to see.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local TextChatService = game:GetService("TextChatService")
local Workspace = game:GetService("Workspace")
-- Through PlayerScripts, the copy that runs: requiring the StarterPlayer one would load a second controller.
local GraphicsQualityController =
	require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.GraphicsQualityController)
local fxBudget = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.fxBudget)
local Components = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Components)
local Theme = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Theme)
local Translate = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Translate)
local voxels = require(StarterPlayer.StarterPlayerScripts.GlobalClient.Utils.voxels)
local SoundsCore = require(ReplicatedStorage.GlobalShared.Core.SoundsCore)
local Types = require(script.Parent.Types)
local boxShow = require(script.Parent.Parent.Parent.Utils.cosmeticBox.boxShow)
local boxTimes = require(script.Parent.Parent.Parent.Utils.cosmeticBox.boxTimes)
local cosmeticBox = require(script.Parent.Parent.Parent.Utils.cosmeticBox)

local Crowd = {}

export type TWon = { Item: Types.TItem, IsNew: boolean }

local UP = Vector3.yAxis
local FLAT = Vector3.new(1, 0, 1)
local SOFT = "rbxassetid://131076345923453"
local BLOCK = "rbxassetid://89149759592651"
local FRAME = "rbxassetid://75984748419851"

local Tune = table.freeze({
	-- Where the little ones land before the big one, in the corner's own space, and how many there are by the graphics tier.
	PLACES = table.freeze({
		cosmeticBox.CORNER * CFrame.new(4.2, 0.22, -11.2),
		cosmeticBox.CORNER * CFrame.new(-7.4, 0.22, -10.2),
		cosmeticBox.CORNER * CFrame.new(-1.4, 0.22, -13.4),
	}),
	LITTLES = table.freeze({ 1, 2, 3 }),
	SIZE = 0.6,
	MOUTH = cosmeticBox.CORNER * CFrame.new(0, 5, -3.6),
	-- Thrown out of the big one's mouth, over in one turn, and fed this long after it has landed.
	FLY = 0.62,
	ARC = 16.8,
	SETTLE = 0.25,
	-- It goes back in this long after its owner's last opening, or once they are so far from it.
	LINGER = 6,
	LEFT_STUDS = 26,
	SEEN = 130,
	-- One with nothing to eat is moved this often, and its swelling with its breath written this coarsely (studs).
	REST_STEP = 1 / 30,
	SLACK = 0.015,
	-- What it is fed comes from over its owner's shoulder.
	FED_FROM = Vector3.new(0, 1.4, -1.6),
	-- Over the owner's root: their head, the fan the prizes open in, and where the best is held.
	HEAD = 2.6,
	FAN_WIDE = 6,
	FAN_UP = 1.3,
	FAN_HIGH = 4.4,
	FAN_DEGREES = 84,
	BEST_UP = 3.6,
	ALONE_UP = 2.6,
	STUDS = 2.1,
	BEST_STUDS = 3.4,
	-- Held up: this much bigger.
	HELD_GROWS = 0.5,
	OUT = 0.42,
	HOME = 0.3,
	HOME_STEP = 0.045,
	-- The rest are gathered into their owner before the best is held up.
	SHOW_AFTER = 0.9,
	SHOW_ALONE = 0.4,
	-- The light behind a picture, times its size.
	LIGHT = 2.1,
	NAME_AFTER = 0.18,
	NAME_SIZE = Vector2.new(9.5, 2.5),
	NAME_UP = 4.1,
	PILLAR_HIGH = 114,
})
-- How long the best is held up, by its rarity, and one owned already.
local HELD = table.freeze({ Common = 2, Rare = 2, Epic = 3, Legendary = 5, Mythic = 6 } :: { [string]: number })
local HELD_OWNED = 1.4
local COLORS = table.freeze({
	Common = Color3.fromRGB(214, 220, 236),
	Rare = Color3.fromRGB(150, 84, 255),
	Epic = Color3.fromRGB(255, 56, 170),
	Legendary = Color3.fromRGB(255, 190, 40),
	Mythic = Color3.fromRGB(240, 48, 60),
} :: { [string]: Color3 })
-- Those named over the head, and those under a pillar: its three beams (width, light emission, colour, transparency at
-- its foot), its pale and deep colours, how many pieces fall, and its beats after the first.
local IS_NAMED = table.freeze({ Epic = true, Legendary = true, Mythic = true } :: { [string]: boolean })
local GREAT = table.freeze({
	Legendary = {
		Beams = {
			{ 0.5, 1, Color3.fromRGB(255, 250, 226), 0.15 },
			{ 1.9, 0.2, COLORS.Legendary, 0.35 },
			{ 5.5, 1, COLORS.Legendary, 0.8 },
		},
		Pale = Color3.fromRGB(255, 240, 180),
		Deep = Color3.fromRGB(206, 100, 8),
		Rain = 90,
		Beats = 0,
		Sound = "Strike",
	},
	Mythic = {
		Beams = {
			{ 0.9, 1, Color3.fromRGB(255, 244, 236), 0.1 },
			{ 3.6, 0.2, COLORS.Mythic, 0.25 },
			{ 10, 1, COLORS.Mythic, 0.72 },
		},
		Pale = Color3.fromRGB(255, 206, 190),
		Deep = Color3.fromRGB(150, 8, 28),
		Rain = 190,
		Beats = 3,
		Sound = "StrikeMythic",
	},
} :: { [string]: any })

type TLittle = {
	Folder: Folder,
	Box: boxShow.TBox,
	-- When it was thrown out and when it was called back in (math.huge: neither).
	CameAt: number,
	LeftAt: number,
	HasLanded: boolean,
	-- Seconds since it was last moved.
	Owed: number,
}

type TPicture = { Part: BasePart, Gui: BillboardGui, Light: ImageLabel, Picture: ImageLabel? }

type TShow = {
	Opener: Player,
	Slot: number?,
	Prizes: { TWon },
	Pictures: { TPicture },
	PressAt: number,
	BestAt: number,
	ShowAt: number,
	OverAt: number,
	Rarity: string,
	IsNew: boolean,
	Opening: boxShow.TOpening,
	Beats: boxTimes.TBeats,
	Snacks: number,
	Done: { [string]: boolean },
}

local folder: Folder? = nil
local littles: { [number]: TLittle } = {}
local shows: { TShow } = {}
local spare: { TPicture } = {}
-- The pillar and the name over the best one: one of each, the last great one's.
local pillar: any = nil
local plate: any = nil
local now = 0
local isBehind = false
local random = Random.new()

local function progress(t: number, at: number, seconds: number): number
	return math.clamp((t - at) / seconds, 0, 1)
end
local function outBack(k: number): number
	local u = k - 1
	return 1 + 2.4 * u * u * u + 1.4 * u * u
end
local function smooth(k: number): number
	return k * k * (3 - 2 * k)
end
local function numbers(...: number): NumberSequence
	local list, keys = { ... }, {}
	for index = 1, #list, 2 do
		table.insert(keys, NumberSequenceKeypoint.new(list[index], list[index + 1]))
	end
	return NumberSequence.new(keys)
end

local function home(): Folder
	local made = folder
	if made then return made end
	made = Instance.new("Folder")
	made.Name = "CosmeticBoxCrowd"
	made.Parent = if isBehind then nil else Workspace
	folder = made
	return made
end

local function spot(name: string): BasePart
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow = false, false, false, false
	part.Transparency = 1
	part.Size = Vector3.one * 0.1
	part.Parent = home()
	return part
end

-- ============================== The little ones ==============================

local function newLittle(): TLittle
	local own = Instance.new("Folder")
	own.Name = "Little"
	own.Parent = home()
	local box = cosmeticBox.New(Tune.MOUTH, Tune.SIZE, own)
	box.Slack = Tune.SLACK
	return {
		Folder = own,
		Box = box,
		CameAt = math.huge,
		LeftAt = math.huge,
		HasLanded = false,
		Owed = 0,
	}
end

-- Whether `box` is one of them, for who hears it.
function Crowd.IsTheirs(box: any): boolean
	for _, little in littles do
		if little.Box == box then return true end
	end
	return false
end

local function isSlotTaken(slot: number): boolean
	for _, show in shows do
		if show.Slot == slot then return true end
	end
	return false
end

-- The free place nearest `at`, nil when all of them are taken.
local function freeSlot(at: Vector3): number?
	local best, bestFar = nil, math.huge
	for slot = 1, Tune.LITTLES[GraphicsQualityController.Tier()] do
		if isSlotTaken(slot) then continue end
		local far = (Tune.PLACES[slot].Position - at).Magnitude
		if far < bestFar then
			best, bestFar = slot, far
		end
	end
	return best
end

-- Between the big one's mouth and its place, `k` of the way out.
local function onItsWay(place: CFrame, k: number): CFrame
	local flat = Tune.MOUTH.Position:Lerp(place.Position, k)
	return CFrame.new(flat + UP * Tune.ARC * k * (1 - k)) * place.Rotation * CFrame.Angles(-math.pi * 2 * k, 0, 0)
end

local function stepLittle(slot: number, little: TLittle, show: TShow?, clock: number, dt: number)
	local box, place = little.Box, Tune.PLACES[slot]
	if clock >= little.LeftAt then
		local k = progress(clock, little.LeftAt, Tune.FLY)
		box.At = onItsWay(place, 1 - k)
		if k >= 1 then
			little.CameAt, little.LeftAt, little.HasLanded = math.huge, math.huge, false
			little.Folder.Parent = nil
			return
		end
	else
		local k = progress(clock, little.CameAt, Tune.FLY)
		box.At = if k >= 1 then place else onItsWay(place, k)
		if k >= 1 and not little.HasLanded then
			little.HasLanded = true
			box.Squash.Speed += 11
			fxBudget.Emit(box.Dust, 12)
			SoundsCore.PlayWorldNamed("Lobby.MonsterBox", "Little", place.Position)
		end
	end

	local t = if show then clock - show.PressAt else -1
	local isEating = show ~= nil and t >= 0 and clock < show.OverAt
	local isStill = clock < little.LeftAt and clock >= little.CameAt + Tune.FLY + Tune.SETTLE
	little.Owed += dt
	if isStill and not isEating and little.Owed < Tune.REST_STEP then return end
	local owed = little.Owed
	little.Owed = 0
	boxShow.Step(box, if t >= 0 then t else -1, clock, owed, if show and t >= 0 then show.Opening else boxShow.REST)
end

-- ============================== What came out ==============================

local function takePicture(won: TWon): TPicture
	local one = table.remove(spare)
	if not one then
		local part = spot("BoxPrize")
		local gui = Instance.new("BillboardGui")
		gui.Name = "Prize"
		gui.LightInfluence = 0
		gui.Size = UDim2.new()
		gui.Parent = part
		local light = Instance.new("ImageLabel")
		light.Name = "Light"
		light.BackgroundTransparency = 1
		light.Size = UDim2.fromScale(1, 1)
		light.Image = SOFT
		light.ImageTransparency = 0.1
		light.Parent = gui
		one = { Part = part, Gui = gui, Light = light, Picture = nil }
	end
	local made = one :: TPicture
	made.Light.ImageColor3 = COLORS[won.Item.Rarity]
	made.Picture = Components.Picture(won.Item.Picture, {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(1 / Tune.LIGHT, 1 / Tune.LIGHT),
		ZIndex = 2,
		Parent = made.Gui,
	})
	return made
end

local function drawPicture(one: TPicture, at: Vector3, studs: number)
	local isShown = studs > 0.02
	if one.Gui.Enabled ~= isShown then one.Gui.Enabled = isShown end
	if not isShown then return end
	one.Part.CFrame = CFrame.new(at)
	one.Gui.Size = UDim2.fromScale(studs * Tune.LIGHT, studs * Tune.LIGHT)
end

local function putAway(show: TShow)
	for _, one in show.Pictures do
		if one.Picture then one.Picture:Destroy() end
		one.Picture = nil
		one.Gui.Enabled = false
		table.insert(spare, one)
	end
	table.clear(show.Pictures)
	if pillar and pillar.Show == show then
		pillar.Show = nil
		for _, one in pillar.Beams do
			one.Beam.Enabled = false
		end
		pillar.Lamp.Enabled = false
	end
	if plate and plate.Show == show then
		plate.Show = nil
		plate.Gui.Enabled = false
	end
end

local function words(parent: Instance, y: number, height: number): TextLabel
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.AnchorPoint = Vector2.new(0.5, 0.5)
	label.Position = UDim2.fromScale(0.5, y)
	label.Size = UDim2.fromScale(1, height)
	label.FontFace = Theme.Font.Display
	label.TextScaled = true
	label.AutoLocalize = false
	local stroke = Instance.new("UIStroke")
	stroke.Color = Color3.fromRGB(20, 12, 40)
	stroke.Thickness = 3
	stroke.Parent = label
	label.Parent = parent
	return label
end

-- The best one's name and its rarity, over it.
local function drawName(show: TShow, at: Vector3)
	local item = show.Prizes[#show.Prizes].Item
	if not plate then
		local part = spot("BoxPrizeName")
		local gui = Instance.new("BillboardGui")
		gui.LightInfluence = 0
		gui.Parent = part
		plate = { Part = part, Gui = gui, Name = words(gui, 0.3, 0.56), Rarity = words(gui, 0.78, 0.4) }
	end
	if plate.Show ~= show then
		plate.Show = show
		plate.Name.Text = Translate.T(item.Name)
		plate.Name.TextColor3 = Color3.new(1, 1, 1)
		plate.Rarity.Text = Translate.T(string.upper(item.Rarity))
		plate.Rarity.TextColor3 = COLORS[item.Rarity]
	end
	local grown = outBack(progress(now, show.ShowAt + Tune.NAME_AFTER, 0.3))
		* (1 - progress(now, show.OverAt - Tune.HOME, Tune.HOME * 0.6))
	plate.Gui.Enabled = now >= show.ShowAt + Tune.NAME_AFTER and grown > 0.02
	plate.Part.CFrame = CFrame.new(at + UP * Tune.NAME_UP)
	plate.Gui.Size = UDim2.fromScale(Tune.NAME_SIZE.X * grown, Tune.NAME_SIZE.Y * grown)
end

-- ============================== A great one's pillar ==============================

local function emitter(parent: Instance, texture: string, props: { [string]: any }): ParticleEmitter
	local made = Instance.new("ParticleEmitter")
	made.Texture = texture
	made.LightInfluence = 0
	made.Rate = 0
	made.Enabled = false
	for key, value in props do
		(made :: any)[key] = value
	end
	made.Parent = parent
	return made
end

local function buildPillar()
	local foot, top, crown, ground = spot("PillarFoot"), spot("PillarTop"), spot("PillarCrown"), spot("PillarGround")
	local low, high = Instance.new("Attachment"), Instance.new("Attachment")
	low.Parent, high.Parent = foot, top
	local beams = {}
	for index = 1, 3 do
		local beam = Instance.new("Beam")
		beam.Attachment0, beam.Attachment1 = low, high
		beam.FaceCamera = true
		beam.Segments = 24
		beam.LightInfluence = 0
		beam.ZOffset = -1 - index
		beam.Enabled = false
		beam.Parent = foot
		beams[index] = { Beam = beam, Width = 0 }
	end
	local mark, head = Instance.new("Attachment"), Instance.new("Attachment")
	mark.Parent, head.Parent = ground, crown
	local lamp = Instance.new("PointLight")
	lamp.Range = 34
	lamp.Brightness = 0
	lamp.Shadows = false
	lamp.Enabled = false
	lamp.Parent = crown
	pillar = {
		Foot = foot,
		Top = top,
		Crown = crown,
		Ground = ground,
		Beams = beams,
		Lamp = lamp,
		Wave = emitter(mark, FRAME, {
			Orientation = Enum.ParticleOrientation.VelocityPerpendicular,
			EmissionDirection = Enum.NormalId.Top,
			SpreadAngle = Vector2.zero,
			Speed = NumberRange.new(0.01),
			Lifetime = NumberRange.new(1.1),
			Size = numbers(0, 4, 0.3, 30, 1, 46),
			Transparency = numbers(0, 0.35, 0.5, 0.7, 1, 1),
			LightEmission = 0.5,
			Brightness = 1.3,
		}),
		Rain = emitter(head, BLOCK, {
			EmissionDirection = Enum.NormalId.Top,
			SpreadAngle = Vector2.new(50, 50),
			Lifetime = NumberRange.new(1.6, 2.6),
			Speed = NumberRange.new(26, 48),
			Drag = 2,
			Acceleration = Vector3.new(0, -22, 0),
			Size = numbers(0, 0.5, 0.5, 0.75, 1, 0),
			LightEmission = 0.45,
			Brightness = 1.4,
		}),
		Rise = emitter(mark, BLOCK, {
			EmissionDirection = Enum.NormalId.Top,
			SpreadAngle = Vector2.new(75, 75),
			Lifetime = NumberRange.new(1.2, 2),
			Speed = NumberRange.new(4, 9),
			Drag = 1,
			Acceleration = Vector3.new(0, 4, 0),
			Size = numbers(0, 0, 0.15, 0.4, 0.8, 0.3, 1, 0),
			LightEmission = 0.45,
			Brightness = 1.4,
		}),
	}
	voxels.Dress(pillar.Rain)
	voxels.Dress(pillar.Rise)
end

local function dressPillar(show: TShow)
	local look, color = GREAT[show.Rarity], COLORS[show.Rarity]
	pillar.Show = show
	for index, one in look.Beams do
		local beam = pillar.Beams[index].Beam
		pillar.Beams[index].Width = one[1]
		beam.LightEmission = one[2]
		beam.Color = ColorSequence.new(one[3])
		beam.Transparency = numbers(0, 1, 0.03, one[4], 0.6, 0.5 + 0.5 * one[4], 1, 1)
		beam.Enabled = true
	end
	pillar.Lamp.Color = color
	pillar.Lamp.Enabled = true
	pillar.Wave.Color = ColorSequence.new(color, look.Deep)
	pillar.Rain.Color = ColorSequence.new(look.Pale, color)
	pillar.Rise.Color = ColorSequence.new(look.Pale, color)
end

local function once(show: TShow, name: string, at: number): boolean
	if now < at or show.Done[name] then return false end
	show.Done[name] = true
	return true
end

local function drawPillar(show: TShow, feet: Vector3, best: Vector3, dt: number)
	if now < show.ShowAt then return end
	if not pillar then buildPillar() end
	if not show.Done.Dressed then
		show.Done.Dressed = true
		dressPillar(show)
	end
	-- A later one has it.
	if pillar.Show ~= show then return end

	local look, showAt = GREAT[show.Rarity], show.ShowAt
	local gone = 1 - progress(now, show.OverAt - 0.5, 0.5)
	local lit = progress(now, showAt, 0.18) * (1 + 0.6 * (1 - progress(now, showAt, 0.5))) * gone
	local breath = 1 + 0.12 * math.sin(now * 3)
	-- Behind its owner as it is seen, so it never crosses the prize nor its name.
	local behind = feet + Workspace.CurrentCamera.CFrame.LookVector * FLAT * 3
	pillar.Foot.CFrame = CFrame.new(behind)
	pillar.Top.CFrame = CFrame.new(behind + UP * (4 + (Tune.PILLAR_HIGH - 4) * smooth(progress(now, showAt, 0.35))))
	pillar.Crown.CFrame = CFrame.new(best)
	pillar.Ground.CFrame = CFrame.new(feet + UP * 0.1)
	for _, one in pillar.Beams do
		one.Beam.Width0 = one.Width * lit * breath
		one.Beam.Width1 = one.Width * lit * breath * 1.3
	end
	pillar.Lamp.Brightness = 0.35 * math.min(1, lit)

	if once(show, "Strike", showAt) then
		SoundsCore.PlayWorldNamed("Lobby.MonsterBox", look.Sound, best)
		fxBudget.Emit(pillar.Wave, 1)
		fxBudget.Emit(pillar.Rain, look.Rain)
		fxBudget.Emit(pillar.Rise, 20)
	end
	if once(show, "Again", showAt + 0.22) then fxBudget.Emit(pillar.Wave, 1) end
	for beat = 1, look.Beats do
		if once(show, `Beat{beat}`, showAt + 0.55 * beat) then
			fxBudget.Emit(pillar.Wave, 1)
			fxBudget.Emit(pillar.Rain, 46)
		end
	end
	if gone >= 1 and random:NextNumber() < dt * 14 then fxBudget.Emit(pillar.Rise, 1) end
end

-- ============================== A show ==============================

-- Its prizes this frame, over `root`.
local function drawShow(show: TShow, root: BasePart, dt: number)
	local count = #show.Prizes
	local little = if show.Slot then littles[show.Slot] else nil
	local mouth = if little then little.Box.Anchor.Position else Tune.MOUTH.Position
	local head = root.Position + UP * Tune.HEAD
	local right = Workspace.CurrentCamera.CFrame.RightVector
	for index, won in show.Prizes do
		local isBest = index == count
		local outAt = if isBest then show.BestAt else show.PressAt + show.Beats.Spits[index]
		if now < outAt then continue end
		local one = show.Pictures[index]
		if not one then
			one = takePicture(won)
			show.Pictures[index] = one
		end
		local k = progress(now, outAt, Tune.OUT)
		local place, studs
		if isBest then
			place = head + UP * (if count > 1 then Tune.BEST_UP else Tune.ALONE_UP)
			studs = Tune.BEST_STUDS
		else
			local share = if count > 2 then (index - 1) / (count - 2) else 0.5
			local angle = math.rad(Tune.FAN_DEGREES * (2 * share - 1))
			place = head
				+ right * (math.sin(angle) * Tune.FAN_WIDE)
				+ UP * (Tune.FAN_UP + math.cos(angle) * Tune.FAN_HIGH)
			studs = Tune.STUDS
		end
		local bob = 0.12 * math.sin(now * 2.4 + index)
		local at = mouth:Lerp(place, smooth(k)) + UP * (2.4 * math.sin(math.pi * k) + bob * k)
		local size = studs * outBack(k)
		local homeAt = if isBest
			then show.OverAt - Tune.HOME
			else show.ShowAt - 0.5 + Tune.HOME_STEP * math.min(index, 9)
		if isBest and IS_NAMED[show.Rarity] and show.IsNew then
			local grown = outBack(progress(now, show.ShowAt, 0.4))
			size *= 1 + Tune.HELD_GROWS * grown
			at += UP * grown
		end
		local back = progress(now, homeAt, Tune.HOME)
		at = at:Lerp(root.Position, back * back)
		drawPicture(one, at, if back >= 1 then 0 else size * (1 - 0.85 * back))
		if not isBest then continue end
		if count > 1 and once(show, "Gather", show.ShowAt - 0.5) then
			SoundsCore.PlayWorldNamed("Lobby.MonsterBox", "Gather", at)
		end
		if not show.IsNew then continue end
		if IS_NAMED[show.Rarity] then drawName(show, at) end
		if GREAT[show.Rarity] then drawPillar(show, root.Position - UP * 3, at, dt) end
	end
end

-- `opener` opened `prizes` (as they were drawn), fed `snacks` of them or Gems (0). `isHurried`: they hold AUTO SKIP.
function Crowd.Show(opener: Player, prizes: { TWon }, snacks: number, isHurried: boolean)
	local character = opener.Character
	local root = if character then character.PrimaryPart else nil
	if not root then return end
	-- Out in the order the opener's own come: the commonest first, a new one after an owned one of its rarity.
	local places: { [TWon]: number } = {}
	for index, won in prizes do
		places[won] = index
	end
	table.sort(prizes, function(a: TWon, b: TWon): boolean
		local rankA = table.find(boxTimes.CLIMB, a.Item.Rarity) :: number
		local rankB = table.find(boxTimes.CLIMB, b.Item.Rarity) :: number
		if rankA ~= rankB then return rankA < rankB end
		if a.IsNew ~= b.IsNew then return b.IsNew end
		return places[a] < places[b]
	end)
	local best = prizes[#prizes]
	local rarity = best.Item.Rarity
	local rarities = table.create(#prizes)
	for index, won in prizes do
		rarities[index] = won.Item.Rarity
	end

	-- Their last one gives way, its little one kept.
	local slot: number? = nil
	for index, show in shows do
		if show.Opener ~= opener then continue end
		slot = show.Slot
		putAway(show)
		table.remove(shows, index)
		break
	end
	slot = slot or freeSlot(root.Position)

	local pressAt = now
	if slot then
		local little = littles[slot]
		if not little then
			little = newLittle()
			littles[slot] = little
		end
		if little.CameAt == math.huge or little.LeftAt < math.huge then
			little.CameAt, little.LeftAt, little.HasLanded = now, math.huge, false
			little.Folder.Parent = home()
			SoundsCore.PlayWorldNamed("Lobby.MonsterBox", "Burp", Tune.MOUTH.Position)
		end
		pressAt = math.max(now, little.CameAt + Tune.FLY + Tune.SETTLE)
		little.Box.Done = {}
		little.Box.From = (root.CFrame * CFrame.new(Tune.FED_FROM)).Position
		boxShow.Feed(
			little.Box,
			if snacks > 0 then cosmeticBox.Snack() else nil,
			if snacks > 0 then #prizes else 0,
			little.Folder
		)
	end

	-- A great one has its whole moment even in a hurry, as on its owner's screen.
	local isQuick = isHurried and not GREAT[rarity]
	local beats = if #prizes > 1 or isQuick then boxTimes.OfMany(rarities, isQuick) else boxTimes.Of(rarity)
	beats = boxTimes.Fed(beats, if snacks > 0 then #prizes else 0, isQuick)
	local bestAt = pressAt + beats.OutAt
	local showAt = bestAt + (if #prizes > 1 then Tune.SHOW_AFTER else Tune.SHOW_ALONE)
	local overAt = showAt + (if best.IsNew then HELD[rarity] else HELD_OWNED)
	table.insert(shows, {
		Opener = opener,
		Slot = slot,
		Prizes = prizes,
		Pictures = {},
		PressAt = pressAt,
		BestAt = bestAt,
		ShowAt = showAt,
		OverAt = overAt,
		Rarity = rarity,
		IsNew = best.IsNew,
		Opening = {
			Rarity = rarity,
			Rarities = rarities,
			Beats = beats,
			IsOwned = not best.IsNew,
			DoneAt = overAt - pressAt,
		},
		Beats = beats,
		Snacks = snacks,
		Done = {},
	})
end

-- While the player's own box is up, over the same corner: none of it is drawn.
function Crowd.SetBehind(isOn: boolean)
	isBehind = isOn
	if folder then folder.Parent = if isOn then nil else Workspace end
end

function Crowd.Step(clock: number, dt: number)
	now = clock
	if #shows == 0 and next(littles) == nil then return end

	local far = (Workspace.CurrentCamera.CFrame.Position - cosmeticBox.CORNER.Position).Magnitude
	local isSeen = not isBehind and far < Tune.SEEN * GraphicsQualityController.Scale()
	for index = #shows, 1, -1 do
		local show = shows[index]
		local character = show.Opener.Character
		local root = if character then character.PrimaryPart else nil
		local little = if show.Slot then littles[show.Slot] else nil
		local place = if show.Slot then Tune.PLACES[show.Slot] else Tune.MOUTH
		-- Kept past its end while its owner stays by it, so the next one is fed to the same little one.
		local hasLeft = root == nil or (root.Position - place.Position).Magnitude > Tune.LEFT_STUDS
		if root == nil or clock >= show.OverAt then putAway(show) end
		if (hasLeft and clock >= show.OverAt) or root == nil or clock >= show.OverAt + Tune.LINGER then
			putAway(show)
			table.remove(shows, index)
			if little and little.LeftAt == math.huge then little.LeftAt = clock end
			continue
		end
		if isSeen and clock < show.OverAt then drawShow(show, root, dt) end
	end

	for slot, little in littles do
		if little.CameAt == math.huge then continue end
		if not isSeen then
			-- Out of sight, one on its way back is back.
			if clock >= little.LeftAt + Tune.FLY then
				little.CameAt, little.LeftAt, little.HasLanded = math.huge, math.huge, false
				little.Folder.Parent = nil
			end
			continue
		end
		local own: TShow? = nil
		for _, show in shows do
			if show.Slot == slot then own = show end
		end
		stepLittle(slot, little, own, clock, dt)
	end
end

-- ============================== The chat ==============================

local ESCAPES = table.freeze({ ["&"] = "&amp;", ["<"] = "&lt;", [">"] = "&gt;" })

-- `name` won `item` from the box called `box`: a line in its rarity's colour.
function Crowd.Tell(name: string, item: Types.TItem, box: string)
	local channels = TextChatService:FindFirstChild("TextChannels")
	local general = if channels then channels:FindFirstChild("RBXGeneral") else nil
	if not general or not general:IsA("TextChannel") then return end
	local line = Translate.F("{name} got {prize} ({rarity}) from the {box}!", {
		name = (string.gsub(name, "[&<>]", ESCAPES)),
		prize = Translate.T(item.Name),
		rarity = Translate.T(string.upper(item.Rarity)),
		box = Translate.T(box),
	})
	general:DisplaySystemMessage(`<font color="#{COLORS[item.Rarity]:ToHex()}"><b>{line}</b></font>`)
end

return table.freeze(Crowd)

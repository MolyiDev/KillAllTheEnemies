--!nonstrict
-- A champion on its plinth: a board's #1 of all time (the #1 donor's in the room's middle), as the statue the server
-- stands there (LeaderboardService's Statues, their own avatar, outfit and all), brought to life on this client,
-- silent. It drops onto the plinth with the Gargoyle's square ring and a burst of its pixels, rises to hover over it,
-- and moves on its loop (Pose) in its aura (Aura), throwing a flare at the loop's peak, when its crown (Crown) hops and
-- blazes. Its name is on the plinth's plaque. A statue going sinks into the plinth. Moved only while a player is near.
--
-- One player #1 of all time on both MOST KILLS and HIGHEST WAVE is shown on both side statues at once (the user's,
-- 2026-12-19, when the room's middle went to the #1 donor): each takes the grand look (Look "Both": its crown, aura,
-- loop and plaque, the plinth's neon in its violet), coming into it with the grand landing's rings and flare.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local Workspace = game:GetService("Workspace")
local vide = require(ReplicatedStorage.Packages.vide)
local Components = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Components)
local Lettered = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Lettered)
local Motion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Motion)
local Theme = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Theme)
local Translate = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Translate)
local fxBudget = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.fxBudget)
local gargoyleFx = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.gargoyleFx)
local Aura = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.championAura)
local viewEdges = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.viewEdges)
local voxels = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.voxels)
local LeaderboardsCore = require(ReplicatedStorage.GlobalShared.Core.LeaderboardsCore)
local Crown = require(script.Parent.Crown)
local Pose = require(script.Parent.Pose)
local Shades = require(script.Parent.Shades)
local Types = require(script.Parent.Types)

local create = vide.create
local source = vide.source
local Palette = Theme.Palette

local UP = Vector3.yAxis
local PIXEL = "rbxassetid://89149759592651"
-- LeaderboardService's Statues names.
local CHAMPION = "Champion"
local LEAVING = "ChampionLeaving"

local Tune = table.freeze({
	-- The fall onto the plinth from DROP studs over it, then up to HOVER over it (a share of the body's size), bobbing
	-- BOB every BOB_SECONDS.
	DROP = 9,
	FALL = 0.42,
	RISE = 1.1,
	HOVER = 0.45,
	BOB = 0.14,
	BOB_SECONDS = 3.2,
	-- A body, its crown and its aura all stand within this of its plinth (at an avatar's size).
	REACH = 12,
	SINK = 4,
	SINK_SECONDS = 0.9,
	-- The loop starts this far before its peak as it lands, so the first thing it does is its blow.
	CUE_LEAD = 1.1,
	-- Its landing: the Gargoyle's ring this wide, and its pixels.
	RING = 3.5,
	LAND_PIXELS = 34,
	MOTE_RATE = 5,
	-- The crown's origin (its band's foot) this far over the head's top (at an avatar's size), bobbing CROWN_BOB.
	CROWN_UP = 0.66,
	CROWN_BOB = 0.12,
	-- #1 ON BOTH comes down from higher and lands harder: a second, wider ring GRAND_RING_DELAY after the first, more
	-- pixels, and its flare as it lands.
	GRAND_DROP = 16,
	GRAND_FALL = 0.55,
	GRAND_RING = 7,
	GRAND_RING_DELAY = 0.18,
	GRAND_PIXELS = 70,
	-- How often a statue still coming in is looked over.
	READY_POLL = 0.2,
})
-- What a statue must have before it is taken: what it is posed, crowned and dressed by.
local READY_PARTS = table.freeze({ "HumanoidRootPart", "Head", "UpperTorso", "RightHand", "LeftHand" })

-- Drawn in the player's language (the plaque's lettered title takes them verbatim).
local TITLES = table.freeze({
	Kills = function(): string
		return Translate.F("#1 {board}", { board = Translate.T(LeaderboardsCore.TITLES.Kills) })
	end,
	Wave = function(): string
		return Translate.F("#1 {board}", { board = Translate.T(LeaderboardsCore.TITLES.Wave) })
	end,
	Both = function(): string
		return Translate.T("#1 ON BOTH")
	end,
	Donations = function(): string
		return Translate.T("#1 TOP DONATOR")
	end,
})
-- The plaque's lettered lines' sizes in px of its canvas, and the widest the name is drawn (shrunk to fit past it).
local Plaque = table.freeze({
	TITLE = 30,
	NAME = 56,
	NAME_WIDTH = 560,
	DETAIL = 32,
})
-- The plinth's lit parts, recoloured with its look.
local LIT_PARTS = table.freeze({ "Glow", "RingFront", "RingBack", "RingLeft", "RingRight" })

export type TStatue = {
	Kind: Types.TKind,
	Accent: Color3,
	-- What it is dressed and moves as: its Kind, or "Both" on a side plinth while one player is #1 on both boards. A
	-- source too, for its plaque.
	Look: Types.TKind,
	Shown: vide.Source<Types.TKind>,
	-- The plinth's lit parts, and the emitters off its top, recoloured with the look.
	Lit: { BasePart },
	Stand: BasePart,
	Row: vide.Source<Types.TRow?>,
	-- The plaque's last line (the number, or both numbers for #1 ON BOTH).
	Detail: vide.Source<string>,
	Model: Model?,
	-- One named the champion but not all in yet (a model streams in after its own instance), and when it is next
	-- looked over.
	Pending: Model?,
	CheckAt: number,
	Joints: Pose.TJoints?,
	Spot: CFrame,
	Scale: number,
	LandAt: number,
	HasLanded: boolean,
	Clock: number,
	Aura: Aura.TAura?,
	Leaving: { Model },
	LeftAt: { [Model]: number },
	LeftFrom: { [Model]: CFrame },
	Motes: ParticleEmitter?,
	Burst: ParticleEmitter?,
	Crown: Crown.TCrown?,
	-- The #1 donor's Donor Shades (TOP DONATORS' statue only).
	Shades: Shades.TShades?,
	Plate: SurfaceGui?,
	Folder: Folder,
}

local Statue = {}

local function pixels(name: string, color: Color3, parent: Instance): ParticleEmitter
	local emitter = Instance.new("ParticleEmitter")
	emitter.Name = name
	emitter.Texture = PIXEL
	voxels.Dress(emitter)
	emitter.Color = ColorSequence.new(color:Lerp(Palette.White, 0.35), color)
	emitter.LightEmission = 0.6
	emitter.Brightness = 2
	emitter.Orientation = Enum.ParticleOrientation.FacingCamera
	emitter.Enabled = false
	emitter.Parent = parent
	return emitter
end

-- The plaque: the title and the #1's name and number, on the plinth's front. Made inside its owner's vide mount,
-- which parents it.
local function buildPlate(statue: TStatue, plate: BasePart): SurfaceGui
	local row = statue.Row
	local function accent(): Color3
		return LeaderboardsCore.ACCENTS[statue.Shown()] or statue.Accent
	end
	local function name(): string
		local shown = row()
		return if shown then shown.Name else Translate.T("NOBODY YET")
	end
	return create("SurfaceGui")({
		Name = `LeaderboardPlate{statue.Kind}`,
		Adornee = plate,
		Face = Enum.NormalId.Front,
		ResetOnSpawn = false,
		LightInfluence = 0,
		Brightness = 1.4,
		SizingMode = Enum.SurfaceGuiSizingMode.FixedSize,
		CanvasSize = Vector2.new(600, 177),
		create("UIListLayout")({
			FillDirection = Enum.FillDirection.Vertical,
			HorizontalAlignment = Enum.HorizontalAlignment.Center,
			VerticalAlignment = Enum.VerticalAlignment.Center,
			SortOrder = Enum.SortOrder.LayoutOrder,
		}),
		Lettered.Words({
			LayoutOrder = 1,
			Text = function()
				return TITLES[statue.Shown()]()
			end,
			IsVerbatim = true,
			Size = Plaque.TITLE,
			Color = accent,
		}),
		-- In a row of its own height, so a long name shrunk to the plaque's width moves nothing round it.
		create("Frame")({
			LayoutOrder = 2,
			Size = UDim2.new(1, 0, 0, Plaque.NAME + 6),
			BackgroundTransparency = 1,
			Lettered.Words({
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(0.5, 0.5),
				Text = name,
				IsVerbatim = true,
				Size = Plaque.NAME,
				Color = accent,
				MaxWidth = Plaque.NAME_WIDTH,
			}),
		}),
		if statue.Kind == "Donations"
			then Lettered.Amount({
				LayoutOrder = 3,
				Lead = "Robux",
				Text = statue.Detail,
				Size = Plaque.DETAIL,
				Color = Palette.Gold,
				-- Nobody has given yet: no mark with no number.
				Visible = function(): boolean
					return statue.Detail() ~= ""
				end,
			})
			else Lettered.Words({
				LayoutOrder = 3,
				Text = statue.Detail,
				IsVerbatim = true,
				Size = Plaque.DETAIL,
				Color = Palette.Gold,
			}),
	}) :: SurfaceGui
end

-- A champion rides its anchored HumanoidRootPart (the PrimaryPart) on its joints: placing that part alone cost
-- 16 us a frame against PivotTo's 42 in Studio, every frame for each statue.
local function place(model: Model, at: CFrame)
	local root = model.PrimaryPart
	if root and root.Anchored then
		root.CFrame = at * root.PivotOffset:Inverse()
	else
		model:PivotTo(at)
	end
end

local function undress(statue: TStatue)
	if statue.Crown then
		Crown.Destroy(statue.Crown)
		statue.Crown = nil
	end
	if statue.Aura then
		Aura.Shed(statue.Aura)
		statue.Aura = nil
	end
	if statue.Shades then
		Shades.Destroy(statue.Shades)
		statue.Shades = nil
	end
end

-- How high it falls from and for how long.
local function fallOf(statue: TStatue): (number, number)
	if statue.Look == "Both" then return Tune.GRAND_DROP, Tune.GRAND_FALL end
	return Tune.DROP, Tune.FALL
end

-- Whether everything it is posed, crowned and dressed by has arrived: taken as it was first named, a body whose parts
-- were still on their way stood bare and still for good.
local function isComplete(model: Model): boolean
	for _, name in READY_PARTS do
		if not model:FindFirstChild(name) then return false end
	end
	return Pose.Joints(model, 1) ~= nil
end

local function take(statue: TStatue, model: Model)
	if statue.Model == model then return end
	local root = model:FindFirstChild("HumanoidRootPart")
	if not (root and root:IsA("BasePart")) then return end

	undress(statue)
	statue.Model = model
	statue.Spot = model:GetPivot()
	statue.Scale = root.Size.Y / 2
	statue.Joints = Pose.Joints(model, statue.Scale)
	-- It falls once the old one is most of the way under the plinth.
	local drop, fall = fallOf(statue)
	statue.LandAt = os.clock() + Tune.SINK_SECONDS * 0.4 + fall
	statue.HasLanded = false
	place(model, statue.Spot + UP * drop)
end

local function leave(statue: TStatue, model: Model)
	if statue.Model == model then
		statue.Model = nil
		statue.Joints = nil
		undress(statue)
	end
	if statue.LeftAt[model] then return end
	table.insert(statue.Leaving, model)
	statue.LeftAt[model] = os.clock()
	statue.LeftFrom[model] = model:GetPivot()
end

-- Follows the statues the server stands in `holder` (Boards.<Kills|Wave|Both>), and its plinth. Made inside its
-- owner's vide mount (the plaque's sources need its scope).
function Statue.New(kind: Types.TKind, accent: Color3, holder: Instance, pedestal: Model): TStatue?
	local stand = pedestal:FindFirstChild("Stand")
	if not (stand and stand:IsA("BasePart")) then return nil end
	local folder = Instance.new("Folder")
	folder.Name = `LeaderboardStatue{kind}`
	folder.Parent = Workspace

	local lit = {}
	for _, name in LIT_PARTS do
		local part = pedestal:FindFirstChild(name)
		if part and part:IsA("BasePart") then table.insert(lit, part) end
	end

	local statue: TStatue = {
		Kind = kind,
		Accent = accent,
		Look = kind,
		Shown = source(kind),
		Lit = lit,
		Stand = stand,
		Row = source(nil :: Types.TRow?),
		Detail = source(""),
		Model = nil,
		Pending = nil,
		CheckAt = 0,
		Joints = nil,
		Spot = CFrame.identity,
		Scale = 1,
		LandAt = math.huge,
		HasLanded = false,
		Clock = 0,
		Aura = nil,
		Leaving = {},
		LeftAt = {},
		LeftFrom = {},
		Motes = nil,
		Burst = nil,
		Crown = nil,
		Shades = nil,
		Plate = nil,
		Folder = folder,
	}

	-- Pixels off the plinth's glowing top, all over it.
	local glow = pedestal:FindFirstChild("Glow")
	local top = if glow and glow:IsA("BasePart") then glow else stand
	local motes = pixels("Motes", accent, top)
	motes.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.22), NumberSequenceKeypoint.new(1, 0) })
	motes.Lifetime = NumberRange.new(1.6, 2.6)
	motes.Speed = NumberRange.new(1.2, 2.4)
	motes.SpreadAngle = Vector2.new(25, 25)
	motes.Shape = Enum.ParticleEmitterShape.Box
	motes.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
	motes.Rate = Tune.MOTE_RATE
	statue.Motes = motes
	local burst = pixels("Burst", accent, top)
	burst.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.42), NumberSequenceKeypoint.new(1, 0) })
	burst.Lifetime = NumberRange.new(0.6, 1.1)
	burst.Speed = NumberRange.new(9, 18)
	burst.SpreadAngle = Vector2.new(70, 70)
	burst.Acceleration = Vector3.new(0, -28, 0)
	burst.Drag = 2
	statue.Burst = burst

	local plate = pedestal:FindFirstChild("Plate")
	if plate and plate:IsA("BasePart") then statue.Plate = buildPlate(statue, plate) end

	local function watch(child: Instance)
		if not child:IsA("Model") then return end
		local function named()
			if child.Name == CHAMPION then
				statue.Pending = child
				statue.CheckAt = 0
			elseif child.Name == LEAVING then
				if statue.Pending == child then statue.Pending = nil end
				leave(statue, child)
			end
		end
		named()
		child:GetPropertyChangedSignal("Name"):Connect(named)
	end
	for _, child in holder:GetChildren() do
		watch(child)
	end
	holder.ChildAdded:Connect(watch)
	holder.ChildRemoved:Connect(function(child: Instance)
		if statue.Pending == child then statue.Pending = nil end
		if child ~= statue.Model then return end
		statue.Model = nil
		statue.Joints = nil
		undress(statue)
	end)

	return statue
end

-- The #1's row and the plaque's last line (nil: the row's own number).
function Statue.Show(statue: TStatue, row: Types.TRow?, detail: string?)
	statue.Row(row)
	if detail then
		statue.Detail(detail)
	elseif not row then
		statue.Detail("")
	elseif statue.Kind == "Kills" then
		statue.Detail(Translate.F("{count} KILLS", { count = Components.Commas(row.Value) }))
	elseif statue.Kind == "Donations" then
		statue.Detail(Components.Commas(row.Value))
	else
		statue.Detail(Translate.F("WAVE {wave}", { wave = Components.Commas(row.Value) }))
	end
end

local function stepCrown(statue: TStatue, model: Model, now: number)
	local crown = statue.Crown
	local head = model:FindFirstChild("Head")
	if not crown or not (head and head:IsA("BasePart")) then return end
	local bob = Tune.CROWN_BOB * math.sin(now * 2 * math.pi / Tune.BOB_SECONDS)
	local top = head.Position + UP * (head.Size.Y / 2 + (Tune.CROWN_UP + bob) * statue.Scale)
	Crown.Step(crown, top, statue.Spot, statue.Scale, now)
end

-- Its flare: the aura's burst, the crown's hop.
local function flare(statue: TStatue, now: number)
	local aura = statue.Aura
	if not (aura and aura.Flare) then return end
	Aura.Flare(aura, statue.Look)
	if statue.Crown then Crown.Flare(statue.Crown, now) end
	if statue.Shades then Shades.Peek(statue.Shades, now) end
end

-- Its crown and aura as its look has them. The #1 donor wears the Donor Shades and the Money Aura, no crown.
local function dress(statue: TStatue, model: Model, now: number)
	local look = statue.Look
	statue.Clock = Pose.Cue(look) - Tune.CUE_LEAD
	statue.Crown = if look ~= "Donations" then Crown.New(look, statue.Scale, statue.Folder) else nil
	statue.Aura = Aura.Wear(look, model, statue.Scale, statue.Folder)
	local head = model:FindFirstChild("Head")
	if statue.Kind == "Donations" and head and head:IsA("BasePart") then
		statue.Shades = Shades.New(head, statue.Scale, statue.Folder)
	end
	-- Placed now: it is moved only while a player is near, and until then it stood at the world's origin.
	stepCrown(statue, model, now)
end

local function land(statue: TStatue, model: Model, now: number, isNear: boolean)
	statue.HasLanded = true
	dress(statue, model, now)
	if not isNear then return end
	if statue.Shades then Shades.Drop(statue.Shades, now) end

	local stand = statue.Stand
	local floor = stand.Position - UP * (stand.Size.Y / 2)
	local isGrand = statue.Look == "Both"
	gargoyleFx.Shock(floor, Tune.RING)
	if statue.Burst then fxBudget.Emit(statue.Burst, if isGrand then Tune.GRAND_PIXELS else Tune.LAND_PIXELS, floor) end
	if isGrand then
		gargoyleFx.Shock(floor, Tune.GRAND_RING, Tune.GRAND_RING_DELAY)
		flare(statue, now)
	end
end

-- Dresses the statue as `look` (its Kind, or "Both" while its #1 is #1 on both boards): the plinth's neon and pixels in
-- its colour and the plaque's title at once, and a statue standing there redressed, coming into the grand look with
-- the grand landing's rings and flare where a player sees it.
function Statue.SetLook(statue: TStatue, look: Types.TKind, isNear: boolean)
	if statue.Look == look then return end
	statue.Look = look
	statue.Shown(look)
	local accent = LeaderboardsCore.ACCENTS[look] or statue.Accent
	for _, part in statue.Lit do
		part.Color = accent
	end
	local paint = ColorSequence.new(accent:Lerp(Palette.White, 0.35), accent)
	if statue.Motes then statue.Motes.Color = paint end
	if statue.Burst then statue.Burst.Color = paint end

	local model = statue.Model
	if not model or not statue.HasLanded then return end
	local now = os.clock()
	undress(statue)
	dress(statue, model, now)
	if not isNear or look ~= "Both" then return end
	local stand = statue.Stand
	local floor = stand.Position - UP * (stand.Size.Y / 2)
	gargoyleFx.Shock(floor, Tune.RING)
	gargoyleFx.Shock(floor, Tune.GRAND_RING, Tune.GRAND_RING_DELAY)
	if statue.Burst then fxBudget.Emit(statue.Burst, Tune.GRAND_PIXELS, floor) end
	flare(statue, now)
end

-- One frame: a statue sinking, the new one falling, landing and rising to hover, its loop, its flare, its aura and
-- crown, the plinth's pixels.
function Statue.Step(statue: TStatue, now: number, dt: number, isNear: boolean)
	for index = #statue.Leaving, 1, -1 do
		local model = statue.Leaving[index]
		local t = math.clamp((now - statue.LeftAt[model]) / Tune.SINK_SECONDS, 0, 1)
		if t >= 1 or not model.Parent then
			table.remove(statue.Leaving, index)
			statue.LeftAt[model] = nil
			statue.LeftFrom[model] = nil
		else
			place(model, statue.LeftFrom[model] - UP * (Tune.SINK * Motion.Accelerate(t)))
		end
	end

	local motes = statue.Motes
	if motes and motes.Enabled ~= isNear then motes.Enabled = isNear end

	local pending = statue.Pending
	if pending and now >= statue.CheckAt then
		statue.CheckAt = now + Tune.READY_POLL
		if not pending.Parent then
			statue.Pending = nil
		elseif isComplete(pending) then
			statue.Pending = nil
			take(statue, pending)
		end
	end

	local model = statue.Model
	if not model then return end
	if not statue.HasLanded then
		local drop, fall = fallOf(statue)
		local t = 1 - math.clamp((statue.LandAt - now) / fall, 0, 1)
		place(model, statue.Spot + UP * (drop * (1 - Motion.Accelerate(t))))
		if t >= 1 then land(statue, model, now, isNear) end
		return
	end
	if not isNear then return end

	local kind = statue.Look
	local cue, seconds = Pose.Cue(kind)
	local before = statue.Clock % seconds
	statue.Clock += dt
	local after = statue.Clock % seconds
	local aura = statue.Aura
	if aura then
		Aura.Feed(aura, dt)
		local isCued = if before <= after then before < cue and after >= cue else before < cue or after >= cue
		if isCued then flare(statue, now) end
	end
	-- Off the screen its loop runs on, and it stands where that has got to as it comes back into view.
	if viewEdges.IsOff(statue.Spot.Position, Tune.REACH * statue.Scale) then return end

	-- Up off the plinth after landing, then a slow bob.
	local risen = Motion.Decelerate(math.clamp((now - statue.LandAt) / Tune.RISE, 0, 1))
	local bob = Tune.BOB * math.sin(now * 2 * math.pi / Tune.BOB_SECONDS) * risen
	place(model, statue.Spot + UP * ((Tune.HOVER * risen + bob) * statue.Scale))
	local joints = statue.Joints
	if joints then Pose.Apply(joints, kind, statue.Clock) end
	stepCrown(statue, model, now)
	if statue.Shades then Shades.Step(statue.Shades, now) end
end

return Statue

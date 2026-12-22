-- The guns' paint (GunPaintCore), drawn: what every player painted theirs (Loadout.Painted), laid by lookPaint on each gun as it stands in
-- a hand, in first person, and wherever a place hands one over (Track: a back, the weapons screen's stage). A gun in a skin keeps
-- its colours. Only the nearest are painted, and finely only up close, as worn looks are (EquipmentWearController's paint pass).
--
-- A gun's own code lights its glow on the appearance it had as it was taken in hand, which a painting takes the place of: whatever is
-- written there is written on the painting too.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterPlayer = game:GetService("StarterPlayer")
local Workspace = game:GetService("Workspace")
local Ignis = require(ReplicatedStorage.Packages.Ignis)
local NetworkMeta = require(StarterPlayer.StarterPlayerScripts.GlobalClient.NetworkMeta)
local GraphicsQualityController = require(script.Parent.GraphicsQualityController)
local ColorsCore = require(ReplicatedStorage.GlobalShared.Core.ColorsCore)
local DataCore = require(ReplicatedStorage.GlobalShared.Core.DataCore)
local GunPaintCore = require(ReplicatedStorage.GlobalShared.Core.GunPaintCore)
local GunsCore = require(ReplicatedStorage.GlobalShared.Core.GunsCore)
local TData = require(ReplicatedStorage.Types.TData)
local frameLabel = require(script.Parent.Parent.Utils.frameLabel)
local lookPaint = require(script.Parent.Parent.Utils.lookPaint)
local wornLooks = require(script.Parent.Parent.Utils.wornLooks)

local LocalPlayer = Players.LocalPlayer

local Tune = table.freeze({
	-- Seconds between two looks round for guns to paint (at once when a paint or a gun changes).
	EVERY = 0.25,
	-- The guns painted at once, times the graphics scale, and the studs a gun is painted finely within.
	COUNT = 10,
	NEAR = 30,
	-- A gun's glow is written again past this change of it.
	GLOW_STEP = 0.02,
})

type TPaints = { ColorsCore.TPaint }
-- A painted part: the appearance its gun came in, whose glow the painting follows (in first person the held gun's), and the glow
-- last followed.
type TPart = { Part: BasePart, Own: SurfaceAppearance, Follow: SurfaceAppearance, Strength: number, Tint: Color3 }
type TTracked = {
	Player: Player,
	Gun: TData.TGun,
	Model: Model,
	Parts: { TPart },
	Handles: { BasePart },
	IsHeld: boolean,
	IsPainted: boolean,
}

local GunPaintController = {}

local painted: { [Player]: { [number]: TPaints } } = {}
-- What this player tries on the weapons screen, over what they have, by gun Id.
local tried: { [number]: TPaints } = {}
local tracked: { [Model]: TTracked } = {}
local isDue = true
local lookedAt = 0

-- `player`'s paints on `gun`, nil in its own colours.
function GunPaintController.PaintsOf(player: Player, gun: TData.TGun): TPaints?
	if #GunPaintCore.SlotsOf(gun) == 0 then return nil end
	if player == LocalPlayer and tried[gun.Id] then return tried[gun.Id] end
	local own = painted[player]
	return if own then own[gun.Id] else nil
end

-- This player's `gun` drawn in `paints` until told otherwise (nil: as they have it), for this client alone.
function GunPaintController.Try(gun: TData.TGun, paints: TPaints?)
	tried[gun.Id] = paints
	isDue = true
end

-- This player's `gun` painted: drawn at once, and sent. The server's word (Painted) puts it right if it is refused.
function GunPaintController.Set(gun: TData.TGun, paints: TPaints)
	tried[gun.Id] = nil
	local own = painted[LocalPlayer] or {}
	own[gun.Id] = if ColorsCore.IsAllOwn(paints) then nil else paints
	painted[LocalPlayer] = own
	isDue = true
	local bytes: { number } = {}
	ColorsCore.Pack(paints, bytes)
	NetworkMeta.Client.Loadout.Paint.Fire(gun.Id, bytes)
end

local function appearanceOf(part: BasePart): SurfaceAppearance?
	return part:FindFirstChildOfClass("SurfaceAppearance")
end

-- `model`, a copy of `gun`'s in the world, painted as `player` has it from here on, until it is gone. `held`: the gun in the hand this
-- one stands for in first person.
local function track(model: Model, player: Player, gun: TData.TGun, held: TTracked?): TTracked
	local entry: TTracked =
		{ Player = player, Gun = gun, Model = model, Parts = {}, Handles = {}, IsHeld = false, IsPainted = false }
	tracked[model] = entry
	local source = GunsCore.GetModel(gun)
	if not source then return entry end

	-- Each painted part's own appearance, for a copy of a painted gun, which wears a painting already.
	local names = GunPaintCore.PartsOf(gun)
	local templates: { [string]: SurfaceAppearance } = {}
	for _, item in source:GetDescendants() do
		if not item:IsA("SurfaceAppearance") or not item.Parent then continue end
		if table.find(names, item.Parent.Name) then templates[item.Parent.Name] = item end
	end
	for _, part in model:GetDescendants() do
		local template = if part:IsA("MeshPart") then templates[part.Name] else nil
		if not template then continue end
		local own = appearanceOf(part)
		if own and own.Name == lookPaint.PAINTED then
			local strength = own.EmissiveStrength
			own:Destroy()
			own = template:Clone()
			own.EmissiveStrength = strength
			own.Parent = part
		end
		if not own then continue end
		local follow = own
		for _, other in if held then held.Parts else {} do
			if other.Part.Name == part.Name then follow = other.Own end
		end
		table.insert(entry.Parts, {
			Part = part,
			Own = own,
			Follow = follow,
			Strength = follow.EmissiveStrength,
			Tint = follow.EmissiveTint,
		})
		table.insert(entry.Handles, part)
	end
	return entry
end

-- A copy of `gun`'s model a place stands somewhere of its own, drawn as `player` painted it for as long as it stands.
function GunPaintController.Track(model: Model, player: Player, gun: TData.TGun)
	if #GunPaintCore.SlotsOf(gun) == 0 or tracked[model] then return end
	track(model, player, gun)
	isDue = true
end

-- The guns in hand now, and this player's in first person.
local function findHeld()
	for _, player in Players:GetPlayers() do
		local character = player.Character
		local tool = if character then character:FindFirstChildOfClass("Tool") else nil
		local gun = if tool then GunsCore.FromToolName(tool.Name) else nil
		if not tool or not gun or #GunPaintCore.SlotsOf(gun) == 0 then continue end
		local model = wornLooks.ModelOf(tool)
		if not model or not model:IsDescendantOf(Workspace) then continue end
		local entry = tracked[model]
		if not entry then
			if not GunPaintController.PaintsOf(player, gun) then continue end
			entry = track(model, player, gun)
			entry.IsHeld = true
		end
		if player ~= LocalPlayer then continue end
		local view = Workspace.CurrentCamera:FindFirstChild("Viewmodel")
		local shown = if view then view:FindFirstChild("Model") else nil
		if shown and shown:IsA("Model") and not tracked[shown] then track(shown, player, gun, entry) end
	end
end

local function paintPass(now: number)
	if not isDue and now - lookedAt < Tune.EVERY then return end
	isDue = false
	lookedAt = now
	findHeld()

	local eye = Workspace.CurrentCamera.CFrame.Position
	local near: { { Entry: TTracked, Paints: TPaints, Distance: number } } = {}
	for model, entry in tracked do
		if not model:IsDescendantOf(Workspace) then
			-- A stage's copy waits out of the world as it is made: only one that is gone is let go.
			if not model.Parent then tracked[model] = nil end
			continue
		end
		if #entry.Handles == 0 then continue end
		local paints = GunPaintController.PaintsOf(entry.Player, entry.Gun)
		if not paints or ColorsCore.IsAllOwn(paints) then
			if entry.IsPainted then
				lookPaint.Paint(entry.Handles, GunPaintCore.MapOf(entry.Gun), GunPaintCore.Own(entry.Gun))
			end
			entry.IsPainted = false
			continue
		end
		local distance = if entry.Player == LocalPlayer then 0 else (entry.Handles[1].Position - eye).Magnitude
		table.insert(near, { Entry = entry, Paints = paints, Distance = distance })
	end
	table.sort(near, function(a, b)
		return a.Distance < b.Distance
	end)

	local most = math.max(2, math.round(Tune.COUNT * GraphicsQualityController.Scale()))
	for index, one in near do
		local entry = one.Entry
		local map = GunPaintCore.MapOf(entry.Gun)
		if index > most then
			if entry.IsPainted then lookPaint.Paint(entry.Handles, map, GunPaintCore.Own(entry.Gun)) end
			entry.IsPainted = false
			continue
		end
		entry.IsPainted = true
		local isNear = one.Distance <= Tune.NEAR
		lookPaint.Paint(entry.Handles, map, one.Paints, if isNear then lookPaint.NEAR_SCALE else lookPaint.FAR_SCALE)
	end
end

-- The glow its gun's code writes, on the painting over it.
local function followGlows()
	for _, entry in tracked do
		if not entry.IsPainted then continue end
		for _, part in entry.Parts do
			local strength, tint = part.Follow.EmissiveStrength, part.Follow.EmissiveTint
			if math.abs(strength - part.Strength) < Tune.GLOW_STEP and tint == part.Tint then continue end
			local worn = appearanceOf(part.Part)
			if not worn or worn == part.Follow then continue end
			part.Strength, part.Tint = strength, tint
			worn.EmissiveStrength = strength
			worn.EmissiveTint = tint
		end
	end
end

NetworkMeta.Server.Loadout.Painted.On(function(player: Player, gunIds: { number }, bytes: { number })
	local own: { [number]: TPaints } = {}
	local at = 1
	for _, gunId in gunIds do
		local gun = DataCore.Weapons.ById[gunId]
		if not gun then break end
		own[gunId], at = ColorsCore.Unpack(bytes, at, #GunPaintCore.SlotsOf(gun))
	end
	painted[player] = own
	isDue = true
end)

GunPaintController.OnPlayerDisconnected = function(player: Player)
	painted[player] = nil
end

GunPaintController.OnStart = function()
	RunService.PreRender:Connect(frameLabel("GunPaintController", function()
		-- Nobody here has painted a gun: nothing to look for.
		if not next(painted) and not next(tried) then return end
		paintPass(os.clock())
		followGlows()
	end))
end

return Ignis.Register(GunPaintController)

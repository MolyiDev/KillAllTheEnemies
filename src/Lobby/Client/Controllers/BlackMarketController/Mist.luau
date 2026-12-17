-- The mist in the black market's door (LairCore.DOOR), drawn by each client for itself: thick enough that nobody sees
-- her from the plaza, blown apart as this player's body goes in through it, back once they are out again. A body walks
-- into it (she has it the moment it is out of sight); its sheet stops one only while she could not take it. A plain
-- module: BlackMarketController makes one, says whether it is drawn, clear and solid, and steps it.
--
-- What hides the cave is one black sheet behind the fog (puffs alone never close, and the engine thins them by
-- distance and graphics level). The sheet hangs from the start, at any distance; the fog, its glow and its bursts
-- are only drawn near the cave (SetDrawn). Everything is a loose anchored part, so the fade's writes cost nothing else.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local SoundsCore = require(ReplicatedStorage.GlobalShared.Core.SoundsCore)
local LairCore = require(ReplicatedStorage.Shared.Core.LairCore)
local fxBudget = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.fxBudget)
local houseFire = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.houseFire)
local voxels = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.voxels)

local Mist = {}

local SOUNDS = "Bosses.SpiderQueen"
local Tune = table.freeze({
	-- The black behind the fog, and the fog's two tones: her web's grey violet, lit from inside by her red.
	DARK = Color3.new(0, 0, 0),
	FOG = Color3.fromRGB(92, 78, 112),
	FOG_DEEP = Color3.fromRGB(44, 30, 58),
	RED = Color3.fromRGB(255, 58, 42),
	-- Puffs a second: the door's fog, the wisps that creep out over the floor, the red motes in it.
	FOG_RATE = 110,
	WISP_RATE = 9,
	MOTE_RATE = 12,
	-- Puffs thrown as it is blown apart, into the cave and out of it.
	BURST_IN = 56,
	BURST_OUT = 20,
	-- The sheet's fade as the mist clears and as it closes, in seconds.
	CLEAR_SECONDS = 0.3,
	CLOSE_SECONDS = 0.9,
	-- The red in the door: a soft glow that stays, and the flash as it is blown apart (VFX.md 86).
	LIGHT = 0.3,
	LIGHT_FLASH = 0.8,
	LIGHT_RANGE = 20,
	FLASH_SECONDS = 0.6,
})
export type TMist = {
	Sheet: BasePart,
	Folder: Folder?,
	Light: PointLight?,
	Fog: ParticleEmitter?,
	Wisp: ParticleEmitter?,
	Mote: ParticleEmitter?,
	BurstIn: ParticleEmitter?,
	BurstOut: ParticleEmitter?,
	-- Whether it is clear, how clear the sheet is drawn (0 shut, 1 gone), and when it last changed (os.clock()).
	IsClear: boolean,
	-- Whether its sheet stops this player's body.
	IsSolid: boolean,
	Shown: number,
	ChangedAt: number,
	SteppedAt: number,
}

local function holder(name: string, frame: CFrame, size: Vector3, parent: Instance?): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Transparency = 1
	part.Size = size
	part.CFrame = frame
	part.Parent = parent
	return part
end

-- The black sheet at the opening's inner side, a little wider than it (the front's rock hides its edges).
local function newSheet(): Part
	local size = LairCore.DOOR_SIZE
	local sheet = holder(
		"BlackMarketSheet",
		LairCore.DOOR * CFrame.new(0, 0, size.Z / 2 - 0.15),
		Vector3.new(size.X + 0.6, size.Y + 0.6, 0.2),
		if LairCore.IS_BUILT then Workspace else nil
	)
	sheet.Color = Tune.DARK
	sheet.Material = Enum.Material.SmoothPlastic
	sheet.Transparency = 0
	sheet.CanCollide = true
	return sheet
end

-- The mist, not drawn yet, its sheet hanging shut and solid.
function Mist.New(): TMist
	return {
		Sheet = newSheet(),
		Folder = nil,
		Light = nil,
		Fog = nil,
		Wisp = nil,
		Mote = nil,
		BurstIn = nil,
		BurstOut = nil,
		IsClear = false,
		IsSolid = true,
		Shown = 0,
		ChangedAt = -math.huge,
		SteppedAt = 0,
	}
end

-- A puff emitter on `part`, out of its whole box along its front. Unlit: the lobby's light would wash it pale.
local function puffs(part: BasePart, name: string, size: number): ParticleEmitter
	local emitter = Instance.new("ParticleEmitter")
	emitter.Name = name
	emitter.Texture = houseFire.Sprites.PUFF
	houseFire.Sheet(emitter)
	emitter.Shape = Enum.ParticleEmitterShape.Box
	emitter.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
	emitter.EmissionDirection = Enum.NormalId.Front
	emitter.Rotation = NumberRange.new(0)
	emitter.RotSpeed = NumberRange.new(-14, 14)
	emitter.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, size * 0.7),
		NumberSequenceKeypoint.new(1, size),
	})
	emitter.Color = ColorSequence.new(Tune.FOG_DEEP, Tune.FOG)
	emitter.LightEmission = 0
	emitter.LightInfluence = 0
	emitter.Enabled = false
	emitter.Parent = part
	return emitter
end

local function setRunning(mist: TMist, isRunning: boolean)
	for _, emitter in { mist.Fog :: ParticleEmitter, mist.Wisp :: ParticleEmitter, mist.Mote :: ParticleEmitter } do
		emitter.Enabled = isRunning
	end
end

local function build(mist: TMist)
	local folder = Instance.new("Folder")
	folder.Name = "BlackMarketMist"
	local door, size = LairCore.DOOR, LairCore.DOOR_SIZE
	local scale = math.min(fxBudget.Scale(), 1.2)

	local light = Instance.new("PointLight")
	light.Color = Tune.RED
	light.Range = Tune.LIGHT_RANGE
	light.Shadows = false
	light.Brightness = Tune.LIGHT
	light.Parent = holder("Glow", mist.Sheet.CFrame, Vector3.one, folder)

	-- The fog fills the opening in front of the sheet and rolls a little out of it.
	local veil = holder("Veil", door * CFrame.new(0, 0, -0.1), Vector3.new(size.X - 1, size.Y - 1.5, 0.6), folder)
	local fog = puffs(veil, "Fog", 9)
	fog.Rate = Tune.FOG_RATE * scale
	fog.Lifetime = NumberRange.new(1.5, 2.1)
	fog.Speed = NumberRange.new(0.2, 0.9)
	fog.SpreadAngle = Vector2.new(50, 50)
	fog.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.25, 0.25),
		NumberSequenceKeypoint.new(0.7, 0.3),
		NumberSequenceKeypoint.new(1, 1),
	})
	local mote = Instance.new("ParticleEmitter")
	mote.Name = "Mote"
	mote.Texture = houseFire.Sprites.BLOCK
	voxels.Dress(mote)
	mote.Shape = Enum.ParticleEmitterShape.Box
	mote.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
	mote.EmissionDirection = Enum.NormalId.Front
	mote.Rate = Tune.MOTE_RATE * scale
	mote.Lifetime = NumberRange.new(1.2, 2)
	mote.Speed = NumberRange.new(0.6, 1.6)
	mote.SpreadAngle = Vector2.new(30, 30)
	mote.Acceleration = Vector3.new(0, 1.2, 0)
	mote.Rotation = NumberRange.new(0)
	mote.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.22), NumberSequenceKeypoint.new(1, 0.08) })
	mote.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.2, 0),
		NumberSequenceKeypoint.new(1, 1),
	})
	mote.Color = ColorSequence.new(Tune.RED, Color3.fromRGB(120, 20, 28))
	mote.LightEmission = 0.6
	mote.LightInfluence = 0
	mote.ZOffset = 0.6
	mote.Enabled = false
	mote.Parent = veil

	-- Wisps creep out over the plaza's floor from the door's foot.
	local foot = holder(
		"Foot",
		door * CFrame.new(0, -size.Y / 2 + 0.7, -size.Z / 2 - 0.6),
		Vector3.new(size.X - 1, 0.6, 0.6),
		folder
	)
	local wisp = puffs(foot, "Wisp", 5)
	wisp.Rate = Tune.WISP_RATE * scale
	wisp.Lifetime = NumberRange.new(2.4, 3.2)
	wisp.Speed = NumberRange.new(1.2, 2.2)
	wisp.SpreadAngle = Vector2.new(34, 4)
	wisp.Drag = 0.5
	wisp.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.2, 0.55),
		NumberSequenceKeypoint.new(1, 1),
	})

	-- Blown apart: one throw into the cave ahead of the body and a smaller one back out round it.
	local back = holder("Back", door * CFrame.Angles(0, math.pi, 0), Vector3.new(size.X - 1, size.Y - 1.5, 0.6), folder)
	for name, part in { BurstIn = back, BurstOut = veil } do
		local burst = puffs(part, name, 9)
		burst.Lifetime = NumberRange.new(0.5, 0.95)
		burst.Speed = NumberRange.new(10, 22)
		burst.SpreadAngle = Vector2.new(62, 38)
		burst.Drag = 3.2
		burst.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.2),
			NumberSequenceKeypoint.new(0.4, 0.45),
			NumberSequenceKeypoint.new(1, 1),
		})
		if name == "BurstIn" then
			mist.BurstIn = burst
		else
			mist.BurstOut = burst
		end
	end

	mist.Folder, mist.Light = folder, light
	mist.Fog, mist.Wisp, mist.Mote = fog, wisp, mote
end

-- Whether the mist is drawn.
function Mist.IsDrawn(mist: TMist): boolean
	local folder = mist.Folder
	return folder ~= nil and folder.Parent ~= nil
end

-- Whether the sheet is whole: nobody sees past it.
function Mist.IsShut(mist: TMist): boolean
	return mist.Shown == 0
end

-- Draws the mist (this player came near the cave) or takes it out of the world, its sheet left hanging shut. It comes
-- in as it stands for a body where this player's is (`isClear`), with no show and no sound.
function Mist.SetDrawn(mist: TMist, isDrawn: boolean, isClear: boolean)
	if isDrawn == Mist.IsDrawn(mist) then return end
	mist.IsClear = isDrawn and isClear
	mist.Shown = if mist.IsClear then 1 else 0
	mist.ChangedAt = -math.huge
	mist.Sheet.Transparency = mist.Shown
	if not isDrawn then
		setRunning(mist, false)
		if mist.Folder then mist.Folder.Parent = nil end
		return
	end

	if not mist.Folder then build(mist) end
	setRunning(mist, not isClear);
	(mist.Light :: PointLight).Brightness = Tune.LIGHT;
	(mist.Folder :: Folder).Parent = Workspace
end

-- Whether its sheet stops this player's body: only while she could not take it (its profile not loaded yet).
function Mist.SetSolid(mist: TMist, isSolid: boolean)
	if isSolid == mist.IsSolid then return end
	mist.IsSolid = isSolid
	mist.Sheet.CanCollide = isSolid
end

-- Blows the mist apart (a body is pulled in) or lets it close again.
function Mist.SetClear(mist: TMist, isClear: boolean, now: number)
	if isClear == mist.IsClear or not Mist.IsDrawn(mist) then return end
	mist.IsClear = isClear
	mist.ChangedAt = now
	setRunning(mist, not isClear)
	if not isClear then return end

	-- The fog standing in the door goes in the frame its throw comes, so it reads as that fog thrown.
	local at = LairCore.DOOR.Position;
	(mist.Fog :: ParticleEmitter):Clear()
	fxBudget.Emit(mist.BurstIn :: ParticleEmitter, Tune.BURST_IN, at)
	fxBudget.Emit(mist.BurstOut :: ParticleEmitter, Tune.BURST_OUT, at)
	SoundsCore.PlayWorldNamed(SOUNDS, "Whoosh", at, 0.8)
end

-- A puff of it thrown out over the plaza: somebody else goes in or comes out, and it stays shut.
function Mist.Puff(mist: TMist)
	local burst = mist.BurstOut
	if burst and Mist.IsDrawn(mist) then fxBudget.Emit(burst, Tune.BURST_OUT, LairCore.DOOR.Position) end
end

-- Fades the sheet and the door's red toward where they should be. Writes only while something is moving.
function Mist.Step(mist: TMist, now: number)
	local dt = math.min(now - mist.SteppedAt, 0.1)
	mist.SteppedAt = now
	if not Mist.IsDrawn(mist) then return end

	local goal = if mist.IsClear then 1 else 0
	if mist.Shown ~= goal then
		local seconds = if mist.IsClear then Tune.CLEAR_SECONDS else Tune.CLOSE_SECONDS
		local step = dt / seconds
		mist.Shown = if mist.IsClear then math.min(mist.Shown + step, 1) else math.max(mist.Shown - step, 0)
		mist.Sheet.Transparency = mist.Shown
	end

	local since = now - mist.ChangedAt
	if mist.IsClear and since < Tune.FLASH_SECONDS + 0.1 then
		local left = math.max(1 - since / Tune.FLASH_SECONDS, 0);
		(mist.Light :: PointLight).Brightness = Tune.LIGHT + (Tune.LIGHT_FLASH - Tune.LIGHT) * left * left
	end
end

return Mist

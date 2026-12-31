-- The sand, stones and sparks a story scene throws up. The film had each as a part of its own, hundreds of them; here a
-- burst is an emitter, made ahead with that burst's own numbers (the exporter reads them off the parts' flights).
local Workspace = game:GetService("Workspace")
local GraphicsQualityController =
	require(game:GetService("Players").LocalPlayer.PlayerScripts.GlobalClient.Controllers.GraphicsQualityController)
local fxBudget = require(game:GetService("Players").LocalPlayer.PlayerScripts.GlobalClient.Utils.fxBudget)
local voxels = require(game:GetService("Players").LocalPlayer.PlayerScripts.GlobalClient.Utils.voxels)
local Piece = require(script.Parent.Piece)
local Track = require(script.Parent.Track)
local Types = require(script.Parent.Types)

local Grains = {}

local UP = Vector3.yAxis

local Tune = table.freeze({
	-- Below High a burst this small, thrown while others are, is left out every other time.
	FEW = 5,
	-- A burst of more than this shows its second colour too.
	TWO_COLORS = 12,
	-- One goes on this much past where the film's lay down: it is under the floor by then, never gone in the air.
	LONGER = 1.12,
	-- A voxel's cube is drawn smaller than the size it is given, and a part's is wider than its side as it turns.
	GROW = 1.6,
	-- What glows of its own: the fire's voxel, solid in its own colour (the spark's came out white).
	LIT_EMISSION = 0.5,
	LIT_GROW = 1.8,
	LIT_BRIGHTNESS = 3.2,
	-- The clock what is thrown flies on is written in steps of this.
	PACE_STEP = 0.02,
})

type TBurst = {
	Data: Types.TGrains,
	Part: Part,
	Emitters: { ParticleEmitter },
	Pace: Track.TTrack?,
	Paced: number,
}
export type TGrains = {
	Bursts: { TBurst },
	Next: number,
	Live: { TBurst },
	-- Those thrown on a clock of their own.
	Paced: { TBurst },
	Stage: CFrame,
}

local function newEmitter(data: Types.TGrains, color: Color3, isUnlit: boolean): ParticleEmitter
	local emitter = Instance.new("ParticleEmitter")
	emitter.Name = "Grains"
	emitter.Enabled = false
	emitter.Texture = voxels.BLOCK
	emitter.Color = ColorSequence.new(color)
	local grow = if data.IsLit then Tune.LIT_GROW else Tune.GROW
	-- A shred's size is its length: its squash makes it that long of a square as big as it is.
	if data.Narrow then grow = math.sqrt(data.Narrow) end
	local low, high = data.Size[1] * grow, data.Size[2] * grow
	local size, spread = (low + high) / 2, (high - low) / 2
	emitter.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, size, spread),
		NumberSequenceKeypoint.new(1, size, spread),
	})
	emitter.Transparency = NumberSequence.new(0)
	-- Particles take the low sun whole, with no shadow on them (sand came out orange): on the map it has its light in its
	-- colour already, the scene's own at that second.
	emitter.LightInfluence = if data.IsLit or isUnlit then 0 else 1
	emitter.LightEmission = if data.IsLit then Tune.LIT_EMISSION else 0
	emitter.Lifetime = NumberRange.new(data.Life[1] * Tune.LONGER, math.max(data.Life[1], data.Life[2]) * Tune.LONGER)
	emitter.Speed = NumberRange.new(data.Speed[1], math.max(data.Speed[1], data.Speed[2]))
	emitter.SpreadAngle = Vector2.new(data.Spread, data.Spread)
	emitter.Acceleration = Vector3.new(0, -data.Fall, 0)
	if data.Drag then emitter.Drag = data.Drag end
	emitter.EmissionDirection = Enum.NormalId.Top
	emitter.Shape = Enum.ParticleEmitterShape.Box
	emitter.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
	voxels.Paint(emitter)
	local narrow = data.Narrow
	if narrow then
		-- A shred: laid along its way, as long as its size.
		emitter.Orientation = Enum.ParticleOrientation.VelocityParallel
		emitter.Squash = NumberSequence.new(-math.log(1 / narrow, 2) / 2)
	end
	if data.IsLit then emitter.Brightness = Tune.LIT_BRIGHTNESS end
	return emitter
end

-- `isUnlit`: thrown in light that is in its colours already.
function Grains.New(list: { Types.TGrains }, isUnlit: boolean, holder: Folder, pace: () -> ()): TGrains
	local isFew = GraphicsQualityController.Tier() ~= GraphicsQualityController.HIGH
	local bursts: { TBurst } = {}
	for i, data in list do
		if isFew and data.Count <= Tune.FEW and i % 2 == 0 then continue end
		local part = Piece.Unseen("Grains", data.Box, holder)
		local emitters = table.create(2)
		for index, color in data.Colors do
			if index > 1 and data.Count < Tune.TWO_COLORS then break end
			local emitter = newEmitter(data, color, isUnlit)
			emitter.Parent = part
			emitters[index] = emitter
		end
		table.insert(bursts, {
			Data = data,
			Part = part,
			Emitters = emitters,
			Pace = if data.Pace then Track.Read(data.Pace) else nil,
			Paced = 1,
		})
		if i % 6 == 0 then pace() end
	end
	return { Bursts = bursts, Next = 1, Live = {}, Paced = {}, Stage = CFrame.identity }
end

-- `stage`'s frame with the emitter's up along `way`; a box thrown nearly straight up stays square to the stage.
local function placeOf(stage: CFrame, data: Types.TGrains): CFrame
	local at = stage * CFrame.new(data.Place)
	local way = data.Way
	if way.Y > 0.97 then return at end
	if way.Y < -0.97 then return at * CFrame.Angles(math.pi, 0, 0) end
	local across = way:Cross(UP).Unit
	return at * CFrame.fromMatrix(Vector3.zero, across, way, across:Cross(way))
end

function Grains.Begin(grains: TGrains, stage: CFrame, t: number)
	grains.Stage = stage
	-- Joined part way: what was thrown before is long down.
	while grains.Bursts[grains.Next] and grains.Bursts[grains.Next].Data.At < t - 0.25 do
		grains.Next += 1
	end
end

local function throw(burst: TBurst)
	local at, count = burst.Part.Position, burst.Data.Count
	local many = #burst.Emitters
	for i, emitter in burst.Emitters do
		local share = count // many + (if i <= count % many then 1 else 0)
		if share <= 0 then continue end
		if burst.Data.IsWhole then
			-- The one the scene is about: the kits' own going off in the same frame would leave nothing of the budget for it.
			fxBudget.Throw(emitter, math.max(math.round(share * fxBudget.Share()), 1))
			continue
		end
		fxBudget.Emit(emitter, share, at)
	end
end

-- One let go over a while (his light coming down as rain) streams at a rate, all of it on High: a burst's budget is for
-- what is gone in half a second.
local function stream(burst: TBurst, isOn: boolean)
	local rate = burst.Data.Count / (burst.Data.Over or 1) * fxBudget.Share() / #burst.Emitters
	for _, emitter in burst.Emitters do
		emitter.Rate = rate
		emitter.Enabled = isOn
	end
end

function Grains.Step(grains: TGrains, t: number)
	while true do
		local burst = grains.Bursts[grains.Next]
		if not burst or t < burst.Data.At then break end
		grains.Next += 1
		burst.Part.CFrame = placeOf(grains.Stage, burst.Data)
		if burst.Data.Over then
			stream(burst, true)
			table.insert(grains.Live, burst)
		else
			throw(burst)
		end
		if burst.Pace then table.insert(grains.Paced, burst) end
	end
	for _, burst in grains.Paced do
		local pace = math.round(Track.At(burst.Pace :: Track.TTrack, t) / Tune.PACE_STEP) * Tune.PACE_STEP
		if pace == burst.Paced then continue end
		burst.Paced = pace
		for _, emitter in burst.Emitters do
			emitter.TimeScale = pace
		end
	end
	for i = #grains.Live, 1, -1 do
		local burst = grains.Live[i]
		if t < burst.Data.At + (burst.Data.Over or 0) then continue end
		stream(burst, false)
		table.remove(grains.Live, i)
	end
end

-- The last sparks of the kits out of the air (Scene.sweep): their folders stand beside the map and their burst layers on
-- the terrain. Never the scene's own grains (its light is still coming down), the map's or a body's.
function Grains.Sweep(holder: Folder?)
	local arena = Workspace:FindFirstChild("Arena")
	for _, child in Workspace:GetChildren() do
		if child == arena or child == holder or child:IsA("Model") then continue end
		-- The engine's own search: asked one by one from here, the terrain's and the pools' thousands were 7 ms of the frame an
		-- ending starts in on a PC, some 100 on a phone.
		for _, emitter in child:QueryDescendants("ParticleEmitter") do
			(emitter :: ParticleEmitter):Clear()
		end
	end
end

return Grains

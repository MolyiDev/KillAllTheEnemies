-- What of a giant outlasts his burst (Shared's giantScenes, After), as the other bosses' deaths have it: a column of light through him that closes to a thread,
-- his light coming down in small points to the end, and his broken crystals round the pool. Stepped by whoever plays the
-- scene; all of it is gone at Release.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local coreLava = require(script.Parent.coreLava)
local giantLens = require(script.Parent.giantLens)
local giantScenes = require(ReplicatedStorage.Shared.Utils.giantScenes)
local Grains = require(script.Parent.storyScene.Grains)
local Ray = require(script.Parent.storyScene.Ray)
local thrownPieces = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.thrownPieces)

local giantAfter = {}

local rgb = Color3.fromRGB
-- By giantScenes.LIGHT.Rays: the points of light, the ray's three colours.
local LOOKS = table.freeze({
	Fire = table.freeze({
		Bright = rgb(255, 176, 72),
		Hue = rgb(255, 112, 26),
		Deep = rgb(214, 58, 10),
		Ray = { Color3.new(1, 1, 1), rgb(255, 176, 48), rgb(255, 70, 0) },
	}),
	Violet = table.freeze({
		Bright = rgb(244, 184, 255),
		Hue = rgb(204, 104, 255),
		Deep = rgb(142, 54, 222),
		Ray = { Color3.new(1, 1, 1), rgb(255, 200, 255), rgb(200, 74, 255) },
	}),
	White = table.freeze({
		Bright = rgb(236, 242, 255),
		Hue = rgb(164, 188, 255),
		Deep = rgb(92, 112, 226),
		Ray = { Color3.new(1, 1, 1), rgb(222, 232, 255), rgb(116, 142, 255) },
	}),
	Gold = table.freeze({
		Bright = rgb(255, 238, 168),
		Hue = rgb(255, 204, 72),
		Deep = rgb(226, 140, 20),
		Ray = { Color3.new(1, 1, 1), rgb(255, 238, 150), rgb(255, 178, 24) },
	}),
})
local GOLD = { rgb(255, 166, 78), rgb(255, 206, 128) }

local Tune = table.freeze({
	-- The column by the seconds since it is there: a share of its width (the Crystal T-Rex's own).
	COLUMN = table.freeze({
		table.freeze({ 0, 0.1 }),
		table.freeze({ 0.17, 1.1 }),
		table.freeze({ 0.34, 0.88 }),
		table.freeze({ 0.84, 0.83 }),
		table.freeze({ 1.01, 0.76 }),
		table.freeze({ 1.18, 0.53 }),
		table.freeze({ 1.35, 0.24 }),
		table.freeze({ 1.52, 0.04 }),
		table.freeze({ 1.68, 0 }),
	}),
	COLUMN_LONG = 320,
	-- No ember of the lava's this near what he looks at.
	STILL_WIDE = 44,
	STILL_AT = Vector3.new(0, 0, 28),
	SPRAY_SPREAD = 134,
	-- As all of him falls (giantChunks), and nothing in the air stops it.
	FALL = 62,
	PACE_STEP = 0.04,
	-- His crystals: from where on his back, how fast they turn, how far they lie in the floor, how often it is asked where that is.
	PIECE_FROM = Vector3.new(0, 19, -3),
	PIECE_TURNS = 9,
	PIECE_LIES = 0.62,
	PIECE_ASKS = 0.12,
})

type TPiece = {
	Part: BasePart,
	From: Vector3,
	To: Vector3,
	LeavesAt: number,
	LandsAt: number,
	Lies: CFrame,
	Axis: Vector3,
	Lift: number,
	Floor: number,
	AskAt: number,
	-- The map's own floor where it lands, looked for once as it leaves and once as it is down.
	Ground: number?,
	IsDown: boolean,
}
export type TAfter = {
	Data: giantScenes.TAfter,
	Look: typeof(LOOKS.Fire),
	Frame: CFrame,
	Bone: (name: string) -> CFrame?,
	Holder: Folder,
	Grains: Grains.TGrains,
	Sprays: { ParticleEmitter },
	Pace: number,
	Column: Ray.TRay?,
	ColumnFrom: Vector3?,
	ColumnAt: number,
	Pieces: { TPiece },
	IsStill: boolean,
}

local function noPace() end

local function newPieces(data: giantScenes.TAfter, frame: CFrame, leavesAt: number): { TPiece }
	local pieces: { TPiece } = {}
	local models = ReplicatedStorage.Models:FindFirstChild("CoreGiant")
	local whole = if models then models:FindFirstChild(data.Piece or "CrystalSpear") else nil
	if not whole or not whole:IsA("BasePart") then return pieces end
	for index, one in data.Pieces do
		local size = one[3]
		local part = whole:Clone()
		part.Name = "Left"
		part.Size = whole.Size * size
		part.Anchored, part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow = true, false, false, false, false
		part.Transparency = 0
		local lies = CFrame.Angles(0, math.rad(one[4]), 0)
			* CFrame.Angles(math.rad(78 + index % 3 * 9), 0, math.rad(index % 4 * 24))
		pieces[index] = {
			Part = part,
			From = frame * (data.PieceFrom or Tune.PIECE_FROM),
			To = frame * Vector3.new(one[1], 0, one[2]),
			LeavesAt = leavesAt,
			LandsAt = one[5],
			Lies = frame.Rotation * lies,
			Axis = Vector3.new(math.sin(index * 2.4), 0.3, math.cos(index * 1.7)).Unit,
			Lift = whole.Size.X * size * 0.5 * Tune.PIECE_LIES,
			Floor = frame.Position.Y,
			AskAt = 0,
			Ground = nil,
			IsDown = false,
		}
	end
	return pieces
end

-- `frame`: his Root's place, looking the way he looks; `bone` where one of his bones is.
function giantAfter.New(scene: giantScenes.TScene, frame: CFrame, bone: (name: string) -> CFrame?): TAfter?
	local data = scene.After
	if not data then return nil end
	local look = LOOKS[giantScenes.LIGHT.Rays] or LOOKS.Fire
	local holder = Instance.new("Folder")
	holder.Name = "GiantAfter"
	holder.Parent = Workspace
	local list = table.create(#data.Motes)
	for index, mote in data.Motes do
		local isSpray = mote.IsSpray == true
		list[index] = {
			At = giantScenes.RealAt(scene, mote.At),
			Place = mote.Place,
			Box = mote.Box,
			-- A spray away from the lens, as the Red Queen's.
			Way = if isSpray then -Vector3.zAxis else -Vector3.yAxis,
			Count = mote.Count,
			Colors = if mote.Hue == "Gold" then GOLD else { (look :: any)[mote.Hue] },
			Size = mote.Size,
			Life = mote.Life,
			Speed = mote.Speed,
			Spread = if isSpray then Tune.SPRAY_SPREAD else 2,
			Fall = if isSpray then Tune.FALL else 0,
			Drag = nil,
			Over = mote.Over,
			IsLit = true,
			IsWhole = isSpray,
		}
	end
	table.sort(list, function(a, b)
		return a.At < b.At
	end)
	local grains = Grains.New(list :: any, true, holder, noPace)
	local sprays = {}
	for _, burst in grains.Bursts do
		if not burst.Data.IsWhole then continue end
		for _, emitter in burst.Emitters do
			table.insert(sprays, emitter)
		end
	end
	Grains.Begin(grains, frame, 0)
	return {
		Data = data,
		Look = look,
		Frame = frame,
		Bone = bone,
		Holder = holder,
		Grains = grains,
		Sprays = sprays,
		Pace = 1,
		Column = nil,
		ColumnFrom = nil,
		ColumnAt = giantScenes.RealAt(scene, data.Column.At),
		Pieces = newPieces(data, frame, data.Column.At),
		IsStill = false,
	}
end

local function stepColumn(after: TAfter, real: number)
	local since = real - after.ColumnAt
	if since < 0 then return end
	local wide = giantLens.At(Tune.COLUMN :: any, since) * after.Data.Column.Wide
	local column = after.Column
	if not column then
		if since > 1.7 then return end
		column = Ray.New(after.Look.Ray, after.Holder)
		after.Column = column
		local bone = after.Bone(after.Data.Column.Bone)
		local at = if bone then bone.Position else after.Frame.Position
		-- Behind him: his face is before it.
		at -= after.Frame.LookVector * -after.Data.Column.Behind
		after.ColumnFrom = Vector3.new(at.X, after.Frame.Position.Y - 4, at.Z)
	end
	local from = after.ColumnFrom
	if from then Ray.Show(column, from, from + Vector3.yAxis * Tune.COLUMN_LONG, wide, 1) end
end

local function floorAt(piece: TPiece, base: number): number
	local at = piece.To
	local floor = piece.Ground or thrownPieces.FloorUnder(Vector3.new(at.X, base + 12, at.Z))
	piece.Ground = floor
	local lava = coreLava.TopAt(at.X, at.Z)
	if lava then floor = math.max(floor, lava) end
	return if floor > base - 30 then floor else base
end

local function stepPieces(after: TAfter, clock: number, dt: number)
	local base = after.Frame.Position.Y
	for _, piece in after.Pieces do
		if clock < piece.LeavesAt then continue end
		local part = piece.Part
		local now = os.clock()
		if now >= piece.AskAt then
			piece.AskAt = now + Tune.PIECE_ASKS
			local floor = floorAt(piece, base)
			-- What it lies on goes down with the lava: so does it.
			if not piece.IsDown then piece.Floor = floor end
			piece.To = Vector3.new(piece.To.X, floor + piece.Lift, piece.To.Z)
		end
		if part.Parent == nil then part.Parent = after.Holder end
		if clock >= piece.LandsAt then
			if piece.IsDown and math.abs(piece.Floor + piece.Lift - piece.To.Y) < 0.02 then continue end
			if not piece.IsDown then
				piece.IsDown, piece.Ground = true, nil
			end
			piece.Floor += (piece.To.Y - piece.Lift - piece.Floor) * (1 - math.exp(-9 * dt))
			part.CFrame = piece.Lies + Vector3.new(piece.To.X, piece.Floor + piece.Lift, piece.To.Z)
			continue
		end
		local long = piece.LandsAt - piece.LeavesAt
		local u = (clock - piece.LeavesAt) / long
		local at = piece.From:Lerp(piece.To, u) + Vector3.yAxis * (Tune.FALL / 2 * long * long * u * (1 - u))
		part.CFrame = CFrame.fromAxisAngle(piece.Axis, (clock - piece.LandsAt) * Tune.PIECE_TURNS) * piece.Lies + at
	end
end

local function still(after: TAfter, isOn: boolean)
	local at = after.Frame * Tune.STILL_AT
	coreLava.Quiet(at.X, at.Z, Tune.STILL_WIDE, isOn)
end

-- At `clock` of the scene, `real` seconds since it began, its clip going at `pace`.
function giantAfter.Step(after: TAfter, clock: number, real: number, pace: number, dt: number)
	Grains.Step(after.Grains, real)
	-- What is thrown flies as slowly as he does; what hangs in the air has its own time.
	local paced = math.max(math.round(pace / Tune.PACE_STEP) * Tune.PACE_STEP, Tune.PACE_STEP)
	if paced ~= after.Pace then
		after.Pace = paced
		for _, emitter in after.Sprays do
			emitter.TimeScale = paced
		end
	end
	local isStill = clock >= after.Data.StillAt or giantLens.Clear > 0
	if isStill ~= after.IsStill then
		after.IsStill = isStill
		still(after, isStill)
	end
	stepColumn(after, real)
	stepPieces(after, clock, dt)
end

function giantAfter.Release(after: TAfter)
	if after.IsStill then still(after, false) end
	after.Holder:Destroy()
	for _, piece in after.Pieces do
		piece.Part:Destroy()
	end
end

return giantAfter

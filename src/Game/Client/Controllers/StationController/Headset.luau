-- The commander's headset (Assets/models/Equipment/CommanderHeadset) as a rig: its parts anchored and placed whole each
-- frame from the model's origin (the middle of the head it is worn on), the Boom and the Aerial turned about their joints,
-- a lamp lit or dead, and a piece broken off flown on its own until it lies still. The game's copy is
-- ReplicatedStorage.Models.StationHeadset, the films' ReplicatedStorage.Story.CommanderHeadset.
local Headset = {}

local LAMPS = { "LinkL", "LinkR", "MicLamp" }
local FALL = 64

export type TPiece = {
	Part: BasePart,
	Rest: CFrame,
	Pivot: Vector3?,
	Move: CFrame,
	Loose: { At: CFrame, Speed: Vector3, Axis: Vector3, Spin: number, Still: boolean }?,
}
export type TRig = { Model: Model, Parts: { [string]: TPiece } }

function Headset.New(template: Model, parent: Instance): TRig
	local model = Instance.new("Model")
	model.Name = "Headset"
	local parts = {}
	for _, source in template:GetChildren() do
		if not source:IsA("BasePart") then continue end
		local part = source:Clone()
		part.Anchored = true
		part.CanCollide, part.CanQuery, part.CanTouch = false, false, false
		part.Parent = model
		local joint = part:FindFirstChild("Joint") :: Attachment?
		parts[part.Name] = {
			Part = part,
			Rest = CFrame.new(source.Position),
			Pivot = if joint then source.Position + joint.Position else nil,
			Move = CFrame.identity,
			Loose = nil,
		}
	end
	model.Parent = parent
	return { Model = model, Parts = parts }
end

-- Bone `name` turned by `move` about its own pivot (the model's axes).
function Headset.Move(rig: TRig, name: string, move: CFrame)
	local piece = rig.Parts[name]
	if piece then piece.Move = move end
end

-- The three lamps lit in `color`, or dead (nil).
function Headset.Lamps(rig: TRig, color: Color3?)
	for _, name in LAMPS do
		local piece = rig.Parts[name]
		if not piece then continue end
		local surface = piece.Part:FindFirstChildOfClass("SurfaceAppearance")
		if surface then surface:Destroy() end
		piece.Part.Material = if color then Enum.Material.Neon else Enum.Material.SmoothPlastic
		piece.Part.Color = color or Color3.fromRGB(34, 36, 44)
	end
end

-- Pieces `names` break off where they are, thrown at `speed`; they fly on their own from then on.
function Headset.Break(rig: TRig, names: { string }, speed: Vector3, random: Random)
	for _, name in names do
		local piece = rig.Parts[name]
		if not piece or piece.Loose then continue end
		piece.Loose = {
			At = piece.Part.CFrame,
			Speed = speed + random:NextUnitVector() * 3,
			Axis = random:NextUnitVector(),
			Spin = random:NextNumber(14, 24),
			Still = false,
		}
	end
end

-- Placed whole at `at`; a loose piece flies a frame on, over a floor `floorAt(point)` tells the height of.
function Headset.Place(rig: TRig, at: CFrame, dt: number?, floorAt: ((Vector3) -> number)?)
	for _, piece in rig.Parts do
		local loose = piece.Loose
		if loose then
			if dt and floorAt and not loose.Still then
				loose.Speed -= Vector3.new(0, FALL * dt, 0)
				local position = loose.At.Position + loose.Speed * dt
				local turn = CFrame.fromAxisAngle(loose.Axis, loose.Spin * dt) * loose.At.Rotation
				local floor = floorAt(position) + 0.08
				if position.Y < floor and loose.Speed.Y < 0 then
					position = Vector3.new(position.X, floor, position.Z)
					local fell = -loose.Speed.Y
					if fell > 4 then
						loose.Speed = Vector3.new(loose.Speed.X * 0.5, fell * 0.35, loose.Speed.Z * 0.5)
						loose.Spin *= 0.55
					else
						loose.Still = true
					end
				end
				loose.At = turn + position
			end
			piece.Part.CFrame = loose.At
			continue
		end
		local frame = piece.Rest
		if piece.Pivot then
			local pivot = CFrame.new(piece.Pivot)
			frame = pivot * piece.Move * pivot:Inverse() * frame
		end
		piece.Part.CFrame = at * frame
	end
end

-- How low the rig reaches placed whole at `at` (its pieces' boxes, the loose ones left out): what it stands on.
function Headset.Lowest(rig: TRig, at: CFrame): number
	local low = math.huge
	for _, piece in rig.Parts do
		if piece.Loose then continue end
		local frame = piece.Rest
		if piece.Pivot then
			local pivot = CFrame.new(piece.Pivot)
			frame = pivot * piece.Move * pivot:Inverse() * frame
		end
		frame = at * frame
		local half = piece.Part.Size / 2
		-- The lowest corner of a box: each axis's reach down added up.
		local reach = math.abs(frame.RightVector.Y) * half.X
			+ math.abs(frame.UpVector.Y) * half.Y
			+ math.abs(frame.LookVector.Y) * half.Z
		low = math.min(low, frame.Position.Y - reach)
	end
	return low
end

function Headset.Destroy(rig: TRig)
	rig.Model:Destroy()
end

return Headset

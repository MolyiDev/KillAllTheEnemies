-- One toy: made in its two sizes, shown as one of them, drawn, and the small sums every way it moves needs.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundsCore = require(ReplicatedStorage.GlobalShared.Core.SoundsCore)
local Kit = require(script.Parent.Kit)
local Types = require(script.Parent.Types)

export type TSpec = { Name: string, Color: Color3, Weight: number, IsLow: boolean }

local Toy = {}

function Toy.YawOf(way: Vector3): number
	return math.atan2(-way.X, -way.Z)
end

function Toy.Flat(way: Vector3): Vector3
	return Vector3.new(way.X, 0, way.Z)
end

-- One toy's own side of two, so neighbours never do the same.
function Toy.SideOf(toy: Types.TToy): number
	return if toy.Index % 2 == 0 then 1 else -1
end

-- Shows the big one or the pocket one (a reparent, twice a fight: never a size); its place is written by whoever draws
-- it this frame. The emitters stay on the big one: in the pocket nothing is thrown.
function Toy.Show(self: Types.TTroupe, toy: Types.TToy, isPocket: boolean)
	local wanted = if isPocket then toy.Pocket else toy.Big
	if toy.Part == wanted then return end
	toy.Part.Parent = nil
	toy.Part, toy.Size = wanted, wanted.Size
	wanted.Parent = self.Folder
end

-- Plays `cue` (Sounds.Equipment.Collector) as the toy named `name` makes it, each by what it is made of; all of them have
-- the one when no name is given. It starts as a toy sets off, its flight in it.
function Toy.Sound(self: Types.TTroupe, cue: string, name: string?)
	local voice = self.Voice
	if not voice then return end
	if name then
		SoundsCore.PlayNamedOnPart(`Equipment.Collector.{cue}`, name, voice)
	else
		SoundsCore.PlayNamedOnPart("Equipment.Collector", cue, voice)
	end
end

function Toy.Draw(toy: Types.TToy, at: CFrame)
	toy.Drawn, toy.Posed = at, nil
	Kit.Put(toy.Part, at)
end

function Toy.New(spec: TSpec, index: number, big: BasePart, pocket: BasePart, floor: Vector3): Types.TToy
	local toy: Types.TToy = {
		Index = index,
		Name = spec.Name,
		Color = spec.Color,
		Weight = spec.Weight,
		Big = big,
		Pocket = pocket,
		Part = big,
		Size = big.Size,
		Is = "Floor",
		Drawn = CFrame.new(floor),
		Spot = Kit.Spot("Toy", big, CFrame.new(0, 0.1 - big.Size.Y / 2, 0)),
		Cheer = Kit.Spot("Cheer", big),
		From = floor,
		To = floor,
		FromYaw = 0,
		ToYaw = 0,
		FromUp = Vector3.yAxis,
		ToUp = Vector3.yAxis,
		At = -0.1 * index,
		Air = 0.3,
		Rest = 0.2,
		High = 0,
		Spin = 0,
		Side = 0,
		Bow = 0,
		Rock = Kit.Spring(0),
		Tip = Kit.Spring(0),
		Cheers = 0,
		CheerAt = nil,
		Leaves = CFrame.identity,
		Land = "Floor",
		Seat = nil,
		Perch = CFrame.identity,
		Posed = nil,
		PosedSide = 0,
		Held = CFrame.identity,
		Give = Kit.Spring(0),
		Lean = Kit.Spring(0),
		Swing = Kit.Spring(0),
		Look = Kit.Spring(0),
		LookAt = index * 0.7,
		Looks = 0,
		HasPopped = false,
	}
	Kit.Tint(toy.Spot, spec.Color)
	Kit.Tint(toy.Cheer, spec.Color)

	return toy
end

return table.freeze(Toy)

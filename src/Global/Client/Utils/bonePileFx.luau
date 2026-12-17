-- The piles of bones lying on the field (lichFx's kit, the models of Assets/models/Abilities/BonePile): what the
-- Grasp of the Grave pulled under and what a Doomsday guard fell into, each a charge for Corpse Lance. A pile pops up
-- out of the floor, glows a little while it lies, shrinks as spikes are fired from it and breaks up with its last one,
-- or sinks when its time is over. A pile is one MeshPart, written only while it arrives or leaves.
local lichFx = require(script.Parent.lichFx)

local bonePileFx = {}

local UP = Vector3.yAxis

local Tune = table.freeze({
	RISE = {
		Core = NumberRange.new(1, 1),
		Bone = NumberRange.new(5, 8),
		Puffs = NumberRange.new(2, 3),
		Motes = NumberRange.new(4, 6),
	},
	BREAK = { Bone = NumberRange.new(5, 8), Motes = NumberRange.new(4, 7), Puffs = NumberRange.new(1, 2) },
	-- What left a pile (Abilities.BonePilesLaid): the piles it may be, how big it is drawn, how many spikes it is
	-- worth and how long after its word it comes up (a body is pulled under first).
	-- A look is painted for the size it is drawn at: the Cage and the Totem for a guard's, the others for a body's.
	CAUSES = {
		{ Looks = { "Scrap", "Throne", "Logs" }, Size = NumberRange.new(0.85, 1.05), Spikes = 2, Delay = 0.38 },
		{ Looks = { "Cage", "Totem" }, Size = NumberRange.new(1.7, 1.9), Spikes = 6, Delay = 0 },
		{ Looks = { "Scrap", "Throne", "Logs" }, Size = NumberRange.new(0.95, 1.15), Spikes = 2, Delay = 0.12 },
	},
	-- Up out of the floor over RISE_SECONDS, past its size and back (OVERSHOOT); gone into it over SINK_SECONDS, or
	-- broken up over BREAK_SECONDS when its last spike leaves. A pile fired from keeps at least LEAST of its size.
	RISE_SECONDS = 0.26,
	OVERSHOOT = 1.9,
	SINK_SECONDS = 0.45,
	BREAK_SECONDS = 0.14,
	LEAST = 0.55,
	-- A soul mote off a lying pile this often a second.
	GLOW_RATE = 1.6,
})

type TPile = {
	At: Vector3,
	Yaw: number,
	Size: number,
	-- Spikes it is worth, and has left.
	Worth: number,
	Left: number,
	-- os.clock it starts to come up, its time is over and (once leaving) it began to go.
	BornAt: number,
	Until: number,
	LeftAt: number?,
	IsBroken: boolean,
	HasRisen: boolean,
	Part: BasePart?,
	Rest: Vector3,
	Floor: CFrame,
	Glow: lichFx.TRider?,
	-- The share of its size it was last drawn at.
	Drawn: number,
}

local piles: { [number]: TPile } = {}

-- 0 to 1 past 1 and back: `overshoot` is how hard.
local function backOut(share: number, overshoot: number): number
	local t = share - 1
	return 1 + (overshoot + 1) * t * t * t + overshoot * t * t
end

-- A pile `id` laid at `at` by `cause`, to lie `seconds`.
function bonePileFx.Lay(id: number, at: Vector3, cause: number, seconds: number)
	bonePileFx.Drop(id)
	local how = Tune.CAUSES[cause] or Tune.CAUSES[1]
	local seed = Random.new(id)
	local look = how.Looks[seed:NextInteger(1, #how.Looks)]
	local size = seed:NextNumber(how.Size.Min, how.Size.Max)
	local source = lichFx.Model(look, "BonePile")
	local part = if source and source:IsA("BasePart") then source:Clone() else nil
	local floor = if part then part:FindFirstChild("Floor") else nil
	local now = os.clock()
	local pile: TPile = {
		At = lichFx.Floor(at),
		Yaw = seed:NextNumber(0, 2 * math.pi),
		Size = size,
		Worth = how.Spikes,
		Left = how.Spikes,
		BornAt = now + how.Delay,
		Until = now + seconds,
		LeftAt = nil,
		IsBroken = false,
		HasRisen = false,
		Part = part,
		Rest = if part then part.Size else Vector3.one,
		Floor = if floor and floor:IsA("Attachment") then floor.CFrame else CFrame.identity,
		Glow = nil,
		Drawn = -1,
	}
	if part then
		part.Anchored = true
		part.CanCollide = false
		part.CanQuery = false
		part.CanTouch = false
		part.CastShadow = false
		part.Transparency = 1
		part.Parent = lichFx.Folder()
	end
	piles[id] = pile
end

-- A spike is fired from pile `id`: it shrinks, and breaks up with its last.
function bonePileFx.Spend(id: number)
	local pile = piles[id]
	if not pile or pile.LeftAt then return end
	pile.Left -= 1
	pile.Drawn = -1
	if pile.Left > 0 then return end
	pile.LeftAt = os.clock()
	pile.IsBroken = true
	lichFx.Burst("SpikeBreak", Tune.BREAK, pile.At + UP * pile.Size, UP)
end

-- Gone at once.
function bonePileFx.Drop(id: number)
	local pile = piles[id]
	if not pile then return end
	piles[id] = nil
	if pile.Part then pile.Part:Destroy() end
	if pile.Glow then lichFx.Unride(pile.Glow, 0) end
end

-- Sinks away now: its time is over, or a new run.
function bonePileFx.Sink(id: number)
	local pile = piles[id]
	if pile and not pile.LeftAt then pile.LeftAt = os.clock() end
end

-- The pile's part at `share` of its size, its footprint's middle on its spot. Written only when the share changes.
local function draw(pile: TPile, share: number)
	local part = pile.Part
	if not part or share == pile.Drawn then return end
	pile.Drawn = share
	local scale = pile.Size * math.max(share, 0.02)
	part.Size = pile.Rest * scale
	part.CFrame = CFrame.new(pile.At)
		* CFrame.Angles(0, pile.Yaw, 0)
		* (CFrame.new(pile.Floor.Position * scale) * pile.Floor.Rotation):Inverse()
end

function bonePileFx.Step(dt: number)
	local now = os.clock()
	for id, pile in piles do
		local age = now - pile.BornAt
		if age < 0 then continue end
		if not pile.HasRisen then
			pile.HasRisen = true
			if pile.Part then
				pile.Part.Transparency = 0
				pile.Glow = lichFx.Ride("PileGlow", pile.Part, pile.Rest * pile.Size, CFrame.identity)
			end
			lichFx.Burst("PileRise", Tune.RISE, pile.At, UP, lichFx.Sized(pile.Size * 0.75))
		end

		local leftAt = pile.LeftAt
		if not leftAt and now >= pile.Until then
			leftAt = now
			pile.LeftAt = now
		end
		if leftAt then
			local gone = (now - leftAt) / (if pile.IsBroken then Tune.BREAK_SECONDS else Tune.SINK_SECONDS)
			if gone >= 1 then
				bonePileFx.Drop(id)
			else
				draw(pile, (1 - gone) * Tune.LEAST)
			end
			continue
		end

		-- What is left of it: a pile fired from is that much smaller.
		local kept = Tune.LEAST + (1 - Tune.LEAST) * pile.Left / pile.Worth
		if age < Tune.RISE_SECONDS then
			draw(pile, kept * backOut(age / Tune.RISE_SECONDS, Tune.OVERSHOOT))
		else
			draw(pile, kept)
			local glow = pile.Glow
			if glow then lichFx.Feed(glow, "Motes", Tune.GLOW_RATE, dt) end
		end
	end
end

-- Whether any pile is out: its owner steps only while there is.
function bonePileFx.IsAny(): boolean
	return next(piles) ~= nil
end

return bonePileFx

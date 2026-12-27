-- Kane's zombie mask in the squad's photo (Photo; its Model is zombieMask's): where it is until his right fist has it, and
-- what is loose on it, its tuft of hair and its elastic. Photo makes it, places its Grip and steps it after its bodies.
local Workspace = game:GetService("Workspace")
local Curve = require(script.Parent.Curve)

local PhotoMask = {}

local ease = Curve.Ease

-- When it comes off (seconds of the moment): his left hand is on its cheek, it is clear of the helmet, his right fist
-- closes on its hair.
PhotoMask.GRAB, PhotoMask.CLEAR, PhotoMask.TAKE = 4.74, 5.0, 5.3
local GRAB, CLEAR, TAKE = PhotoMask.GRAB, PhotoMask.CLEAR, PhotoMask.TAKE
-- Its elastic lets go of the helmet.
local LET_GO = 5.0

-- Its Grip in his Head part's frame while it is on: its rim round the visor, touching the helmet nowhere.
local WORN = CFrame.new(0, 0.35, -0.95) * CFrame.Angles(0.1, 0, 0) * CFrame.new(0, 1.26, 0.21)
-- Where the end of his left arm is as that hand has it by its left cheek, in the Grip's frame.
PhotoMask.CHEEK = Vector3.new(-1.38, -1.3, -0.5)

-- Its way off, in his chest's frame: straight off his face toward the lens, then down and across to his right fist, its
-- chin left behind on the hand that has its cheek.
local WAY = table.freeze({
	{ GRAB, Vector3.new(0, 3.1, -0.76) },
	{ (GRAB + CLEAR) / 2, Vector3.new(-0.02, 3.18, -1.3) },
	{ CLEAR, Vector3.new(0.04, 3.0, -1.72) },
	{ (CLEAR + TAKE) / 2, Vector3.new(0.48, 2.36, -1.8) },
	{ TAKE, Vector3.new(1.0, 1.52, -1.64) },
	{ TAKE + 0.4, Vector3.new(0.94, 1.2, -1.52) },
})
-- Its pitch, yaw and roll on that way.
local TURN = table.freeze({
	{ GRAB, Vector3.new(0.1, 0, 0) },
	{ CLEAR, Vector3.new(0.02, 0.05, -0.1) },
	{ TAKE, Vector3.new(0.04, 0.12, -0.36) },
	{ TAKE + 0.4, Vector3.new(0.04, 0.12, -0.3) },
})

local Tune = table.freeze({
	-- How long the mask takes to leave the head's moves for the hand's (seconds).
	LEAVE = 0.22,
	-- The tuft: its root in the Grip's frame, how far back it lies on the helmet (radians), its swing (turns a second,
	-- damping, how much of the mask's push it takes, the furthest it goes past where it hangs), and as a fist closes on it.
	ROOT = Vector3.new(0, -0.8, 0.12),
	LAID = 0.75,
	SWAY = 2.1,
	SWAY_DAMP = 0.2,
	SWAY_PUSH = 0.045,
	SWAY_MOST = 0.55,
	SWAY_LAID = 0.1,
	GRIPPED = 6,
	GRIPPED_DAMP = 0.8,
	-- The elastic: its links, its length hanging (studs), its width and thickness, its ends in the Grip's frame, its two
	-- tones (every other link: a weave), how fast its middle leaves the helmet (the Head part's frame), how long it takes
	-- to be its own length again, its fall and what the air takes of its speed a second.
	LINKS = 12,
	LONG = 3.02,
	WIDE = 0.12,
	THICK = 0.045,
	ENDS = { Vector3.new(-0.6185, -1.096, 0.0033), Vector3.new(0.6269, -1.183, 0.1345) },
	TONES = { Color3.fromRGB(240, 160, 32), Color3.fromRGB(200, 124, 28) },
	FLUNG = Vector3.new(0, 5, -16),
	SHRINK = 0.1,
	FALL = 70,
	AIR = 3.2,
	STEP = 1 / 120,
	-- The plastic it cannot go through, in the Grip's frame: from its crown to its chin, out to its cheeks, and how far
	-- back a joint of it is kept.
	CROWN = -0.75,
	CHIN = -2.25,
	CHEEKS = 0.72,
	BEHIND = 0.06,
	PASSES = 10,
	-- Its way round the helmet from behind each ear (the Head part's frame: out, back), its height there, and what these
	-- come to as it is dragged up the dome.
	ROUND = { Vector2.new(0.8, -0.26), Vector2.new(0.8, 0.33), Vector2.new(0.35, 0.8) },
	HIGH = 0.36,
	DOME = { Vector2.new(0.62, -0.3), Vector2.new(0.58, 0.1), Vector2.new(0.26, 0.34) },
	DOME_HIGH = 0.9,
})
local LINKS = Tune.LINKS
local COUNT = LINKS + 1

export type TMask = {
	-- The tuft's weld to the Grip, and where it has the tuft standing up, as in a fist.
	Hair: Weld?,
	HairAt: CFrame,
	-- The tuft's lean from standing (radians: back, to its left) and its speed.
	Lean: Vector2,
	LeanSpeed: Vector2,
	-- The Grip's last place and speed.
	Was: Vector3?,
	Speed: Vector3,
	-- The elastic: its links and their frames, its joints now and a step ago, whether it is loose, how long each link was
	-- as it let go, the time its steps have still to take, and each link's length as last written.
	Links: { BasePart },
	Frames: { CFrame },
	Joints: { Vector3 },
	JointsWas: { Vector3 },
	IsLoose: boolean,
	Stretched: number,
	Owed: number,
	Sizes: { number },
}

-- The mask whose Grip `grip` is, its elastic made of parts under `folder`.
function PhotoMask.New(grip: BasePart, folder: Instance): TMask
	local hair = grip:FindFirstChild("Hair") :: Weld?
	local links = table.create(LINKS)
	for i = 1, LINKS do
		local link = Instance.new("Part")
		link.Name = "Elastic"
		link.Anchored = true
		link.CanCollide = false
		link.CanQuery = false
		link.CanTouch = false
		link.CastShadow = false
		link.Material = Enum.Material.SmoothPlastic
		link.Color = Tune.TONES[i % 2 + 1]
		link.Parent = folder
		links[i] = link
	end

	return {
		Hair = hair,
		HairAt = if hair then hair.C0 else CFrame.identity,
		Lean = Vector2.zero,
		LeanSpeed = Vector2.zero,
		Was = nil,
		Speed = Vector3.zero,
		Links = links,
		Frames = table.create(LINKS, CFrame.identity),
		Joints = table.create(COUNT, Vector3.zero),
		JointsWas = table.create(COUNT, Vector3.zero),
		IsLoose = false,
		Stretched = 0,
		Owed = 0,
		Sizes = table.create(LINKS, 0),
	}
end

-- Back on his helmet, everything on it still.
function PhotoMask.Begin(mask: TMask)
	mask.Lean, mask.LeanSpeed = Vector2.new(Tune.LAID, 0), Vector2.zero
	mask.Was, mask.Speed = nil, Vector3.zero
	mask.IsLoose, mask.Owed = false, 0
end

-- Where its Grip is at `m` until his right fist has it: on his `head`, then on its way off before his chest (`torso`).
function PhotoMask.Frame(torso: CFrame, head: CFrame, m: number): CFrame
	local worn = head * WORN
	if m <= GRAB then return worn end
	local turn = Curve.At(TURN, m)
	local way = torso * CFrame.new(Curve.At(WAY, m)) * CFrame.Angles(turn.X, turn.Y, turn.Z)
	return worn:Lerp(way, ease((m - GRAB) / Tune.LEAVE))
end

-- The tuft's lean: a spring to where it lies or stands, pushed the other way by the mask's own moves.
local function stepHair(mask: TMask, grip: CFrame, m: number, dt: number)
	local hair = mask.Hair
	if not hair then return end
	local at = grip.Position
	local was = mask.Was
	local speed = if was then (at - was) / dt else Vector3.zero
	local push = if was then grip:VectorToObjectSpace((speed - mask.Speed) / dt) else Vector3.zero
	mask.Was, mask.Speed = at, speed

	local held = ease((m - TAKE + 0.14) / 0.14)
	local off = ease((m - GRAB) / (CLEAR - GRAB))
	-- Off the helmet there is nothing under it: it falls further back, and is stood up as the fist gathers it.
	local rest = (Tune.LAID + 0.2 * off) * (1 - held)
	local omega = 2 * math.pi * (Tune.SWAY + (Tune.GRIPPED - Tune.SWAY) * held)
	local damp = Tune.SWAY_DAMP + (Tune.GRIPPED_DAMP - Tune.SWAY_DAMP) * held
	local pushed = Vector2.new(push.Z, push.X) * Tune.SWAY_PUSH * (1 - held) * omega
	local lean, leanSpeed = mask.Lean, mask.LeanSpeed
	-- In short steps: gripped it is stiff, and one long frame would throw it.
	local steps = math.ceil(dt / Tune.STEP)
	local step = dt / steps
	for _ = 1, steps do
		leanSpeed += (-(lean - Vector2.new(rest, 0)) * omega * omega - leanSpeed * 2 * damp * omega + pushed) * step
		lean += leanSpeed * step
	end
	-- Kept softly within its reach: over the helmet it cannot go further back.
	local most = Tune.SWAY_MOST
	local back = Tune.SWAY_LAID + (most - Tune.SWAY_LAID) * off
	local along = lean.X - rest
	along = if along > 0 then back * math.tanh(along / back) else most * math.tanh(along / most)
	mask.Lean = Vector2.new(rest + along, most * math.tanh(lean.Y / most))
	mask.LeanSpeed = leanSpeed
	hair.C0 = CFrame.new(Tune.ROOT) * CFrame.Angles(mask.Lean.X, 0, -mask.Lean.Y) * CFrame.new(-Tune.ROOT) * mask.HairAt
end

-- The elastic round the helmet at `m`, its joints even along the way from one end round behind to the other.
local round: { Vector3 } = table.create(8)
local function wrap(mask: TMask, grip: CFrame, head: CFrame, m: number)
	local up = ease((m - GRAB - 0.05) / (LET_GO - GRAB - 0.05))
	local high = Tune.HIGH + (Tune.DOME_HIGH - Tune.HIGH) * up
	round[1], round[8] = grip * Tune.ENDS[1], grip * Tune.ENDS[2]
	for i = 1, 3 do
		local at = Tune.ROUND[i]:Lerp(Tune.DOME[i], up)
		-- Behind the ears it is still low while the back of it climbs.
		local y = if i == 1 then Tune.HIGH + (high - Tune.HIGH) * 0.7 else high
		round[1 + i] = head * Vector3.new(-at.X, y, at.Y)
		round[8 - i] = head * Vector3.new(at.X, y, at.Y)
	end
	local long = 0
	for i = 1, 7 do
		long += (round[i + 1] - round[i]).Magnitude
	end
	local joints, was = mask.Joints, mask.JointsWas
	local k, gone = 1, 0
	for i = 1, COUNT do
		local want = long * (i - 1) / LINKS
		while k < 7 and gone + (round[k + 1] - round[k]).Magnitude < want do
			gone += (round[k + 1] - round[k]).Magnitude
			k += 1
		end
		local from, to = round[k], round[k + 1]
		was[i] = joints[i]
		joints[i] = from:Lerp(to, math.clamp((want - gone) / math.max((to - from).Magnitude, 1e-4), 0, 1))
	end
	mask.Stretched = long / LINKS
end

-- Off over the helmet's top, the elastic's middle flies forward after the mask: what its joints were a step ago is all
-- the speed they have.
local function letGo(mask: TMask, head: CFrame)
	mask.IsLoose = true
	local flung = head:VectorToWorldSpace(Tune.FLUNG) * Tune.STEP
	local joints, was = mask.Joints, mask.JointsWas
	for i = 1, COUNT do
		was[i] = joints[i] - flung * math.sin(math.pi * (i - 1) / LINKS)
	end
end

-- The elastic loose: a cord on its two ends, short steps of its own, pulled back to its own length as it lets go.
local function fall(mask: TMask, grip: CFrame, m: number, dt: number)
	local joints, was = mask.Joints, mask.JointsWas
	local own = Tune.LONG / LINKS
	local rest = mask.Stretched + (own - mask.Stretched) * ease((m - LET_GO) / Tune.SHRINK)
	local first, last = grip * Tune.ENDS[1], grip * Tune.ENDS[2]
	mask.Owed = math.min(mask.Owed + dt, 0.05)
	local steps = math.floor(mask.Owed / Tune.STEP + 1e-6)
	mask.Owed -= steps * Tune.STEP
	local kept = math.exp(-Tune.AIR * Tune.STEP)
	local drop = Vector3.yAxis * (Tune.FALL * Tune.STEP * Tune.STEP)
	local fromFirst, fromLast = joints[1], joints[COUNT]
	for n = 1, steps do
		for i = 2, COUNT - 1 do
			local here = joints[i]
			local next = here + (here - was[i]) * kept - drop
			-- Never through the plastic: beside the mask it stays behind it.
			local on = grip:PointToObjectSpace(next)
			if on.Y < Tune.CROWN and on.Y > Tune.CHIN and math.abs(on.X) < Tune.CHEEKS and on.Z < Tune.BEHIND then
				next = grip * Vector3.new(on.X, on.Y, Tune.BEHIND)
				here = next
			end
			joints[i], was[i] = next, here
		end
		joints[1], joints[COUNT] = fromFirst:Lerp(first, n / steps), fromLast:Lerp(last, n / steps)
		for _ = 1, Tune.PASSES do
			for i = 1, LINKS do
				local a, b = joints[i], joints[i + 1]
				local to = b - a
				local far = to.Magnitude
				if far < 1e-5 then continue end
				local off = to * ((far - rest) / far)
				-- Its two ends are the mask's, and never give.
				if i == 1 then
					joints[i + 1] = b - off
				elseif i == LINKS then
					joints[i] = a + off
				else
					joints[i], joints[i + 1] = a + off / 2, b - off / 2
				end
			end
		end
	end
	if steps == 0 then
		joints[1], joints[COUNT] = first, last
	end
end

local function drawElastic(mask: TMask, grip: CFrame, head: CFrame, m: number)
	local joints, sizes, frames = mask.Joints, mask.Sizes, mask.Frames
	-- Its flat side lies on the helmet, and faces fore and aft as it hangs.
	local hung = ease((m - LET_GO) / 0.14)
	local fore, up = grip.LookVector, head.UpVector
	for i, link in mask.Links do
		local a, b = joints[i], joints[i + 1]
		local way = b - a
		local far = way.Magnitude
		if far < 1e-4 then continue end
		way /= far
		local wide = up:Lerp(fore:Cross(way), hung)
		wide -= way * wide:Dot(way)
		if wide.Magnitude < 1e-3 then wide = way:Cross(fore) end
		wide = wide.Unit
		local long = math.round((far + Tune.THICK) * 100) / 100
		if long ~= sizes[i] then
			sizes[i] = long
			link.Size = Vector3.new(Tune.WIDE, Tune.THICK, long)
		end
		frames[i] = CFrame.fromMatrix((a + b) / 2, wide, way:Cross(wide), way)
	end
	Workspace:BulkMoveTo(mask.Links, frames, Enum.BulkMoveMode.FireCFrameChanged)
end

-- What is loose on it, `dt` on, its Grip placed at `grip` for `m`; `head` his Head part now.
function PhotoMask.Step(mask: TMask, grip: CFrame, head: CFrame, m: number, dt: number)
	if dt <= 0 then return end
	stepHair(mask, grip, m, dt)
	if m < LET_GO then
		wrap(mask, grip, head, m)
	else
		if not mask.IsLoose then letGo(mask, head) end
		fall(mask, grip, m, dt)
	end
	drawElastic(mask, grip, head, m)
end

return PhotoMask

-- GOOBER on a map with a rock roof (bore; TraderRobotCave, Models.md 132, Animations.md 65): his drill in place of his
-- thruster. He comes down through the roof with his arms up (the CaveArrive clip, its travel CaveTravel's), brakes to a
-- hover on the power out of the ring of windows over his drill, and leaves with a wave, down through the floor
-- (CaveLeave), which closes over his fingertips. His stall's Robot plays the clips; this places him, turns and heats his
-- drill, burns his brake and throws the rock (boreFx). Plain functions over the show they make.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Clips = require(script.Parent.Clips)
local CaveTravel = require(script.Parent.CaveTravel)
local Rig = require(script.Parent.Rig)
local bore = require(script.Parent.Parent.Parent.Utils.bore)
local boreFx = require(script.Parent.Parent.Parent.Utils.boreFx)
local TimeCore = require(ReplicatedStorage.GlobalShared.Core.TimeCore)

local Cave = {}

local UP = Vector3.yAxis

-- His cave clips by the name of the act each stands in for.
Cave.CLIPS = table.freeze({ Arrive = "CaveArrive", Leave = "CaveLeave" })

local Tune = table.freeze({
	-- His hover place over his stall's floor, his drill's point under it and his fingertips over it with his arms up
	-- (travel.py's), the radius of the rock he breaks, and the lowest roof his coming is made for.
	HOVER = 3,
	POINT = 1.95,
	TOP = 20.05,
	RADIUS = 3.6,
	LEAST_ROOF = 32,
	-- Before his first clip has posed him he is kept this far up in the rock.
	WAIT = 40,
	-- How fast he is going down as his clip ends (studs a second, travel.py's).
	SINKING = 14.8,
	-- His drill's turns at full speed (radians a second): his bit's, and his cutter's against it; its flutes' glow.
	BIT = math.rad(620),
	CUTTER = -math.rad(290),
	GLOW = 4,
	TINT = Color3.fromRGB(255, 160, 50),
	-- His brake: a tongue of light out of each window of his ring (RING out from his middle, FOOT under his thruster's), up
	-- to TONGUE studs long, flickering, from FROM seconds into his arrival, full at FULL and gone at OUT.
	TONGUES = 8,
	RING = 2.35,
	TONGUE = 4.7,
	WIDE = 0.75,
	FROM = 2.45,
	FULL = 2.62,
	OUT = 3.5,
	-- The floor stays broken round him this long at most (Under ends it).
	CRATER_HOLD = 6,
})

export type TCave = {
	-- His hover place, the roof over his stall's floor and the colours of both.
	Frame: CFrame,
	Foot: Vector3,
	Roof: number,
	RoofColor: Color3?,
	FloorColor: Color3,
	Runner: boreFx.TRunner,
	-- His bit's and his cutter's joints and how far round they are; what glows.
	Spins: { { Weld: Weld, Joint: CFrame, Rate: number } },
	Turn: number,
	Flutes: SurfaceAppearance?,
	Heat: number,
	-- His brake's tongues: each one's Beam and its far end.
	Tongues: { { Beam: Beam, To: Attachment } },
	Brake: number,
}

local TONGUE_COLOR = ColorSequence.new({
	ColorSequenceKeypoint.new(0, Color3.fromRGB(226, 252, 255)),
	ColorSequenceKeypoint.new(0.35, Color3.fromRGB(110, 235, 255)),
	ColorSequenceKeypoint.new(1, Color3.fromRGB(40, 130, 255)),
})

-- A drill part's Weld turned about its Joint by its C1 alone.
local function spinOf(rig: Rig.TRig, name: string, rate: number): { Weld: Weld, Joint: CFrame, Rate: number }?
	local part = rig.Parts[name]
	local weld = if part then part:FindFirstChildOfClass("Weld") else nil
	local joint = if part then part:FindFirstChild("Joint") else nil
	if not weld or not joint or not joint:IsA("Attachment") then return nil end
	weld.C0 *= joint.CFrame
	weld.C1 = joint.CFrame
	return { Weld = weld, Joint = joint.CFrame, Rate = rate }
end

local function tonguesOf(thruster: BasePart): { { Beam: Beam, To: Attachment } }
	local tongues = {}
	for index = 1, Tune.TONGUES do
		local turn = CFrame.Angles(0, (index - 0.5) * 2 * math.pi / Tune.TONGUES, 0)
		local from, to = Instance.new("Attachment"), Instance.new("Attachment")
		from.Name, to.Name = `Tongue{index}`, `TongueEnd{index}`
		from.CFrame = turn * CFrame.new(0, 0, Tune.RING)
		to.CFrame = from.CFrame
		from.Parent, to.Parent = thruster, thruster
		local beam = Instance.new("Beam")
		beam.Name = "Tongue"
		beam.Attachment0, beam.Attachment1 = from, to
		beam.Width0, beam.Width1 = Tune.WIDE, Tune.WIDE * 0.45
		beam.FaceCamera = true
		beam.Segments = 1
		beam.LightEmission = 0.8
		beam.LightInfluence = 0
		beam.Brightness = 2
		beam.Color = TONGUE_COLOR
		beam.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.05),
			NumberSequenceKeypoint.new(0.7, 0.3),
			NumberSequenceKeypoint.new(1, 1),
		})
		beam.Enabled = false
		beam.Parent = thruster
		tongues[index] = { Beam = beam, To = to }
	end
	return tongues
end

-- GOOBER's drill on `rig` hovering at `frame`; nil on a map with a sky.
function Cave.New(rig: Rig.TRig?, frame: CFrame): TCave?
	if not rig or not bore.HasRoof() then return nil end
	local foot = frame.Position - UP * Tune.HOVER
	local roof, roofColor = bore.RoofOver(foot)
	local spins = {}
	local bit = spinOf(rig, "Bit", Tune.BIT)
	local cutter = spinOf(rig, "Cutter", Tune.CUTTER)
	if bit then table.insert(spins, bit) end
	if cutter then table.insert(spins, cutter) end
	local flutes = if rig.Parts.Bit then rig.Parts.Bit:FindFirstChildOfClass("SurfaceAppearance") else nil
	if flutes then
		flutes.EmissiveTint = Tune.TINT
		flutes.EmissiveStrength = 0
	end
	return {
		Frame = frame,
		Foot = foot,
		Roof = roof or bore.Tune.ROOF,
		RoofColor = roofColor,
		FloorColor = boreFx.FloorColor(foot),
		Runner = boreFx.NewRunner(Tune.RADIUS),
		Spins = spins,
		Turn = 0,
		Flutes = flutes,
		Heat = 0,
		Tongues = if rig.Parts.Thruster then tonguesOf(rig.Parts.Thruster) else {},
		Brake = 0,
	}
end

-- How far over his hover place he is `into` seconds into `clip`, and whether he is gone under the floor.
function Cave.HeightAt(cave: TCave, clip: string, into: number, isPosed: boolean): (number, boolean)
	if clip == Cave.CLIPS.Arrive then
		local roof = math.max(cave.Roof, Tune.LEAST_ROOF)
		return if isPosed then CaveTravel.ArriveY(math.max(into, 0), roof) else roof + Tune.WAIT, false
	elseif clip == Cave.CLIPS.Leave then
		-- Under the floor with his clip done, he goes on down the hole he leaves until its dark has him.
		local since = into - (Clips.RobotCave.CaveLeave.Seconds - 1 / 60)
		local on = if since > 0 then Tune.SINKING * since + 0.5 * bore.Tune.PLUNGE * since * since else 0
		return CaveTravel.LeaveY(into) - on, since >= 0 and on >= boreFx.DeepAt(cave.Foot)
	end
	return 0, false
end

-- An event of his cave clips: the rock's answer.
function Cave.OnEvent(cave: TCave, event: string)
	local foot = cave.Foot
	local roof = foot + UP * cave.Roof
	if event == "BreakThrough" then
		boreFx.Crumble(cave.Runner, roof, 0)
		boreFx.Break(cave.Runner, roof, foot.Y, cave.RoofColor)
	elseif event == "Clear" then
		boreFx.Through(cave.Runner, foot.Y)
	elseif event == "Bite" then
		boreFx.Bite(cave.Runner, foot, cave.FloorColor, nil, true)
		boreFx.Crater(foot, Tune.RADIUS, Tune.CRATER_HOLD, cave.FloorColor)
	elseif event == "Under" then
		boreFx.Close(foot, Tune.RADIUS, cave.FloorColor)
	end
end

-- How hard he brakes, 0 to 1.
local function brakeAt(clip: string, into: number): number
	if clip ~= Cave.CLIPS.Arrive or into < Tune.FROM or into > Tune.OUT then return 0 end
	if into < Tune.FULL then return (into - Tune.FROM) / (Tune.FULL - Tune.FROM) end
	local stop = Clips.RobotCave.CaveArrive.Events.Stop
	if into < stop then return 1 end
	return (1 - (into - stop) / (Tune.OUT - stop)) ^ 2
end

local function stepBrake(cave: TCave, brake: number, clock: number)
	if brake == 0 and cave.Brake == 0 then return end
	cave.Brake = brake
	for index, tongue in cave.Tongues do
		local isOn = brake > 0.02
		if tongue.Beam.Enabled ~= isOn then tongue.Beam.Enabled = isOn end
		if not isOn then continue end
		local long = Tune.TONGUE * brake * (0.85 + 0.15 * math.sin(clock * 70 + index * 2))
		local from = (tongue.Beam.Attachment0 :: Attachment).CFrame
		tongue.To.CFrame = from * CFrame.new(0, -long, long * 0.12)
	end
end

-- One frame of him `into` seconds into `clip`, standing `height` over his hover place, at `clock` (`dt` on).
function Cave.Step(cave: TCave, clip: string, into: number, height: number, clock: number, dt: number)
	local isComing, isGoing = clip == Cave.CLIPS.Arrive, clip == Cave.CLIPS.Leave
	local spin, heat = 0, 0
	if isComing or isGoing then
		spin, heat = CaveTravel.Spin(clip, into), CaveTravel.Heat(clip, into)
	end
	if spin > 0 and dt > 0 then
		cave.Turn += spin * dt
		for _, one in cave.Spins do
			-- The other way in its own frame: a Weld's C1 is the parent as the part sees it.
			one.Weld.C1 = one.Joint * CFrame.Angles(0, -one.Rate * cave.Turn, 0)
		end
	end
	local glow = math.round(heat * 16) / 16
	if glow ~= cave.Heat then
		cave.Heat = glow
		if cave.Flutes then cave.Flutes.EmissiveStrength = glow * Tune.GLOW end
	end
	stepBrake(cave, brakeAt(clip, into), clock)

	local events = Clips.RobotCave.CaveArrive.Events
	local foot = cave.Foot
	local roof = foot + UP * cave.Roof
	if isComing and into < events.BreakThrough then
		boreFx.Crumble(cave.Runner, roof, math.max(into, 0) / events.BreakThrough)
	elseif isComing or isGoing then
		local at = foot.Y + Tune.HOVER + height
		boreFx.Grind(
			cave.Runner,
			foot,
			at - Tune.POINT,
			at + Tune.TOP,
			if isComing then roof.Y else nil,
			spin,
			cave.RoofColor,
			cave.FloorColor
		)
	end
	boreFx.Step(TimeCore.TimeScale)
end

function Cave.Destroy(cave: TCave)
	boreFx.FreeRunner(cave.Runner)
end

return Cave

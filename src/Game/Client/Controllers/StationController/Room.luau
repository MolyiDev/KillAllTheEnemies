-- The station's one room (ReplicatedStorage.Models.Station, made by tools/tutorial/station.luau; Maps.md section 19), from
-- the big screen the commander hears Bravo go dark on, down the steps, past Bravo's four empty hatches, to the last pod.
-- It tells it with the sound off: every light in it is somebody's. A trooper's line goes dark and their hatch, their name
-- and their lamp go with it; the fist lands and the alarm sweeps down what is left from there; and the way to the last pod
-- lights at the commander's feet.
-- A plain module: whoever plays the scene (StationController, the offline films) makes a room, steps it and asks its moments.
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local Punch = require(script.Parent.Punch)
local Screens = require(script.Parent.Screens)
local Utils = Players.LocalPlayer.PlayerScripts.GlobalClient.Utils
local fxBudget = require(Utils.fxBudget)
local houseFire = require(Utils.houseFire)
local voxels = require(Utils.voxels)

local Room = {}

-- Everything in the model's own space: the deck's floor under the desk is 0, the screen at -Z, the pods at +Z.
Room.FLOOR = -2.4
Room.STAND = Vector3.new(0, 3, -3.9)
Room.DESK_TOP = 2.35
-- Where the fist lands on the desk, and where the headset ends up.
Room.FIST = Vector3.new(0.75, Room.DESK_TOP, -6.3)
Room.HEADSET = Vector3.new(-1.75, Room.DESK_TOP, -6.1)
-- The last pod's hatch.
Room.LAST = Vector3.new(0, Room.FLOOR, 58)
-- `Rack` is whose hatch (the model's Rack1 and 2 are the far pair, 1 and 3 on the left): the first two lost are on the side
-- the lens comes up the room by.
Room.SQUAD = {
	{ Name = "REYES", Role = "SQUAD LEAD", Mark = Color3.fromRGB(255, 200, 60), Rack = 3 },
	{ Name = "KANE", Role = "HEAVY", Mark = Color3.fromRGB(255, 110, 70), Rack = 2 },
	{ Name = "MIRA", Role = "SCOUT", Mark = Color3.fromRGB(90, 230, 255), Rack = 1 },
	{ Name = "DOC", Role = "MEDIC", Mark = Color3.fromRGB(110, 230, 120), Rack = 4 },
}

local BLOCK = houseFire.Sprites.BLOCK
local SOFT = "rbxassetid://131076345923453"
local C = Screens.Colors
local BLUE = Color3.fromRGB(89, 120, 206)
local DARK = Color3.fromRGB(24, 26, 34)
local CREAM = Color3.fromRGB(176, 174, 146)
local ALARM = Color3.fromRGB(176, 40, 36)
-- What the alarm leaves of the room's own lights once its sweep has gone by: embers. The red that is seen is the
-- beacons' and the screens' alone, or the way to the pod is one more bright line among twenty.
local EMBER = Color3.fromRGB(58, 14, 18)
local DIM_ALARM = Color3.fromRGB(34, 12, 16)
local ORANGE = Color3.fromRGB(230, 106, 28)
local HOT = Color3.fromRGB(255, 226, 150)
-- What the screen throws on the room: paler than it is drawn, or every grey comes out cyan.
local SCREEN_LIGHT = Color3.fromRGB(170, 220, 240)
local READY = Color3.fromRGB(109, 182, 101)
-- The room's air for each state, what nothing lights: the lobby's own, all but full, while it is calm, so the loss has
-- further to fall.
Room.AIR = table.freeze({
	Calm = Color3.fromRGB(226, 228, 240),
	-- The dark the last of them leaves, and the alarm's a shade under it: what is lit then (Room.Mood) is lit by one thing.
	Lost = Color3.fromRGB(38, 42, 64),
	Alarm = Color3.fromRGB(44, 42, 62),
})
local AIR = Room.AIR
-- How much of the calm room's light the open sky keeps while the room goes dark.
Room.SKY_KEPT = 0.6
-- The commander's own lights once the room is dark (Room.Mood), each from something that is there: the stars through the
-- desk's side window, cold, over the desk; and the last pod's lamp down the lane, warm, on whoever walks to it.
local MOODS = table.freeze({
	Stars = table.freeze({
		From = Vector3.new(-14, 9, -9),
		At = Vector3.new(0, 4.6, -4),
		Color = Color3.fromRGB(150, 188, 255),
		Brightness = 2.6,
		Range = 30,
		Angle = 50,
	}),
	Pod = table.freeze({
		From = Vector3.new(-3, 9, 52),
		At = Vector3.new(0, 5, 18),
		Color = Color3.fromRGB(255, 226, 184),
		Brightness = 1.8,
		Range = 56,
		Angle = 50,
	}),
})
-- The last pod's lamp once it is ready and with the commander in it, and the turning beacons' own light: the far pair, over
-- the pod, keep only POD_BEACON of theirs with the lamp all the way up, or the face in it is as red as the walls.
local KEY_READY, KEY_IN = 2.6, 3.4
local BEACON, POD_BEACON = 1.5, 0.3
-- A hatch's leaves hang this far down, open; the spring they swing on (the lobby's bays').
local LEAF_OPEN = math.rad(86)
local SWING, RING = 13, 21
-- How fast the blow runs down the room (studs a second).
local SWEEP = 120

local function numbers(points: { number }): NumberSequence
	local keys = table.create(#points // 2)
	for i = 1, #points, 2 do
		keys[#keys + 1] = NumberSequenceKeypoint.new(points[i], points[i + 1])
	end
	return NumberSequence.new(keys)
end

-- How high the floor is as a body walks it at `z` down the room's middle: a slope over the steps.
function Room.WalkAt(z: number): number
	return Room.FLOOR * math.clamp((z - 7) / 5.5, 0, 1)
end

----------------------------------------------------------------------------------------------------------------------
-- The lights: every neon piece belongs to a named group, and a group goes to a colour over some seconds, after a wait.
----------------------------------------------------------------------------------------------------------------------
-- Each piece keeps its own way there, so a change can run down the room.
local function groupOf(set, name: string, parts: { BasePart })
	local list = table.create(#parts)
	for i, part in parts do
		list[i] = {
			Part = part,
			Now = part.Color,
			From = part.Color,
			To = part.Color,
			Age = 1,
			Seconds = 0,
			Away = (part.Position - set.At * Room.FIST).Magnitude,
		}
	end
	set.Groups[name] = list
end

-- `from`: how many studs a second it runs out from the desk; everywhere at once when left out.
local function tint(set, name: string, color: Color3, seconds: number?, wait: number?, from: number?)
	for _, piece in set.Groups[name] do
		table.insert(set.Queue, {
			At = set.Clock + (wait or 0) + (if from then piece.Away / from else 0),
			Piece = piece,
			Color = color,
			Seconds = seconds or 0,
		})
	end
end

-- Out as a tube goes: gone, back red for a blink, gone.
local function killed(set, name: string, wait: number)
	tint(set, name, C.Red, 0, wait)
	tint(set, name, DARK, 0, wait + 0.07)
	tint(set, name, C.Red, 0, wait + 0.15)
	tint(set, name, DARK, 0.18, wait + 0.2)
end

local function stepLights(set, dt: number)
	local queue, kept = set.Queue, 0
	for i = 1, #queue do
		local item = queue[i]
		if set.Clock < item.At then
			kept += 1
			queue[kept] = item
			continue
		end
		local piece = item.Piece
		piece.From, piece.To, piece.Age, piece.Seconds = piece.Now, item.Color, 0, item.Seconds
		set.Moving[piece] = true
	end
	for i = #queue, kept + 1, -1 do
		queue[i] = nil
	end
	for piece in set.Moving do
		piece.Age += dt
		local share = if piece.Seconds <= 0 then 1 else math.min(1, piece.Age / piece.Seconds)
		piece.Now = if share >= 1 then piece.To else piece.From:Lerp(piece.To, share)
		piece.Part.Color = piece.Now
		if share >= 1 then set.Moving[piece] = nil end
	end
end

local function named(parent: Instance, name: string): { BasePart }
	local found = {}
	for _, child in parent:GetChildren() do
		if child.Name == name then table.insert(found, child) end
	end
	assert(#found > 0, `the station has no {parent.Name}.{name}`)
	return found
end

----------------------------------------------------------------------------------------------------------------------
-- Making it
----------------------------------------------------------------------------------------------------------------------
-- Dresses `model`, a copy of the station nobody else holds, stood at `at`.
function Room.New(model: any, at: CFrame)
	model:PivotTo(at)
	local folder = Instance.new("Folder")
	folder.Name = "Effects"
	folder.Parent = model
	local set = {
		Model = model,
		At = at,
		Groups = {},
		Queue = {},
		Moving = {},
		Calls = {},
		Passes = {},
		Clock = 0,
		Lost = 0,
		IsAlarm = false,
		Air = AIR.Calm,
		Rim = 1,
		Hop = -1,
		Strength = 1,
		Blink = 0,
		KeyNow = 0,
		KeyGoal = 0,
	}

	groupOf(set, "Blue", named(model.Lines, "Blue"))
	local cream = named(model.Lines, "Cream")
	for _, pot in model.Planters:GetChildren() do
		table.insert(cream, pot["Plane.001"])
	end
	groupOf(set, "Cream", cream)
	groupOf(set, "Screen", named(model.Screen, "Frame"))
	groupOf(set, "Sides", named(model.Sides, "Frame"))
	groupOf(set, "Halo", named(model.Last, "Halo"))
	groupOf(set, "LastRim", named(model.Last, "Rim"))
	groupOf(set, "Well", named(model.Last, "Well"))
	groupOf(set, "WingEdge", named(model.Desk, "Edge"))
	groupOf(set, "Keys", named(model.Desk, "Key"))
	for i = 1, 3 do
		groupOf(set, "Edge" .. i, named(model.Desk, "Edge" .. i))
		groupOf(set, "Step" .. i, named(model.Lane, "Step" .. i))
	end
	for i = 1, 8 do
		groupOf(set, "Run" .. i, named(model.Lane, "Run" .. i))
	end
	set.Signs, set.Lamps = {}, {}
	for _, who in Room.SQUAD do
		local i = who.Rack
		local rack = model.Racks["Rack" .. i]
		for _, name in { "Rim", "Conduit", "Lamp", "Wall" } do
			groupOf(set, name .. i, named(rack, name))
		end
		groupOf(set, "Sign" .. i, named(rack, "SignFrame"))
		set.Signs[i] = Screens.Sign(rack.Sign, who)
		set.Lamps[i] = rack.LampLight.Spot
	end
	set.Vitals = Screens.Vitals(model.Screen.Face, Room.SQUAD)
	set.Squads = Screens.Squads(model.Sides.SquadsFace)
	set.Dig = Screens.Dig(model.Sides.DigFace, Room.SQUAD)
	-- Each spike of a line pings its trooper on the map too, and goes on to whoever plays the room (Room.Step's onBeat).
	set.Beat = function(index: number, isRacing: boolean)
		Screens.DigBeat(set.Dig, index)
		if set.Heard then set.Heard(index, isRacing) end
	end
	set.Wings = { Screens.Wing(model.Desk.WingLeftFace, 1), Screens.Wing(model.Desk.WingRightFace, 4) }
	set.Header = Screens.Header(model.Last.Header)

	set.Glow = model.ScreenGlow.Glow
	set.Fill = model.Fill.Glow
	set.Key = model.Last.Key.Spot
	-- The pod's lifted window and its hood stand in its way: with shadows it never reached who sits in it.
	set.Key.Shadows = false
	set.Well = model.Last.WellLight.Spot
	set.Beacons = {}
	for _, beacon in model.Beacons:GetChildren() do
		local turner = beacon.Turner
		table.insert(set.Beacons, {
			Lamp = beacon.Lamp,
			Glow = beacon.Lamp.Glow,
			Turner = turner,
			At = turner.CFrame,
			Lights = { turner.Front, turner.Back },
			IsByPod = at:PointToObjectSpace(turner.Position).Z > 20,
		})
	end
	set.Leaves = {}
	for name, side in { LeafLeft = -1, LeafRight = 1 } do
		local leaf = model.Last[name]
		-- Hinged along the top of its outer edge.
		table.insert(set.Leaves, {
			Part = leaf,
			Rest = leaf.CFrame,
			Hinge = CFrame.new(side * leaf.Size.X / 2, leaf.Size.Y / 2, 0),
			Turn = side,
		})
	end

	-- What is on the desk, each with how long the blow takes to reach it.
	local fist = at * CFrame.new(Room.FIST)
	set.Punch = Punch.New(model.Desk, folder, fist)
	set.Things = {}
	for i, name in { "Mug", "Slate" } do
		local lead = model.Desk[name]
		local second = model.Desk[if name == "Mug" then "MugHandle" else "SlateGlow"]
		local thing = {
			Parts = { lead, second },
			Rests = { lead.CFrame, second.CFrame },
			Middle = lead.Position,
			Wait = (lead.Position - fist.Position).Magnitude * 0.008,
			Up = if name == "Mug" then 15 else 10,
			Turn = if i == 1 then Vector3.new(0.5, 0, 0.35) else Vector3.new(0.12, 0.25, 0.3),
		}
		table.insert(set.Things, thing)
	end
	for _, key in named(model.Desk, "Key") do
		local wait = (key.Position - fist.Position).Magnitude * 0.014
		table.insert(set.Things, {
			Parts = { key },
			Rests = { key.CFrame },
			Middle = key.Position,
			Wait = wait,
			Up = 4.6,
			Turn = Vector3.new(0.2, 0, 0.12),
		})
	end

	local function holder(size: Vector3, where: CFrame): Part
		local part = Instance.new("Part")
		part.Anchored = true
		part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow = false, false, false, false
		part.Transparency = 1
		part.Size = size
		part.CFrame = at * where
		part.Parent = folder
		return part
	end
	local function emitter(parent: Instance, props: { [string]: any }): ParticleEmitter
		local made = Instance.new("ParticleEmitter")
		made.Texture = BLOCK
		made.Rate = 0
		made.Enabled = false
		made.LightInfluence = 0
		for key, value in props do
			(made :: any)[key] = value
		end
		made.Parent = parent
		voxels.Dress(made)
		return made
	end
	-- Grit the hits outside shake out of the ceiling, and dust hanging in the screen's light.
	set.Grit = emitter(holder(Vector3.new(34, 0.2, 60), CFrame.new(0, 20.4, 36)), {
		Lifetime = NumberRange.new(1.2, 2),
		Speed = NumberRange.new(2, 8),
		EmissionDirection = Enum.NormalId.Bottom,
		SpreadAngle = Vector2.new(20, 20),
		Size = NumberSequence.new(0.2),
		Transparency = numbers({ 0, 0, 0.7, 0.1, 1, 1 }),
		Color = ColorSequence.new(Color3.fromRGB(150, 152, 170)),
		Acceleration = Vector3.new(0, -26, 0),
		LightInfluence = 1,
	})
	set.DeskGrit = emitter(holder(Vector3.new(30, 0.2, 12), CFrame.new(0, 21.4, -8)), {
		Lifetime = NumberRange.new(1.1, 1.7),
		Speed = NumberRange.new(2, 7),
		EmissionDirection = Enum.NormalId.Bottom,
		SpreadAngle = Vector2.new(16, 16),
		Size = NumberSequence.new(0.22),
		Transparency = numbers({ 0, 0, 0.7, 0.1, 1, 1 }),
		Color = ColorSequence.new(Color3.fromRGB(150, 152, 170)),
		Acceleration = Vector3.new(0, -28, 0),
		LightInfluence = 1,
	})
	local motes = emitter(holder(Vector3.new(34, 12, 12), CFrame.new(0, 8, -7)), {
		Lifetime = NumberRange.new(4, 6),
		Speed = NumberRange.new(0.2, 0.6),
		SpreadAngle = Vector2.new(180, 180),
		Size = NumberSequence.new(0.06),
		Transparency = numbers({ 0, 1, 0.2, 0.55, 0.8, 0.7, 1, 1 }),
		Color = ColorSequence.new(Color3.fromRGB(150, 214, 240)),
		LightEmission = 0.6,
	})
	motes.Rate, motes.Enabled = 7, true

	-- The planet's light up the open hatch (the bays' shaft).
	local anchor = holder(Vector3.one, CFrame.new(Room.LAST))
	local foot, top = Instance.new("Attachment"), Instance.new("Attachment")
	foot.CFrame, top.CFrame = CFrame.new(0, -3, 0), CFrame.new(0, 20, 0)
	foot.Parent, top.Parent = anchor, anchor
	local shaft = Instance.new("Beam")
	shaft.Attachment0, shaft.Attachment1 = foot, top
	shaft.Texture = SOFT
	shaft.TextureMode = Enum.TextureMode.Stretch
	shaft.FaceCamera = true
	shaft.Width0, shaft.Width1 = 10, 5
	shaft.Color = ColorSequence.new(Color3.fromRGB(170, 230, 255))
	shaft.LightEmission, shaft.LightInfluence = 1, 0
	shaft.Transparency = NumberSequence.new(1)
	shaft.Enabled = false
	shaft.Parent = anchor
	set.Shaft, set.Puff = shaft, foot

	set.Outside = holder(Vector3.one, CFrame.new(0, 8, 114))
	local passed = holder(Vector3.one, CFrame.lookAt(Vector3.new(0, 12, 76), Vector3.new(0, -2, 44)))
	local passLight = Instance.new("SpotLight")
	passLight.Color = Color3.fromRGB(214, 130, 255)
	passLight.Brightness, passLight.Range, passLight.Angle, passLight.Shadows = 0, 60, 120, false
	passLight.Parent = passed
	set.PassLight = passLight

	set.Moods = {}
	for name, mood in MOODS do
		local light = Instance.new("SpotLight")
		light.Color, light.Range, light.Angle, light.Shadows = mood.Color, mood.Range, mood.Angle, false
		light.Brightness = 0
		light.Parent = holder(Vector3.one, CFrame.lookAt(mood.From, mood.At))
		set.Moods[name] = { Light = light, Goal = 0, Now = 0, Rate = 1 }
	end
	return set
end

----------------------------------------------------------------------------------------------------------------------
-- Its moments
----------------------------------------------------------------------------------------------------------------------
-- A trooper's line (Screens.Mode), and everything in the room that is theirs.
function Room.Mode(set, index: number, mode: string)
	Screens.Mode(set.Vitals, index, mode)
	Screens.DigMode(set.Dig, index, mode)
	local i = Room.SQUAD[index].Rack
	if mode == "Race" or mode == "Flat" then
		for _, name in { "Rim", "Conduit", "Sign" } do
			tint(set, name .. i, if mode == "Race" then ORANGE else C.Red, if mode == "Race" then 0.25 else 0.05)
		end
		return
	end
	if mode ~= "Dark" then return end
	set.Lost += 1
	Screens.SetSign(set.Signs[i], "Lost")
	killed(set, "Rim" .. i, 0)
	killed(set, "Conduit" .. i, 0.04)
	killed(set, "Sign" .. i, 0.08)
	killed(set, "Wall" .. i, 0.12)
	killed(set, "Lamp" .. i, 0.02)
	if set.Lost < 4 then return end

	-- The last of them takes the rest of the room, from the far end to the commander.
	local bravo = set.Squads.Rows.BRAVO
	bravo.Word.Text, bravo.Word.TextColor3 = "LOST", C.Red
	bravo.Row.BackgroundColor3 = Color3.fromRGB(34, 12, 14)
	set.Header.TextColor3 = Color3.fromRGB(70, 84, 104)
	for n = 8, 1, -1 do
		tint(set, "Run" .. n, DARK, 0.1, (8 - n) * 0.035)
	end
	for n = 3, 1, -1 do
		tint(set, "Step" .. n, DARK, 0.1, 0.28 + (3 - n) * 0.035)
	end
	tint(set, "LastRim", DARK, 0.2)
	tint(set, "Halo", DARK, 0.2)
	tint(set, "Blue", DARK, 0.3, 0.1)
	tint(set, "Cream", DARK, 0.3, 0.15)
	tint(set, "Sides", C.Red, 0.4)
	tint(set, "Screen", C.Red, 0.4)
	tint(set, "WingEdge", ALARM, 0.4)
	tint(set, "Keys", Color3.fromRGB(120, 40, 40), 0.4)
	for n = 1, 3 do
		tint(set, "Edge" .. n, ALARM, 0.4)
	end
end

-- The fist lands (Punch): the light along the desk goes out where it broke, what is on it jumps as the blow reaches it, every
-- picture is knocked, the ceiling lets go of its dust.
function Room.Blow(set)
	Punch.Blow(set.Punch)
	set.Vitals.Jolt, set.Hop = 0, 0
	fxBudget.Emit(set.DeskGrit, 34, set.Punch.Fist.Position)
	fxBudget.Emit(set.Grit, 30, set.Punch.Fist.Position)
	killed(set, "Edge2", 0)
	-- White through what light there is, out from the blow.
	for _, name in { "Edge1", "Edge3", "WingEdge", "Keys" } do
		tint(set, name, Color3.fromRGB(255, 210, 190), 0, 0, SWEEP)
		tint(set, name, if name == "Keys" then Color3.fromRGB(120, 40, 40) else ALARM, 0.3, 0.06, SWEEP)
	end
end

-- Something light lands on the desk at `at`: what is near it jumps a little.
function Room.Tap(set, at: Vector3)
	fxBudget.Emit(set.Punch.Layers.Smoke, 2, at)
	for _, piece in set.Groups.Keys do
		if (piece.Part.Position - at).Magnitude < 4 then
			local was = piece.To
			piece.From, piece.To, piece.Age, piece.Seconds = Color3.fromRGB(255, 180, 150), was, 0, 0.4
			piece.Now = piece.From
			set.Moving[piece] = true
		end
	end
end

-- The headset spiked into the desk at `at`: sparks off the metal, the keys by it flaring, the lights jumping.
function Room.Smash(set, at: Vector3)
	Punch.Smash(set.Punch, at)
	Room.Tap(set, at)
	set.Blink = math.max(set.Blink, 0.1)
end

-- The alarm, sweeping down the room from the desk.
function Room.Alarm(set, isOn: boolean)
	if set.IsAlarm == isOn then return end
	set.IsAlarm = isOn
	set.AlarmAt = set.Clock
	local groups = { "Blue", "Cream", "Wall1", "Wall2", "Wall3", "Wall4" }
	for _, name in groups do
		local calm = if name == "Blue" then BLUE else CREAM
		if isOn then
			tint(set, name, Color3.fromRGB(255, 96, 80), 0, 0.02, SWEEP)
			tint(set, name, if name == "Blue" then EMBER else DIM_ALARM, 0.35, 0.07, SWEEP)
		else
			tint(set, name, if set.Lost >= 4 then DARK else calm, 0.3)
		end
	end
end

-- The way to the last pod: from the desk's edge down the steps and the lane, and at its end the hatch, the light over it and
-- its word. Returns how long it takes.
function Room.Run(set): number
	local wait = 0
	local function go(name: string, seconds: number)
		tint(set, name, HOT, 0, wait)
		tint(set, name, ORANGE, 0.35, wait + 0.05)
		wait += seconds
	end
	go("Edge1", 0)
	go("Edge3", 0.07)
	for i = 1, 3 do
		go("Step" .. i, 0.05)
	end
	for i = 1, 8 do
		go("Run" .. i, 0.055)
	end
	go("LastRim", 0.1)
	tint(set, "Halo", Color3.fromRGB(255, 240, 205), 0.12, wait)
	table.insert(set.Calls, {
		At = set.Clock + wait,
		Run = function()
			set.Header.Text, set.Header.TextColor3 = "1 POD READY", C.Amber
			set.KeyGoal = KEY_READY
		end,
	})
	return wait
end

-- The commander is in: the hatch's line goes green, its light comes up.
function Room.Ready(set)
	tint(set, "LastRim", READY, 0.2)
	set.KeyGoal = KEY_IN
end

-- One of the commander's lights (MOODS) to `share` of itself, at `rate` a second.
function Room.Mood(set, name: string, share: number, rate: number)
	local mood = set.Moods[name]
	mood.Goal, mood.Rate = share, rate
end

-- The last hatch `swung` seconds after its leaves let go (under 0: shut).
function Room.Hatch(set, swung: number)
	local open = if swung > 0 then 1 - math.exp(-SWING * swung) * math.cos(RING * swung) else 0
	for _, leaf in set.Leaves do
		leaf.Part.CFrame = leaf.Rest
			* leaf.Hinge
			* CFrame.Angles(0, 0, leaf.Turn * LEAF_OPEN * open)
			* leaf.Hinge:Inverse()
	end
	local lit = math.clamp(open, 0, 1)
	set.Well.Brightness = 3.2 * lit
	set.Shaft.Enabled = lit > 0
	set.Shaft.Transparency = numbers({ 0, 1 - 0.4 * lit, 0.5, 1 - 0.2 * lit, 1, 1 })
end

-- One of the meteors goes by the last pod's window on its way down, its light thrown through it over the room. `lane` is
-- where in the window it crosses (-1 to 1).
local PASS_SECONDS = 0.75
local TAILS = {
	{
		Wide = 9,
		Long = 1,
		Clear = 0.35,
		Emission = 0.4,
		Color = ColorSequence.new(Color3.fromRGB(200, 60, 160), Color3.fromRGB(70, 24, 150)),
	},
	{
		Wide = 4.6,
		Long = 0.75,
		Clear = 0.05,
		Emission = 0.9,
		Color = ColorSequence.new(Color3.fromRGB(255, 190, 150), Color3.fromRGB(190, 70, 255)),
	},
	{
		Wide = 2,
		Long = 0.5,
		Clear = 0,
		Emission = 1,
		Color = ColorSequence.new(Color3.fromRGB(255, 255, 244), Color3.fromRGB(255, 180, 190)),
	},
}
function Room.Pass(set, lane: number)
	local at = set.At
	local pass = {
		Age = 0,
		From = at * Vector3.new(lane * 20 + 15, 48, 130),
		To = at * Vector3.new(lane * 20 - 13, -36, 118),
		Beams = {},
	}
	for k, tail in TAILS do
		local head, back = Instance.new("Attachment"), Instance.new("Attachment")
		head.Parent, back.Parent = set.Outside, set.Outside
		local beam = Instance.new("Beam")
		beam.Attachment0, beam.Attachment1 = head, back
		beam.Width0, beam.Width1 = tail.Wide, 0
		beam.Color, beam.LightEmission, beam.LightInfluence = tail.Color, tail.Emission, 0
		beam.FaceCamera, beam.Segments, beam.ZOffset = true, 1, k
		beam.Transparency = numbers({ 0, tail.Clear, 0.5, tail.Clear + 0.1, 1, 1 })
		beam.Parent = set.Outside
		pass.Beams[k] = { Beam = beam, Head = head, Back = back, Long = tail.Long }
	end
	table.insert(set.Passes, pass)
end

local function stepPasses(set, dt: number)
	local glow = 0
	for i = #set.Passes, 1, -1 do
		local pass = set.Passes[i]
		pass.Age += dt
		local u = pass.Age / PASS_SECONDS
		for _, tail in pass.Beams do
			tail.Head.WorldPosition = pass.From:Lerp(pass.To, u)
			tail.Back.WorldPosition = pass.From:Lerp(pass.To, u - 0.55 * tail.Long)
		end
		glow = math.max(glow, math.sin(math.pi * math.clamp(u, 0, 1)))
		if u < 1.6 then continue end
		for _, tail in pass.Beams do
			tail.Beam:Destroy()
			tail.Head:Destroy()
			tail.Back:Destroy()
		end
		table.remove(set.Passes, i)
	end
	set.PassLight.Brightness = 2.4 * glow
end

-- Something outside hits the station: grit off the ceiling, the lights blink.
function Room.Quake(set, strength: number)
	fxBudget.Emit(set.Grit, math.round(26 * strength), set.At.Position)
	set.Blink = 0.22 * strength
end

----------------------------------------------------------------------------------------------------------------------
-- A frame of it
----------------------------------------------------------------------------------------------------------------------
-- What stands on the desk thrown up as the blow reaches it, down again and a smaller hop.
local function stepThings(set)
	for _, thing in set.Things do
		local age = set.Hop - thing.Wait
		local lift, share = 0, 0
		if age > 0 then
			local fall = 70
			local first = 2 * thing.Up / fall
			local up, from = thing.Up, 0
			if age > first then
				up, from = thing.Up * 0.38, first
			end
			local t = age - from
			lift = math.max(0, up * t - fall / 2 * t * t)
			share = math.sin(math.clamp(age / first, 0, 1) * math.pi)
		end
		local middle = CFrame.new(thing.Middle)
		local turn = thing.Turn * share
		local move = middle * CFrame.new(0, lift, 0) * CFrame.Angles(turn.X, turn.Y, turn.Z) * middle:Inverse()
		for i, part in thing.Parts do
			part.CFrame = move * thing.Rests[i]
		end
	end
end

-- `clock` and `dt` in seconds; `onBeat(index, isRacing)` hears each spike of a line.
function Room.Step(set, clock: number, dt: number, onBeat: ((number, boolean) -> ())?)
	set.Clock += dt
	for i = #set.Calls, 1, -1 do
		local call = set.Calls[i]
		if set.Clock < call.At then continue end
		table.remove(set.Calls, i)
		call.Run()
	end
	stepLights(set, dt)
	stepPasses(set, dt)
	set.Heard = onBeat
	Screens.StepVitals(set.Vitals, clock, dt, set.Beat)
	Screens.StepDig(set.Dig, clock, dt)

	local spit = Punch.Step(set.Punch, dt, set.At.Y)
	if spit > 0 then
		for _, piece in set.Groups.Edge2 do
			if not set.Moving[piece] then piece.Part.Color = DARK:Lerp(Color3.fromRGB(150, 236, 255), spit) end
		end
	end
	if set.Hop >= 0 then
		set.Hop += dt
		stepThings(set)
		local knock = math.exp(-set.Hop * 6)
		Screens.Knock(set.Squads.Root, clock, knock)
		Screens.Knock(set.Dig.Root, clock + 1.7, knock)
		if set.Hop > 1.2 then set.Hop = -1 end
	end

	local share = set.Lost / 4
	local isAlarm = set.IsAlarm
	set.Strength += ((if set.Lost >= 4 then 0.15 else 1) - set.Strength) * (1 - math.exp(-6 * dt))
	local jump = if set.Hop >= 0 then math.exp(-set.Hop * 5) else 0
	for _, wing in set.Wings do
		Screens.StepWing(wing, clock + jump * 40, if set.Lost >= 4 then C.Red else C.Cyan, set.Strength + jump * 1.6)
	end
	-- What lights the deck is the screen: dimmer and redder with each line gone.
	set.Glow.Color = SCREEN_LIGHT:Lerp(Color3.fromRGB(255, 124, 110), share)
	set.Glow.Brightness = 0.9 - 0.4 * share
	set.Fill.Brightness = (0.55 - 0.2 * share) * set.Rim
	for _, who in Room.SQUAD do
		-- A lamp's own light goes with its panel.
		local lit = math.clamp(set.Groups["Lamp" .. who.Rack][1].Now.G / CREAM.G, 0, 1)
		set.Lamps[who.Rack].Brightness = if lit < 0.3 then 0 else 1.1 * lit
	end
	set.Blink = math.max(0, set.Blink - dt)
	local isOut = set.Blink > 0 and math.sin(clock * 75) > 0
	set.KeyNow += (set.KeyGoal - set.KeyNow) * (1 - math.exp(-9 * dt))
	set.Key.Brightness = if isOut then 0 else set.KeyNow
	for name, mood in set.Moods do
		if mood.Now == mood.Goal then continue end
		mood.Now += (mood.Goal - mood.Now) * (1 - math.exp(-mood.Rate * dt))
		if math.abs(mood.Goal - mood.Now) < 0.01 then mood.Now = mood.Goal end
		mood.Light.Brightness = (MOODS :: any)[name].Brightness * mood.Now
	end

	set.Air = set.Air:Lerp(if isAlarm then AIR.Alarm else AIR.Calm:Lerp(AIR.Lost, share), 1 - math.exp(-9 * dt))
	-- The open sky's stays most of the way up: what is out in space (the worlds, the rocks) is not the room's to darken,
	-- and pinned all the way the room's own red went grey through its windows (Space lifts the worlds' glow the rest).
	Lighting.Ambient, Lighting.OutdoorAmbient = set.Air, set.Air:Lerp(AIR.Calm, Room.SKY_KEPT)

	for i, beacon in set.Beacons do
		-- Each comes on as the sweep gets to it.
		local isLit = isAlarm
			and set.Clock - set.AlarmAt > (beacon.At.Position - set.Punch.Fist.Position).Magnitude / SWEEP
		beacon.Turner.CFrame = beacon.At * CFrame.Angles(0, clock * 6 + i * 1.6, 0) * CFrame.Angles(-0.42, 0, 0)
		local pulse = 0.5 + 0.5 * math.sin(clock * 6 + i * 1.6)
		local strength = BEACON
			* (if beacon.IsByPod then 1 - (1 - POD_BEACON) * math.min(1, set.KeyNow / KEY_READY) else 1)
		for _, light in beacon.Lights do
			light.Brightness = if isLit and not isOut then strength else 0
		end
		beacon.Glow.Brightness = if isLit then 0.25 + 0.35 * pulse else 0
		beacon.Lamp.Color = if isLit
			then C.Red:Lerp(Color3.fromRGB(255, 150, 130), pulse * 0.5)
			else Color3.fromRGB(70, 24, 24)
		beacon.Lamp.Material = if isLit then Enum.Material.Neon else Enum.Material.SmoothPlastic
	end
end

return Room

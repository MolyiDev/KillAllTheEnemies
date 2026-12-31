-- The War Horn as it is seen (GlobalClient/Utils): its marks catching and going out, the air it draws in at its cup, the note leaving its
-- bell and the front that note is, and the rally on its wearer's weapon.
--   The front IS the horn's own mouth: the eight-sided bell leaves the horn tipped as it hangs, lies down round the wearer as it grows and
--   runs out over the field with them standing in its throat, a wall of the field's own studded bricks lit from under, white-hot where it
--   meets the floor, cooling as it climbs and broken along its top (the user's pick of three, make_wall_looks.py), the
--   floor's bricks heaved and its dust rolled along under it. Its corners stop on the reach dealt (HornCore). No ring lies on the floor.
--   The wall is what is seen: 32 Beams. The loose light is few and big (some 180 alive at the peak on High), since a whole squad may blow at
--   once; a teammate's is thinner and lower than one's own, and a body two fronts go through is lit by the first.
-- The look is on templates at ReplicatedStorage.Effects.WarHornFx (Assets/effects/warhorn/make_warhorn_effects_rbxmx.py); without them
-- nothing is drawn. Everything here runs on the match's time. EquipmentTricksController's WarCall says when.
local Debris = game:GetService("Debris")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local burstLayers = require(script.Parent.burstLayers)
local floorMap = require(script.Parent.floorMap)
local fxBudget = require(script.Parent.fxBudget)
local fxPaint = require(script.Parent.fxPaint)
local heldRide = require(script.Parent.heldRide)
local kitLayers = require(script.Parent.kitLayers)
local motorParts = require(script.Parent.motorParts)
local GraphicsQualityController = require(script.Parent.Parent.Controllers.GraphicsQualityController)
local HornCore = require(ReplicatedStorage.GlobalShared.Core.HornCore)
local TimeCore = require(ReplicatedStorage.GlobalShared.Core.TimeCore)
local TricksCore = require(ReplicatedStorage.GlobalShared.Core.TricksCore)

local CALL = TricksCore.TRICKS.WarCall
local KIT = "WarHornFx"
local UP = Vector3.yAxis
local FLAT = Vector3.new(1, 0, 1)
local TAU = 2 * math.pi
local range = NumberRange.new
-- What a painted horn's light takes the place of (the generator's AMBER).
local KEY = Color3.fromRGB(255, 170, 44)
local LIGHT = Color3.fromRGB(255, 190, 96)

local Tune = table.freeze({
	-- The front: the bell's eight sides. It lies down out of the horn's own lean over LAY seconds. Its throat and lip are so many studs
	-- tall at its biggest, GROWN studs out, and SPENT of that at its reach (a blow's force fades); each leans out, the lip most.
	SIDES = 8,
	LAY = 0.15,
	THROAT = 3.4,
	LIP = 2.5,
	BORN = 0.42,
	GROWN = 6,
	SPENT = 0.76,
	-- A mark on it, of the throat's height.
	MARK = 0.75,
	THROAT_LEAN = math.rad(9),
	LIP_LEAN = math.rad(44),
	-- How see-through it is as it leaves, at its reach, and the seconds it comes apart in there.
	CLEAR = 0,
	CLEAR_FAR = 0.3,
	-- Another player's: this see-through already as it leaves, this much of the height, and this share of what is thrown and heaved.
	OTHERS_CLEAR = 0.34,
	OTHERS_TALL = 0.8,
	OTHERS_SHARE = 0.5,
	-- How finely what it is drawn with is written: steps of its height and of how see-through it is.
	WIDTH_STEP = 0.07,
	CLEAR_STEPS = 8,
	BREAK = 0.13,
	-- See-through by the eye: whole this far off, gone this near.
	EYE_FAR = 9,
	EYE_NEAR = 3.5,
	-- No loose light is thrown this near the eye.
	LENS = 10,
	-- What it raises off the floor: a ring of dust and chips at each of these, ANGLES of them; the bricks it heaves stand in rings
	-- EVERY studs apart, one every GAP studs round, so big and lifted so high by the wearer and at the reach, up and down in HEAVE.
	RINGS = { 4, 9.5, 15, 20 },
	ANGLES = 8,
	BRICKS_FROM = 3.6,
	EVERY = 4,
	GAP = 6.4,
	BRICK = 3.1,
	LIFT = 1.5,
	LIFT_FAR = 0.45,
	HEAVE = 0.3,
	TIP = math.rad(24),
	BRICKS_MOST = 90,
	-- Built ahead, as the horn fills: how many of each size, this many a frame.
	WARM = 16,
	WARM_FRAME = 4,
	-- The floor is looked for from this far over the wearer's feet to this far under.
	FLOOR_OVER = 3,
	FLOOR_UNDER = 9,
	-- The mouth past its light's middle, studs.
	MOUTH = 0.75,
	-- The bell's burst in first person, where it is over the shoulder: this small.
	CLOSE = 0.3,
	FLASH = 0.62,
	FLASH_RANGE = 28,
	FLASH_SECONDS = 0.3,
	-- The air drawn in comes from this far round the cup.
	GATHER = 2.6,
	-- This many bodies a blow burst whole as it goes through them, the nearest to the wearer, and so many more after them only blink; one
	-- lit this lately is not lit again.
	STRUCK_MOST = 13,
	BLINK_MOST = 14,
	STRUCK_REST = 0.7,
	-- The banner: studs long, how soon it is out, waves a second, how much its wearer's speed drags it, and the share of its turn a
	-- mark burns away in.
	BANNER = 4.375,
	BANNER_OPENS = 0.3,
	BANNER_HZ = 1.5,
	BANNER_DRAG = 0.03,
	BANNER_BURN = 0.3,
	-- The rally: embers a second off the weapon, and the clock in first person: its size is WarCall's.
	EMBERS = 10,
	EMBERS_CLOSE = 7,
	RALLY_LIGHT = 0.22,
	-- A shot of the rally throws its light this long after the last that did, at least.
	VOLLEY_EVERY = 0.12,
})

type TCounts = { [string]: NumberRange }
local LIT: TCounts = { Core = range(1), Pixels = range(2, 3) }
local FULL: TCounts = { Core = range(1), Glow = range(1), Bars = range(4, 5), Pixels = range(4, 5) }
local MOTE: TCounts = { Pixels = range(1) }
local GATHER: TCounts = { Pixels = range(1), Streaks = range(0, 1) }
local BELL: TCounts = {
	Core = range(1),
	Glow = range(1),
	Long = range(6, 7),
	Bars = range(8, 10),
	Body = range(4),
	Pixels = range(6, 7),
	Shade = range(3),
	Breath = range(2),
}
local NOTE: TCounts = { Bars = range(1), Pixels = range(1) }
local FOOT: TCounts = { Dust = range(1), Chips = range(1) }
local SPRAY: TCounts = { Pixels = range(1) }
local BREAKS: TCounts = { Pixels = range(1, 2) }
local STRUCK: TCounts = { Core = range(1), Bars = range(2, 3), Pixels = range(2, 3) }
local BLINK: TCounts = { Core = range(1), Bars = range(1) }
local OUT: TCounts = { Pixels = range(3), Wisp = range(1) }
local CATCH: TCounts = { Core = range(1), Bars = range(5, 6), Pixels = range(4, 5) }
local VOLLEY: TCounts = { Bars = range(2), Pixels = range(1) }

local kit = kitLayers.New({})
kitLayers.KeepApart(kit)
local random = Random.new()
local clock = 0

local function templates(): Instance?
	local found = kit.Templates
	if found then return found end
	local effects = ReplicatedStorage:FindFirstChild("Effects")
	found = if effects then effects:FindFirstChild(KIT) else nil
	kit.Templates = found
	return found
end

local function burst(name: string, counts: TCounts, at: Vector3, up: Vector3?, size: number?, color: Color3?)
	if not templates() then return end
	local layers = kitLayers.PlaceSized(kit, name, size or 1, at, up or UP)
	for layer, count in counts do
		if color and (layer == "Dust" or layer == "Chips") then
			local shade = if layer == "Chips"
				then color:Lerp(Color3.new(1, 1, 1), 0.12)
				else color:Lerp(Color3.fromRGB(214, 204, 184), 0.45)
			layers.Emitters[layer].Color = ColorSequence.new(shade)
		end
		burstLayers.Emit(layers, layer, burstLayers.Roll(count))
	end
end

-- An unseen part that stands where it is put, for what hangs on it.
local function stand(name: string): BasePart
	local part = Instance.new("Part")
	part.Name = name
	part.Size = Vector3.one * 0.2
	part.Transparency = 1
	part.Anchored = true
	part.CanCollide, part.CanQuery, part.CanTouch = false, false, false
	return part
end

local warHornFx = {}

-- The monsters standing within `radius` of `center`, by their ids on the wire, and where one is drawn (its ground frame; nil when it is not):
-- the place's own (EquipmentTricksController.SetBodiesNear and SetBodyFinder). Until they are set nothing is lit as the front goes through.
warHornFx.BodiesNear = nil :: ((center: Vector3, radius: number) -> { number })?
warHornFx.BodyOf = nil :: ((id: number) -> CFrame?)?

local NO_FLOOR = Color3.fromRGB(150, 140, 120)
local lobbyParams: RaycastParams? = nil

-- The floor under `at` and its colour, or `at` and a grey.
local function floorAt(at: Vector3): (Vector3, Color3)
	local params = lobbyParams
	if not params and not Workspace:FindFirstChild("Arena") then
		-- The shooting range's.
		local lobby = Workspace:FindFirstChild("Lobby")
		if not lobby then return at, NO_FLOOR end
		local made = RaycastParams.new()
		made.FilterType = Enum.RaycastFilterType.Include
		made.FilterDescendantsInstances = { lobby }
		lobbyParams, params = made, made
	end
	local floor, _, part = floorMap.Under(at + UP * Tune.FLOOR_OVER, Tune.FLOOR_OVER + Tune.FLOOR_UNDER, params)
	return floor or at, if part and not part:IsA("Terrain") then part.Color else NO_FLOOR
end

-- ============================== A light for a blink ==============================
local flashPart: BasePart? = nil
local flashLight: PointLight? = nil
local flashAt = -math.huge

local function flash(at: Vector3)
	local part, light = flashPart, flashLight
	if not part or not light then
		local made = stand("WarHornFlash")
		local lamp = Instance.new("PointLight")
		lamp.Color = LIGHT
		lamp.Range = Tune.FLASH_RANGE
		lamp.Shadows = false
		lamp.Parent = made
		made.Parent = Workspace
		part, light = made, lamp
		flashPart, flashLight = made, lamp
	end
	(part :: BasePart).CFrame = CFrame.new(at);
	(light :: PointLight).Enabled = true
	flashAt = clock
end

local function stepFlash()
	local light = flashLight
	if not light or not light.Enabled then return end
	local u = (clock - flashAt) / Tune.FLASH_SECONDS
	light.Brightness = Tune.FLASH * math.max(1 - u, 0) ^ 1.5
	if u >= 1 then light.Enabled = false end
end

-- ============================== The bricks it heaves ==============================
local brickPool = motorParts.NewPool("WarHornBricks", Tune.BRICKS_MOST)
local brickTemplates: { BasePart } = {}
type TBrick = { Mover: motorParts.TMover, Rest: CFrame, At: number, Lift: number, Tip: number }
local bricks: { TBrick } = {}

for index, scale in { 1, 0.78, 0.6 } do
	local part = Instance.new("Part")
	part.Name = `Brick{index}`
	part.Size = Vector3.new(2, 1.2, 2) * scale * (Tune.BRICK / 2)
	part.Material = Enum.Material.Plastic
	part.TopSurface = Enum.SurfaceType.Studs
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.CanCollide, part.CanQuery, part.CanTouch = false, false, false
	part.Massless = true
	part.CastShadow = false
	brickTemplates[index] = part
end

local isWarming = false

-- Some of the bricks built ahead, a few a frame: a blow takes half of them at once.
local function stepWarm()
	local wants = {}
	for index, template in brickTemplates do
		wants[index] = { Template = template, Count = math.ceil(Tune.WARM * fxBudget.Share()) }
	end
	isWarming = not motorParts.WarmSet(brickPool, wants, Tune.WARM_FRAME)
end

-- The bricks of a front from `center`, each let go of as the front gets to it.
local function layBricks(center: Vector3, startsAt: number, own: number)
	local share = fxBudget.Share() * own
	local out = Tune.BRICKS_FROM
	while out < CALL.RADIUS - 0.8 do
		local far = out / CALL.RADIUS
		local count = math.round(TAU * out / Tune.GAP * share)
		local first = random:NextNumber(0, TAU)
		for index = 1, count do
			local angle = first + (index + random:NextNumber(-0.3, 0.3)) / count * TAU
			local away = out + random:NextNumber(-0.7, 0.7)
			local way = Vector3.new(math.cos(angle), 0, math.sin(angle))
			local floor, color = floorAt(center + way * away)
			local size = if far < 0.35 then 1 elseif far < 0.7 then 2 else 3
			local mover = motorParts.Take(brickPool, brickTemplates[math.min(size + random:NextInteger(0, 1), 3)])
			if not mover then return end
			mover.Part.Color = color
			table.insert(bricks, {
				Mover = mover,
				-- Its top on the floor, square to the way the front goes: it is tipped over that way as it is lifted.
				Rest = CFrame.lookAlong(floor - UP * (mover.Size.Y / 2 + 0.03), way),
				At = startsAt + away / CALL.SPEED,
				Lift = (Tune.LIFT + (Tune.LIFT_FAR - Tune.LIFT) * far) * random:NextNumber(0.7, 1.25),
				Tip = Tune.TIP * random:NextNumber(0.5, 1.2),
			})
		end
		out += Tune.EVERY
	end
end

local function stepBricks()
	for index = #bricks, 1, -1 do
		local brick = bricks[index]
		local u = (clock - brick.At) / Tune.HEAVE
		if u < 0 then continue end
		if u >= 1 then
			motorParts.Release(brickPool, brick.Mover)
			bricks[index] = bricks[#bricks]
			bricks[#bricks] = nil
			continue
		end
		-- Knocked up at once and falling back: highest a third of the way.
		local high = if u < 0.32 then math.sin(u / 0.32 * math.pi / 2) else 1 - ((u - 0.32) / 0.68) ^ 2
		brick.Mover.Joint.Transform = brick.Rest
			* CFrame.new(0, brick.Lift * high, 0)
			* CFrame.Angles(-brick.Tip * high, 0, 0)
	end
end

-- ============================== The front ==============================
type TStrip = { Ends: { Attachment }, Beams: { Beam }, Width: number }
type TWall = {
	Holder: BasePart,
	Rim: TStrip,
	Lip: TStrip,
	Throat: TStrip,
	Marks: TStrip,
	Clears: { number },
	Paint: string,
}
type TFront = {
	-- The bodies in its reach as it leaves that it has not gone through yet, and how many of the others were lit.
	Ahead: { number },
	Lit: number,
	-- What another player's is thinned by; whether the horn's marks stand on it (not on Low).
	Share: number,
	HasMarks: boolean,
	Wall: TWall?,
	-- The bell as it left the horn, and the wearer's feet then: what is dealt is dealt round these.
	Mouth: CFrame,
	Center: Vector3,
	At: number,
	-- The next of Tune.RINGS it gets to, and whether it has come apart at its reach.
	Ring: number,
	HasBroken: boolean,
	IsClose: boolean,
	Paint: fxPaint.TPaint?,
}
local walls: { TWall } = {}
local fronts: { TFront } = {}

local function newStrip(holder: BasePart, name: string): TStrip
	local template = (templates() :: Instance):FindFirstChild(name) :: Beam
	local ends, beams = {}, {}
	for index = 1, Tune.SIDES do
		local corner = Instance.new("Attachment")
		corner.Parent = holder
		ends[index] = corner
	end
	for index = 1, Tune.SIDES do
		local strip = template:Clone()
		strip.Attachment0 = ends[index]
		strip.Attachment1 = ends[index % Tune.SIDES + 1]
		strip.Parent = holder
		beams[index] = strip
	end
	return { Ends = ends, Beams = beams, Width = -1 }
end

-- The horn's own marks on the throat's sides, each upright in the middle of one: its two ends to a side.
local function newMarks(holder: BasePart): TStrip
	local folder = templates() :: Instance
	local ends, beams = {}, {}
	for index = 1, Tune.SIDES do
		local a, b = Instance.new("Attachment"), Instance.new("Attachment")
		a.Parent, b.Parent = holder, holder
		ends[index * 2 - 1], ends[index * 2] = a, b
		local mark = (folder:FindFirstChild(`Mark{(index - 1) % HornCore.MARKS + 1}`) :: Beam):Clone()
		mark.Attachment0, mark.Attachment1 = a, b
		mark.Parent = holder
		beams[index] = mark
	end
	return { Ends = ends, Beams = beams, Width = -1 }
end

local function takeWall(): TWall?
	local kept = table.remove(walls)
	if kept then return kept end
	if not templates() then return nil end
	local holder = stand("WarHornFront")
	local wall = {
		Holder = holder,
		Rim = newStrip(holder, "Rim"),
		Lip = newStrip(holder, "Lip"),
		Throat = newStrip(holder, "Skirt"),
		Marks = newMarks(holder),
		Clears = table.create(Tune.SIDES, -1),
		Paint = "",
	}
	holder.Parent = Workspace
	return wall
end

local function showStrip(strip: TStrip, isOn: boolean)
	for _, beam in strip.Beams do
		beam.Enabled = isOn
	end
end

local function showWall(wall: TWall, isOn: boolean, hasMarks: boolean)
	showStrip(wall.Rim, isOn)
	showStrip(wall.Lip, isOn)
	showStrip(wall.Throat, isOn)
	showStrip(wall.Marks, isOn and hasMarks)
end

local function widen(strip: TStrip, width: number)
	if math.abs(width - strip.Width) < Tune.WIDTH_STEP * width then return end
	strip.Width = width
	for _, beam in strip.Beams do
		beam.Width0, beam.Width1 = width, width
	end
end

local function smooth(u: number): number
	local x = math.clamp(u, 0, 1)
	return x * x * (3 - 2 * x)
end

local cornerClears = table.create(Tune.SIDES, 0)

-- The marks `size` studs tall, each halfway between two corners of the throat and a little inside it.
local function layMarks(wall: TWall, size: number)
	widen(wall.Marks, size)
	for index = 1, Tune.SIDES do
		local from, to = wall.Throat.Ends[index].CFrame, wall.Throat.Ends[index % Tune.SIDES + 1].CFrame
		local along = to.Position - from.Position
		local half = math.min(size, along.Magnitude * 0.8) / 2
		local way, tallWay = along.Unit, (from.YVector + to.YVector).Unit
		local middle = (from.Position + to.Position) / 2 + way:Cross(tallWay) * 0.06
		wall.Marks.Ends[index * 2 - 1].CFrame = CFrame.fromMatrix(middle - way * half, way, tallWay)
		wall.Marks.Ends[index * 2].CFrame = CFrame.fromMatrix(middle + way * half, way, tallWay)
	end
end

-- The bell `out` studs across its lip's corners, `lay` of the way down onto the floor, `tall` of its height; `clear` see-through.
local function layWall(front: TFront, wall: TWall, out: number, lay: number, tall: number, clear: number)
	local up = front.Mouth.YVector:Lerp(UP, lay).Unit
	local at = front.Mouth.Position:Lerp(front.Center, lay)
	-- One of its flats square to the wearer's own back and front, whatever way it hung.
	local side = up:Cross(Vector3.zAxis)
	side = if side.Magnitude > 0.05 then side.Unit else Vector3.xAxis
	local ahead = side:Cross(up)
	local throat, lip = Tune.THROAT * tall, Tune.LIP * tall
	local throatOut, throatUp = throat * math.sin(Tune.THROAT_LEAN), throat * math.cos(Tune.THROAT_LEAN)
	local lipOut, lipUp = lip * math.sin(Tune.LIP_LEAN), lip * math.cos(Tune.LIP_LEAN)
	local foot = math.max(out - throatOut - lipOut, 0.2)
	widen(wall.Throat, throat)
	widen(wall.Lip, lip)
	local eye = Workspace.CurrentCamera.CFrame.Position
	for index = 1, Tune.SIDES do
		local angle = (index - 0.5) / Tune.SIDES * TAU
		local way = side * math.cos(angle) + ahead * math.sin(angle)
		local low = at + way * foot
		local collar = low + way * throatOut + up * throatUp
		local top = collar + way * lipOut + up * lipUp
		local across = way:Cross(up)
		local throatWay, lipWay = (collar - low).Unit, (top - collar).Unit
		wall.Throat.Ends[index].CFrame = CFrame.fromMatrix((low + collar) / 2, across, throatWay)
		wall.Lip.Ends[index].CFrame = CFrame.fromMatrix((collar + top) / 2, across, lipWay)
		wall.Rim.Ends[index].CFrame = CFrame.fromMatrix(low + throatWay * 0.1, across, throatWay)
		local near = if front.IsClose
			then 0
			else math.clamp((Tune.EYE_FAR - (eye - collar).Magnitude) / (Tune.EYE_FAR - Tune.EYE_NEAR), 0, 1)
		cornerClears[index] = 1 - (1 - clear) * (1 - near)
	end
	if front.HasMarks then layMarks(wall, throat * Tune.MARK) end
	for index = 1, Tune.SIDES do
		local a, b = cornerClears[index], cornerClears[index % Tune.SIDES + 1]
		local step = math.round(a * Tune.CLEAR_STEPS) * 100 + math.round(b * Tune.CLEAR_STEPS)
		if step == wall.Clears[index] then continue end
		wall.Clears[index] = step
		local seen = NumberSequence.new(a, b)
		wall.Rim.Beams[index].Transparency = seen
		wall.Lip.Beams[index].Transparency = seen
		wall.Throat.Beams[index].Transparency = seen
		if front.HasMarks then wall.Marks.Beams[index].Transparency = seen end
	end
end

-- Whether loose light at `at` is out of the lens: a voxel thrown right by the eye is a crate on the screen.
local function isFar(at: Vector3): boolean
	return ((Workspace.CurrentCamera.CFrame.Position - at) * FLAT).Magnitude > Tune.LENS
end

-- The dust, chips and light at `out` studs from the middle, where the front is now.
local function kickUp(front: TFront, out: number)
	local far = out / CALL.RADIUS
	local first = random:NextNumber(0, TAU)
	-- A burst of one is thrown whatever the tier (fxBudget), so it is the bursts that are fewer.
	local count = math.ceil(Tune.ANGLES * front.Share * fxBudget.Share())
	for index = 1, count do
		local angle = first + index / count * TAU
		local way = Vector3.new(math.cos(angle), 0, math.sin(angle))
		local floor, color = floorAt(front.Center + way * out)
		burst("Foot", FOOT, floor + UP * 0.3, way + UP * 0.2, 1 - 0.4 * far, color)
		if index % 2 == 0 and front.Share == 1 and isFar(floor) then
			burst("Spray", SPRAY, floor + UP * (3.4 - 1.6 * far), way + UP * 0.8, 1 - 0.3 * far)
		end
	end
end

-- When each body was last lit by a front, anybody's.
local litAt: { [number]: number } = {}

-- The bodies the front has got to, `out` studs from its middle, lit and let go of.
local function strike(front: TFront, out: number)
	local find = warHornFx.BodyOf
	local ahead = front.Ahead
	if not find then return end
	local most = Tune.STRUCK_MOST * fxBudget.Share() * front.Share
	local blinks = most + Tune.BLINK_MOST * fxBudget.Share() * front.Share
	for index = #ahead, 1, -1 do
		local id = ahead[index]
		local body = find(id)
		local offset = if body then (body.Position - front.Center) * FLAT else Vector3.zero
		if body and offset.Magnitude > out then continue end
		ahead[index] = ahead[#ahead]
		ahead[#ahead] = nil
		if not body or front.Lit >= blinks or clock - (litAt[id] or -math.huge) < Tune.STRUCK_REST then continue end
		local chest = body.Position + UP * 3
		if not isFar(chest) then continue end
		litAt[id] = clock
		front.Lit += 1
		local way = if offset.Magnitude > 0.1 then offset.Unit else Vector3.zAxis
		burst("Struck", if front.Lit <= most then STRUCK else BLINK, chest - way * 0.6, way + UP * 0.35)
	end
end

-- One frame of a front; true once it is gone.
local function stepFront(front: TFront): boolean
	local since = clock - front.At
	local arrives = CALL.RADIUS / CALL.SPEED
	local out = HornCore.FrontAt(since)
	kitLayers.Painted(kit, front.Paint, function()
		-- What is dealt is dealt a little ahead of what is drawn, so it is lit there.
		strike(front, math.min(out, CALL.RADIUS) + TricksCore.GRACE)
		while front.Ring <= #Tune.RINGS and out >= Tune.RINGS[front.Ring] do
			kickUp(front, Tune.RINGS[front.Ring])
			front.Ring += 1
		end
	end)
	local wall = front.Wall
	if not wall then return since > arrives end
	local grown = Tune.BORN + (1 - Tune.BORN) * smooth(out / Tune.GROWN)
	local spent = 1 + (Tune.SPENT - 1) * math.clamp((out - Tune.GROWN) / (CALL.RADIUS - Tune.GROWN), 0, 1)
	local clear = Tune.CLEAR + (Tune.CLEAR_FAR - Tune.CLEAR) * (out / CALL.RADIUS)
	if front.Share < 1 then
		clear = 1 - (1 - clear) * (1 - Tune.OTHERS_CLEAR)
		grown *= Tune.OTHERS_TALL
	end
	local past = (since - arrives) / Tune.BREAK
	if past > 0 then
		if not front.HasBroken then
			front.HasBroken = true
			kitLayers.Painted(kit, front.Paint, function()
				local count = math.ceil(Tune.SIDES * front.Share * fxBudget.Share())
				for index = 1, count do
					local angle = (index - 0.5) / count * TAU
					local at = front.Center
						+ Vector3.new(math.cos(angle), 0, math.sin(angle)) * (CALL.RADIUS - 1)
						+ UP * 1.3
					if isFar(at) then burst("Breaks", BREAKS, at) end
				end
			end)
		end
		clear = 1 - (1 - clear) * math.max(1 - past, 0)
		spent *= 1 - 0.55 * math.min(past, 1)
	end
	layWall(front, wall, math.max(out, 1.1), smooth(since / Tune.LAY), grown * spent, clear)
	return past >= 1
end

local function giveWall(wall: TWall)
	showWall(wall, false, false)
	table.insert(walls, wall)
end

-- ============================== What WarCall asks for ==============================

-- Mark `mark` at `at` catches, `out` off the horn's flat.
function warHornFx.Lit(at: Vector3, out: Vector3)
	burst("Lit", LIT, at + out * 0.15, out)
end

-- A copy of the emitter `layer` of template `name`.
local function copyOf(folder: Instance, name: string, layer: string): ParticleEmitter
	local template = folder:FindFirstChild(name) :: Instance
	return (template:FindFirstChild(layer) :: ParticleEmitter):Clone()
end

-- A copy of template `name`'s layer `layer` that stays on `handle` at `spot` in it (made once, gone with it): what rides the horn is locked
-- to it, never thrown beside it (its wearer runs out from under it).
local riders: { [BasePart]: { [string]: ParticleEmitter } } = {}
local function riderOf(handle: BasePart, spot: CFrame, name: string, layer: string): ParticleEmitter?
	local mine = riders[handle]
	if not mine then
		mine = {}
		riders[handle] = mine
		handle.Destroying:Once(function()
			riders[handle] = nil
		end)
	end
	local found = mine[layer]
	if found then return found end
	local folder = templates()
	if not folder then return nil end
	local at = Instance.new("Attachment")
	at.Name = layer
	at.CFrame = spot
	local made = copyOf(folder, name, layer)
	if kit.Paint then fxPaint.Apply(made, kit.Paint) end
	made.Parent = at
	at.Parent = handle
	mine[layer] = made
	return made
end

-- Mark `mark`'s rune leaps off the horn at whoever looks, on its own `handle` at `spot`.
function warHornFx.Leap(mark: number, handle: BasePart, spot: CFrame)
	local rune = riderOf(handle, spot, "Leaps", `Rune{mark}`)
	if rune then fxBudget.Emit(rune, 1) end
end

-- The light a lit mark stands in, on its own `handle` at `spot`: on while it is lit.
function warHornFx.Halo(handle: BasePart, spot: CFrame, isOn: boolean)
	local mine = riders[handle]
	if not isOn and not (mine and mine.Halo) then return end
	local halo = riderOf(handle, spot, "Halo", "Halo")
	if not halo or halo.Enabled == isOn then return end
	halo.Rate = 2
	halo.Enabled = isOn
end

-- The rally's clock, standing off what `spotOf` answers for each mark (a part and where on it) until its turn to go out: `size` across.
local clocks: { [Model]: { Instance } } = {}
function warHornFx.EndClock(character: Model)
	local spots = clocks[character]
	if not spots then return end
	for _, spot in spots do
		spot:Destroy()
	end
	clocks[character] = nil
end
function warHornFx.StartClock(character: Model, spotOf: (mark: number) -> (BasePart?, CFrame?), size: number)
	warHornFx.EndClock(character)
	local folder = templates()
	if not folder then return end
	local spots = {}
	for mark = 1, HornCore.MARKS do
		local part, at = spotOf(mark)
		if not part or not at then continue end
		local spot = Instance.new("Attachment")
		spot.Name = "Clock"
		spot.CFrame = at
		local rune = copyOf(folder, "Runes", `Rune{mark}`)
		-- It pops in, holds, and in its last moments swells and is gone: one particle, its whole life its own.
		local life = CALL.SECONDS * mark / HornCore.MARKS
		local pop, last = 0.16 / life, 1 - 0.22 / life
		rune.Lifetime = NumberRange.new(life)
		rune.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.2 * size),
			NumberSequenceKeypoint.new(pop * 0.5, 1.35 * size),
			NumberSequenceKeypoint.new(pop, size),
			NumberSequenceKeypoint.new(last, size),
			NumberSequenceKeypoint.new(1, 1.7 * size),
		})
		rune.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0),
			NumberSequenceKeypoint.new(last, 0),
			NumberSequenceKeypoint.new(1, 1),
		})
		if kit.Paint then fxPaint.Apply(rune, kit.Paint) end
		rune.Parent = spot
		spot.Parent = part
		fxBudget.Emit(rune, 1)
		table.insert(spots, spot)
	end
	clocks[character] = spots
end

-- The horn is nearly full: what a blow takes at once is built ahead.
function warHornFx.Warm()
	isWarming = true
	if #walls == 0 then
		local wall = takeWall()
		if wall then table.insert(walls, wall) end
	end
end

-- The last one did, and the throat with it: `mouth` is WarHorn.Mouth.
function warHornFx.Full(mouth: CFrame, isClose: boolean)
	burst("Full", FULL, mouth * Vector3.new(0, Tune.MOUTH, 0), mouth.YVector, if isClose then Tune.CLOSE else 1)
end

-- A grain of light let out of the throat while it waits.
function warHornFx.Mote(mouth: CFrame)
	burst(
		"Mote",
		MOTE,
		mouth * Vector3.new(random:NextNumber(-0.5, 0.5), Tune.MOUTH * 0.6, random:NextNumber(-0.5, 0.5)),
		mouth.YVector
	)
end

-- A grain of air drawn in at the cup.
function warHornFx.Gather(cup: Vector3)
	local out = random:NextUnitVector()
	burst("Gather", GATHER, cup + out * Tune.GATHER, -out)
end

-- The horn blows: its note out of `mouth`, and the front round `center` (the wearer's feet). `isOwn`: this player's horn.
function warHornFx.Blow(mouth: CFrame, center: Vector3, isClose: boolean, isOwn: boolean)
	local at = mouth * CFrame.new(0, Tune.MOUTH, 0)
	burst("Bell", BELL, at.Position, at.YVector, if isClose then Tune.CLOSE else 1)
	-- Off the screen, or too far to matter: nothing of its front is stood.
	if not fxBudget.IsDrawn(center) then return end
	flash(at.Position + at.YVector * 1.5)
	local hasMarks = GraphicsQualityController.Tier() > GraphicsQualityController.LOW
	local wall = takeWall()
	if wall then
		local paint = kit.Paint
		local key = if paint then paint.Key else ""
		if key ~= wall.Paint then
			wall.Paint = key
			fxPaint.Apply(wall.Holder, paint)
		end
		for index = 1, Tune.SIDES do
			wall.Clears[index] = -1
		end
		showWall(wall, true, hasMarks)
	end
	local near = warHornFx.BodiesNear
	if #fronts == 0 then table.clear(litAt) end
	local share = if isOwn then 1 else Tune.OTHERS_SHARE
	table.insert(fronts, {
		Wall = wall,
		Mouth = at,
		Center = center + UP * 0.05,
		At = clock,
		Ring = 1,
		HasBroken = false,
		Ahead = if near then near(center, CALL.RADIUS + TricksCore.GRACE) else {},
		Lit = 0,
		Share = share,
		HasMarks = hasMarks,
		IsClose = isClose,
		Paint = kit.Paint,
	})
	layBricks(center, clock, share)
end

-- The note goes on out of `mouth`.
function warHornFx.Note(mouth: CFrame, isClose: boolean)
	burst("Note", NOTE, mouth * Vector3.new(0, Tune.MOUTH, 0), mouth.YVector, if isClose then Tune.CLOSE else 1)
end

-- A mark goes out.
function warHornFx.Out(at: Vector3, out: Vector3)
	burst("Out", OUT, at + out * 0.15, out)
end

-- ============================== The rally on the weapon ==============================
-- What rides the weapon: a carrier with the embers and the light (in first person the clock is StartClock's), on whichever Handle is drawn.
type TRally = {
	Host: () -> (BasePart?, CFrame?),
	IsClose: boolean,
	Weld: Weld,
	Carrier: BasePart,
	Ember: ParticleEmitter,
	-- This player's own, and everybody's on High.
	Light: PointLight?,
	Lit: number,
	EndsAt: number,
	VolleyAt: number,
}
local rallies: { [Model]: TRally } = {}

-- `character`'s weapon catches the call: `host` answers the Handle drawn and where its middle is in it.
function warHornFx.Rally(character: Model, host: () -> (BasePart?, CFrame?), isClose: boolean, isOwn: boolean)
	warHornFx.EndRally(character)
	local folder = templates()
	local handle, middle = host()
	if not folder or not handle or not middle then return end
	local carrier, weld = heldRide.Carrier("WarHornRally")
	local ember = copyOf(folder, "Ember", "Pixels")
	-- Off the whole length of it: the carrier is the box they are born in.
	carrier.Size = if isClose then Vector3.new(0.1, 0.16, 0.8) else Vector3.new(0.35, 0.5, 2.6)
	ember.Rate = (if isClose then Tune.EMBERS_CLOSE else Tune.EMBERS) * fxBudget.Scale()
	ember.Enabled = true
	ember.Parent = carrier
	local light: PointLight? = nil
	if isOwn or GraphicsQualityController.Tier() == GraphicsQualityController.HIGH then
		local made = Instance.new("PointLight")
		made.Color = LIGHT
		made.Range = 12
		made.Brightness = 0
		made.Shadows = false
		made.Parent = carrier
		light = made
	end
	if kit.Paint then fxPaint.Apply(carrier, kit.Paint) end
	rallies[character] = {
		Host = host,
		IsClose = isClose,
		Weld = weld,
		Carrier = carrier,
		Ember = ember,
		Light = light,
		Lit = 0,
		EndsAt = clock + CALL.SECONDS,
		VolleyAt = 0,
	}
	heldRide.Place(weld, handle, CFrame.identity, middle)
	carrier.Parent = Workspace
	burst("Catch", CATCH, (handle.CFrame * middle).Position, UP, if isClose then 0.22 else 0.8)
end

function warHornFx.EndRally(character: Model)
	local rally = rallies[character]
	if not rally then return end
	rallies[character] = nil
	rally.Ember.Enabled = false
	if rally.Light then rally.Light.Enabled = false end
	heldRide.Leave(rally.Weld)
	Debris:AddItem(rally.Carrier, 1)
end

-- A shot of `character`'s rally leaves `muzzle` (its LookVector down the shot).
function warHornFx.Volley(character: Model, muzzle: CFrame, isClose: boolean)
	local rally = rallies[character]
	if not rally or clock < rally.VolleyAt then return end
	rally.VolleyAt = clock + Tune.VOLLEY_EVERY
	burst(
		"Volley",
		VOLLEY,
		muzzle.Position + muzzle.LookVector * (if isClose then 0.5 else 0.3),
		muzzle.LookVector,
		if isClose then 0.45 else 1
	)
end

local function stepRallies()
	for character, rally in rallies do
		local handle, middle = rally.Host()
		if not character.Parent or clock >= rally.EndsAt then
			warHornFx.EndRally(character)
			continue
		end
		if handle and middle and rally.Weld.Part0 ~= handle then
			heldRide.Place(rally.Weld, handle, CFrame.identity, middle)
		end
		local since = CALL.SECONDS - (rally.EndsAt - clock)
		local light = rally.Light
		if not light then continue end
		local lit = smooth(since / 0.2) * (0.85 + 0.15 * math.sin(clock * 9)) * smooth((rally.EndsAt - clock) / 0.5)
		if math.abs(lit - rally.Lit) < 0.04 then continue end
		rally.Lit = lit
		light.Brightness = Tune.RALLY_LIGHT * lit
	end
end

-- ============================== The banner ==============================
-- The rally over its wearer: the note left hanging out of the bell as a banner of light with the horn's five marks on it, for everybody to
-- see who is rallied and for how long: it burns away toward the bell, a mark at a time. Two Beams, the cloth and what is lit on it, on two
-- attachments, bent as cloth is.
type TBanner = {
	Mouth: () -> CFrame?,
	Holder: BasePart,
	A: Attachment,
	B: Attachment,
	Beams: { Beam },
	At: number,
	Way: Vector3,
	Last: Vector3,
	Share: number,
	Long: number,
	Owed: number,
}
local banners: { [Model]: TBanner } = {}

function warHornFx.EndBanner(character: Model)
	local banner = banners[character]
	if not banner then return end
	banners[character] = nil
	banner.Holder:Destroy()
end

function warHornFx.Banner(character: Model, mouth: () -> CFrame?)
	warHornFx.EndBanner(character)
	local folder = templates()
	local at = mouth()
	if not folder or not at then return end
	local holder = stand("WarHornBanner")
	local a, b = Instance.new("Attachment"), Instance.new("Attachment")
	a.Parent, b.Parent = holder, holder
	local beams = {}
	for index, name in { "Cloth", "Banner" } do
		local strip = (folder:FindFirstChild(name) :: Beam):Clone()
		strip.Attachment0, strip.Attachment1 = a, b
		strip.Enabled = true
		strip.Parent = holder
		beams[index] = strip
	end
	if kit.Paint then fxPaint.Apply(holder, kit.Paint) end
	holder.Parent = Workspace
	banners[character] = {
		Mouth = mouth,
		Holder = holder,
		A = a,
		B = b,
		Beams = beams,
		At = clock,
		Way = at.YVector,
		Last = at.Position,
		Share = -1,
		Long = -1,
		Owed = 0,
	}
end

local function stepBanners(dt: number)
	for character, banner in banners do
		local since = clock - banner.At
		local mouth = banner.Mouth()
		if not mouth or not character.Parent or since >= CALL.SECONDS then
			warHornFx.EndBanner(character)
			continue
		end
		-- It flies up and out off the bell, dragged behind the way its wearer goes.
		local at = mouth * Vector3.new(0, Tune.MOUTH * 0.7, 0)
		local speed = (at - banner.Last) / math.max(dt, 1e-3)
		banner.Last = at
		local out = mouth.YVector * FLAT
		out = if out.Magnitude > 0.05 then out.Unit else Vector3.xAxis
		local want = (out * 0.85 + UP * 0.62 - speed * FLAT * Tune.BANNER_DRAG).Unit
		banner.Way = banner.Way:Lerp(want, 1 - math.exp(-7 * dt)).Unit
		local way = banner.Way
		-- What is left of it: whole until its first mark goes, each going in the last part of its turn.
		local left = 1 - since / CALL.SECONDS
		local marks = left * HornCore.MARKS
		local whole = math.floor(marks)
		local share = (whole + math.min((marks - whole) / Tune.BANNER_BURN, 1)) / HornCore.MARKS
		local opened = 1 - (1 - math.clamp(since / Tune.BANNER_OPENS, 0, 1)) ^ 3
		local long = Tune.BANNER * share * opened
		local side = way:Cross(UP).Unit
		local over = side:Cross(way)
		-- A wave runs down it, small at the bell and more at its end.
		local wave = clock * Tune.BANNER_HZ * TAU
		local bendA = over * math.sin(wave) * 0.28 + side * math.cos(wave * 0.7) * 0.2
		local bendB = over * math.sin(wave - 1.9) * 0.75 + side * math.cos(wave * 0.7 - 1.4) * 0.4
		local tip = at + way * long + over * math.sin(wave - 1.2) * 0.16 * long
		banner.A.CFrame = CFrame.lookAlong(at, (way + bendA).Unit) * CFrame.Angles(0, math.pi / 2, 0)
		banner.B.CFrame = CFrame.lookAlong(tip, (way + bendB).Unit) * CFrame.Angles(0, math.pi / 2, 0)
		if math.abs(long - banner.Long) > 0.03 then
			banner.Long = long
			for _, strip in banner.Beams do
				strip.CurveSize0, strip.CurveSize1 = long * 0.36, long * 0.36
			end
		end
		if math.abs(share - banner.Share) > 0.004 then
			if share < banner.Share then
				banner.Owed += (banner.Share - share) * Tune.BANNER * 9
				while banner.Owed >= 1 do
					banner.Owed -= 1
					burst("Scrap", MOTE, tip + over * random:NextNumber(-0.6, 0.6), way + UP)
				end
			end
			banner.Share = share
			for _, strip in banner.Beams do
				strip.TextureLength = math.max(share, 0.01)
			end
		end
	end
end

-- ============================== A frame ==============================

-- Runs `run` (this kit's calls for one wearer) in `color`'s family instead of the horn's amber (nil: its own).
function warHornFx.Painted(color: Color3?, run: () -> ())
	kitLayers.Painted(kit, fxPaint.Of(KEY, color), run)
end

function warHornFx.Clock(): number
	return clock
end

function warHornFx.Step(dt: number)
	clock += dt * TimeCore.TimeScale
	kitLayers.SetTimeScale(kit, TimeCore.TimeScale)
	for index = #fronts, 1, -1 do
		local front = fronts[index]
		if not stepFront(front) then continue end
		table.remove(fronts, index)
		if front.Wall then giveWall(front.Wall) end
	end
	if #bricks > 0 then stepBricks() end
	if isWarming then stepWarm() end
	stepFlash()
	stepRallies()
	stepBanners(dt * TimeCore.TimeScale)
	kitLayers.EndFrame(kit)
end

return warHornFx

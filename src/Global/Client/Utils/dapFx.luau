-- What two palms meeting throw (EmotesController/Show), in both places: the trails off the hands, two frames in ink
-- (dapRays.Ink), then its icon's own burst of painted spikes (dapRays) and a carpet of sparks in the two players' own
-- colours. A plain dap's drawn frames are for the two of them alone, so a lobby full of daps never flashes anybody's
-- screen; a lucky one's are the whole server's, its hands come in on fire with the light held back, and its blast is
-- dapBlast's.
-- It takes a dap over from the slap on: whoever leaves in the middle of it takes nothing of it away.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local dapBlast = require(script.Parent.dapBlast)
local dapKit = require(script.Parent.dapKit)
local dapRays = require(script.Parent.dapRays)
local dapView = require(script.Parent.dapView)
local fxBudget = require(script.Parent.fxBudget)
local voxels = require(script.Parent.voxels)
local EmotesCore = require(ReplicatedStorage.GlobalShared.Core.EmotesCore)
local TimeCore = require(ReplicatedStorage.GlobalShared.Core.TimeCore)
local sightCast = require(ReplicatedStorage.GlobalShared.Utils.sightCast)
local EDapLuck = require(ReplicatedStorage.Types.Enums.EDapLuck)

local dapFx = {}

local WHITE, BLACK = Color3.new(1, 1, 1), Color3.new()
local UP = Vector3.yAxis
local FLAT = Vector3.new(1, 0, 1)
local BLOCK = voxels.BLOCK
local SOFT = "rbxassetid://131076345923453"
local GOLD, RED = dapKit.GOLD, dapKit.RED
local numbers, ramp = dapKit.Numbers, dapKit.Ramp

local Tune = table.freeze({
	-- The floor under the hands is looked for this far down; with none, it is this far under them.
	SEARCH = 14,
	HIGH = 4.15,
	-- How long before the slap a lucky one's hands catch fire, and the light takes to go.
	LUCK = 0.55,
	DIM = 0.35,
	DIM_SUPER = 0.5,
	DIM_MEGA = 1.15,
	-- A plain trail is this much of its light at first, all of it at the slap.
	TRAIL_RATE = 70,
	FIRE_RATE = 120,
	-- No hand's trail this near the lens (first person).
	LENS = 3,
	-- The picture drawn at the hands covers as much of the view from anywhere: its size is for this far off.
	INK_FROM = 15,
	INK_LEAST = 0.8,
	-- A drawn frame held longer than this is drawn again, as a hand would.
	REDRAWN = 0.1,
	-- The white after the frames, and how fast it falls.
	WHITE = 0.5,
	WHITE_FALL = 13,
	WHITE_LUCKY = 0.32,
	WHITE_LUCKY_FALL = 11,
	LIGHT = 0.8,
	-- A lucky one burns enough of its own on the floor.
	LIGHT_LUCKY = 0.45,
	LIGHT_RANGE = 46,
	LIGHT_FALL = 0.42,
	CARPET = 30,
	-- On Low nothing of the carpet runs at a lens nearer than this.
	CLEAR = 24,
	SPRAY = 14,
	-- What is built a frame of what the next moments need.
	BUILT = 3,
})

-- What a slap is, handed to Meet. `Beat` is told as each moment of it comes: "Blow" (its burst), "Clap" (a mega one's
-- second, over everybody).
export type TSlap = {
	At: Vector3,
	-- The way One came, flat.
	Way: Vector3,
	Luck: number,
	One: Color3,
	Two: Color3,
	-- Whether this view is one of the two's.
	IsMine: boolean,
	Beat: (name: string, at: Vector3) -> (),
}
type TShow = TSlap & {
	Floor: Vector3,
	FloorColor: Color3,
	IsInked: boolean,
	Frame: number,
	Redrawn: number,
	-- Its own clock (the pair's, from the slap), and how long since it blew.
	Clock: number,
	Real: number,
	Since: number?,
	Beats: number,
}

local random = Random.new()
local shows: { TShow } = {}
local light: PointLight? = nil
local lightLeft, lightFrom = 0, 0

-- ============================== Its layers ==============================

local trail = dapKit.NewPool(12, function(make)
	local core = make("Core", BLOCK)
	core.SpreadAngle = Vector2.new(180, 180)
	core.Lifetime, core.Speed, core.Drag = NumberRange.new(0.16, 0.34), NumberRange.new(0.3, 2.6), 3
	core.Size = numbers({ 0, 0.8, 0.35, 0.6, 1, 0 })
	core.LightEmission, core.Brightness, core.ZOffset = 0.2, 1.15, 0.4
	local glow = make("Glow", SOFT)
	glow.Lifetime, glow.Speed = NumberRange.new(0.12), NumberRange.new(0)
	glow.Size = numbers({ 0, 1.7, 1, 0.8 })
	glow.Transparency = numbers({ 0, 0.74, 1, 1 })
	glow.LightEmission = 1
end)
-- A lucky hand's fire, streaming off it.
local function flame(tones: dapKit.TTones, size: number)
	return dapKit.NewPool(8, function(make)
		for name, isShade in { Fire = false, Shade = true } do
			dapKit.Paint(make, name, {
				Size = if isShade then size * 0.9 else size,
				Life = NumberRange.new(0.22, 0.5),
				Speed = NumberRange.new(0.5, 5),
				Spread = 180,
				Drag = 2,
				Rise = 11,
				Tones = tones,
				Shade = isShade,
			})
		end
		local sparks = make("Sparks", BLOCK)
		sparks.SpreadAngle = Vector2.new(180, 180)
		sparks.Lifetime, sparks.Speed, sparks.Drag = NumberRange.new(0.35, 0.7), NumberRange.new(4, 13), 2.5
		sparks.Acceleration = Vector3.new(0, 7, 0)
		sparks.Size = numbers({ 0, 0.42, 0.7, 0.34, 1, 0 })
		sparks.Color = ramp({ tones.Hot, tones.Pale, tones.Deep })
		sparks.LightEmission, sparks.Brightness = 1, 2
		local glow = make("Glow", SOFT)
		glow.Lifetime, glow.Speed = NumberRange.new(0.12), NumberRange.new(0)
		glow.Size = numbers({ 0, 3.6 * size, 1, 2.4 * size })
		glow.Color = ColorSequence.new(tones.Pale, tones.Hue)
		glow.Transparency = numbers({ 0, 0.62, 1, 1 })
		glow.LightEmission = 1
	end)
end
local goldFlame, redFlame = flame(GOLD, 0.85), flame(RED, 1.05)
-- A mega one draws its breath: light pulled in to where the hands will meet.
local breath = dapKit.NewPool(10, function(make)
	local motes = make("Motes", BLOCK)
	motes.SpreadAngle = Vector2.new(4, 4)
	motes.Lifetime, motes.Speed = NumberRange.new(0.26), NumberRange.new(30)
	motes.Size = numbers({ 0, 0, 0.3, 0.8, 1, 0.35 })
	motes.Color = ColorSequence.new(RED.Hue, GOLD.Hot)
	motes.LightEmission, motes.Brightness = 1, 2
	local streaks = make("Streaks", BLOCK)
	streaks.Orientation, streaks.Squash = Enum.ParticleOrientation.VelocityParallel, NumberSequence.new(-3)
	streaks.SpreadAngle = Vector2.new(4, 4)
	streaks.Lifetime, streaks.Speed = NumberRange.new(0.2), NumberRange.new(42)
	streaks.Size = numbers({ 0, 0, 0.35, 0.9, 1, 0.4 })
	streaks.Color = ColorSequence.new(GOLD.Hue, GOLD.Hot)
	streaks.LightEmission, streaks.Brightness = 1, 2
end)

-- The light its burst stands in.
local halo = dapKit.NewPool(3, function(make)
	local glow = make("Glow", SOFT)
	glow.Lifetime, glow.Speed, glow.LightEmission, glow.ZOffset = NumberRange.new(0.34), NumberRange.new(0), 1, -2
	glow.Size = numbers({ 0, 20, 0.25, 15, 1, 6 })
	glow.Transparency = numbers({ 0, 0.4, 0.4, 0.7, 1, 1 })
	glow.Color = ColorSequence.new(WHITE, GOLD.Pale)
end)
-- What is thrown out of the world goes out as the white one alone.
local FAR: { dapRays.TRing } = { { Color = "White", Count = 8, Long = 0.6, Second = 0.5, Back = 0, Hold = 0.3 } }
local carpet = dapKit.NewPool(Tune.CARPET, function(make)
	-- Out over the floor, fast, dragged to a stop, and there they hang and go out one by one.
	local sparks = make("Carpet", BLOCK)
	sparks.SpreadAngle = Vector2.new(9, 7)
	sparks.Lifetime, sparks.Speed, sparks.Drag = NumberRange.new(0.75, 1.5), NumberRange.new(34, 98), 5.2
	sparks.Acceleration = Vector3.new(0, 1.1, 0)
	sparks.Size = numbers({ 0, 1.25, 0.12, 0.85, 0.7, 0.62, 1, 0 })
	sparks.LightEmission, sparks.Brightness = 0.5, 1.7
	local wall = make("Wall", dapKit.PUFF)
	wall.SpreadAngle = Vector2.new(12, 9)
	wall.Lifetime, wall.Speed, wall.Drag = NumberRange.new(0.6, 1.05), NumberRange.new(34, 52), 4.2
	wall.Acceleration = Vector3.new(0, 2, 0)
	wall.Size = numbers({ 0, 0.9, 0.25, 2.5, 1, 4 })
	wall.Transparency = numbers({ 0, 0.35, 0.4, 0.55, 1, 1 })
	wall.LightEmission = 0
end)
local spray = dapKit.NewPool(Tune.SPRAY, function(make)
	-- Up and out, and down again.
	local sparks = make("Spray", BLOCK)
	sparks.SpreadAngle = Vector2.new(24, 24)
	sparks.Lifetime, sparks.Speed, sparks.Drag = NumberRange.new(0.5, 1.05), NumberRange.new(26, 62), 2.2
	sparks.Acceleration = Vector3.new(0, -58, 0)
	sparks.Size = numbers({ 0, 1.0, 0.6, 0.6, 1, 0 })
	sparks.LightEmission, sparks.Brightness = 0.4, 1.5
end)
local clap = dapKit.NewPool(4, function(make)
	local dust = make("Dust", dapKit.PUFF)
	dust.SpreadAngle = Vector2.new(180, 180)
	dust.Lifetime, dust.Speed, dust.Drag = NumberRange.new(0.28, 0.48), NumberRange.new(3, 8), 5
	dust.Acceleration = Vector3.new(0, 1.2, 0)
	dust.Size = numbers({ 0, 0.4, 0.3, 0.95, 1, 1.5 })
	dust.Transparency = numbers({ 0, 0.4, 0.4, 0.6, 1, 1 })
	dust.Color = ColorSequence.new(Color3.fromRGB(226, 214, 200))
	dust.LightEmission = 0
	-- A swing at nothing: a little air going on past the hand.
	local air = make("Air", dapKit.PUFF)
	air.SpreadAngle = Vector2.new(16, 16)
	air.Lifetime, air.Speed, air.Drag = NumberRange.new(0.2, 0.34), NumberRange.new(9, 18), 5
	air.Size = numbers({ 0, 0.3, 0.4, 0.8, 1, 1.1 })
	air.Transparency = numbers({ 0, 0.55, 0.5, 0.75, 1, 1 })
	air.LightEmission = 0
end)
-- The light round something gone so far it is a star.
local twinkle = dapKit.NewPool(2, function(make)
	local glow = make("Glow", SOFT)
	glow.Lifetime, glow.Speed, glow.LightEmission = NumberRange.new(0.7), NumberRange.new(0), 1
	glow.Size = numbers({ 0, 0.4, 0.14, 1.9, 0.4, 0.9, 1, 0.1 })
	glow.Transparency = numbers({ 0, 0.3, 0.3, 0.5, 1, 1 })
	glow.Color = ColorSequence.new(WHITE, GOLD.Pale)
end)

-- What comes off a body thrown out of the world: fire and pixels left hanging along its way.
local wake = dapKit.NewPool(6, function(make)
	for name, isShade in { Fire = false, Shade = true } do
		dapKit.Paint(make, name, {
			Size = 2.4,
			Life = NumberRange.new(0.35, 0.7),
			Speed = NumberRange.new(2, 12),
			Spread = 180,
			Drag = 2,
			Rise = 2,
			Tones = if isShade then RED else GOLD,
			Shade = isShade,
		})
	end
end)

-- ============================== What Show calls ==============================

-- What a dap of `luck` needs, built a few pieces a frame from its answer on.
function dapFx.Warm(luck: number)
	for _, pool in { trail, halo, carpet, spray, clap } do
		dapKit.Warm(pool)
	end
	if luck == EDapLuck.Plain then
		dapRays.Warm(dapRays.PLAIN)
		return
	end
	dapKit.Warm(goldFlame)
	if luck == EDapLuck.Mega then
		for _, pool in { redFlame, breath, wake, twinkle } do
			dapKit.Warm(pool)
		end
	end
	dapBlast.Warm(luck == EDapLuck.Mega)
end

-- A hand on its way to a slap `left` seconds off, `share` (0 to 1) of the way through its swing: what it leaves in the air
-- at `at`, this frame. `index`: 1 or 2, whose.
function dapFx.Hand(at: Vector3, color: Color3, index: number, luck: number, share: number, left: number, dt: number)
	local camera = Workspace.CurrentCamera
	if not camera or (camera.CFrame.Position - at).Magnitude < Tune.LENS then return end
	if luck == EDapLuck.Plain or left > Tune.LUCK then
		local copy = dapKit.Take(trail, at)
		copy.Layers.Core.Color = ramp({ WHITE:Lerp(color, 0.35), color, color:Lerp(BLACK, 0.25) })
		fxBudget.Emit(copy.Layers.Core, dapKit.Many(Tune.TRAIL_RATE * (0.4 + share), dt * TimeCore.TimeScale), at)
		if share > 0.35 then
			copy.Layers.Glow.Color = ColorSequence.new(color)
			fxBudget.Emit(copy.Layers.Glow, 1, at)
		end
		return
	end

	local isMega = luck == EDapLuck.Mega
	local copy = dapKit.Take(if isMega and index == 2 then redFlame else goldFlame, at)
	local many = Tune.FIRE_RATE * (if isMega then 1.4 else 1)
	fxBudget.Emit(copy.Layers.Glow, 1, at)
	dapKit.Throw(copy, {
		Fire = dapKit.Many(many, dt),
		Shade = dapKit.Many(many * 0.4, dt),
		Sparks = dapKit.Many(many * 0.4, dt),
	}, at)
end

-- The last of a lucky one's way in, `left` seconds before the slap at `at`: the light goes, and to a mega one light is
-- drawn in.
function dapFx.Hush(at: Vector3, luck: number, left: number, dt: number)
	if luck == EDapLuck.Plain or left > Tune.LUCK then return end
	local isMega = luck == EDapLuck.Mega
	local share = math.clamp((Tune.LUCK - left) / Tune.DIM, 0, 1)
	dapView.Dim(share * share * (3 - 2 * share), if isMega then Tune.DIM_MEGA else Tune.DIM_SUPER)
	if not isMega or left < 0.12 then return end
	for _ = 1, dapKit.Many(75, dt) do
		local out = random:NextUnitVector()
		out = Vector3.new(out.X, math.abs(out.Y) * 0.8, out.Z)
		local copy = dapKit.Take(breath, at + out * 8.2, -out)
		fxBudget.Emit(copy.Layers[if random:NextNumber() < 0.5 then "Motes" else "Streaks"], 1, at)
	end
end

function dapFx.Meet(slap: TSlap)
	local found = sightCast(slap.At, -UP * Tune.SEARCH, dapKit.FloorParams())
	local show = slap :: TShow
	show.Floor = if found then found.Position else slap.At - UP * Tune.HIGH
	show.FloorColor = if found then found.Instance.Color else Color3.fromRGB(188, 160, 130)
	show.IsInked = (slap.IsMine or slap.Luck ~= EDapLuck.Plain) and dapView.Take()
	show.Frame, show.Redrawn, show.Clock, show.Real, show.Beats = 0, 0, 0, 0, 0
	show.Since = nil
	table.insert(shows, show)
end

-- The grip's pull after the slap: a wink of it.
function dapFx.Wink(at: Vector3, way: Vector3, one: Color3, two: Color3)
	dapRays.Burst(at, dapRays.WINK, 1)
	local turn = random:NextNumber(0, 2 * math.pi)
	for k = 1, 6 do
		local a = turn + k / 6 * 2 * math.pi
		local out = Vector3.new(math.cos(a), random:NextNumber(-0.2, 0.9), math.sin(a))
		local color = if k % 3 == 0 then GOLD.Pale elseif out:Dot(way) < 0 then one else two
		local copy = dapKit.Take(spray, at, out)
		copy.Layers.Spray.Color = ramp({ WHITE, color, color:Lerp(BLACK, 0.3) })
		fxBudget.Emit(copy.Layers.Spray, 3, at)
	end
end

-- Two palms that never met (a wall between them): what each swing left of the air at `at`, and nothing more.
function dapFx.Air(at: Vector3, way: Vector3)
	dapKit.Throw(dapKit.Take(clap, at, way), { Air = 5 }, at)
end

-- The hands let go.
function dapFx.LetGo(at: Vector3)
	dapKit.Throw(dapKit.Take(clap, at), { Dust = 2 }, at)
end

-- A body on its way out of the world, its middle at `at` this frame, `gone` (0 to 1) of the way to a speck.
function dapFx.Wake(at: Vector3, gone: number, dt: number)
	local copy = dapKit.Take(wake, at + random:NextUnitVector() * 5 * (1 - gone))
	local many = 32 * (1 - gone) ^ 3
	dapKit.Throw(
		copy,
		{ Fire = dapKit.Many(many, dt), Shade = dapKit.Many(many * 0.5, dt) },
		Workspace.CurrentCamera.Focus.Position
	)
end

-- Something thrown out of the world is a star, `size` studs across, at `at`.
function dapFx.Star(at: Vector3, size: number)
	local copy = dapKit.Take(twinkle, at)
	dapRays.Burst(at, FAR, size)
	copy.Layers.Glow.Size = numbers({ 0, 0.4, 0.14, 1.9, 0.4, 0.9, 1, 0.1 }, size)
	-- Far over the play: fed to the budget at the camera's focus (VFX.md 67).
	dapKit.Throw(copy, { Glow = 1 }, Workspace.CurrentCamera.Focus.Position)
end

-- ============================== Each frame ==============================

-- One of the two drawn frames up: its picture, and the view turned to ink. `frame` 1 is black on white.
local function draw(show: TShow, frame: number, dt: number)
	dapView.Draw(frame == 2)
	show.Redrawn += dt
	if show.Frame == frame and show.Redrawn < Tune.REDRAWN then return end
	local isNew = show.Frame ~= frame
	show.Frame, show.Redrawn = frame, 0
	local seen = Workspace.CurrentCamera.CFrame.Position - show.At
	local size = math.max(seen.Magnitude / Tune.INK_FROM, Tune.INK_LEAST) * (if frame == 1 then 1 else 1.12)
	-- Each time a hand draws it again it is a little bigger.
	if not isNew then
		size *= 1 + 0.05 * show.Real / Tune.REDRAWN
	end
	dapRays.Ink(show.At, size, frame == 1)
end

local function shine(at: Vector3, color: Color3, brightness: number)
	local lamp = light
	if not lamp then
		local host = Instance.new("Attachment")
		host.Name, host.Parent = "DapLight", Workspace.Terrain
		lamp = Instance.new("PointLight")
		lamp.Range, lamp.Shadows, lamp.Enabled, lamp.Parent = Tune.LIGHT_RANGE, false, false, host
		light = lamp
	end
	(lamp.Parent :: Attachment).WorldPosition = at
	lamp.Color = color
	lightLeft, lightFrom = Tune.LIGHT_FALL, brightness
end

-- The burst and the light of it.
local function blow(show: TShow)
	local isLucky = show.Luck ~= EDapLuck.Plain
	if show.IsInked then
		dapRays.EndInk()
		dapView.Flash(
			if isLucky then Tune.WHITE_LUCKY else Tune.WHITE,
			if isLucky then Tune.WHITE_LUCKY_FALL else Tune.WHITE_FALL,
			if isLucky then GOLD.Pale else WHITE
		)
	end
	if isLucky then
		dapBlast.Go({
			At = show.At,
			Floor = show.Floor,
			Color = show.FloorColor,
			IsMega = show.Luck == EDapLuck.Mega,
			One = show.One,
			Two = show.Two,
			Way = show.Way,
			Beat = function(name: string, at: Vector3)
				if name == "Clap" then shine(at, GOLD.Hue, Tune.LIGHT) end
				show.Beat(name, at)
			end,
		})
	else
		local copy = dapKit.Take(halo, show.At)
		dapRays.Burst(show.At, dapRays.PLAIN, 1, show.Way)
		dapKit.Throw(copy, { Glow = 1 }, show.At)
	end
	if (Workspace.CurrentCamera.CFrame.Position - show.At).Magnitude < 160 then
		if isLucky then
			shine(show.At, GOLD.Hue, Tune.LIGHT_LUCKY)
		else
			shine(show.At, Color3.fromRGB(255, 240, 214), Tune.LIGHT)
		end
	end
	show.Beat("Blow", show.At)
end

-- Round it over the floor, each half in the colour of the one who came from there, gold and white between.
local function spread(show: TShow)
	local at = show.At
	local isLucky = show.Luck ~= EDapLuck.Plain
	local turn = math.atan2(show.Way.Z, show.Way.X)
	local dust = dapKit.Dust(show.FloorColor)
	local seen = (Workspace.CurrentCamera.CFrame.Position - at) * FLAT
	local isClear = fxBudget.Share() < 0.5 and seen.Magnitude < Tune.CLEAR and seen.Magnitude > 0.5
	-- A lucky one's front goes over the same floor: half as many of its own.
	for k = 1, Tune.CARPET, if isLucky then 2 else 1 do
		local a = turn + (k - 0.5) / Tune.CARPET * 2 * math.pi
		local out = Vector3.new(math.cos(a), 0, math.sin(a))
		if isClear and out:Dot(seen.Unit) > 0.8 then continue end
		local own = if out:Dot(show.Way) < 0 then show.One else show.Two
		local color = if isLucky then (if k % 4 == 0 then own else GOLD.Hue) elseif k % 3 == 0 then GOLD.Pale else own
		local layers = dapKit.Take(carpet, show.Floor + UP * 0.55 + out * 1.6, out + UP * 0.02).Layers
		layers.Carpet.Color = ramp({ WHITE, WHITE:Lerp(color, 0.7), color })
		layers.Wall.Color = dust
		fxBudget.Emit(layers.Carpet, if isLucky then 4 else 6, at)
		fxBudget.Emit(layers.Wall, if isLucky then 1 else 2, at)
	end
end

local function throwUp(show: TShow)
	local at = show.At
	for k = 1, Tune.SPRAY do
		local a = k / Tune.SPRAY * 2 * math.pi
		local out = Vector3.new(math.cos(a), random:NextNumber(0.5, 1.5), math.sin(a))
		local color = if k % 3 == 0 then GOLD.Hue elseif out:Dot(show.Way) < 0 then show.One else show.Two
		local copy = dapKit.Take(spray, at, out)
		copy.Layers.Spray.Color = ramp({ WHITE, color, color:Lerp(BLACK, 0.3) })
		fxBudget.Emit(copy.Layers.Spray, 4, at)
	end
end

-- Its beats a frame apart, so no one frame builds and throws them all: true once it has nothing more.
local function stepShow(show: TShow, dt: number): boolean
	show.Real += dt
	if not show.Since then
		show.Clock += dt * EmotesCore.INK_SPEED[show.Luck]
		-- Whoever is shown no drawn frame of a plain one is shown its burst with its clap.
		local isDue = show.Clock >= EmotesCore.INK or (show.Luck == EDapLuck.Plain and not show.IsInked)
		if show.IsInked and (not isDue or show.Frame < 2) then
			draw(show, if show.Clock >= EmotesCore.INK / 2 and show.Frame > 0 then 2 else 1, dt)
			return false
		end
		if not isDue then return false end
		show.Since = 0
		blow(show)
		return false
	end

	show.Beats += 1
	if show.Beats == 1 then
		spread(show)
		return false
	end
	if show.Luck == EDapLuck.Plain then throwUp(show) end
	return true
end

local function stepLight(dt: number)
	local lamp = light
	if not lamp or lightLeft <= 0 then return end
	lightLeft = math.max(lightLeft - dt, 0)
	lamp.Enabled = lightLeft > 0
	lamp.Brightness = lightFrom * (lightLeft / Tune.LIGHT_FALL) ^ 1.5
end

-- Once a frame in real seconds, whether or not anybody daps; a held match holds all of it.
function dapFx.Step(dt: number)
	local isHeld = TimeCore.IsPaused
	local scaled = if isHeld then 0 else dt * TimeCore.TimeScale
	dapKit.Step(Tune.BUILT)
	dapRays.Step(Tune.BUILT)
	if not isHeld then
		for index = #shows, 1, -1 do
			if stepShow(shows[index], dt) then table.remove(shows, index) end
		end
		stepLight(dt)
	end
	dapBlast.Step(scaled)
	dapView.Step(dt, isHeld)
end

return dapFx

-- The crystal the giant breaks off his own back and throws, from the frame it leaves his fist (his clip carries it until then): flown point first on an arc whose ends and seconds are the
-- server's, stood in the floor where it lands with the lava coming up round it, and burst once it has let that out. One part, the very
-- stone that left him (his owner's template), two ribbons behind it while it flies.
local Workspace = game:GetService("Workspace")
local coreGiantLayers = require(script.Parent.coreGiantLayers)
local creatureFx = require(script.Parent.creatureFx)

local coreGiantSpear = {}

local UP = Vector3.yAxis
local VIOLET = coreGiantLayers.VIOLET

local Tune = table.freeze({
	-- How high its way bends over a straight one, for each stud of it.
	ARC = 0.1,
	-- It stops with this share of its length in the floor, leaning as it came by at least this much off upright.
	SUNK = 0.34,
	-- It leaves his hand pointing as he held it, and has come round to its way by then.
	TURNS_IN = 0.14,
	LEAN = 0.5,
	-- Struck in, it rings: this many radians either way, this fast, gone in about this long.
	RING = 0.09,
	RING_HZ = 11,
	RING_DIES = 6,
	TRAIL = 0.2,
})

type TState = "Flying" | "Standing" | "Gone"

local part: BasePart? = nil
local trails: { Trail } = {}
local state: TState = "Gone"
local from, to = Vector3.zero, Vector3.zero
local startedAt, seconds = 0, 1
local rest = CFrame.identity
-- The way its point showed as it left his hand.
local heldWay: Vector3? = nil
local landed: ((at: Vector3, way: Vector3) -> ())? = nil
local clock = 0

local function hide()
	state = "Gone"
	for _, trail in trails do
		trail.Enabled = false
	end
	if part then part.CFrame = CFrame.new(0, -400, 0) end
end

-- Its part made from `template` (his own stone, standing on +Y) the first time.
function coreGiantSpear.Make(template: BasePart)
	if part then return end
	local made = template:Clone()
	made.Name = "CoreGiantSpear"
	made.Anchored = true
	made.CanCollide = false
	made.CanQuery = false
	made.CanTouch = false
	made.Transparency = 0
	local size = template.Size
	local function ribbon(wide: number, color: ColorSequence, light: number, life: number)
		local a, b = Instance.new("Attachment"), Instance.new("Attachment")
		a.Position, b.Position = Vector3.new(wide, -size.Y * 0.3, 0), Vector3.new(-wide, -size.Y * 0.3, 0)
		a.Parent, b.Parent = made, made
		local trail = Instance.new("Trail")
		trail.Attachment0, trail.Attachment1 = a, b
		trail.FaceCamera = true
		trail.Color = color
		trail.LightEmission = light
		trail.LightInfluence = 0
		trail.Transparency = creatureFx.Numbers({ 0, 0.15, 0.5, 0.45, 1, 1 })
		trail.WidthScale = NumberSequence.new(1, 0.2)
		trail.Lifetime = life
		trail.MinLength = 0.5
		trail.Enabled = false
		trail.Parent = made
		table.insert(trails, trail)
	end
	-- Its dark behind its light, and longer.
	ribbon(1.9, creatureFx.Ramp(VIOLET.Deep, VIOLET.Cool), 0, Tune.TRAIL * 1.7)
	ribbon(1.2, creatureFx.Ramp(VIOLET.Pale, VIOLET.Hue, VIOLET.Deep), 0.6, Tune.TRAIL)
	made.CFrame = CFrame.new(0, -400, 0)
	made.Parent = Workspace.Terrain
	part = made
end

-- Thrown from `start` at the floor at `at`, there in `flight` seconds; `onLand` is told where and which way it came. `point`: where its
-- point was as he let go of it.
function coreGiantSpear.Throw(
	start: Vector3,
	at: Vector3,
	flight: number,
	onLand: (at: Vector3, way: Vector3) -> (),
	point: Vector3?
)
	if not part then return end
	heldWay = if point and (point - start).Magnitude > 0.1 then (point - start).Unit else nil
	from, to = start, at
	startedAt, seconds, landed = clock, flight, onLand
	state = "Flying"
	for _, trail in trails do
		trail:Clear()
		trail.Enabled = true
	end
end

-- Where it stands, while it does: its middle and its way up.
function coreGiantSpear.Standing(): (Vector3?, Vector3)
	return if state == "Standing" then rest.Position else nil, rest.UpVector
end

-- Where it is on its way, while it flies.
function coreGiantSpear.Flying(): Vector3?
	return if state == "Flying" and part then part.Position else nil
end

-- Gone at once, wherever it is (its owner bursts it).
coreGiantSpear.Hide = hide

local function placeAt(u: number): Vector3
	local high = (to - from).Magnitude * Tune.ARC
	return from:Lerp(to, u) + UP * (4 * high * u * (1 - u))
end

local function pointed(at: Vector3, way: Vector3): CFrame
	local side = way:Cross(UP)
	side = if side.Magnitude > 1e-3 then side.Unit else Vector3.xAxis
	return CFrame.fromMatrix(at, side, way)
end

-- Once a frame, `dt` of the enemies' time.
function coreGiantSpear.Step(dt: number)
	clock += dt
	local made = part
	if not made or state == "Gone" then return end
	local length = made.Size.Y
	if state == "Flying" then
		local u = (clock - startedAt) / seconds
		if u < 1 then
			local at = placeAt(u)
			local way = (placeAt(math.min(u + 0.02, 1.02)) - at).Unit
			local held, round = heldWay, (clock - startedAt) / Tune.TURNS_IN
			if held and round < 1 then
				made.CFrame = pointed(at, held):Lerp(pointed(at, way), round * round * (3 - 2 * round))
			else
				made.CFrame = pointed(at, way)
			end
			return
		end
		local way = (to - placeAt(0.96)).Unit
		-- As it came, but never so flat that it lies.
		local lean = Vector3.new(way.X, 0, way.Z)
		lean = if lean.Magnitude > 1e-3 then lean.Unit else Vector3.zAxis
		local down = (lean * Tune.LEAN - UP * math.sqrt(1 - Tune.LEAN * Tune.LEAN)).Unit
		rest = pointed(to - down * length * (0.5 - Tune.SUNK), down)
		state = "Standing"
		startedAt = clock
		for _, trail in trails do
			trail.Enabled = false
		end
		if landed then landed(to, way) end
	end
	local since = clock - startedAt
	if since > 1 then return end
	local ring = Tune.RING * math.exp(-Tune.RING_DIES * since) * math.sin(since * Tune.RING_HZ * 2 * math.pi)
	-- About where it stands in the floor.
	local foot = CFrame.new(0, length * (0.5 - Tune.SUNK), 0)
	made.CFrame = rest * foot * CFrame.Angles(ring, 0, ring * 0.6) * foot:Inverse()
end

return coreGiantSpear

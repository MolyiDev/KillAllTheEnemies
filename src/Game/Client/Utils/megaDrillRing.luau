-- The mission's drill's ring (megaDrillTune.RING), where a player standing fills it and repairs it: twelve lamp posts
-- that come up out of the floor round it and its outline on the floor, both in its state's light. Running, the fuel's
-- amber, brighter with this player inside; broken down, red and blinking, its posts turned green one after another by
-- its repair and the floor filling with it; winding up to burst, gold; gone back into the floor as it leaves.
-- megaDrillShow steps it.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local gemDrillPieces = require(script.Parent.gemDrillPieces)
local megaDrillLook = require(script.Parent.megaDrillLook)
local siegeFx = require(script.Parent.siegeFx)
local floorWarning = require(script.Parent.Parent.Parent.GlobalClient.Utils.floorWarning)
local SoundsCore = require(ReplicatedStorage.GlobalShared.Core.SoundsCore)
local megaDrillTune = require(ReplicatedStorage.Shared.Utils.megaDrillTune)
local ETelegraphs = require(ReplicatedStorage.Types.Enums.ETelegraphs)

local WHITE = Color3.new(1, 1, 1)
local UP = Vector3.yAxis
local SCALE = megaDrillTune.SCALE
local RING = megaDrillTune.RING
local EVENTS = "Events"
local POSTS = 12
local Palette = megaDrillLook.Palette

local Tune = table.freeze({
	-- Its posts come up one after another EVERY apart from FROM seconds after it lands, over RISE, springing OVER past their
	-- height, and go back down LEAVE_EVERY apart. One may stand STEP over or under the drill's floor, and is TALL.
	FROM = 1.25,
	EVERY = 0.07,
	RISE = 0.32,
	OVER = 0.25,
	LEAVE_EVERY = 0.03,
	STEP = 5,
	TALL = 1.62 * SCALE,
	-- A lamp's light: GLOW its glass at full, written in STEPS; REST of it with this player out of the ring; broken down, a
	-- green one GREEN, flashing the rest over FLASH seconds as it turns, a red one BLINK_ON and BLINK_OFF.
	GLOW = 0.9,
	STEPS = 10,
	REST = 0.45,
	GREEN = 0.8,
	FLASH = 0.4,
	BLINK_ON = 0.9,
	BLINK_OFF = 0.2,
	-- Their cues climb a whole tone each two posts, or the climb is not heard (Sounds.md, "Pitch runs"): from these speeds,
	-- coming up and turning green.
	CLIMB = 1.12,
	UP_SPEED = 0.9,
	GREEN_SPEED = 0.82,
	-- The outline: how clear it is with this player in it and out of it, its fill, how fast it settles between them, and
	-- how fast it pulses.
	LIFT = 0.04,
	CLEAR_IN = 0.05,
	CLEAR_OUT = 0.45,
	CLEAR_RATE = 8,
	CLEAR_STEPS = 50,
	FILL = 0.62,
	PULSE = 0.8,
})

-- What the ring shows, kept up to date by its drill: the seconds since it landed and since it left, how far it has wound up
-- to its burst (0 to 1), whether it has powered up, its health, how many repair it, whether its alarm's blink is on and how
-- fast it blinks, and whether this player stands in it.
export type TState = {
	Since: number,
	LeftFor: number?,
	Winding: number?,
	IsPowered: boolean,
	IsDown: boolean,
	Health: number,
	Repairers: number,
	IsBlinkOn: boolean,
	BlinkRate: number,
	IsInRing: boolean,
}

type TPost = {
	Post: BasePart,
	Lamp: BasePart?,
	Glass: SurfaceAppearance?,
	-- Where its foot stands, and its pieces' places off it.
	Foot: Vector3,
	PostAt: CFrame,
	LampAt: CFrame,
	-- How far it is up and its light, as last written.
	Rise: number,
	Color: Color3,
	Glow: number,
	IsHeard: boolean,
	-- Seconds since it turned green.
	GreenFor: number,
}

export type TRing = {
	State: TState,
	At: Vector3,
	Folder: Instance,
	Posts: { TPost },
	-- How many of them its repair has turned green.
	Green: number,
	Flat: floorWarning.TFlat,
	Age: number,
	Clear: number,
}

local megaDrillRing = {}

local arenaParams: RaycastParams? = nil
local arenaOf: Instance? = nil

-- The floor under (x, z) near `y`, nil where there is none within a post's STEP (a wall, a drop).
local function floorAt(x: number, y: number, z: number): number?
	local arena = Workspace:FindFirstChild("Arena")
	if not arena then return y end
	if not arenaParams or arenaOf ~= arena then
		local made = RaycastParams.new()
		made.FilterType = Enum.RaycastFilterType.Include
		made.FilterDescendantsInstances = { arena }
		arenaParams, arenaOf = made, arena
	end
	local hit = Workspace:Raycast(Vector3.new(x, y + 40, z), Vector3.new(0, -60, 0), arenaParams)
	if not hit or math.abs(hit.Position.Y - y) > Tune.STEP then return nil end
	return hit.Position.Y
end

-- The post's two pieces off the model, and where the middle of its foot is (its Joint).
local function postPieces(): (BasePart?, BasePart?, CFrame)
	local model = gemDrillPieces.Template(megaDrillLook.MODEL)
	local post = if model then model:FindFirstChild("Pylon") else nil
	local lamp = if model then model:FindFirstChild("PylonLamp") else nil
	if not post or not post:IsA("BasePart") then return nil, nil, CFrame.identity end
	local joint = post:FindFirstChild("Joint") :: Attachment?
	local foot = if joint then post.CFrame * joint.CFrame else post.CFrame
	return post, if lamp and lamp:IsA("BasePart") then lamp else nil, foot
end

-- A copy of one of them, where it stands off its foot, and its glass.
local function copyPiece(source: BasePart, foot: CFrame): (BasePart, CFrame, SurfaceAppearance?)
	local part = source:Clone()
	for _, child in part:GetChildren() do
		if not child:IsA("SurfaceAppearance") then child:Destroy() end
	end
	part.Size = source.Size * SCALE
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	local off = foot:ToObjectSpace(source.CFrame)
	return part, off.Rotation + off.Position * SCALE, part:FindFirstChildOfClass("SurfaceAppearance")
end

local function newPosts(at: Vector3): { TPost }
	local posts: { TPost } = {}
	local source, lampSource, foot = postPieces()
	if not source then return posts end
	for index = 1, POSTS do
		local angle = (index - 1) / POSTS * 2 * math.pi
		local x, z = at.X + math.sin(angle) * RING, at.Z + math.cos(angle) * RING
		local y = floorAt(x, at.Y, z)
		if not y then continue end
		local post, postAt = copyPiece(source, foot)
		local lamp, lampAt, glass = nil, CFrame.identity, nil
		if lampSource then
			lamp, lampAt, glass = copyPiece(lampSource, foot)
		end
		local turn = CFrame.Angles(0, angle, 0)
		table.insert(posts, {
			Post = post,
			Lamp = lamp,
			Glass = glass,
			Foot = Vector3.new(x, y, z),
			PostAt = turn * postAt,
			LampAt = turn * lampAt,
			Rise = -1,
			Color = WHITE,
			Glow = -1,
			IsHeard = false,
			GreenFor = math.huge,
		})
	end
	return posts
end

-- A post `rise` of the way up out of the floor (over 1 as it springs), out of the scene at 0.
local function raise(post: TPost, rise: number, folder: Instance)
	if rise == post.Rise then return end
	post.Rise = rise
	local parent = if rise > 0 then folder else nil
	local at = CFrame.new(post.Foot - UP * Tune.TALL * (1 - rise))
	post.Post.CFrame = at * post.PostAt
	if post.Post.Parent ~= parent then post.Post.Parent = parent end
	local lamp = post.Lamp
	if not lamp then return end
	lamp.CFrame = at * post.LampAt
	if lamp.Parent ~= parent then lamp.Parent = parent end
end

local function light(post: TPost, color: Color3, glow: number)
	local stepped = math.round(glow * Tune.STEPS) / Tune.STEPS
	if color == post.Color and stepped == post.Glow then return end
	post.Color = color
	post.Glow = stepped
	local glass = post.Glass
	if not glass then return end
	glass.Color = Palette.Off:Lerp(color, math.min(stepped * 1.4, 1))
	glass.EmissiveStrength = Tune.GLOW * stepped
end

-- How far up post `index` is.
local function riseOf(state: TState, index: number): number
	local leftFor = state.LeftFor
	if leftFor then return 1 - math.clamp((leftFor - (index - 1) * Tune.LEAVE_EVERY) / Tune.RISE, 0, 1) ^ 2 end
	local up = math.clamp((state.Since - Tune.FROM - (index - 1) * Tune.EVERY) / Tune.RISE, 0, 1)
	return math.sin(up * math.pi / 2) + Tune.OVER * math.sin(up * math.pi) * up
end

-- Post `index`'s colour and how bright it is.
local function lightOf(ring: TRing, post: TPost, index: number): (Color3, number)
	local state = ring.State
	if state.Winding then return Palette.FuelPale, 1 end
	if state.IsDown then
		if index > ring.Green then return Palette.Down, if state.IsBlinkOn then Tune.BLINK_ON else Tune.BLINK_OFF end
		local flash = math.max(1 - post.GreenFor / Tune.FLASH, 0)
		return Palette.Repair, Tune.GREEN + (1 - Tune.GREEN) * flash
	end
	if not state.IsPowered then return Palette.Fuel, 0 end
	return Palette.Fuel, if state.IsInRing then 1 else Tune.REST
end

-- Cue `name` at `post`, `step` whole tones over `speed`.
local function climb(name: string, post: TPost, speed: number, step: number)
	SoundsCore.PlayWorldClimb(EVENTS, name, post.Foot, speed * Tune.CLIMB ^ step)
end

local function stepPosts(ring: TRing, dt: number)
	for index, post in ring.Posts do
		local rise = riseOf(ring.State, index)
		if rise > 0 and not post.IsHeard then
			post.IsHeard = true
			if index % 2 == 1 then climb("MegaPost", post, Tune.UP_SPEED, index // 2) end
			siegeFx.Glints(post.Foot + UP * 2, 2, Palette.Fuel)
		end
		raise(post, rise, ring.Folder)
		post.GreenFor += dt
		light(post, lightOf(ring, post, index))
	end
end

-- The outline, its fill the repair, or its wind-up to the burst.
local function stepFlat(ring: TRing, dt: number)
	local state = ring.State
	if state.Since < Tune.FROM then return end
	ring.Age += dt
	local isLeaving = state.LeftFor ~= nil
	local goal = if isLeaving then 1 elseif state.IsInRing or state.IsDown then Tune.CLEAR_IN else Tune.CLEAR_OUT
	ring.Clear += (goal - ring.Clear) * (1 - math.exp(-Tune.CLEAR_RATE * dt))

	local color, filled, fill = Palette.Fuel, 0, Palette.Repair
	if state.Winding then
		filled, fill = state.Winding ^ 2, Palette.Fuel
	elseif state.IsDown then
		color = if state.Repairers > 0 then Palette.Repair else Palette.Down
		filled = state.Health
	end
	floorWarning.DrawFlat(
		ring.Flat,
		CFrame.new(ring.At + UP * Tune.LIFT),
		RING,
		0,
		floorWarning.PopScale(ring.Age),
		floorWarning.Pulse(ring.Flat, color, dt, if state.IsDown then state.BlinkRate else Tune.PULSE, 0),
		math.max(math.round(ring.Clear * Tune.CLEAR_STEPS) / Tune.CLEAR_STEPS, floorWarning.PopClear(ring.Age)),
		filled,
		floorWarning.FillTint(fill, 0),
		Tune.FILL
	)
end

-- The ring of a drill at `at`, under the floor and unlit, drawn in `folder`.
function megaDrillRing.New(at: Vector3, folder: Instance, blinkRate: number): TRing
	return {
		State = {
			Since = 0,
			LeftFor = nil,
			Winding = nil,
			IsPowered = false,
			IsDown = false,
			Health = 1,
			Repairers = 0,
			IsBlinkOn = false,
			BlinkRate = blinkRate,
			IsInRing = false,
		},
		At = at,
		Folder = folder,
		Posts = newPosts(at),
		Green = 0,
		Flat = floorWarning.NewFlat("MegaDrillRing", ETelegraphs.Circle, RING, folder),
		Age = 0,
		Clear = 1,
	}
end

-- Whether `position` stands in the ring of a drill at `at`.
function megaDrillRing.Holds(at: Vector3, position: Vector3): boolean
	local x, z = position.X - at.X, position.Z - at.Z
	return x * x + z * z <= RING * RING
end

-- How many posts a repair at `health` has turned green: its share of those there are (a wall or a drop leaves a ring fewer
-- than POSTS), so the last turns as it is whole.
local function greenAt(ring: TRing, health: number): number
	return math.floor(health * #ring.Posts + 1e-3)
end

-- Up already, for a player who comes in on it: nothing of its coming up is heard, nor of the posts its repair had turned.
function megaDrillRing.Stand(ring: TRing, health: number)
	for _, post in ring.Posts do
		post.IsHeard = true
	end
	ring.Green = greenAt(ring, health)
end

-- It broke down: every post red again.
function megaDrillRing.Redden(ring: TRing)
	ring.Green = 0
end

-- Its repair is at `health`: its posts turned green one after another.
function megaDrillRing.Repair(ring: TRing, health: number)
	local green = greenAt(ring, health)
	while ring.Green < green do
		ring.Green += 1
		local post = ring.Posts[ring.Green]
		post.GreenFor = 0
		siegeFx.Glints(post.Foot + UP * 5, 4, Palette.Repair)
		if ring.Green % 2 == 0 then climb("MegaLamp", post, Tune.GREEN_SPEED, ring.Green // 2 - 1) end
	end
end

-- Whole again: a glint off every post.
function megaDrillRing.Cheer(ring: TRing)
	for _, post in ring.Posts do
		siegeFx.Glints(post.Foot + UP * 5, 2, Palette.Repair)
	end
end

-- Once a frame, its State written before.
function megaDrillRing.Step(ring: TRing, dt: number)
	stepPosts(ring, dt)
	stepFlat(ring, dt)
end

function megaDrillRing.Free(ring: TRing)
	for _, post in ring.Posts do
		post.Post:Destroy()
		if post.Lamp then post.Lamp:Destroy() end
	end
	floorWarning.FreeFlat(ring.Flat)
end

return megaDrillRing

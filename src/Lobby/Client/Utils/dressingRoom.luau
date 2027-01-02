-- The dressing room: where the camera goes while the classes screen is up (its CLASSES, EQUIPMENT and COSMETICS
-- pages), a show room (showRoom: ReplicatedStorage.Models.DressingRoom, made by tools/lobby/dressing_room.py). The
-- player's body stays where it stood; the page on show stands a copy of it on the room's disc (avatarTurntable), so its
-- aura, its glide or broom and what it wears are seen in the world, lit as the plaza is.
--
-- The avatar drops onto the disc as the camera comes in (a flash, a square ring, the camera dipping), and another class
-- or look steps on in a puff. The room is lit in the shown thing's rarity (SetAccent).
local Players = game:GetService("Players")
local StarterPlayer = game:GetService("StarterPlayer")
local Workspace = game:GetService("Workspace")
local Motion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Motion)
local UiClock = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.UiClock)
local hiddenBodies = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.hiddenBodies)
local wornLooks = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.wornLooks)
local showRoom = require(script.Parent.showRoom)

local Tune = table.freeze({
	-- The lens, and how far it looks down on the avatar (degrees). The body it frames is an avatar's own height
	-- (studs: R6's legs, torso and head), so a class grown bigger stands that much taller, as on the old stage.
	FOV = 40,
	PITCH = 8,
	BODY_STUDS = 5,
	-- The camera comes in from up, back and to the side of where it rests, its lens this much wider, over DOLLY.
	DOLLY = 1.1,
	DOLLY_FROM = Vector3.new(5, 6, 16),
	FOV_FROM = 54,
	-- Where it looks as it starts: this far over the disc, the avatar's chest.
	DOLLY_LOOK = 2.5,
	-- The page's middle, where the avatar stands across it unless a page moves it (SetCenter), and how long a move
	-- eases over (seconds).
	CENTER_X = 960,
	CENTER_EASE = 0.45,
	-- Which way FaceYaw turns the body (the spot faces the camera turned half round).
	FACE_SIGN = -1,
	-- The avatar drops onto the disc from this far up once the camera is in, falling as a dropped thing does; another
	-- class or look steps on from a hop's height.
	DROP_AT = 0.42,
	DROP_STUDS = 9,
	DROP = 0.42,
	STEP_STUDS = 1.2,
	STEP = 0.2,
	-- The camera dips as the avatar lands (studs).
	KICK = 0.32,
	KICK_STEP = 0.12,
	-- A landing or a change flashes the accent's pieces toward white.
	FLASH_LAND = 0.8,
	FLASH_STEP = 0.55,
	FLASH_CHEER = 0.35,
})

-- Each burst's particles, by template and emitter (Assets/effects/dressingroom).
local BURSTS = table.freeze({
	Land = { Core = 1, Ring = 1, Flash = 1, Pixels = 26, Motes = 14 },
	Swap = { Column = 16, Pixels = 18, Ring = 1 },
	Cheer = { Ring = 1, Motes = 10 },
})

-- How the room looks at what stands on the disc: `Far` times as far off as at an avatar on foot, its feet at the same
-- height of the page; the body and the disc turned `Turn` degrees round from facing the lens (its head to the
-- page's right, below 0 to its left); the camera `Aside` studs to the page's right, to stand in the middle something
-- longer than it is wide; its feet `Up` px of the page higher, for paws that stand nearer the lens than the feet; and
-- what takes the hand over it at the least (`Grab`, px of the page, up from the feet).
export type TView = { Far: number, Turn: number, Aside: number, Up: number, Grab: Vector2 }

-- An avatar on foot's: facing the lens, as far off as frames it.
local PLAIN_VIEW: TView = table.freeze({ Far = 1, Turn = 0, Aside = 0, Up = 0, Grab = Vector2.zero })

-- A copy on the disc (Stand): its idle, and what it is drawn as (another key steps on in a puff).
type TStanding = { Copy: Model, Idle: AnimationTrack?, Key: string }
type TFall = { At: number, Height: number, Seconds: number, IsBig: boolean, HasLanded: boolean }

local dressingRoom = {}

-- Whether the screens stand their avatar in the room. A story of a screen has no world to stand it in and sets this
-- false, so its avatar is drawn in a viewport.
dressingRoom.IsUsed = true

-- An avatar's height at its own size, which the page's stage frames (a stage's px in the room's studs).
dressingRoom.BODY_STUDS = Tune.BODY_STUDS

local room: showRoom.TRoom? = nil
-- The accent last asked for, which the room is built lit in.
local accent: Color3? = nil
-- Where a body's feet stand on the disc, facing the lens: the disc only ever turns about its middle.
local spot = CFrame.identity
local disc: BasePart? = nil
local discRest = CFrame.identity
local pageScale: () -> number = function()
	return 1
end
local feetY, bodyPx = 830, 380
-- Where across the page the avatar stands (px of the 1920 page): eased from one place to the next.
local centerFrom, centerTo, centerAt = Tune.CENTER_X, Tune.CENTER_X, -math.huge

-- The view of what stands on the disc (SetView), eased as the centre is.
local viewFrom, viewTo, viewAt = PLAIN_VIEW, PLAIN_VIEW, -math.huge

local yawDeg = 0
local fall: TFall = { At = math.huge, Height = 0, Seconds = 1, IsBig = true, HasLanded = true }
local standing: TStanding? = nil
-- The copies waiting hidden (Wait), each with its watch for what is put on it since (a piece, an aura) and for its
-- end.
local waiting: { [Model]: { RBXScriptConnection } } = {}

-- Whether the screens stand their avatar in the room: this place has it and the screen is not a story's (IsUsed).
function dressingRoom.IsAvailable(): boolean
	return dressingRoom.IsUsed and showRoom.IsAvailable("DressingRoom")
end

-- The folder a page's copy stands in while it is on show, nil while the room is not up.
function dressingRoom.Folder(): Folder?
	return if room and room.Model.Parent then room.Stand else nil
end

-- Where a body's feet stand on the disc, facing the lens (its -Z toward the camera).
function dressingRoom.Spot(): CFrame
	return spot
end

-- How far over the disc the body on it is now: dropping in, or stepping on.
function dressingRoom.Lift(): number
	local t = (UiClock.Now() - fall.At) / fall.Seconds
	if t <= 0 then return fall.Height end
	if t >= 1 then return 0 end
	return fall.Height * (1 - t * t)
end

-- The disc turned with the body on it (degrees, as the turntable turns it).
function dressingRoom.Turn(degrees: number)
	if degrees == yawDeg or not disc then return end
	yawDeg = degrees
	disc.CFrame = CFrame.new(discRest.Position) * CFrame.Angles(0, math.rad(degrees), 0) * discRest.Rotation
end

local function isTaken(): boolean
	return room ~= nil and showRoom.IsTaken(room)
end

local function centerNow(): number
	local into = Motion.Out(Motion.Progress(UiClock.Now(), centerAt, Tune.CENTER_EASE))
	return centerFrom + (centerTo - centerFrom) * into
end

-- The avatar stands `xPx` across the 1920 page (its middle, 960, by default), the camera easing over to it: a page
-- whose panel takes more of one side moves it into the room left.
function dressingRoom.SetCenter(xPx: number)
	if xPx == centerTo then return end
	centerFrom = centerNow()
	centerTo = xPx
	centerAt = UiClock.Now()
end

-- Where across the 1920 page the avatar stands now (px), as the camera eases over (SetCenter): what takes the hand over
-- the body follows it.
function dressingRoom.Center(): number
	return centerNow()
end

local function viewNow(): TView
	local into = Motion.Out(Motion.Progress(UiClock.Now(), viewAt, Tune.CENTER_EASE))
	if into >= 1 then return viewTo end
	return {
		Far = viewFrom.Far + (viewTo.Far - viewFrom.Far) * into,
		Turn = viewFrom.Turn + (viewTo.Turn - viewFrom.Turn) * into,
		Aside = viewFrom.Aside + (viewTo.Aside - viewFrom.Aside) * into,
		Up = viewFrom.Up + (viewTo.Up - viewFrom.Up) * into,
		Grab = viewTo.Grab,
	}
end

-- What stands on the disc is looked at in `view` (nil: an avatar on foot's), the camera and the body easing over to it.
-- The first of a visit is there from the start: nobody sees the room yet.
function dressingRoom.SetView(view: TView?)
	local wanted = view or PLAIN_VIEW
	if wanted == viewTo then return end
	viewFrom = viewNow()
	viewTo = wanted
	viewAt = if isTaken() then UiClock.Now() else -math.huge
end

-- How far the body at rest is turned from the spot (degrees about up, added to the turntable's): to face the lens while
-- it stands off the page's middle (the camera slid aside sees it from its side, so it turns toward the camera as it
-- slides over, as far as the camera is off it), and on from there to its view's diagonal.
function dressingRoom.FaceYaw(): number
	local camera = Workspace.CurrentCamera
	local focal = camera.ViewportSize.Y / 2 / math.tan(math.rad(Tune.FOV / 2))
	return math.deg(math.atan((centerNow() - Tune.CENTER_X) * pageScale() / focal)) * Tune.FACE_SIGN + viewNow().Turn
end

-- The accent the room is lit in: the shown thing's rarity. A change eases in with a flash.
function dressingRoom.SetAccent(color: Color3)
	accent = color
	if room then showRoom.SetAccent(room, color) end
end

local function burst(name: string)
	if room then showRoom.Burst(room, name, BURSTS[name]) end
end

-- Another class or look stepped onto the disc: it hops on in a puff. Nothing while the avatar is still dropping in.
function dressingRoom.Swap()
	if not isTaken() or (fall.IsBig and not fall.HasLanded) then return end
	fall = { At = UiClock.Now(), Height = Tune.STEP_STUDS, Seconds = Tune.STEP, IsBig = false, HasLanded = false }
	burst("Swap")
	showRoom.Flash(Tune.FLASH_STEP)
end

-- `copy` stops waiting (Wait): its watches end.
local function unwait(copy: Model)
	local watches = waiting[copy]
	waiting[copy] = nil
	if not watches then return end
	for _, watch in watches do
		watch:Disconnect()
	end
end

-- `copy` takes the disc: a tab came up with a copy other than the one there (the same one, every tab standing the
-- class worn, changes nothing), or its copy was made again. Drawn as another class (`key`), it steps on in a puff
-- (Swap); drawn the same, it goes on with the idle where the last one was. The one it replaces waits hidden. The first
-- of a visit drops in with the room.
function dressingRoom.Stand(copy: Model, idle: AnimationTrack?, key: string)
	local old = standing
	if old and old.Copy == copy then return end
	standing = { Copy = copy, Idle = idle, Key = key }
	unwait(copy)
	hiddenBodies.Show(copy)

	if not old or not old.Copy.Parent then return end
	if old.Idle and idle and old.Key == key then idle.TimePosition = old.Idle.TimePosition end
	dressingRoom.Wait(old.Copy)
	if old.Key ~= key then dressingRoom.Swap() end
end

-- Whether `copy` is the one on the disc.
function dressingRoom.IsStanding(copy: Model): boolean
	return standing ~= nil and standing.Copy == copy
end

-- `copy` waits on the disc, hidden, for its page to come up (Stand); what is put on it meanwhile is hidden too.
function dressingRoom.Wait(copy: Model)
	if standing and standing.Copy == copy then return end
	hiddenBodies.Hide(copy)
	if waiting[copy] then return end
	local isDue = false
	local function added()
		if isDue then return end
		isDue = true
		-- Once what is being put on is all on.
		task.defer(function()
			isDue = false
			if waiting[copy] then hiddenBodies.Hide(copy) end
		end)
	end
	local watches = {
		copy.DescendantAdded:Connect(added),
		-- Shown on its way out, so hiddenBodies forgets it.
		copy.Destroying:Connect(function()
			unwait(copy)
			hiddenBodies.Show(copy)
		end),
	}
	-- Its worn pieces hang beside it (classAvatar.WornFolder).
	local worn = wornLooks.Of(copy)
	if worn then table.insert(watches, worn.DescendantAdded:Connect(added)) end
	waiting[copy] = watches
end

-- The avatar cheered (a click, a look landing on it).
function dressingRoom.Cheer()
	if not isTaken() then return end
	burst("Cheer")
	showRoom.Flash(Tune.FLASH_CHEER)
end

local function land(isBig: boolean)
	showRoom.Kick(if isBig then Tune.KICK else Tune.KICK_STEP)
	if not isBig then return end
	burst("Land")
	showRoom.Flash(Tune.FLASH_LAND)
end

local function build(): showRoom.TRoom?
	if room then return room end
	local made = showRoom.Room("DressingRoom", nil, accent)
	if not made then return nil end
	local origin = made.Origin
	local pedestal = made.Model:FindFirstChild("Pedestal")
	local found = if pedestal then pedestal:FindFirstChild("Disc") else nil
	disc = if found and found:IsA("BasePart") then found else nil
	discRest = if disc then disc.CFrame else CFrame.identity
	-- The disc is upright on its X: its top is half its X over its middle.
	local top = if disc then disc.Position.Y + disc.Size.X / 2 else origin.Position.Y
	spot = CFrame.new(origin.Position.X, top, origin.Position.Z) * origin.Rotation * CFrame.Angles(0, math.pi, 0)
	room = made
	return made
end

-- Where the camera rests: the body framed as the page's stage stands it (`feetY` and `bodyPx` px of the 1080 page,
-- fitted to the window by `pageScale`, its middle at the center across it), looking down on it by PITCH, and as much
-- further off and higher up the page as its view says.
local function rest(): CFrame
	local camera = Workspace.CurrentCamera
	local origin = if room then room.Origin else CFrame.identity
	local scale = pageScale()
	local focal = camera.ViewportSize.Y / 2 / math.tan(math.rad(Tune.FOV / 2))
	local pitch = math.rad(Tune.PITCH)
	local below = math.atan((feetY - 540) * scale / focal) + pitch
	local above = math.atan((feetY - bodyPx - 540) * scale / focal) + pitch
	local view = viewNow()
	local distance = Tune.BODY_STUDS / (math.tan(below) - math.tan(above)) * view.Far
	local height = distance * math.tan(math.atan((feetY - view.Up - 540) * scale / focal) + pitch)
	-- Across: the camera slides the other way, so the body sits that many px off the middle at its distance.
	local across = -(centerNow() - Tune.CENTER_X) * scale / focal * distance + view.Aside
	local eye =
		origin:PointToWorldSpace(origin:PointToObjectSpace(spot.Position) + Vector3.new(across, height, distance))

	return CFrame.new(eye) * origin.Rotation * CFrame.Angles(-pitch, 0, 0)
end

local function look(): Vector3
	return spot.Position + Vector3.new(0, Tune.DOLLY_LOOK, 0)
end

local function onTaken()
	yawDeg = 0
	if disc then disc.CFrame = discRest end
	fall = {
		At = showRoom.TakenAt() + Tune.DROP_AT,
		Height = Tune.DROP_STUDS,
		Seconds = Tune.DROP,
		IsBig = true,
		HasLanded = false,
	}
end

local function onStep(now: number)
	if fall.HasLanded or now < fall.At + fall.Seconds then return end
	fall.HasLanded = true
	land(fall.IsBig)
end

local function onGiven()
	standing = nil
end

-- Takes the camera into the room behind a cut, framing the body where the page's stage stands it: its feet `feetAt`
-- px down the 1080 page and `heightPx` tall, the page fitted to the window by `scale`. False when this place has no
-- room.
function dressingRoom.Enter(scale: () -> number, feetAt: number, heightPx: number): boolean
	local made = build()
	if not made then return false end
	pageScale, feetY, bodyPx = scale, feetAt, heightPx
	showRoom.Enter({
		Room = made,
		Rest = rest,
		Look = look,
		Fov = Tune.FOV,
		FovFrom = Tune.FOV_FROM,
		Dolly = Tune.DOLLY,
		DollyFrom = Tune.DOLLY_FROM,
		OnTaken = onTaken,
		OnStep = onStep,
		OnGiven = onGiven,
	})
	return true
end

-- Gives the camera back behind a cut and takes the room out of the world.
function dressingRoom.Leave()
	if room then showRoom.Leave(room) end
end

return dressingRoom

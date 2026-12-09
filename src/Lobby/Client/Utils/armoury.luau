-- The armoury: where the camera goes while the weapons screen is up, a show room (showRoom:
-- ReplicatedStorage.Models.Armoury, made by tools/lobby/dressing_room.py's armoury layout). The gun on show is a copy of
-- its own model at the size it is held in a match (its data's Length, as buildGunTool scales it), floating over the room's plinth in a column of its rarity's light, so its glow, its
-- look and how big it is are seen in the world, lit as the plaza is. The camera stands back until the whole gun fits
-- where the screen's stage stood it (in or out as another comes on), and the gun turns as the stage turns it (the
-- hand's turn, the turn in, the spin and pop of a purchase: the stage's pose, given each frame).
--
-- The gun drops into the column as the camera comes in and is caught there (a flash, a square ring, the camera
-- dipping); another gun or look steps in in a puff; a purchase, a level or putting it on the back throws the room's
-- burst in the moment's colour, flares the gun's own glow and dips the camera. A gun whose model carries several looks
-- of its body (`Body` and its `Body<Name>` twins: the Potion Flask's rainbow and five potions) shows each in turn, lit,
-- hopping into the next in a burst of that look's glow. Only this client has any of it.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local Workspace = game:GetService("Workspace")
local GunPicture = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.GunPicture)
local Motion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Motion)
local UiClock = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.UiClock)
local showRoom = require(script.Parent.showRoom)
local DataCore = require(ReplicatedStorage.GlobalShared.Core.DataCore)
local GunsCore = require(ReplicatedStorage.GlobalShared.Core.GunsCore)
local TData = require(ReplicatedStorage.Types.TData)

local Progress = Motion.Progress

local Tune = table.freeze({
	-- The lens, and how far it looks down on the gun (degrees).
	FOV = 40,
	PITCH = 8,
	-- The camera stands back until the gun's box (studs: its longer side and GunPicture's margin, at least MIN_STUDS, so
	-- a small gun stands small in the room) fills the screen's box (px), easing in or out over FRAME as another comes on.
	MIN_STUDS = 3.4,
	MARGIN = 1.2,
	FRAME = 0.5,
	-- The gun floats with its lowest point at rest (rolled by the card's tilt) at least this far over the plinth's top:
	-- a big one is lifted.
	CLEAR = 0.7,
	REST_ROLL = 18,
	-- The camera comes in from up, back and to the side of where it rests, its lens this much wider, over DOLLY.
	DOLLY = 1.1,
	DOLLY_FROM = Vector3.new(-4, 4, 12),
	FOV_FROM = 54,
	-- The gun drops into the column from this far up once the camera is in, falling as a dropped thing does, and is
	-- caught: it sinks this far under its place and comes back on a spring. Another gun or look steps in from a hop.
	DROP_AT = 0.42,
	DROP_STUDS = 7,
	DROP = 0.4,
	CATCH = 0.4,
	CATCH_DECAY = 6,
	CATCH_RATE = 15,
	STEP_STUDS = 1,
	STEP = 0.18,
	-- It bobs in the column: studs up and down, seconds a bob.
	BOB = 0.12,
	BOB_PERIOD = 3.4,
	-- The camera dips (studs) as it is caught, steps in, or is paid for.
	KICK = 0.24,
	KICK_STEP = 0.08,
	KICK_PAID = 0.2,
	-- The accent's pieces flash toward white.
	FLASH_LAND = 0.8,
	FLASH_STEP = 0.5,
	FLASH_POKE = 0.3,
	FLASH_PAID = 0.85,
	-- A purchase flares the gun's own glow (its SurfaceAppearances' EmissiveStrength) by this much, dying over this.
	SURGE = 5,
	SURGE_SECONDS = 1.1,
	-- A gun of several looks shows the one it is built showing for REST_LOOK seconds from the catch, then each other
	-- for LOOK_SECONDS, lit LOOK_GLOW bright, hopping into the next.
	REST_LOOK = 2.4,
	LOOK_SECONDS = 1.4,
	LOOK_GLOW = 1.2,
})

-- Each burst's particles, by template and emitter (Assets/effects/dressingroom).
local BURSTS = table.freeze({
	Land = { Core = 1, Ring = 1, Flash = 1, Pixels = 26, Motes = 14 },
	Swap = { Column = 12, Pixels = 16, Ring = 1 },
	Cheer = { Ring = 1, Motes = 10 },
	Paid = { Core = 1, Bars = 10, Ring = 1, RingLate = 1, Sparks = 22, Pixels = 26, Motes = 18 },
})
-- What rides the gun's middle rather than the plinth's top.
local CARRIERS = table.freeze({ Swap = "Heart", Cheer = "Heart", Paid = "Heart" })

-- How the stage stands the gun now: degrees it is turned (a positive turn takes its near side right), tipped (its top
-- toward the camera), rolled (its barrel climbing), and its size (1 its own).
export type TPose = { Yaw: number, Tip: number, Roll: number, Grow: number }

-- How the screen frames the gun: the page's scale (its 1920 x 1080 fitted to the window), the middle of the gun's box
-- on the page and its side (px), and the stage's pose.
export type TFraming = {
	Scale: () -> number,
	At: Vector2,
	Box: number,
	Pose: () -> TPose,
}

-- A gun's copy on show: its middle and pivot in the frame of its picture's axes (X out of the barrel, Y up), the studs
-- the camera frames for it and how far it is lifted, the model's own scale (a model can carry one: ScaleTo sets the
-- scale outright, so a swell is laid on it), the swell it is drawn at now, and its glows.
type TCopy = {
	Model: Model,
	Middle: Vector3,
	PivotIn: CFrame,
	Studs: number,
	Rise: number,
	Own: number,
	Swell: number,
	Glows: { [SurfaceAppearance]: number },
	-- Its looks shown in turn (none for a gun of one look): the one it is built showing first, which is shown, and
	-- when the turns began (UiClock: when it was caught, never before).
	Looks: { BasePart },
	Look: number,
	LooksAt: number,
}
-- What the camera frames: the box's studs and the gun's lift over the Heart.
type TFrame = { Studs: number, Rise: number }
type TFall = { At: number, Height: number, Seconds: number, IsBig: boolean, HasLanded: boolean }

local armoury = {}

-- Whether the weapons screen stands its gun in the room. A story of the screen has no world and sets this false.
armoury.IsUsed = true

local room: showRoom.TRoom? = nil
-- The accent last asked for, which the room is built lit in.
local accent: Color3? = nil
local heart = Vector3.zero
-- The plinth's top, which the gun stays clear of, and the camera's turn at rest (the room's, looking down by PITCH),
-- which the gun's pose is laid in.
local plinthTop = 0
local view = CFrame.identity
local framing: TFraming? = nil
-- The gun and look on show, and the key (GunPicture's: Id * LOOKS + look) of the last one a copy was made for, made or
-- not (a gun with no model is not tried again every frame).
local shownGun, shownLook = 0, 0
local madeKey = -1
local copy: TCopy? = nil
local fall: TFall = { At = math.huge, Height = 0, Seconds = 1, IsBig = true, HasLanded = true }
local caughtAt = -math.huge
local surgeAt = -math.huge
-- The framing eased from one gun's to the next.
local frameFrom: TFrame = { Studs = Tune.MIN_STUDS, Rise = 0 }
local frameTo: TFrame = frameFrom
local frameAt = -math.huge

-- By gun Id and look, as Id * LOOKS + look (GunPicture's key).
local LOOKS = 256
-- A box's eight corners, as signs.
local CORNERS = table.freeze({
	Vector3.new(-1, -1, -1),
	Vector3.new(-1, -1, 1),
	Vector3.new(-1, 1, -1),
	Vector3.new(-1, 1, 1),
	Vector3.new(1, -1, -1),
	Vector3.new(1, -1, 1),
	Vector3.new(1, 1, -1),
	Vector3.new(1, 1, 1),
})

-- Whether the screen stands its gun in the room: this place has it and the screen is not a story's (IsUsed).
function armoury.IsAvailable(): boolean
	return armoury.IsUsed and showRoom.IsAvailable("Armoury")
end

local function isTaken(): boolean
	return room ~= nil and showRoom.IsTaken(room)
end

-- The gun on show: gun `gunId` in its look number `look` (its own, 0). Another than the one on the plinth steps in in
-- a puff.
function armoury.Show(gunId: number, look: number)
	shownGun, shownLook = gunId, look
end

-- The room is lit in `color`: the gun's rarity.
function armoury.SetAccent(color: Color3)
	accent = color
	if room then showRoom.SetAccent(room, color) end
end

-- A click on the gun: a small ring and motes off it.
function armoury.Poke()
	if not room or not isTaken() then return end
	showRoom.Burst(room, "Cheer", BURSTS.Cheer)
	showRoom.Flash(Tune.FLASH_POKE)
end

-- The gun bought, raised or put on the back: the room's burst in `color` round it, its own glow flared, a flash and a
-- dip.
function armoury.Cheer(color: Color3)
	if not room or not isTaken() then return end
	showRoom.Burst(room, "Paid", BURSTS.Paid, color)
	showRoom.Flash(Tune.FLASH_PAID)
	showRoom.Kick(Tune.KICK_PAID)
	surgeAt = UiClock.Now()
end

-- Scales `model` to the size `gun` is held at in a match: its length along its barrel (GunsCore.FindAxes) is the data's
-- Length, as buildGunTool makes the Tool (a book is built at its model's own size).
local function heldSize(model: Model, gun: TData.TGun)
	if not gun.Length or gun.Hold == "Book" then return end
	local frame = GunsCore.FindAxes(model, gun)
	local low, high = math.huge, -math.huge
	for _, part in model:GetDescendants() do
		if not part:IsA("BasePart") then continue end
		local half = part.Size / 2
		for _, corner in CORNERS do
			local along = frame:PointToObjectSpace(part.CFrame * (half * corner)).X
			low = math.min(low, along)
			high = math.max(high, along)
		end
	end
	if high > low then model:ScaleTo(model:GetScale() * gun.Length / (high - low)) end
end

-- The body's looks of `model` (its MeshParts named `Body...`) to show in turn, the one it is built showing first, the
-- rest by name; none when it has one.
local function looksOf(model: Model): { BasePart }
	local looks: { BasePart } = {}
	for _, part in model:GetDescendants() do
		if part:IsA("MeshPart") and string.sub(part.Name, 1, 4) == "Body" then looks[#looks + 1] = part end
	end
	if #looks < 2 then return {} end
	table.sort(looks, function(a: BasePart, b: BasePart): boolean
		if (a.Transparency == 0) ~= (b.Transparency == 0) then return a.Transparency == 0 end
		return a.Name < b.Name
	end)
	return looks
end

-- `made`'s look number `index` shown and lit, the others hidden and dark (their glow's rest, which a surge adds to).
local function showLook(made: TCopy, index: number)
	made.Look = index
	for at, look in made.Looks do
		local isShown = at == index
		look.Transparency = if isShown then 0 else 1
		local surface = look:FindFirstChildOfClass("SurfaceAppearance")
		if not surface then continue end
		made.Glows[surface] = if isShown then Tune.LOOK_GLOW else 0
		surface.EmissiveStrength = made.Glows[surface]
	end
end

-- The copy of gun `gunId`'s model in look `look` at its held size, or nil when the place has no model for it.
local function makeCopy(gunId: number, look: number): TCopy?
	local picture = GunPicture.FromGun(gunId, look)
	local base = DataCore.Weapons.ById[gunId]
	if not picture or not base then return nil end
	local model = picture.Model:Clone()
	GunPicture.HideTwins(model)
	heldSize(model, GunsCore.Look(base, look))
	-- The picture's turn, round wherever the scale left the model (only the frame's turn matters: its middle is measured).
	local axes = CFrame.fromMatrix(model:GetBoundingBox().Position, picture.Barrel, picture.Up)

	-- Its box in the frame of its axes.
	local low, high = Vector3.one * math.huge, -Vector3.one * math.huge
	local glows = {}
	for _, item in model:GetDescendants() do
		if item:IsA("SurfaceAppearance") then glows[item] = item.EmissiveStrength end
		if not item:IsA("BasePart") then continue end
		item.Anchored = true
		item.CanCollide = false
		item.CanQuery = false
		item.CanTouch = false
		local frame = axes:ToObjectSpace(item.CFrame)
		local half = item.Size / 2
		for _, corner in CORNERS do
			local point = frame * (half * corner)
			low = low:Min(point)
			high = high:Max(point)
		end
	end
	if low.X > high.X then
		model:Destroy()
		return nil
	end
	local size = high - low
	local roll = math.rad(Tune.REST_ROLL)
	local below = size.X / 2 * math.sin(roll) + size.Y / 2 * math.cos(roll)

	local made = {
		Model = model,
		Middle = (low + high) / 2,
		PivotIn = axes:ToObjectSpace(model:GetPivot()),
		Studs = math.max(Tune.MIN_STUDS, Tune.MARGIN * math.max(size.X, size.Y)),
		Rise = math.max(0, plinthTop + Tune.CLEAR + below - heart.Y),
		Own = model:GetScale(),
		Swell = 1,
		Glows = glows,
		Looks = looksOf(model),
		Look = 1,
		LooksAt = math.huge,
	}
	if #made.Looks > 0 then showLook(made, 1) end
	return made
end

-- The framing now: the box's studs and the gun's lift, eased from the last gun's.
local function frameNow(): (number, number)
	local into = Motion.Out(Progress(UiClock.Now(), frameAt, Tune.FRAME))
	return frameFrom.Studs + (frameTo.Studs - frameFrom.Studs) * into,
		frameFrom.Rise + (frameTo.Rise - frameFrom.Rise) * into
end

-- The camera frames `made`: easing over from where it is, or there at once (the first gun of a visit).
local function frameOn(made: TCopy, isEased: boolean)
	local studs, rise = frameNow()
	frameFrom = if isEased then { Studs = studs, Rise = rise } else { Studs = made.Studs, Rise = made.Rise }
	frameTo = { Studs = made.Studs, Rise = made.Rise }
	frameAt = UiClock.Now()
end

-- The copy on the plinth is the gun on show: made again when it changes, stepping in in a puff once the first has been
-- caught, the camera easing in or out to its size.
local function keepShown()
	local key = shownGun * LOOKS + shownLook
	if key == madeKey then return end
	madeKey = key
	local made = makeCopy(shownGun, shownLook)
	local hadOne = copy ~= nil
	local isStep = hadOne and fall.HasLanded
	if copy then copy.Model:Destroy() end
	copy = made
	if made then frameOn(made, hadOne) end
	if made and room then made.Model.Parent = room.Stand end
	if not isStep or not room then return end
	fall = { At = UiClock.Now(), Height = Tune.STEP_STUDS, Seconds = Tune.STEP, IsBig = false, HasLanded = false }
	showRoom.Burst(room, "Swap", BURSTS.Swap)
	showRoom.Flash(Tune.FLASH_STEP)
end

-- How far over its place the gun is now: dropping in or stepping in, caught, and bobbing.
local function lift(now: number): number
	local t = (now - fall.At) / fall.Seconds
	local height = if t <= 0 then fall.Height elseif t >= 1 then 0 else fall.Height * (1 - t * t)
	local since = now - caughtAt
	local catch = if since >= 0 and since < 2
		then -Tune.CATCH * math.exp(-since * Tune.CATCH_DECAY) * math.sin(since * Tune.CATCH_RATE)
		else 0
	local bob = Tune.BOB * math.sin(2 * math.pi * (now - showRoom.TakenAt()) / Tune.BOB_PERIOD)
	return height + catch + bob
end

-- The gun where the stage's pose stands it, over its place in the column. Its size is written only when it changes.
local function place(now: number)
	local made = copy
	if not made or not room or not framing then return end
	local pose = framing.Pose()
	local swell = math.max(pose.Grow, 0.05)
	local _, rise = frameNow()
	if math.abs(swell - made.Swell) > 1e-4 then
		made.Model:ScaleTo(made.Own * swell)
		made.Swell = swell
	end

	local turned = CFrame.new(heart + Vector3.new(0, rise + lift(now), 0))
		* view
		* CFrame.Angles(0, 0, math.rad(pose.Roll))
		* CFrame.Angles(math.rad(pose.Tip), 0, 0)
		* CFrame.Angles(0, math.rad(pose.Yaw), 0)
	local axes = turned * CFrame.new(-made.Middle * swell)
	made.Model:PivotTo(axes * CFrame.new(made.PivotIn.Position * swell) * made.PivotIn.Rotation)
end

-- A gun of several looks, once caught: each in turn, hopping into the next in a burst of its glow's colour.
local function cycleLooks(now: number)
	local made = copy
	if not made or #made.Looks == 0 or not fall.HasLanded or not room then return end
	if made.LooksAt == math.huge then made.LooksAt = now end
	local into = (now - made.LooksAt) % (Tune.REST_LOOK + (#made.Looks - 1) * Tune.LOOK_SECONDS)
	local index = if into < Tune.REST_LOOK then 1 else 2 + math.floor((into - Tune.REST_LOOK) / Tune.LOOK_SECONDS)
	if index == made.Look then return end
	showLook(made, index)
	local surface = made.Looks[index]:FindFirstChildOfClass("SurfaceAppearance")
	fall = { At = now, Height = Tune.STEP_STUDS, Seconds = Tune.STEP, IsBig = false, HasLanded = false }
	showRoom.Burst(room, "Swap", BURSTS.Swap, if surface then surface.EmissiveTint else nil)
	showRoom.Kick(Tune.KICK_STEP)
end

-- The gun's own glow flared by a purchase, written only while it dies away.
local function surge(now: number)
	local made = copy
	local since = now - surgeAt
	if not made or since < 0 or since > Tune.SURGE_SECONDS + 0.1 then return end
	local added = Tune.SURGE * (1 - Motion.Out(Progress(since, 0, Tune.SURGE_SECONDS)))
	for appearance, strength in made.Glows do
		appearance.EmissiveStrength = strength + added
	end
end

local function build(): showRoom.TRoom?
	if room then return room end
	local made = showRoom.Room("Armoury", CARRIERS, accent)
	if not made then return nil end
	local rig = made.Model:FindFirstChild("Rig")
	local part = if rig then rig:FindFirstChild("Heart") else nil
	heart = if part and part:IsA("BasePart") then part.Position else made.Origin.Position
	local pedestal = made.Model:FindFirstChild("Pedestal")
	local cap = if pedestal then pedestal:FindFirstChild("Disc") else nil
	plinthTop = if cap and cap:IsA("BasePart") then cap.Position.Y + cap.Size.Y / 2 else made.Origin.Position.Y
	view = made.Origin.Rotation * CFrame.Angles(-math.rad(Tune.PITCH), 0, 0)
	room = made
	return made
end

-- Where the camera rests: the gun's box (frameNow's studs, round its lifted middle) framed where the page's stage stands
-- it (`framing.At` and `framing.Box` px of the 1080 page, fitted to the window by its scale), looking down by PITCH.
-- Runs only on a visit, which Enter starts with the framing set.
local function rest(): CFrame
	local spec = framing :: TFraming
	local origin = (room :: showRoom.TRoom).Origin
	local scale = spec.Scale()
	local focal = Workspace.CurrentCamera.ViewportSize.Y / 2 / math.tan(math.rad(Tune.FOV / 2))
	local studs, rise = frameNow()
	local distance = studs * focal / (spec.Box * scale)
	local down = math.rad(Tune.PITCH) + math.atan((spec.At.Y - 540) * scale / focal)
	local middle = heart + Vector3.new(0, rise, 0)
	local eye = middle + origin:VectorToWorldSpace(Vector3.new(0, math.sin(down), math.cos(down)) * distance)

	return CFrame.new(eye) * view
end

local function look(): Vector3
	local _, rise = frameNow()
	return heart + Vector3.new(0, rise, 0)
end

local function onTaken()
	keepShown()
	fall = {
		At = showRoom.TakenAt() + Tune.DROP_AT,
		Height = Tune.DROP_STUDS,
		Seconds = Tune.DROP,
		IsBig = true,
		HasLanded = false,
	}
	caughtAt = -math.huge
	surgeAt = -math.huge
end

local function onStep(now: number)
	keepShown()
	if not fall.HasLanded and now >= fall.At + fall.Seconds then
		fall.HasLanded = true
		if fall.IsBig then
			caughtAt = now
			showRoom.Kick(Tune.KICK)
			showRoom.Flash(Tune.FLASH_LAND)
			if room then showRoom.Burst(room, "Land", BURSTS.Land) end
		else
			showRoom.Kick(Tune.KICK_STEP)
		end
	end
	cycleLooks(now)
	place(now)
	surge(now)
end

-- Out of the room, the copy goes: the next visit makes the gun it shows then.
local function onGiven()
	if copy then copy.Model:Destroy() end
	copy = nil
	madeKey = -1
end

-- Takes the camera into the room behind a cut, framing the gun as `spec` says. False when this place has no room.
function armoury.Enter(spec: TFraming): boolean
	local made = build()
	if not made then return false end
	framing = spec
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
function armoury.Leave()
	if room then showRoom.Leave(room) end
end

return armoury

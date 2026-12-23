-- The Collector Aura (TCosmetic.Aura "Collector"), the toy parade: worn by EquipmentWearController as the champions'
-- auras are, on a player's body or a copy a screen stands up. This is its host: it reads the body, what is worn on it,
-- who else wears one near by and whether a fight is on (SetFight, the match's), and steps the toys (Motion). Its toys
-- are drawn in a folder of their own, never the body's worn folder: a copy of a body clones that one whole.
local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")
local GraphicsQualityController =
	require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.GraphicsQualityController)
local hiddenBodies = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.hiddenBodies)
local wornLooks = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.wornLooks)
local Kit = require(script.Kit)
local Motion = require(script.Motion)
local Seats = require(script.Seats)
local Types = require(script.Types)

local Tune = table.freeze({
	-- The toys stay on their players this long after a fight's last monster, so no gap between waves brings them down.
	CALM_SECONDS = 2.5,
	-- Past this from the camera they are put away, and back once this near.
	FAR = 130,
	NEAR = 110,
	-- Wearers this near know of each other (Motion keeps each ring on its own side).
	OTHERS = 16,
	-- What is worn is measured again so often: a piece can come on, or finish loading, at any time.
	MEASURE_EVERY = 1,
	-- The floor under the body is looked for this often; with none in reach for CARRIED_AFTER it is being
	-- carried (a pod falling, a ride).
	LOOK_EVERY = 0.2,
	CARRIED_AFTER = 0.5,
	-- Past this see-through the body counts as gone (a downed one is a pile of bricks: reviveFx).
	GONE = 0.95,
})

-- Where each limb of an R6 body is off its torso at rest: what is worn is measured there, whatever the pose.
local REST = table.freeze({
	Torso = CFrame.identity,
	-- What floats beside the body rides its root (the Mini GOOBER, the Phylactery).
	HumanoidRootPart = CFrame.identity,
	Head = CFrame.new(0, 1.5, 0),
	["Left Arm"] = CFrame.new(-1.5, 0, 0),
	["Right Arm"] = CFrame.new(1.5, 0, 0),
	["Left Leg"] = CFrame.new(-0.5, -2, 0),
	["Right Leg"] = CFrame.new(0.5, -2, 0),
})

export type TParade = {
	Body: Model,
	Root: BasePart,
	Humanoid: Humanoid?,
	Folder: Folder,
	Seed: number,
	-- Counted up a parade: the hue its squares take beside another's.
	Owner: number,
	Scale: number,
	Toys: Types.TTroupe,
	Motion: Kit.TMotion,
	State: Types.TState,
	-- A copy a screen stands up is in no fight, and held still by the screen.
	IsStaged: boolean,
	-- A copy riding a pod in its player's place.
	IsRider: boolean,
	IsFar: boolean,
	-- Where its root is, and the frame that was read in.
	At: CFrame,
	ReadIn: number,
	-- When what is worn was last looked over, and what it came to.
	MeasuredAt: number,
	WornKey: number,
	-- When a floor was last looked for under it and last found (State.FloorY).
	LookedAt: number,
	FloorAt: number,
	-- Whether either look came due while it was away, and waits for it to be back.
	IsLookOwed: boolean,
	IsMeasureOwed: boolean,
}

local toyParade = {}

local parades: { TParade } = {}
local shedding: { TParade } = {}
local root: Folder? = nil
-- How many have been worn on this client: the first fetches every toy, or one would come up blank the first time it is
-- shown (the pocket ones are drawn only once a fight starts).
local wornCount = 0
local isFighting = false
local foughtAt = -math.huge
local random = Random.new()
-- The frame being fed (Step ends one), and what every wearer reads of it, read once.
local frame = 0
local eyeIn = -1
local eye = Vector3.zero

local function isLowNow(): boolean
	return GraphicsQualityController.Tier() == GraphicsQualityController.LOW
end

-- Where the camera is this frame.
local function eyeNow(): Vector3
	if eyeIn ~= frame then
		eyeIn = frame
		eye = Workspace.CurrentCamera.CFrame.Position
	end

	return eye
end

-- Where `parade`'s root is this frame, for itself and for every other near it.
local function rootOf(parade: TParade): CFrame
	if parade.ReadIn ~= frame then
		parade.ReadIn = frame
		parade.At = parade.Root.CFrame
	end

	return parade.At
end

local function folderOf(name: string): Folder
	local holder = root
	if not holder or not holder.Parent then
		holder = Instance.new("Folder")
		holder.Name = "ToyParades"
		holder.Parent = Workspace
		root = holder
	end
	local folder = Instance.new("Folder")
	folder.Name = name
	folder.Parent = holder

	return folder
end

-- The limb of `body` that worn part `handle` hangs on and where on it, by its own joint at rest (an avatar's accessory,
-- equipmentPieces): never where it is drawn, which a pose, a flap or a piece falling on moves.
local function restOf(body: Model, handle: BasePart): (BasePart?, CFrame)
	for _, joint in handle:GetJoints() do
		if not joint:IsA("JointInstance") then continue end
		local isSecond = joint.Part1 == handle
		local other = if isSecond then joint.Part0 else joint.Part1
		if not other or other.Parent ~= body or not REST[other.Name] then continue end
		local at = joint.C0 * joint.C1:Inverse()
		return other, if isSecond then at else at:Inverse()
	end

	return nil, CFrame.identity
end

type TWorn = { Name: string, At: CFrame, Size: Vector3 }

-- Adds to `found` what of `body`'s is worn in `holder`: an accessory of its own, or of a folder in it (a copy of a body
-- holds the clone of its worn folder).
local function addWorn(found: { TWorn }, body: Model, scale: number, holder: Instance)
	for _, child in holder:GetChildren() do
		if child:IsA("Folder") then
			addWorn(found, body, scale, child)
			continue
		end
		if not child:IsA("Accessory") then continue end
		local handle = child:FindFirstChildWhichIsA("BasePart")
		-- One hidden under a piece takes no room.
		if not handle or handle.Transparency >= 1 then continue end
		local limb, on = restOf(body, handle)
		if not limb then continue end
		local at = CFrame.new(REST[limb.Name].Position * scale) * on
		table.insert(found, { Name = child.Name, At = at, Size = handle.Size })
	end
end

-- A number that changes with anything `found` that would move a seat.
local function keyOf(found: { TWorn }, isCarried: boolean): number
	local key = if isCarried then 1 else 0
	for _, piece in found do
		key += piece.Size:Dot(Vector3.new(3.1, 7.7, 13.3)) + piece.At.Position:Dot(Vector3.new(1.7, 5.9, 11.1))
	end

	return key
end

-- Works out again where each toy sits when what `parade`'s body wears (its avatar's own accessories, its worn pieces)
-- has changed, or it has sat down or got up. A seat that is as it was stays the same one.
local function measure(parade: TParade)
	local body, scale, state = parade.Body, parade.Scale, parade.State
	local found: { TWorn } = {}
	addWorn(found, body, scale, body)
	local worn = wornLooks.Of(body)
	if worn then addWorn(found, body, scale, worn) end
	local key = keyOf(found, state.IsCarried)
	if math.abs(key - parade.WornKey) < 0.01 then return end
	parade.WornKey = key

	local boxes: { Seats.TBox } = {}
	for _, piece in found do
		Seats.AddBoxes(boxes, piece.Name, piece.At, piece.Size, scale)
	end
	local sizes = {}
	for _, toy in parade.Toys.Toys do
		sizes[toy.Name] = toy.Pocket.Size / scale
	end
	local seats = Seats.Of(boxes, sizes, state.IsCarried)
	for name, seat in seats do
		local was = state.Seats[name]
		if was and Seats.IsSame(was, seat) then seats[name] = was end
	end
	state.Seats = seats
end

-- Fills `into` with the feet of the other wearers near `parade`.
local function nearOthers(parade: TParade, into: { Vector3 })
	table.clear(into)
	local here = rootOf(parade).Position
	local count = 0
	for _, other in parades do
		if other == parade or other.State.IsAway then continue end
		if (rootOf(other).Position - here).Magnitude > Tune.OTHERS then continue end
		count += 1
		into[count] = Kit.Feet(rootOf(other), other.Scale)
	end
end

-- The toys on `body` (an R6 body of `scale`), nil for a body they cannot ride or a place without them. `isStaged`: a
-- copy a screen stands up; `isRider`: one sat in a pod.
function toyParade.Wear(body: Model, scale: number, isStaged: boolean, isRider: boolean?): TParade?
	local rootPart, torso, head =
		body:FindFirstChild("HumanoidRootPart"), body:FindFirstChild("Torso"), body:FindFirstChild("Head")
	if not rootPart or not rootPart:IsA("BasePart") then return nil end
	if not torso or not torso:IsA("BasePart") or not head or not head:IsA("BasePart") then return nil end

	local folder = folderOf(body.Name)
	local seed = random:NextNumber()
	wornCount += 1
	if wornCount == 1 then Kit.Fetch() end
	local toys =
		Motion.Wear(folder, seed, wornCount, rootPart.CFrame, isLowNow(), scale, if isStaged then nil else torso)
	if #toys.Toys == 0 then
		folder:Destroy()
		return nil
	end
	local parade: TParade = {
		Body = body,
		Root = rootPart,
		Humanoid = body:FindFirstChildOfClass("Humanoid"),
		Folder = folder,
		Seed = seed,
		Owner = wornCount,
		Scale = scale,
		Toys = toys,
		Motion = Kit.NewMotion(),
		State = {
			IsFight = false,
			IsCarried = false,
			IsAway = false,
			Torso = torso.CFrame,
			Head = head.CFrame,
			TorsoPart = torso,
			HeadPart = head,
			Seats = {},
			FloorY = nil,
			Others = {},
		},
		IsStaged = isStaged,
		IsRider = isRider == true,
		IsFar = false,
		At = rootPart.CFrame,
		ReadIn = -1,
		MeasuredAt = -math.huge,
		WornKey = math.huge,
		LookedAt = -math.huge,
		FloorAt = os.clock(),
		IsLookOwed = false,
		IsMeasureOwed = false,
	}
	table.insert(parades, parade)

	return parade
end

-- Takes the toys off: each leaps, spins and is gone in a puff of its pixels; `isInstant`, they are gone at once (a body
-- leaving, or put on again at another size).
function toyParade.Shed(parade: TParade, isInstant: boolean?)
	local index = table.find(parades, parade)
	if index then table.remove(parades, index) end
	if isInstant or parade.State.IsAway then
		Motion.Destroy(parade.Toys)
		parade.Folder:Destroy()
		return
	end
	Motion.Shed(parade.Toys)
	table.insert(shedding, parade)
end

-- Whether the match is fighting: monsters left, or a boss up (MatchController).
function toyParade.SetFight(isOn: boolean)
	if isFighting and not isOn then foughtAt = os.clock() end
	isFighting = isOn
end

-- Whether `parade` is not to be seen: far off, down, hidden, or its body out of the world.
local function isAway(parade: TParade, at: CFrame, isHidden: boolean): boolean
	local distance = (at.Position - eyeNow()).Magnitude
	parade.IsFar = distance > (if parade.IsFar then Tune.NEAR else Tune.FAR)

	return isHidden
		or parade.IsFar
		or hiddenBodies.Is(parade.Body)
		or parade.State.TorsoPart.Transparency > Tune.GONE
		or not parade.Body:IsDescendantOf(Workspace)
end

-- One frame of `parade`; `isHidden`, its own player is looking out of its head. Away, it only keeps up with how its
-- body moves, to come back as if it had never left.
function toyParade.Feed(parade: TParade, dt: number, isHidden: boolean)
	local now = os.clock()
	local rootPart, state, humanoid = parade.Root, parade.State, parade.Humanoid
	local at = rootOf(parade)

	-- The low graphics form is another set of toys.
	local isLow = isLowNow()
	if parade.Toys.IsLow ~= isLow then
		Motion.Destroy(parade.Toys)
		local voice = if parade.IsStaged then nil else state.TorsoPart
		parade.Toys = Motion.Wear(parade.Folder, parade.Seed, parade.Owner, at, isLow, parade.Scale, voice)
		parade.WornKey = math.huge
	end

	local isAir = humanoid ~= nil and not parade.IsStaged and humanoid.FloorMaterial == Enum.Material.Air
	local hasStayed = Kit.Move(parade.Motion, at, isAir, dt)
	state.IsAway = isAway(parade, at, isHidden) or not hasStayed
	if now - parade.LookedAt > Tune.LOOK_EVERY then
		parade.LookedAt, parade.IsLookOwed = now, true
	end
	if now - parade.MeasuredAt > Tune.MEASURE_EVERY then
		parade.MeasuredAt, parade.IsMeasureOwed = now, true
	end
	if state.IsAway then
		Motion.Step(parade.Toys, parade.Motion, state, dt)
		return
	end

	if parade.IsLookOwed then
		parade.IsLookOwed = false
		local feet = Kit.Feet(at, parade.Scale)
		state.FloorY = (Kit.Floor(feet, feet.Y))
		if state.FloorY then parade.FloorAt = now end
	end
	state.IsFight = not parade.IsStaged and (isFighting or now - foughtAt < Tune.CALM_SECONDS)
	-- Sat, or held by something that moves it (a pod): a body of its own player's is never anchored.
	state.IsCarried = parade.IsRider
		or (humanoid ~= nil and humanoid.Sit)
		or (not parade.IsStaged and rootPart.Anchored)
		or now - parade.FloorAt > Tune.CARRIED_AFTER
	state.Torso = state.TorsoPart.CFrame
	state.Head = state.HeadPart.CFrame
	if parade.IsMeasureOwed then
		parade.IsMeasureOwed = false
		measure(parade)
	end
	nearOthers(parade, state.Others)
	Motion.Step(parade.Toys, parade.Motion, state, dt)
end

-- One frame of those being taken off. Called after the last Feed of the frame, which it ends (rootOf).
function toyParade.Step(dt: number)
	for index = #shedding, 1, -1 do
		local parade = shedding[index]
		if not Motion.ShedStep(parade.Toys, dt) then continue end
		Motion.Destroy(parade.Toys)
		parade.Folder:Destroy()
		table.remove(shedding, index)
	end
	frame += 1
end

return toyParade

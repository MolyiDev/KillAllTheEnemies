--!nonstrict
-- The Shark Launcher's show in the theatre's case: the game's own launcher Tool (buildGunTool) worked by its own pieces
-- (sharkAction), floating at the case's left and firing the game's own sharks (sharkFx) into waves of the match's
-- zombies holding the case's right end, every GIANT_EVERY-th shot the giant; then, the crowd gone, it glides to the
-- middle grown and fires level into the right wall on a loop, as the shop card's launcher fires through its right side.
-- Its sounds (SharkController's, on sharkFx's hooks) are heard only while the theatre's sound is on (SetHeard). The
-- sharks bite as the server deals (SharkCore's pass and bite); a dive's survivors are tossed by sharkFx, which is shown
-- the show's bodies (Bodies). Positions are on the case's stage (+Z toward the glass, +X the audience's right), laid in
-- the world by the frame the theatre hands in.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local enemyImpacts = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.enemyImpacts)
local sharkAction = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.sharkAction)
local sharkFx = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.sharkFx)
local LoadoutCore = require(ReplicatedStorage.GlobalShared.Core.LoadoutCore)
local SharkCore = require(ReplicatedStorage.GlobalShared.Core.SharkCore)
local buildGunTool = require(ReplicatedStorage.buildGunTool)
local Show = require(script.Parent.Parent.ShopController.Stage.Show)
local Zombies = require(script.Parent.Parent.ShopController.Stage.Show.Zombies)

local SharkShow = {}

local V = Vector3.new
local UP = Vector3.yAxis
local FLAT = V(1, 0, 1)
local SharkTune = SharkCore.Tune

local Scene = table.freeze({
	-- The launcher floats here (its Handle), on a bob and a sway, turned onto its aim. Inside the middle pane: further
	-- out, the case's left post hid it from straight in front.
	LAUNCHER = V(-9.5, 3.6, -2.5),
	BOB = 0.18,
	BOB_PERIOD = 2.4,
	-- Its turn onto a new aim: a spring's radians a second; its kick back on a shot (studs, the giant's more).
	TURN_RATE = 5,
	KICK = 0.7,
	KICK_GIANT = 1.8,
	-- When it fires (scene seconds): the last, the GIANT_EVERY-th shot, is the giant's.
	SHOTS = { 1.7, 3.0, 4.3, 5.6, 6.9, 8.6 },
	-- The finale: from FINALE it glides to CENTRE over GLIDE seconds, growing to GROWN times its size (a little past
	-- it and back), turned to the stage's right, and fires toward AIM every LOOP_EVERY seconds from LOOP_FROM, until
	-- SECONDS. AIM is far past the right wall, so the flight is still near level where the wall stops it (round four:
	-- aimed at the wall's foot, each arc was squeezed into a few studs and its nose pitched down in a snap).
	FINALE = 10.2,
	CENTRE = V(0, 5.6, -3.5),
	GLIDE = 1.1,
	GROWN = 2.2,
	AIM = V(60, 0, -3),
	LOOP_FROM = 11.6,
	LOOP_EVERY = 2.6,
	SECONDS = 15,
	-- The case's hatches on the stage (tools/lobby/theatre.py's), and how far over the floor a body is held before it
	-- drops.
	HATCHES = { V(15, 0, -3), V(-15, 0, -3), V(0, 0, -5.5) },
	FALL = 16.2,
	-- The crowd closes on the launcher's foot no nearer than this: the case's right third.
	NEAR = 19,
})

-- Each body: its kind, its hatch, where it walks to first, when it drops. All through the right hatch, kept to the
-- case's right end, so each shark is seen to fly most of the stage before it bites (round three: dropped in the middle
-- and walking up to the launcher, they took each shark out of the muzzle).
local KINDS = table.freeze({ Walker = "Basic", Runner = "Fast", Brute = "Heavy", Bomber = "Exploding" })
local WAVES = table.freeze({
	{ "Walker", 1, V(13, 0, -2), 0.2 },
	{ "Runner", 1, V(16, 0, 1.5), 0.35 },
	{ "Walker", 1, V(14, 0, -6), 0.5 },
	{ "Brute", 1, V(18, 0, -3.5), 0.65 },
	{ "Walker", 1, V(12, 0, 0.5), 1.9 },
	{ "Bomber", 1, V(16, 0, -1), 2.0 },
	{ "Runner", 1, V(13, 0, -7), 2.1 },
	{ "Walker", 1, V(18, 0, 2), 2.2 },
	{ "Brute", 1, V(15, 0, -4.5), 3.2 },
	{ "Walker", 1, V(12, 0, -2.5), 3.3 },
	{ "Walker", 1, V(17, 0, 0), 3.4 },
	{ "Runner", 1, V(14, 0, 3), 3.5 },
	{ "Walker", 1, V(13, 0, -5.5), 4.6 },
	{ "Bomber", 1, V(17, 0, 1.5), 4.7 },
	{ "Walker", 1, V(19, 0, -2), 4.8 },
	{ "Brute", 1, V(15, 0, -0.5), 4.9 },
	-- The giant's crowd: the most of all, packed round one spot for its bite.
	{ "Walker", 1, V(13, 0, -2), 6.0 },
	{ "Walker", 1, V(15, 0, 0.5), 6.08 },
	{ "Runner", 1, V(14, 0, -4), 6.16 },
	{ "Brute", 1, V(16.5, 0, -2.5), 6.24 },
	{ "Walker", 1, V(12.5, 0, 1), 6.32 },
	{ "Bomber", 1, V(17, 0, -0.5), 6.4 },
	{ "Walker", 1, V(13.5, 0, -5), 6.48 },
	{ "Runner", 1, V(15.5, 0, 2), 6.56 },
	{ "Walker", 1, V(16, 0, -5), 6.64 },
	{ "Brute", 1, V(12, 0, -1), 6.72 },
})

-- A body's id for sharkFx: past any the place sends (the lobby's dummies' and the match's are small).
local ID_BASE = 1000000

-- The show's bodies by id, for sharkFx (one show at a time in the case), and the place's own Bodies it answers for
-- every other id.
local shown: { [number]: any } = {}
local placeBodies = nil
-- Whether the theatre's sound is on, and the holders of its sharks (whose sounds it decides).
local isHeard = false
local holders: { [Instance]: true } = setmetatable({}, { __mode = "k" }) :: any
local isHooked = false

-- The theatre's sound turned on or off.
function SharkShow.SetHeard(heard: boolean)
	isHeard = heard
end

-- SharkController's sound hooks on sharkFx (and sharkAction's rise) passed a show's sharks only while its sound is on;
-- the rise's splash is drawn either way. Wrapped once, whatever the controller set before.
local function hookSounds()
	if isHooked then return end
	isHooked = true
	for _, field in { "OnLaunch", "OnPass", "OnDive", "OnFinish" } do
		local own = (sharkFx :: any)[field];
		(sharkFx :: any)[field] = function(shark, ...)
			if holders[shark.Holder] and not isHeard then return end
			if own then own(shark, ...) end
		end
	end
	local ownRise = sharkAction.OnRise
	sharkAction.OnRise = function(tool: Tool, at: Vector3)
		if holders[tool.Parent :: Instance] and not isHeard then
			sharkFx.Rise(at, false)
			return
		end
		if ownRise then ownRise(tool, at) end
	end
end

-- Every part, joint and attachment of `tool` grown `scale` times its own size (`rests`: their own sizes, taken the
-- first time), the Handle with them, which sharkAction reads to grow its pieces' travel.
local function growTool(tool: Tool, rests: { [Instance]: any }, scale: number)
	for _, item in tool:GetDescendants() do
		local rest = rests[item]
		if rest == nil then
			if item:IsA("BasePart") then
				rest = item.Size
			elseif item:IsA("JointInstance") then
				rest = { item.C0, item.C1 }
			elseif item:IsA("Attachment") then
				rest = item.CFrame
			else
				rest = false
			end
			rests[item] = rest
		end
		if not rest then continue end
		if item:IsA("BasePart") then
			item.Size = rest * scale
		elseif item:IsA("JointInstance") then
			item.C0 = CFrame.new(rest[1].Position * scale) * rest[1].Rotation
			item.C1 = CFrame.new(rest[2].Position * scale) * rest[2].Rotation
		elseif item:IsA("Attachment") then
			item.CFrame = CFrame.new(rest.Position * scale) * rest.Rotation
		end
	end
end

-- sharkFx shown the case's bodies beside the place's own (once: the first shark show).
local function showBodies()
	if placeBodies ~= nil then return end
	placeBodies = sharkFx.Bodies or false
	sharkFx.Bodies = {
		GetCFrame = function(id: number): CFrame?
			local zombie = shown[id]
			if zombie then
				return if Zombies.IsAlive(zombie) then Zombies.GroundFrame(zombie.Feet, zombie.Facing) else nil
			end
			return if placeBodies then placeBodies.GetCFrame(id) else nil
		end,
		Shape = function(id: number): (vector?, boolean)
			local zombie = shown[id]
			if zombie then return vector.create(zombie.Height * 0.62, zombie.Height, 1.2), false end
			if placeBodies then return placeBodies.Shape(id) end
			return nil, false
		end,
		Drive = function(id: number, driver: (() -> CFrame?)?)
			local zombie = shown[id]
			if zombie then
				zombie.Driver = driver
				if not driver then Zombies.Release(zombie) end
				return
			end
			if placeBodies then placeBodies.Drive(id, driver) end
		end,
		Near = function(at: Vector3, radius: number, into: { number }): number
			local count = if placeBodies then placeBodies.Near(at, radius, into) else 0
			for id, zombie in shown do
				if not Zombies.IsUp(zombie) then continue end
				local off = (zombie.Feet - at) * FLAT
				if off.Magnitude > radius then continue end
				count += 1
				into[count] = id
			end
			return count
		end,
	}
end

-- The launcher as a hand holds it, standing free: its Handle anchored and placed, everything welded to it inert.
local function launcherOf(gun, parent: Instance): Tool?
	local tool = buildGunTool(gun)
	if not tool then return nil end
	for _, part in tool:GetDescendants() do
		if part:IsA("BasePart") then
			part.CanCollide = false
			part.CanQuery = false
			part.CanTouch = false
			part.CastShadow = false
		end
	end
	local handle = tool:FindFirstChild("Handle") :: BasePart
	handle.Anchored = true
	-- The still parts are held by WeldConstraints, which keep the offset they were made at: grown (growTool), the
	-- body stayed where it was while the ram and the shark, on Welds, went out with their growth, and the ram's punch
	-- came off the gun. As Welds they grow with the rest.
	for _, constraint in handle:GetChildren() do
		if not constraint:IsA("WeldConstraint") then continue end
		local part0, part1 = constraint.Part0, constraint.Part1
		if not part0 or not part1 then continue end
		local weld = Instance.new("Weld")
		weld.Part0 = part0
		weld.Part1 = part1
		weld.C0 = part0.CFrame:ToObjectSpace(part1.CFrame)
		weld.Parent = handle
		constraint:Destroy()
	end
	tool.CanBeDropped = false
	tool.RequiresHandle = true
	tool.Parent = parent
	return tool
end

-- The middle of the tool's drawn bounds in its Handle's space, at its own size: the Handle is the grip, well behind
-- the barrel, so the finale centres this, not the Handle.
local function middleOf(tool: Tool, handle: BasePart): Vector3
	local low, high = Vector3.one * math.huge, -Vector3.one * math.huge
	for _, part in tool:GetDescendants() do
		if not part:IsA("BasePart") or part.Transparency >= 1 then continue end
		local relative = handle.CFrame:ToObjectSpace(part.CFrame)
		local half = part.Size / 2
		local reach = relative.XVector:Abs() * half.X
			+ relative.YVector:Abs() * half.Y
			+ relative.ZVector:Abs() * half.Z
		low = low:Min(relative.Position - reach)
		high = high:Max(relative.Position + reach)
	end
	return if low.X <= high.X then (low + high) / 2 else Vector3.zero
end

-- The body of the crowd where the most others stand round it (the shark is sent where it reaches most), or nil.
local function thickest(zombies: { any }): any?
	local best, bestCount = nil, -1
	for _, zombie in zombies do
		if not Zombies.IsUp(zombie) or not zombie.IsLanded then continue end
		local count = 0
		for _, other in zombies do
			if other ~= zombie and Zombies.IsUp(other) and ((other.Feet - zombie.Feet) * FLAT).Magnitude < 4.5 then
				count += 1
			end
		end
		if count > bestCount then
			best, bestCount = zombie, count
		end
	end
	return best
end

-- The show set up in `spec.World` on the stage at `spec.Frame`. Returns the show (its Clock in scene seconds), its
-- step, its end and its seconds; nil when the place lacks the launcher or the zombies.
function SharkShow.New(spec): (any?, () -> (), () -> (), number)
	local frame: CFrame = spec.Frame
	local gun = LoadoutCore.ByName["Shark Launcher"]
	local kit = Show.Kit({
		IsFlashed = true,
		Fall = Scene.FALL,
		Landed = spec.ZombieLanded,
		Struck = spec.Struck,
		Swung = spec.Swung,
		Room = spec.Room,
	})
	if not gun or not kit.IsReady then
		return nil, function() end, function() end, 0
	end
	local holder = Instance.new("Model")
	holder.Name = "SharkHolder"
	holder.Parent = spec.World
	local tool = launcherOf(gun, holder)
	if not tool then
		holder:Destroy()
		return nil, function() end, function() end, 0
	end
	showBodies()
	hookSounds()
	holders[holder] = true
	local handle = tool:FindFirstChild("Handle") :: BasePart
	local muzzle = tool:FindFirstChild("Muzzle", true)
	-- The barrel's way in the Handle's space, read off where the model puts its Muzzle (level), and the turn that
	-- lays it along -Z: the Handle is turned so the barrel, not the Handle's own look, points at the aim.
	local barrel = if muzzle and muzzle:IsA("Attachment")
		then handle.CFrame:VectorToObjectSpace(muzzle.WorldPosition - handle.Position) * FLAT
		else -Vector3.zAxis
	barrel = if barrel.Magnitude > 1e-3 then barrel.Unit else -Vector3.zAxis
	local alongBarrel = CFrame.lookAt(Vector3.zero, barrel):Inverse()
	local middle = middleOf(tool, handle)

	local function world(point: Vector3): Vector3
		return frame:PointToWorldSpace(point)
	end
	local launcherAt = world(Scene.LAUNCHER)
	local centre = world(Scene.CENTRE)
	local foot = launcherAt * FLAT + UP * frame.Position.Y
	local rests = {}
	local grown = 1

	local show = { Clock = 0, Hatches = {}, Zombies = {} }
	for _, wave in WAVES do
		table.insert(show.Hatches, { At = wave[4], Where = world(Scene.HATCHES[wave[2]]) })
	end

	local entered = 0
	local shots = 0
	local sharks = {}
	local way = frame:VectorToWorldSpace(V(1, 0, 0))
	local shotAt = -math.huge
	local heading = way
	local isGiantShot = false
	local started = os.clock()
	local last = 0

	local function step()
		local wall = os.clock() - started
		local dt = math.min(wall - last, 1 / 15)
		last = wall
		show.Clock += dt
		local t = show.Clock

		-- The bodies drop in as their time comes and go for the launcher's foot once down.
		while WAVES[entered + 1] and t >= WAVES[entered + 1][4] do
			entered += 1
			local wave = WAVES[entered]
			local at = world(Scene.HATCHES[wave[2]])
			local goal = world(wave[3])
			local zombie = Zombies.New(
				kit,
				spec.World,
				wave[1],
				require(ReplicatedStorage.Data.Enemies:FindFirstChild(KINDS[wave[1]])),
				at,
				goal - at,
				goal,
				9,
				true
			)
			shown[ID_BASE + entered] = zombie
			show.Zombies[entered] = zombie
		end
		for _, zombie in show.Zombies do
			if zombie.Driver and zombie.State ~= "Corpse" then
				local frameNow = zombie.Driver()
				if frameNow then Zombies.Carry(zombie, frameNow, t) end
			end
			Zombies.Chase(zombie, foot, Scene.NEAR)
			Zombies.Step(zombie, dt, t)
		end

		-- Where it floats: at its spot, then in the finale gliding to the middle and growing past its size and back.
		-- In the middle its drawn bounds are centred across the stage (kept at CENTRE's height), not its Handle.
		local glide = math.clamp((t - Scene.FINALE) / Scene.GLIDE, 0, 1)
		local eased = glide * glide * (3 - 2 * glide)
		local at = launcherAt
		if glide > 0 then
			local turn = CFrame.lookAt(Vector3.zero, heading) * alongBarrel
			at = launcherAt:Lerp(centre - turn:VectorToWorldSpace(middle * grown) * FLAT, eased)
		end
		local swell = if glide > 0
			then 1 + (Scene.GROWN - 1) * (1 + 2.2 * (glide - 1) ^ 3 + 1.2 * (glide - 1) ^ 2)
			else 1
		if math.abs(swell - grown) > 0.01 or (glide >= 1 and grown ~= Scene.GROWN) then
			grown = if glide >= 1 then Scene.GROWN else swell
			growTool(tool, rests, grown)
		end
		if glide > 0 then foot = at * FLAT + UP * frame.Position.Y end

		-- The shots: aimed at the thickest of the crowd, the giant on its count; in the finale across the stage's right
		-- side on a loop.
		local nextShot = Scene.SHOTS[shots + 1]
		if not nextShot and t >= Scene.LOOP_FROM then
			nextShot = Scene.LOOP_FROM + (shots - #Scene.SHOTS) * Scene.LOOP_EVERY
		end
		if nextShot and t >= nextShot then
			-- The finale fires at the wall alone.
			local target = if t < Scene.FINALE then thickest(show.Zombies) else nil
			local aim = if target then target.Feet else world(Scene.AIM)
			shots += 1
			shotAt = t
			isGiantShot = SharkCore.IsGiant(shots, gun)
			local flat = (aim - at) * FLAT
			way = if flat.Magnitude > 1e-3 then flat.Unit else way
			sharkAction.Fire(tool, shots, gun)
			local start = if muzzle then muzzle.WorldPosition else at
			local origin = start - way * SharkTune.MUZZLE_AHEAD
			local handleShark = sharkFx.Fire({
				Holder = holder,
				Tool = tool,
				Gun = gun,
				IsOwn = false,
				Muzzle = function()
					return muzzle
				end,
				NearScale = grown,
				Lying = function()
					return sharkAction.Shark(tool)
				end,
				Origin = origin,
				Aim = aim,
				Count = shots,
			})
			table.insert(sharks, { Shark = handleShark, Flown = 0, HasBitten = false })
		end

		-- What each shark flies through, and its dive's bite, dealt as SharkCore deals them.
		for index = #sharks, 1, -1 do
			local flying = sharks[index]
			local shark = flying.Shark
			local run = shark.Run
			local flown = shark.Flown or 0
			if flown > flying.Flown then
				local a, b = SharkCore.At(run, flying.Flown), SharkCore.At(run, flown)
				local radius = SharkCore.PassRadius(gun, run.IsGiant, flown)
				for _, zombie in show.Zombies do
					if not Zombies.IsAlive(zombie) then continue end
					if not SharkCore.Passes(a, b, radius, zombie.Feet, 1.2, zombie.Height) then continue end
					local out = (b - a) * FLAT
					out = if out.Magnitude > 1e-3 then out.Unit else way
					Zombies.Kill(zombie, a, out * 34 + UP * 26)
				end
				flying.Flown = flown
			end
			if shark.HasDived and not flying.HasBitten then
				flying.HasBitten = true
				local bite = SharkCore.Bite(gun, run.IsGiant, run.Length)
				for _, zombie in show.Zombies do
					if not Zombies.IsAlive(zombie) then continue end
					local off = (zombie.Feet - run.Bite) * FLAT
					if off.Magnitude > bite + SharkTune.GRACE then continue end
					local out = if off.Magnitude > 0.3 then off.Unit else way
					if run.IsGiant then
						Zombies.Burst(zombie, enemyImpacts, run.Bite)
					else
						Zombies.Kill(zombie, run.Bite, out * 16 + UP * 48)
					end
				end
				table.remove(sharks, index)
			end
		end

		-- The launcher: onto its aim, floating, kicked back by each shot (as far as it is grown).
		local goalWay = way
		local turned = heading:Lerp(goalWay, 1 - math.exp(-Scene.TURN_RATE * dt))
		turned = if turned.Magnitude > 1e-3 then turned.Unit else goalWay
		heading = turned
		local age = t - shotAt
		local kick = if age >= 0 and age < 1.5 then math.exp(-age * 7) * math.cos(age * 12) else 0
		local back = kick * (if isGiantShot then Scene.KICK_GIANT else Scene.KICK) * grown
		local bob = Scene.BOB * grown * math.sin(2 * math.pi * wall / Scene.BOB_PERIOD)
		handle.CFrame = CFrame.lookAt(at + UP * bob - turned * back, at + UP * bob + turned)
			* CFrame.Angles(math.rad(5) * math.max(kick, 0), 0, 0)
			* alongBarrel
		sharkAction.Hold(tool)
	end

	local function stop()
		sharkFx.Drop(holder)
		for id, zombie in shown do
			if table.find(show.Zombies, zombie) then shown[id] = nil end
		end
		holder:Destroy()
	end

	return show, step, stop, Scene.SECONDS
end

-- Every hatch the show opens, when (scene seconds) and over where.
function SharkShow.Hatches(show): { { At: number, Where: Vector3 } }
	return table.clone(show.Hatches)
end

return SharkShow

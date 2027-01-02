-- Fire Tornado as every client sees it (Utils/fireTornadoFx): the two beats of the caster's wings that raise it, the
-- tornado going where the server says, the bodies going up it round and round and thrown out at its top (each drawn by
-- its own flight: Bodies.Fly), and its blast. The caster's own is raised from the press.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")
local NetworkClasses = require(StarterPlayer.StarterPlayerScripts.GlobalClient.NetworkClasses)
local BodyPoseController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.BodyPoseController)
local CameraController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.CameraController)
local GamepadController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.GamepadController)
local dragonFireFx = require(script.Parent.Parent.Parent.Parent.Utils.dragonFireFx)
local dragonWorn = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.dragonWorn)
local fireTornadoFx = require(script.Parent.Parent.Parent.Parent.Utils.fireTornadoFx)
local fovPunch = require(script.Parent.Parent.Parent.Parent.Utils.fovPunch)
local DragonFireCore = require(ReplicatedStorage.GlobalShared.Core.DragonFireCore)
local Bodies = require(script.Parent.Parent.Bodies)
local Cues = require(script.Parent.Parent.Cues)
local Local = require(script.Parent.Parent.Local)
local TData = require(ReplicatedStorage.Types.TData)
local Types = require(script.Parent.Parent.Types)

local ServerNetworkFire = NetworkClasses.Server.DragonFire
local Twister = DragonFireCore.Tornado
local UP = Vector3.yAxis
local FLAT = Vector3.new(1, 0, 1)
local HIDDEN_DEPTH = 200

local Tune = table.freeze({
	-- Each beat of the wings: the chest thrown back, then down with it (radians), for this share of the beat.
	BACK_CHEST = 0.3,
	BACK_NOD = 0.12,
	DOWN_CHEST = -0.34,
	DOWN_DROP = 0.28,
	UP_SHARE = 0.4,
	SETTLE_SECONDS = 0.35,
	-- The view: each beat kicks it and shakes it, the second harder; the lens opens through both and closes as it goes.
	BEAT_KICK = 7,
	BEAT_SHAKE = 1.7,
	BEAT_BUZZ = 0.55,
	FOV = 7,
	FOV_IN = 0.2,
	FOV_OUT = 0.35,
	-- One near rumbles; its blast shakes everybody within reach of it.
	RUMBLE = 0.7,
	RUMBLE_EVERY = 0.15,
	RUMBLE_NEAR = 12,
	RUMBLE_REACH = 60,
	BLAST_SHAKE = 5,
	BLAST_SECONDS = 0.7,
	BLAST_NEAR = 18,
	BLAST_REACH = 130,
	BLAST_FOV = 6,
	BLAST_BUZZ = 1,
	-- A body is drawn into it from where it stood over this long, turning this fast (radians a second) as it goes up.
	TAKE_SECONDS = 0.22,
	SPIN_LEAST = 2.5,
	SPIN_MOST = 6,
	-- Thrown, it tumbles this fast; it goes up this much of the way it falls first.
	TUMBLE = 11,
	-- One nearer the view than this is held out of the picture (a skinned body is never faded): it would fill it.
	LENS_STUDS = 14,
	-- One never confirmed by the server goes out after this.
	CONFIRM = 1.3,
	LAND_GAP = 0.07,
	LOOP_FADE = 0.35,
	-- How long its deep takes to come up a step as it grows.
	DEEPEN = 0.5,
})

-- A body in one or out of it: whose, the angle and when it was taken, how it turns, the frame it was drawn at then; once
-- thrown, the frame it left, where it comes down and when it left.
type TCarried = {
	Key: number,
	Angle: number,
	Since: number,
	Spin: number,
	From: CFrame,
	Drawn: CFrame,
	To: Vector3?,
	Left: CFrame,
	LeftAt: number,
}
-- A caster beating their wings: when they began and which of its moments are done.
type TBeating = { Model: Model, Root: BasePart, Since: number, Stage: number, IsOwn: boolean }

local FireTornado = {}

local carried: { [number]: TCarried } = {}
local beatings: { [number]: TBeating } = {}
-- What each is heard by: its own turning, and the deep of it, which comes in as it grows (Share of its Volume, over the
-- radius it was born with).
type THeard = { Sound: Sound?, Holder: BasePart, Deep: Sound?, Volume: number, Share: number, Radius: number? }
local loops: { [number]: THeard } = {}
local places: { [number]: Vector3 } = {}
-- The local player's own, until the server's word of it: when it was pressed.
local pressedAt: number? = nil
local gameNow = 0
local rumbleAt = 0
local landedAt = 0
local random = Random.new()

local function smooth(x: number): number
	local u = math.clamp(x, 0, 1)
	return u * u * (3 - 2 * u)
end

local function openLoop(casterId: number, at: Vector3)
	if loops[casterId] then return end
	local holder = dragonFireFx.NewLight("TornadoSound", 12)
	holder.CFrame = CFrame.new(at + UP * 4)
	local deep = Cues.Loop("FireTornadoLoopDeep", holder)
	local volume = if deep then deep.Volume else 0
	if deep then deep.Volume = 0 end
	loops[casterId] = {
		Sound = Cues.Loop("FireTornadoLoop", holder, Twister.SPIN_UP),
		Holder = holder,
		Deep = deep,
		Volume = volume,
		Share = 0,
		Radius = nil,
	}
end

-- It has drunk burning floor and is `radius` now: deeper for it, told in tenths.
local function deepen(loop: THeard, radius: number)
	local born = loop.Radius or radius
	loop.Radius = born
	local share = math.round(math.clamp((radius / born - 1) / (Twister.MOST - 1), 0, 1) * 10) / 10
	local deep = loop.Deep
	if share == loop.Share or not deep then return end
	loop.Share = share
	TweenService:Create(deep, TweenInfo.new(Tune.DEEPEN), { Volume = loop.Volume * share }):Play()
end

local function closeLoop(casterId: number)
	local loop = loops[casterId]
	if not loop then return end
	loops[casterId] = nil
	if loop.Deep then Cues.FadeOut(loop.Deep, Tune.LOOP_FADE) end
	if loop.Sound then
		Cues.FadeOut(loop.Sound, Tune.LOOP_FADE, loop.Holder)
	else
		loop.Holder:Destroy()
	end
end

local function raise(casterId: number, model: Model?, at: Vector3, radius: number, seconds: number, isOwn: boolean)
	fireTornadoFx.Begin(casterId, at, radius, seconds)
	places[casterId] = at
	openLoop(casterId, at)
	local heard = loops[casterId]
	if heard then heard.Radius = radius end
	local root = if model then model:FindFirstChild("HumanoidRootPart") else nil
	if not model or not root or not root:IsA("BasePart") then return end
	beatings[casterId] = { Model = model, Root = root, Since = gameNow, Stage = 0, IsOwn = isOwn }
	-- Its second push falls with the second beat here (Tune.UP_SHARE).
	dragonWorn.Cue(model, "Tornado", seconds)
	Cues.PlayOnPart("FireTornadoRaise", root)
end

-- The local player's own, never confirmed, is over: its picture, its sounds and the rumble round it.
local function giveUp()
	pressedAt = nil
	fireTornadoFx.End(Local.Id, places[Local.Id] or Vector3.zero, 0)
	places[Local.Id] = nil
	closeLoop(Local.Id)
end

function FireTornado.CastAhead(ability: TData.TAbility, root: BasePart, aim: Vector3)
	if Local.Id == 0 or fireTornadoFx.IsUp(Local.Id) then return end
	local toward = (aim - root.Position) * FLAT
	local way = if toward.Magnitude > 0.5 then toward.Unit else (root.CFrame.LookVector * FLAT).Unit
	local ahead = if Local.IsDragon then Twister.BORN_AHEAD_DRAGON else Twister.BORN_AHEAD
	local sight = Local.Sight
	if sight then
		local wall, open = sight(root.Position, way * (ahead + 1))
		if wall then ahead = math.max(open - 2, 0) end
	end
	local at = root.Position + way * ahead
	local floor = dragonFireFx.FloorUnder(at, 2, 12)
	pressedAt = gameNow
	raise(Local.Id, Local.Character, floor or at - UP * 3, ability.Radius, Twister.SPIN_UP, true)
	fovPunch.Hold("FireTornado", Tune.FOV, Tune.FOV_IN)
end

-- The beats on the caster's body: back and down, twice, and up again.
local function stepBeating(casterId: number, beating: TBeating)
	local beat = Twister.SPIN_UP / 2
	local age = gameNow - beating.Since
	local stage = beating.Stage
	-- Two moments a beat: the wings up, then down.
	local due = math.floor(age / beat) * 2 + (if age % beat >= beat * Tune.UP_SHARE then 2 else 1)
	if age >= Twister.SPIN_UP then due = 5 end
	if due > stage then
		beating.Stage = due
		if due == 1 or due == 3 then
			BodyPoseController.Stance(beating.Model, Tune.BACK_CHEST, 0, Tune.BACK_NOD)
		elseif due == 2 or due == 4 then
			local hard = if due == 4 then 1.5 else 1
			BodyPoseController.Stance(beating.Model, Tune.DOWN_CHEST, Tune.DOWN_DROP, 0)
			dragonFireFx.Burst(
				"Dust",
				{ Dust = 2 },
				beating.Root.Position - UP * 2.4,
				beating.Root.CFrame.LookVector + UP * 0.05,
				1.3
			)
			Cues.PlayOnPart(if due == 4 then "FireTornadoBeatHard" else "FireTornadoBeat", beating.Root)
			if beating.IsOwn then
				CameraController.AddRecoil(Tune.BEAT_KICK * hard, 0)
				CameraController.Shake(Tune.BEAT_SHAKE * hard, Cues.SHAKE_ROUGHNESS, 0.2)
				GamepadController.Rumble(Tune.BEAT_BUZZ, 0.1)
			end
		elseif beating.IsOwn then
			fovPunch.Hold("FireTornado", 0, Tune.FOV_OUT)
		end
	end
	if age < Twister.SPIN_UP + Tune.SETTLE_SECONDS then return end
	beatings[casterId] = nil
	BodyPoseController.Stance(beating.Model, 0, 0, 0)
end

-- Where the body `id` is drawn now: its feet's frame, and itself turning; nil once it is let go.
local function fly(id: number): (CFrame?, CFrame?)
	local one = carried[id]
	if not one then return nil, nil end
	local to = one.To
	local drawn: CFrame?
	if to then
		local age = gameNow - one.LeftAt
		local share = age / Twister.THROW
		if share >= 1 then
			carried[id] = nil
			dragonFireFx.Burst(
				"Dust",
				{ Dust = 1 },
				to + UP * 0.4,
				Vector3.new(random:NextNumber(-1, 1), 0.1, random:NextNumber(-1, 1)),
				1
			)
			if os.clock() - landedAt > Tune.LAND_GAP then
				landedAt = os.clock()
				Cues.Play("FireTornadoLand", to)
			end
			return nil, nil
		end
		-- On along the way it left, then down: slower across as it falls, faster down.
		local across = 1 - (1 - share) ^ 1.6
		local left = one.Left.Position
		local flat = left:Lerp(to, across)
		local rise = Twister.THROW_RISE * 4 * share * (1 - share)
		local y = left.Y + (to.Y - left.Y) * share * share + rise * (1 - share * 0.5)
		drawn = CFrame.new(flat.X, y, flat.Z)
			* one.Left.Rotation
			* CFrame.Angles(-age * Tune.TUMBLE * (1 - 0.35 * share), 0, 0)
	else
		local age = gameNow - one.Since
		local frame = fireTornadoFx.FrameOf(one.Key, one.Angle, age, one.Spin)
		-- It is gone and nobody said where the body went: it is let down where it is.
		if not frame then
			carried[id] = nil
			return nil, nil
		end
		drawn = one.From:Lerp(frame, smooth(age / Tune.TAKE_SECONDS))
	end
	local found = drawn :: CFrame
	one.Drawn = found
	local look = found.LookVector * FLAT
	local feet = CFrame.new(found.Position)
	if look.Magnitude > 0.05 then feet = CFrame.lookAt(found.Position, found.Position + look) end
	local lens = Workspace.CurrentCamera.CFrame.Position
	if (found.Position + found.UpVector * 2.5 - lens).Magnitude < Tune.LENS_STUDS then
		return feet, found - UP * HIDDEN_DEPTH
	end
	return feet, found
end

local function letGo(id: number)
	if not carried[id] then return end
	carried[id] = nil
	Bodies.Fly(id, nil)
	Bodies.SetTint(id, nil)
end

function FireTornado.Step(now: number, dt: number)
	if now < gameNow then
		for casterId in places do
			fireTornadoFx.End(casterId, places[casterId], 0)
			closeLoop(casterId)
		end
		table.clear(places)
	end
	gameNow = now
	local pressed = pressedAt
	if pressed and now - pressed > Tune.CONFIRM then giveUp() end
	for casterId, beating in beatings do
		stepBeating(casterId, beating)
	end
	fireTornadoFx.Step(dt)

	if now < rumbleAt or next(places) == nil then return end
	rumbleAt = now + Tune.RUMBLE_EVERY
	for _, at in places do
		Cues.ShakeBy(at, Tune.RUMBLE, Tune.RUMBLE_EVERY * 1.6, Tune.RUMBLE_NEAR, Tune.RUMBLE_REACH)
	end
end

function FireTornado.SelfRemoving()
	if pressedAt then giveUp() end
	beatings[Local.Id] = nil
	fovPunch.Hold("FireTornado", 0, Tune.FOV_OUT)
end

fireTornadoFx.OnBlast = function(key: number, at: Vector3)
	Cues.Play("FireTornadoBlast", at)
	Cues.ShakeBy(at, Tune.BLAST_SHAKE, Tune.BLAST_SECONDS, Tune.BLAST_NEAR, Tune.BLAST_REACH)
	if key ~= Local.Id then return end
	fovPunch.Punch(Tune.BLAST_FOV, 0.3)
	GamepadController.Rumble(Tune.BLAST_BUZZ, 0.3)
end

ServerNetworkFire.TornadoBegan.On(function(casterId: number, at: Vector3, _: Vector3, radius: number, seconds: number)
	-- The caster raised theirs as they pressed: only where it really stands is news.
	if casterId == Local.Id and pressedAt then
		pressedAt = nil
		places[casterId] = at
		fireTornadoFx.Begin(casterId, at, radius, seconds)
		return
	end
	raise(casterId, Cues.ModelOf(casterId), at, radius, seconds, false)
end)

ServerNetworkFire.TornadoMoved.On(function(casterId: number, at: Vector3, radius: number)
	places[casterId] = at
	fireTornadoFx.Move(casterId, at, radius)
	openLoop(casterId, at)
	local loop = loops[casterId]
	if not loop then return end
	loop.Holder.CFrame = CFrame.new(at + UP * 4)
	deepen(loop, radius)
end)

-- Only the bodies this client draws: the rest it was never shown.
ServerNetworkFire.TornadoLifted.On(function(casterId: number, ids: { number })
	local at = places[casterId]
	if not at then return end
	local heardAt: Vector3? = nil
	for _, id in ids do
		local frame = Bodies.GetCFrame(id)
		if not frame or carried[id] then continue end
		local offset = frame.Position - at
		carried[id] = {
			Key = casterId,
			Angle = math.atan2(offset.Z, offset.X),
			Since = gameNow,
			Spin = random:NextNumber(Tune.SPIN_LEAST, Tune.SPIN_MOST) * (if random:NextNumber() < 0.5 then -1 else 1),
			From = frame,
			Drawn = frame,
			To = nil,
			Left = frame,
			LeftAt = 0,
		}
		Bodies.Fly(id, function()
			return fly(id)
		end)
		-- (no tint: a Highlight is drawn over all of its fire, and a crowd of them is a brown wall)
		heardAt = heardAt or frame.Position
	end
	if heardAt then Cues.Play("FireTornadoLift", heardAt) end
end)

ServerNetworkFire.TornadoThrew.On(function(_: number, ids: { number }, spots: { Vector3 })
	for index, id in ids do
		local one = carried[id]
		local to = spots[index]
		if not one or not to then continue end
		one.To, one.Left, one.LeftAt = to, one.Drawn, gameNow
		Bodies.SetTint(id, nil)
	end
end)

ServerNetworkFire.TornadoEnded.On(function(casterId: number, at: Vector3, reach: number)
	places[casterId] = nil
	if casterId == Local.Id then pressedAt = nil end
	fireTornadoFx.End(casterId, at, reach)
	closeLoop(casterId)
	if reach > 0 then Cues.Play("FireTornadoFold", at) end
	-- What it goes out holding is let down.
	if reach > 0 then return end
	for id, one in carried do
		if one.Key == casterId and not one.To then letGo(id) end
	end
end)

Bodies.Killed:Connect(function(id: number)
	carried[id] = nil
end)

return FireTornado :: Types.TKind

-- The Core's ending, for the server (ShatteredGiant/moves/FIGHT.md, `End`): from his last hit nobody is hurt and nothing new
-- comes, the squad stands before him, what is left of the crowd breaks as the light bursts, the flood runs back, and only then is
-- his wave over and the rest owed. What is seen of it is every client's own, on the same seconds. Beaten or not, the flood is
-- given back here (his kind leaves it).
--
-- All of this is for a death with no scene (the story scenes switched off). With one (StoryScenesCore.GiantFall) the match has stood still for
-- it, the flood has run back in it (Tide), and his kill comes after: what is left of the crowd breaks then, and nothing more pours in.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local BossIntroService = require(script.Parent.Parent.BossIntroService)
local CharacterService = require(script.Parent.Parent.CharacterService)
local EnemiesService = require(script.Parent.Parent.EnemiesService)
local EnemyMovementService = require(script.Parent.Parent.EnemyMovementService)
local RoundService = require(script.Parent.Parent.RoundService)
local StoryScenesCore = require(ReplicatedStorage.Shared.Core.StoryScenesCore)
local TimeCore = require(ReplicatedStorage.GlobalShared.Core.TimeCore)
local Components = require(ReplicatedStorage.GlobalShared.ECS.Components)
local Tags = require(ReplicatedStorage.GlobalShared.ECS.Tags)
local EnemyWorld = require(ReplicatedStorage.GlobalShared.ECS.Worlds.EnemyWorld)
local World = require(ReplicatedStorage.GlobalShared.ECS.Worlds.World)
local EEnemiesIds = require(ReplicatedStorage.Types.Enums.Data.EEnemiesIds)

local CharactersQuery = World:query(Components.HumanoidRootPart):with(Tags.Character, Tags.Alive):cached()

-- Seconds of the game from his last hit (clips.json, `End`).
local Tune = table.freeze({
	-- Inside the 0.3 s the picture is dark.
	STAND = 0.15,
	BURST = 8.8,
	EBB = 11,
	OVER = 23.6,
	-- Nobody is hurt: said again this often, for who comes back or in meanwhile.
	SHIELD_EVERY = 0.5,
	SHIELD = 1,
	-- Where the squad stands: this far from him, up to that far either side of where he looks, apart from each other, on floor at
	-- most this far over or under his hands.
	NEAR = 40,
	FAR = 60,
	STEP = 4,
	WIDE = 40,
	TURN = 8,
	APART = 5,
	LEVEL = 6,
	ROOT_HEIGHT = 3,
})

export type TGround = {
	EndFlood: () -> (),
	DryFor: (x: number, z: number, near: number) -> (number, number?),
	-- Whether (x, z) is in lava of the ground's own, which stays as his runs back.
	IsWetAfter: (x: number, z: number) -> boolean,
}
type TScene = {
	From: number,
	At: vector,
	Yaw: number,
	Round: number,
	IsStood: boolean,
	IsBurst: boolean,
	IsEbbed: boolean,
}

local TheEnd = {}

local ground: TGround = nil :: any
local scene: TScene? = nil
local shieldAt = 0
-- The Core whose fall has been told in a scene, by its InstanceId.
local fallenId: number? = nil

function TheEnd.Bind(lent: TGround)
	ground = lent
end

function TheEnd.IsOn(): boolean
	return scene ~= nil
end

-- The place 40 out before him, off every one of `taken`, dry where any is: on the last of the floor none may be, and nobody
-- burns meanwhile: then where it is dry once the flood is back.
local function placeFor(at: vector, yaw: number, taken: { vector }): vector?
	local wet: vector? = nil
	local after: vector? = nil
	for out = Tune.NEAR, Tune.FAR, Tune.STEP do
		for side = 0, Tune.WIDE, Tune.TURN do
			for _, sign in { 1, -1 } do
				local turn = yaw + math.rad(side * sign)
				local x, z = at.x + math.sin(turn) * out, at.z + math.cos(turn) * out
				local dryFor, y = ground.DryFor(x, z, at.y)
				if not y or math.abs(y - at.y) > Tune.LEVEL then continue end
				local spot = vector.create(x, y, z)
				local isFree = true
				for _, other in taken do
					if vector.magnitude(other - spot) < Tune.APART then isFree = false end
				end
				if not isFree then continue end
				-- A platform of the tide stands until he is gone, not for good.
				if dryFor >= Tune.OVER then return spot end
				wet = wet or spot
				if not after and not ground.IsWetAfter(x, z) then after = spot end
			end
		end
	end

	return after or wet
end

-- The standing ones, before him and looking at him. One a scene or a seat holds stays where it is.
local function standSquad(one: TScene)
	local taken: { vector } = {}
	for _, root in CharactersQuery do
		if root.Anchored then continue end
		local spot = placeFor(one.At, one.Yaw, taken)
		if not spot then return end
		table.insert(taken, spot)
		local up = spot.y + Tune.ROOT_HEIGHT
		root.AssemblyLinearVelocity = Vector3.zero
		root.CFrame = CFrame.lookAt(Vector3.new(spot.x, up, spot.z), Vector3.new(one.At.x, up, one.At.z))
	end
end

local function begin(at: vector, yaw: number)
	scene = {
		From = TimeCore.GameClock,
		At = at,
		Yaw = yaw,
		Round = RoundService.Round,
		IsStood = false,
		IsBurst = false,
		IsEbbed = false,
	}
	shieldAt = 0
	RoundService.SetEnding(true)
	-- They stop where they are as he does; the clocks run on, for what is drawn of him.
	EnemyMovementService.IsHeld = true
end

local function finish(one: TScene)
	scene = nil
	if not one.IsEbbed then ground.EndFlood() end
	RoundService.SetEnding(false)
	EnemyMovementService.IsHeld = false
end

BossIntroService.OnScene:Connect(function(sceneId: number, instanceId: number)
	if StoryScenesCore.GiantFall(sceneId) == "Core" then fallenId = instanceId end
end)

-- Killed: his ending. Taken off by the console or a run reset: only the flood goes with him.
EnemiesService.OnEnemyRemoving:Connect(function(entity: any, isKilled: boolean?)
	local data = EnemyWorld:get(entity, Components.Data)
	if not data or data.Id ~= EEnemiesIds.TheCore then return end
	local at = EnemyWorld:get(entity, Components.Position)
	local isTold = fallenId ~= nil and fallenId == EnemyWorld:get(entity, Components.InstanceId)
	fallenId = nil
	if not isKilled or not at or RoundService.State ~= RoundService.ERoundState.Fighting then
		ground.EndFlood()
		return
	end
	if isTold then
		-- What his waves still owed is let go of.
		RoundService.SetEnding(true)
		RoundService.SetEnding(false)
		ground.EndFlood()
		EnemiesService.KillAll(nil, at)
		return
	end
	begin(at, EnemyWorld:get(entity, Components.Yaw) or 0)
end)

RunService.Heartbeat:Connect(function()
	local one = scene
	if not one or TimeCore.IsPaused then return end
	-- The run was stopped or jumped elsewhere under it.
	if RoundService.State ~= RoundService.ERoundState.Fighting or RoundService.Round ~= one.Round then
		finish(one)
		return
	end
	local now = TimeCore.GameClock
	local since = now - one.From
	if now >= shieldAt then
		shieldAt = now + Tune.SHIELD_EVERY
		CharacterService.ShieldAll(Tune.SHIELD)
	end
	if since >= Tune.STAND and not one.IsStood then
		one.IsStood = true
		standSquad(one)
	end
	if since >= Tune.BURST and not one.IsBurst then
		one.IsBurst = true
		EnemiesService.KillAll(nil, one.At)
	end
	if since >= Tune.EBB and not one.IsEbbed then
		one.IsEbbed = true
		ground.EndFlood()
	end
	if since >= Tune.OVER then finish(one) end
end)

return TheEnd

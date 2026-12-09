-- Overgrowth (the user's, 2026-12-08: a big turret, as a champion's ultimate turret, "while still healing and making the
-- others better"): a giant pod erupts where its Mandrake aims (Pods, its giant: a ward monsters bite, big thorns and
-- globs of swamp), its head slamming down as it comes up (a blow that throws out what is round it); every pod of its
-- Mandrake's is mended and overgrown for the Duration (Pods reads Empower: quicker, harder thorns; every client
-- draws them bigger and fiery), and Spitter Pod is free, back every EmpoweredCooldown and sprouts at once. The giant
-- withers when it is over, or once bitten through.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local Network = require(ServerScriptService.GlobalServer.Network)
local Empower = require(script.Parent.Parent.Empower)
local Field = require(script.Parent.Parent.Field)
local Pods = require(script.Parent.Parent.Pods)
local AbilitiesCore = require(ReplicatedStorage.GlobalShared.Core.AbilitiesCore)
local BogCore = require(ReplicatedStorage.GlobalShared.Core.BogCore)
local Components = require(ReplicatedStorage.GlobalShared.ECS.Components)
local World = require(ReplicatedStorage.GlobalShared.ECS.Worlds.World)
local getCharacterFeet = require(ReplicatedStorage.GlobalShared.Utils.Functions.getCharacterFeet)
local TData = require(ReplicatedStorage.Types.TData)
local Types = require(script.Parent.Parent.Types)

local ServerNetworkAbilities = Network.Server.Abilities

local GIANT = BogCore.Giant
local FLAT = Vector3.new(1, 0, 1)

local Overgrowth = {}

-- Who it empowers now: until when on the field's clock, their character's id on the wire, their giant and when it
-- slams.
type TActive = { Until: number, Id: number, Ability: TData.TAbility, Giant: Pods.TPod?, SlamAt: number }
local active: { [Player]: TActive } = {}
local mine: { Pods.TPod } = {}

function Overgrowth.Cast(caster: Types.TCaster, ability: TData.TAbility, aimPoint: Vector3)
	local field = Field.Get()
	local now = field.Clock()
	local root = caster.Root
	local humanoid = World:get(caster.CharacterEntity, Components.Humanoid)
	if not humanoid then return end
	local feet = getCharacterFeet(root, humanoid, 0)
	local aim = AbilitiesCore.ClampAim(root.Position, aimPoint, ability.Range)
	local found = field.Landing(feet, aim)
	local landing = Vector3.new(found.x, found.y, found.z)
	local away = (landing - Vector3.new(feet.x, feet.y, feet.z)) * FLAT
	local way = if away.Magnitude > 2 then away.Unit else (root.CFrame.LookVector * FLAT).Unit
	local yaw = BogCore.Yaw(way)
	local at = field.WardSpot(landing, GIANT.HALF, BogCore.GIANT_OUTLINE, yaw) or landing

	local seconds = ability.Duration
	Empower.Set(caster.Player, {
		Since = now,
		Until = now + seconds,
		Size = 1,
		Cooldown = ability.EmpoweredCooldown or 0.35,
		Passives = nil,
		Kinds = { SpitterPod = true } :: { [TData.TAbilityKind]: true },
	})

	local mended = {}
	for _, pod in Pods.Of(caster.Player, mine) do
		if not pod.WardId or pod.IsGiant then continue end
		Pods.Restore(pod)
		mended[#mended + 1] = pod.Id
	end
	ServerNetworkAbilities.OvergrowthStarted.FireAll(caster.InstanceId, seconds, mended)
	local giant = Pods.Sprout(caster.Player, caster.InstanceId, ability, at, yaw, now, GIANT.RUMBLE, true)
	local old = active[caster.Player]
	if old and old.Giant then Pods.Remove(old.Giant, false) end
	active[caster.Player] = {
		Until = now + seconds,
		Id = caster.InstanceId,
		Ability = ability,
		Giant = giant,
		SlamAt = now + GIANT.RUMBLE + BogCore.BEATS.EruptSlam,
	}
end

function Overgrowth.IsOut(player: Player): boolean
	return active[player] ~= nil
end

local function finish(player: Player, isQuiet: boolean)
	local state = active[player]
	if not state then return end
	active[player] = nil
	Empower.Set(player, nil)
	local giant = state.Giant
	if giant and Pods.Get(giant.Id) == giant then Pods.Remove(giant, isQuiet) end
	ServerNetworkAbilities.OvergrowthEnded.FireAll(state.Id)
end

function Overgrowth.Step(now: number, _: number, _: number)
	for player, state in active do
		local giant = state.Giant
		if giant and now >= state.SlamAt then
			state.SlamAt = math.huge
			if Pods.Get(giant.Id) == giant then
				local ability = state.Ability
				Pods.Slam(giant, ability.BlastRadius or 10, (ability.Damage or 0) * GIANT.SLAM_SHARE)
			end
		end
		if now >= state.Until then finish(player, false) end
	end
end

function Overgrowth.Clear()
	for player in active do
		finish(player, true)
	end
end

function Overgrowth.PlayerLeft(player: Player)
	active[player] = nil
	Empower.Set(player, nil)
end

-- The giant is a placed thing: it collapses and the ultimate ends with it.
function Overgrowth.Withdraw(player: Player)
	finish(player, false)
end

return Overgrowth :: Types.TKind

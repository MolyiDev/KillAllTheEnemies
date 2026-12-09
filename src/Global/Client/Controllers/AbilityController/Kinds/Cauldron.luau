-- The Cauldron as every client sees it (Utils/cauldronFx): its Witch calling it down (an arm thrown up), its fall and
-- crash, its boil, the monsters it spits out and the teammates it heals, and it sinking away. It bubbles all the while it
-- stands (CauldronLoop, from its landing until it has sunk).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local Workspace = game:GetService("Workspace")
local Network = require(StarterPlayer.StarterPlayerScripts.GlobalClient.Network)
local BodyPoseController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.BodyPoseController)
local GamepadController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.GamepadController)
local cauldronFx = require(script.Parent.Parent.Parent.Parent.Utils.cauldronFx)
local blasts = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.blasts)
local TimeCore = require(ReplicatedStorage.GlobalShared.Core.TimeCore)
local WitchCore = require(ReplicatedStorage.GlobalShared.Core.WitchCore)
local Bodies = require(script.Parent.Parent.Bodies)
local Cues = require(script.Parent.Parent.Cues)
local Local = require(script.Parent.Parent.Local)
local TData = require(ReplicatedStorage.Types.TData)
local Types = require(script.Parent.Parent.Types)

local ServerNetworkAbilities = Network.Server.Abilities

local Tune = table.freeze({
	-- The call: the chest thrown back and the head up as the arm goes up, given back STANCE_SECONDS later.
	CALL_CHEST = 0.24,
	CALL_NOD = 0.32,
	STANCE_SECONDS = 0.45,
	KICK = 2.2,
	-- Its landing shakes the views within LAND_REACH, hardest at LAND_NEAR; the caster's pad buzzes.
	LAND_SHAKE = 2.4,
	LAND_SHAKE_SECONDS = 0.45,
	LAND_NEAR = 14,
	LAND_REACH = 110,
	LAND_BUZZ = 0.6,
	LAND_BUZZ_SECONDS = 0.2,
	-- What its landing kills is thrown out of a blast this far under it.
	BLAST_UNDER = 1.5,
	BLAST_REACH = 9,
	-- A body's chest when its shape is unknown.
	CHEST = 2.5,
})

local Cauldron = {}

-- The casters whose call is given back at an os.clock.
local backsAt: { [Model]: number } = {}
-- Each pot by id: where it was planted, and its bubbling (an Attachment there holding the loop) once it has landed.
local spots: { [number]: Vector3 } = {}
local bubbling: { [number]: Attachment } = {}

local function call(model: Model?)
	if not model then return end
	BodyPoseController.Stance(model, Tune.CALL_CHEST, 0, Tune.CALL_NOD)
	BodyPoseController.Kick(model, Tune.KICK)
	backsAt[model] = os.clock() + Tune.STANCE_SECONDS
end

function Cauldron.CastAhead(_: TData.TAbility, root: BasePart, _: Vector3)
	Cues.PlayOnPart("CauldronCall", root)
	call(Local.Character)
end

function Cauldron.Step(_: number, dt: number)
	local now = os.clock()
	for model, at in backsAt do
		if now < at then continue end
		backsAt[model] = nil
		BodyPoseController.Stance(model, 0, 0, 0)
	end
	cauldronFx.Step(dt, TimeCore.TimeScale)
end

-- The pot planted nearest `at` (its landing reports only where), if it has no bubbling yet.
local function landedId(at: Vector3): number?
	local best, bestDistance = nil, math.huge
	for id, spot in spots do
		local distance = ((spot - at) * Vector3.new(1, 0, 1)).Magnitude
		if bubbling[id] or distance >= bestDistance then continue end
		best, bestDistance = id, distance
	end
	return best
end

-- The landed pot's bubbling, on an Attachment where it stands, until it sinks (CauldronGone).
local function bubble(at: Vector3)
	local id = landedId(at)
	if not id then return end

	local anchor = Instance.new("Attachment")
	anchor.WorldPosition = at
	anchor.Parent = Workspace.Terrain
	bubbling[id] = anchor
	Cues.Loop("CauldronLoop", anchor)
end

cauldronFx.OnLanded = function(at: Vector3)
	Cues.Play("CauldronSlam", at)
	bubble(at)
	blasts.Add(at - Vector3.yAxis * Tune.BLAST_UNDER, Tune.BLAST_REACH)
	Cues.ShakeBy(at, Tune.LAND_SHAKE, Tune.LAND_SHAKE_SECONDS, Tune.LAND_NEAR, Tune.LAND_REACH)
end

cauldronFx.OnPulse = function(at: Vector3)
	Cues.Play("CauldronBoil", at)
end

ServerNetworkAbilities.CauldronPlanted.On(
	function(id: number, casterId: number, at: Vector3, radius: number, seconds: number, drop: number)
		cauldronFx.Plant(id, at, radius, seconds, drop)
		spots[id] = at
		Cues.Play("CauldronFall", at + Vector3.yAxis * WitchCore.Cauldron.DROP_HEIGHT)
		if casterId == Local.Id then
			GamepadController.Rumble(Tune.LAND_BUZZ * 0.5, Tune.LAND_BUZZ_SECONDS)
			return
		end
		local caster = Cues.ModelOf(casterId)
		call(caster)
		local root = if caster then caster:FindFirstChild("HumanoidRootPart") else nil
		if root and root:IsA("BasePart") then Cues.PlayOnPart("CauldronCall", root) end
	end
)

ServerNetworkAbilities.CauldronBoiled.On(function(_: number, ids: { number })
	local chests = {}
	for _, id in ids do
		local frame = Bodies.GetCFrame(id)
		if not frame then continue end
		local shape = Bodies.Shape(id)
		chests[#chests + 1] = frame.Position + Vector3.yAxis * (if shape then shape.x else Tune.CHEST)
	end
	cauldronFx.Boiled(chests)
	if chests[1] then Cues.Play("CauldronSpit", chests[1]) end
end)

ServerNetworkAbilities.CauldronHealed.On(function(_: number, ids: { number }, tops: { Vector3 })
	local roots = {}
	for _, id in ids do
		local model = Cues.ModelOf(id)
		local root = if model then model:FindFirstChild("HumanoidRootPart") else nil
		if root and root:IsA("BasePart") then roots[#roots + 1] = root end
	end
	cauldronFx.Healed(roots)
	cauldronFx.Mended(tops)
end)

-- Its time out: it sinks over SINK seconds, and its bubbling goes down with it.
ServerNetworkAbilities.CauldronGone.On(function(id: number)
	cauldronFx.Gone(id)
	local spot = spots[id]
	spots[id] = nil
	if spot then Cues.Play("CauldronSink", spot) end
	local anchor = bubbling[id]
	bubbling[id] = nil
	if not anchor then return end
	local sound = anchor:FindFirstChildOfClass("Sound")
	if sound then
		Cues.FadeOut(sound, WitchCore.Cauldron.SINK, anchor)
	else
		anchor:Destroy()
	end
end)

return Cauldron :: Types.TKind

-- What is done to a player's body for a while, drawn by every client on each: GIANT and TINY (their size), SUPER SPEED and
-- OVERPOWERED (what trails off them), and LAUNCH, which only their own client can do to them.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local GlobalClient = Players.LocalPlayer.PlayerScripts.GlobalClient
local bodyPull = require(GlobalClient.Utils.bodyPull)
local bodyScale = require(GlobalClient.Utils.bodyScale)
local fovPunch = require(GlobalClient.Utils.fovPunch)
local fxBudget = require(GlobalClient.Utils.fxBudget)
local houseFire = require(GlobalClient.Utils.houseFire)
local voxels = require(GlobalClient.Utils.voxels)
local Motion = require(game:GetService("StarterPlayer").StarterPlayerScripts.GlobalClient.UI.Motion)
local AbuseCore = require(ReplicatedStorage.GlobalShared.Core.AbuseCore)
local SoundsCore = require(ReplicatedStorage.GlobalShared.Core.SoundsCore)
local Types = require(script.Parent.Types)

local Tune = table.freeze({
	GROW = 0.7,
	SHRINK_BACK = 0.45,
	-- The size is written again once it has moved STEP and STEP_SECONDS have passed: each write walks the whole body and
	-- draws it all again (performance/17). GIANT's spring starts at 9 times its own size a second, so a 60 fps screen
	-- still writes it every frame there, and a 144 or 240 Hz one as often as that, not every frame (22 to 25 writes a
	-- grow, not 39 to 45). STEP_SECONDS is a tenth under a 60 fps frame: at 1/60 exactly, every frame a hair short
	-- skipped its write.
	STEP = 0.03,
	STEP_SECONDS = 0.9 / 60,
	PUFF = 26,
	TRAIL = 0.45,
	SPARKS = 22,
	SPARK_SECONDS = 1,
	-- LAUNCH: the room kept under a ceiling, the smoke it leaves and how far the view opens on the way up.
	HEAD_ROOM = 8,
	SMOKE_SECONDS = 1.1,
	SMOKE = 60,
	FOV = 16,
	FOV_SECONDS = 0.25,
	-- It is over once they stand again, and never later than this.
	LONGEST = 9,
})

local Bodies = {}

local function rootOf(character: Model?): BasePart?
	local root = if character then character:FindFirstChild("HumanoidRootPart") else nil
	return if root and root:IsA("BasePart") then root else nil
end

-- Square pixels thrown once off `at`, in `color`.
local function puff(root: BasePart, color: Color3, count: number, speed: number)
	local attachment = Instance.new("Attachment")
	attachment.Parent = root
	local emitter = Instance.new("ParticleEmitter")
	emitter.Texture = houseFire.Sprites.BLOCK
	voxels.Dress(emitter)
	emitter.Color = ColorSequence.new(color:Lerp(Color3.new(1, 1, 1), 0.5), color)
	emitter.Size = NumberSequence.new(0.55, 0)
	emitter.Lifetime = NumberRange.new(0.4, 0.8)
	emitter.Speed = NumberRange.new(speed * 0.4, speed)
	emitter.SpreadAngle = Vector2.new(180, 180)
	emitter.Drag = 4
	emitter.LightEmission = 0.4
	emitter.LightInfluence = 0
	emitter.Enabled = false
	emitter.Parent = attachment
	fxBudget.Emit(emitter, count, root.Position)
	task.delay(1.2, attachment.Destroy, attachment)
end

-- ============================== Size ==============================

-- A body on its way to a size: times its own (the class's), from what it was drawn at.
-- `WrittenAt`: when it was last drawn at a new size; `IsGrowing`: its held tools kept in for it (bodyScale.Growing).
type TGrowth = {
	Character: Model,
	Base: number,
	From: number,
	To: number,
	At: number,
	Seconds: number,
	Drawn: number,
	WrittenAt: number,
	IsGrowing: boolean,
}

-- Every body not at its own size, whichever of GIANT and TINY has it: one goes straight into the other, and each body's own
-- size is read once, before either.
local growths: { [Player]: TGrowth } = {}

local function aim(player: Player, character: Model, to: number, seconds: number)
	local before = growths[player]
	local current = if before and before.Character == character then before else nil
	if before and not current and before.IsGrowing then bodyScale.Growing(before.Character, false) end
	bodyScale.Growing(character, true)
	growths[player] = {
		Character = character,
		Base = if current then current.Base else character:GetScale(),
		From = if current then current.Drawn else 1,
		To = to,
		At = os.clock(),
		Seconds = seconds,
		Drawn = if current then current.Drawn else 1,
		WrittenAt = if current then current.WrittenAt else -math.huge,
		IsGrowing = true,
	}
end

-- Draws every body where its growth is at `now`. Returns whether any is still off its own size.
local function stepSizes(now: number): boolean
	for player, growth in growths do
		if not growth.Character.Parent then
			if growth.IsGrowing then bodyScale.Growing(growth.Character, false) end
			growths[player] = nil
			continue
		end
		local t = math.clamp((now - growth.At) / growth.Seconds, 0, 1)
		local isDone = t >= 1
		local drawn = if isDone then growth.To else growth.From + (growth.To - growth.From) * Motion.OutBack(t)
		local isDue = math.abs(drawn - growth.Drawn) > Tune.STEP and now - growth.WrittenAt >= Tune.STEP_SECONDS
		if growth.Drawn ~= drawn and (isDone or isDue) then
			local root = rootOf(growth.Character)
			local tall = if root then root.Size.Y else 0
			bodyScale.Set(growth.Character, growth.Base * drawn)
			-- It grows from its middle: their own client stands it on the floor again.
			if root and player == Players.LocalPlayer and root.Size.Y > tall then
				root.CFrame += Vector3.new(0, (root.Size.Y - tall) * 1.5, 0)
			end
			growth.Drawn = drawn
			growth.WrittenAt = now
		end
		if isDone and growth.IsGrowing then
			growth.IsGrowing = false
			bodyScale.Growing(growth.Character, false)
		end
		if isDone and growth.To == 1 then growths[player] = nil end
	end

	return next(growths) ~= nil
end

-- GIANT or TINY: each of their players' bodies at `size` times its own.
function Bodies.Size(size: number): Types.TEffect
	local effect = {}

	local function begin(player: Player, character: Model)
		local root = rootOf(character)
		if not root then return end
		aim(player, character, size, Tune.GROW)
		puff(root, if size > 1 then Color3.fromRGB(230, 60, 72) else Color3.fromRGB(58, 140, 255), Tune.PUFF, 30)
		SoundsCore.PlayNamedOnPart("Guns.Boulder", "Grow", root)
	end

	function effect.Start(start: Types.TStart)
		for _, player in start.Players do
			local growth = growths[player]
			local character = player.Character
			if not character or (growth and growth.Character == character and growth.To == size) then continue end
			begin(player, character)
		end
	end

	function effect.Stop()
		for player, growth in growths do
			if growth.To ~= size or not growth.Character.Parent then continue end
			aim(player, growth.Character, 1, Tune.SHRINK_BACK)
			local root = rootOf(growth.Character)
			if root then puff(root, Color3.fromRGB(226, 222, 255), Tune.PUFF, 20) end
		end
	end

	effect.BodyAdded = begin
	effect.Step = stepSizes

	return effect
end

-- ============================== What trails off them ==============================

-- SUPER SPEED's streaks, or OVERPOWERED's sparks, on each of their players. Taken off, they stop and what they already
-- drew lives out its `linger` seconds before they go.
local function marks(
	dress: (root: BasePart) -> { Instance },
	linger: number,
	onSelf: ((isOn: boolean) -> ())?
): Types.TEffect
	local effect = {}
	local worn: { [Player]: { Instance } } = {}
	local dying: { { Instances: { Instance }, Until: number } } = {}

	local function undress(player: Player)
		local instances = worn[player]
		if not instances then return end
		worn[player] = nil
		for _, instance in instances do
			-- Each class narrowed alone: the type checker writes no property of a union.
			-- selene: allow(if_same_then_else)
			if instance:IsA("Trail") then
				instance.Enabled = false
			elseif instance:IsA("ParticleEmitter") then
				instance.Enabled = false
			end
		end
		table.insert(dying, { Instances = instances, Until = os.clock() + linger })
	end

	local function begin(player: Player, character: Model)
		undress(player)
		local root = rootOf(character)
		if root then worn[player] = dress(root) end
		if player == Players.LocalPlayer and onSelf then onSelf(true) end
	end

	function effect.Start(start: Types.TStart)
		for _, player in start.Players do
			if worn[player] or not player.Character then continue end
			begin(player, player.Character)
			local root = rootOf(player.Character)
			if root then SoundsCore.PlayNamedOnPart("Upgrades", "LevelUp", root) end
		end
	end

	function effect.Stop()
		for player in table.clone(worn) do
			undress(player)
		end
		if onSelf then onSelf(false) end
	end

	effect.BodyAdded = begin

	function effect.Step(now: number): boolean
		for index = #dying, 1, -1 do
			local each = dying[index]
			if now < each.Until then continue end
			for _, instance in each.Instances do
				instance:Destroy()
			end
			table.remove(dying, index)
		end

		return #dying > 0
	end

	return effect
end

function Bodies.Speed(): Types.TEffect
	return marks(
		function(root: BasePart): { Instance }
			local made = {}
			for index, side in { -0.9, 0.9 } do
				local top, bottom = Instance.new("Attachment"), Instance.new("Attachment")
				top.Position = Vector3.new(side * root.Size.X / 2, root.Size.Y * 0.4, 0.4)
				bottom.Position = Vector3.new(side * root.Size.X / 2, -root.Size.Y * 1.1, 0.4)
				top.Parent, bottom.Parent = root, root
				local trail = Instance.new("Trail")
				trail.Attachment0 = top
				trail.Attachment1 = bottom
				trail.Lifetime = Tune.TRAIL
				trail.MinLength = 0.2
				trail.LightEmission = 0.7
				trail.LightInfluence = 0
				trail.FaceCamera = false
				trail.Color = if index == 1
					then ColorSequence.new(Color3.fromRGB(51, 217, 128), Color3.fromRGB(80, 205, 255))
					else ColorSequence.new(Color3.fromRGB(255, 193, 59), Color3.fromRGB(51, 217, 128))
				trail.Transparency = NumberSequence.new(0.35, 1)
				trail.Parent = root
				table.move({ top, bottom, trail }, 1, 3, #made + 1, made)
			end
			return made
		end,
		Tune.TRAIL,
		function(isOn: boolean)
			bodyPull.SetWalk(if isOn then AbuseCore.SPEED else 1)
			fovPunch.Hold("AbuseSpeed", if isOn then 8 else 0, 0.3)
		end
	)
end

function Bodies.Power(): Types.TEffect
	return marks(function(root: BasePart): { Instance }
		local emitter = Instance.new("ParticleEmitter")
		emitter.Texture = houseFire.Sprites.BLOCK
		voxels.Dress(emitter)
		emitter.Color = ColorSequence.new(Color3.fromRGB(255, 243, 176), Color3.fromRGB(255, 140, 30))
		emitter.Size = NumberSequence.new(0.35, 0)
		emitter.Lifetime = NumberRange.new(0.6, Tune.SPARK_SECONDS)
		emitter.Speed = NumberRange.new(3, 7)
		emitter.SpreadAngle = Vector2.new(25, 25)
		emitter.Acceleration = Vector3.new(0, 8, 0)
		emitter.LightEmission = 0.8
		emitter.LightInfluence = 0
		emitter.Rate = Tune.SPARKS * fxBudget.Scale()
		emitter.Parent = root
		return { emitter }
	end, Tune.SPARK_SECONDS)
end

-- ============================== Launch ==============================

-- Straight up and down again: nobody walks until they stand, so they come down where they stood and never on a roof.
local function fly(character: Model, root: BasePart)
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if not humanoid or root.Anchored then return end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { character }
	local gravity = Workspace.Gravity
	local speed = AbuseCore.LAUNCH_SPEED * math.sqrt(math.min(gravity / 196.2, 1))
	local top = speed * speed / (2 * gravity)
	local roof = Workspace:Raycast(root.Position, Vector3.new(0, top + Tune.HEAD_ROOM, 0), params)
	if roof then speed = math.sqrt(2 * gravity * math.max(roof.Distance - Tune.HEAD_ROOM, 4)) end

	-- Launched again in the air, they walk as they did before the first.
	local walk = if bodyPull.Walk > 0 then bodyPull.Walk else 1
	bodyPull.SetWalk(0)
	humanoid:ChangeState(Enum.HumanoidStateType.Freefall)
	root.AssemblyLinearVelocity = Vector3.new(0, speed, 0)
	fovPunch.Hold("AbuseLaunch", Tune.FOV, Tune.FOV_SECONDS)
	local startedAt = os.clock()
	local rises = speed / gravity
	task.wait(rises)
	fovPunch.Hold("AbuseLaunch", 0, 0.5)
	while character.Parent and os.clock() - startedAt < Tune.LONGEST do
		task.wait()
		if humanoid.FloorMaterial ~= Enum.Material.Air then break end
	end
	-- Unless something else set it meanwhile.
	if bodyPull.Walk == 0 then bodyPull.SetWalk(walk) end
end

-- `player` fired into the sky: the smoke and the bang on every client, the flight on their own.
function Bodies.Launch(player: Player)
	local character = player.Character
	local root = rootOf(character)
	if not character or not root then return end
	SoundsCore.PlayNamedOnPart("Guns", "RocketLauncher", root)
	puff(root, Color3.fromRGB(255, 140, 30), Tune.PUFF, 40)
	local smoke = Instance.new("ParticleEmitter")
	smoke.Texture = houseFire.Sprites.BLOCK
	voxels.Dress(smoke)
	smoke.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 243, 176)),
		ColorSequenceKeypoint.new(0.15, Color3.fromRGB(255, 140, 30)),
		ColorSequenceKeypoint.new(0.4, Color3.fromRGB(120, 110, 130)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(60, 52, 70)),
	})
	smoke.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1.2),
		NumberSequenceKeypoint.new(0.3, 2),
		NumberSequenceKeypoint.new(1, 0),
	})
	smoke.Lifetime = NumberRange.new(0.8, 1.5)
	smoke.Speed = NumberRange.new(4, 10)
	smoke.EmissionDirection = Enum.NormalId.Bottom
	smoke.SpreadAngle = Vector2.new(22, 22)
	smoke.LightInfluence = 0.3
	smoke.Rate = Tune.SMOKE * fxBudget.Scale()
	smoke.Parent = root
	task.delay(Tune.SMOKE_SECONDS, function()
		smoke.Enabled = false
		task.wait(1.6)
		smoke:Destroy()
	end)
	if player == Players.LocalPlayer then task.spawn(fly, character, root) end
end

return Bodies

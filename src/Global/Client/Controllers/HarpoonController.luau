-- The Harpoon Gun's shots in every hand, in the match and the lobby's range (PlanWeapons.md, tier 4's Epic): carried
-- as a rifle (its hold is the guns', so ViewmodelController and BodyPoseController hold it as one), each shot drawn by
-- Client/Utils/harpoonFx and its own harpoon and reel worked by Client/Utils/harpoonAction. The shooter's own shot is
-- drawn as they fire (WeaponController's SpellCasters.Harpoon), flying down the line this client works out, and takes
-- the server's word (Weapons.Harpooned: where it really stops, the bodies on its line) when it comes; everyone else's
-- is drawn from that word alone. What it hits and carries is the server's (WeaponService's Spells/Harpoon,
-- RangeService), on HarpoonCore's beats, so a body is thrown onto the shaft and the slam lands as they are dealt. The
-- view answers: a jolt for each body the shooter's own harpoon goes through, a shake for every slam by how near it is.
-- One harpoon is out at a time: the trigger waits until the last is home (WeaponController's SpellReady). Its sounds
-- are Client/Utils/harpoonSounds, on harpoonFx's beats.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterPlayer = game:GetService("StarterPlayer")
local Workspace = game:GetService("Workspace")
local Ignis = require(ReplicatedStorage.Packages.Ignis)
local Network = require(StarterPlayer.StarterPlayerScripts.GlobalClient.Network)
local CameraController = require(script.Parent.CameraController)
local GamepadController = require(script.Parent.GamepadController)
local ViewmodelController = require(script.Parent.ViewmodelController)
local WeaponController = require(script.Parent.WeaponController)
local Bodies = require(script.Parent.AbilityController.Bodies)
local harpoonFx = require(script.Parent.Parent.Utils.harpoonFx)
local heldFx = require(script.Parent.Parent.Utils.heldFx)
local harpoonSounds = require(script.Parent.Parent.Utils.harpoonSounds)
local CharacterCore = require(ReplicatedStorage.GlobalShared.Core.CharacterCore)
local GunsCore = require(ReplicatedStorage.GlobalShared.Core.GunsCore)
local HarpoonCore = require(ReplicatedStorage.GlobalShared.Core.HarpoonCore)
local sightCast = require(ReplicatedStorage.GlobalShared.Utils.sightCast)
local Components = require(ReplicatedStorage.GlobalShared.ECS.Components)
local World = require(ReplicatedStorage.GlobalShared.ECS.Worlds.World)
local TData = require(ReplicatedStorage.Types.TData)
local frameLabel = require(StarterPlayer.StarterPlayerScripts.GlobalClient.Utils.frameLabel)

local ServerNetworkWeapons = Network.Server.Weapons
local LocalPlayer = Players.LocalPlayer

local HarpoonController = {}

-- A frame's seconds on the place's clock: the lobby's as they are, the match's scaled by its time scale
-- (WeaponRunController sets it).
HarpoonController.GetDeltaTime = function(dt: number): number
	return dt
end

local Tune = table.freeze({
	-- The shooter's own view as its harpoon goes through a body: a jolt and a buzz.
	THUNK_SHAKE = 0.55,
	THUNK_SECONDS = 0.14,
	THUNK_BUZZ = 0.3,
	-- A slam shakes the view by how near it is: SLAM_SHAKE at its middle (SLAM_PER_BODY more for each body it carried),
	-- falling off with the square of the distance to nothing SLAM_REACH of its reaches out, SLAM_CLOSE as much in
	-- first person, over SLAM_SECONDS. The shooter's own buzzes.
	SLAM_SHAKE = 2.2,
	SLAM_PER_BODY = 0.18,
	SLAM_REACH = 7,
	SLAM_CLOSE = 0.55,
	SLAM_SECONDS = 0.45,
	SLAM_BUZZ = 0.55,
	SLAM_BUZZ_SECONDS = 0.22,
	SHAKE_ROUGHNESS = 0.07,
	-- A shot of the shooter's own the server never answers is let go of after this long.
	PENDING_SECONDS = 3,
})

-- The shooter's own harpoons drawn ahead of the server's word, oldest first, and when each was fired.
local pending: { { Handle: harpoonFx.THandle, At: number } } = {}

-- Where the shooter's own harpoon stops: what the server's cast meets, the lobby's world in the lobby.
local function cast(origin: Vector3, direction: Vector3): (RaycastResult?, number)
	return sightCast(origin, direction, harpoonFx.CastParams())
end

local function toolMuzzle(tool: Tool?): Attachment?
	local handle = if tool then tool:FindFirstChild("Handle") else nil
	local muzzle = if handle then handle:FindFirstChild("Muzzle") else nil
	return if muzzle and muzzle:IsA("Attachment") then muzzle else nil
end

-- The muzzle the shooter sees their harpoon leave: first person's copy's while it is drawn, else the tool's.
local function ownMuzzle(tool: Tool?): () -> Attachment?
	return function()
		return ViewmodelController.GetMuzzle() or toolMuzzle(tool)
	end
end

-- How big first person's copy is against the held tool, by how far each one's muzzle is from its Handle.
local function nearScale(tool: Tool?): number
	local held = toolMuzzle(tool)
	local close = ViewmodelController.GetMuzzle()
	if not held or not close or held.Position.Magnitude < 1e-3 then return 1 end
	return math.clamp(close.Position.Magnitude / held.Position.Magnitude, 0.1, 1)
end

-- A shot of the shooter's own (WeaponController's SpellCasters): drawn now down the line this client works out,
-- the bodies on it to come with the server's word. Everyone else's is drawn from that word.
local function fire(gun: TData.TGun, shooter: Model, target: Vector3, _: number, isOwn: boolean)
	if not isOwn then return end
	local root = shooter:FindFirstChild("HumanoidRootPart")
	if not root or not root:IsA("BasePart") then return end
	local tool = shooter:FindFirstChildOfClass("Tool")
	local origin = root.Position + Vector3.yAxis * GunsCore.Tune.EYE_HEIGHT
	local way, stop = HarpoonCore.Line(origin, target, gun.Range, cast)
	local handle = harpoonFx.Fire({
		Holder = shooter,
		Tool = tool,
		Gun = gun,
		IsOwn = true,
		Muzzle = ownMuzzle(tool),
		NearScale = if ViewmodelController.IsActive then nearScale(tool) else 1,
		Origin = origin,
		Way = way,
		Stop = stop,
		Ids = {},
		Alongs = {},
	})
	pending[#pending + 1] = { Handle = handle, At = os.clock() }
end

local function thunked(at: Vector3, isOwn: boolean)
	harpoonSounds.Thunk(at)
	if not isOwn then return end
	CameraController.Shake(Tune.THUNK_SHAKE, Tune.SHAKE_ROUGHNESS, Tune.THUNK_SECONDS)
	GamepadController.Rumble(Tune.THUNK_BUZZ, Tune.THUNK_SECONDS)
end

local function slammed(at: Vector3, radius: number, carried: number, isOwn: boolean)
	harpoonSounds.Slam(at, carried)
	local distance = (Workspace.CurrentCamera.CFrame.Position - at).Magnitude
	local share = 1 - distance / (radius * Tune.SLAM_REACH)
	if share > 0 then
		local shake = (Tune.SLAM_SHAKE + Tune.SLAM_PER_BODY * carried) * share * share
		if ViewmodelController.IsActive then
			shake *= Tune.SLAM_CLOSE
		end
		CameraController.Shake(shake, Tune.SHAKE_ROUGHNESS, Tune.SLAM_SECONDS)
	end
	if isOwn then GamepadController.Rumble(Tune.SLAM_BUZZ, Tune.SLAM_BUZZ_SECONDS) end
end

local function render(frameDt: number)
	local dt = HarpoonController.GetDeltaTime(frameDt)
	harpoonFx.Step(if frameDt > 0 then dt / frameDt else 1)
	local now = os.clock()
	harpoonSounds.Step(now)
	for index = #pending, 1, -1 do
		if now - pending[index].At > Tune.PENDING_SECONDS then table.remove(pending, index) end
	end
end

HarpoonController.OnCharacterRemoving = function(character: Model)
	harpoonFx.Drop(character)
end

HarpoonController.OnStart = function()
	WeaponController.SpellCasters.Harpoon = fire
	-- One harpoon out at a time: the next shot waits until the last is home, as the server does.
	WeaponController.SpellReady.Harpoon = function(): boolean
		local character = LocalPlayer.Character
		return character == nil or heldFx.Now() >= harpoonFx.HomeAt(character)
	end
	harpoonFx.Bodies = {
		GetCFrame = function(id: number): CFrame?
			return Bodies.GetCFrame(id)
		end,
		Shape = function(id: number): (vector?, boolean)
			return Bodies.Shape(id)
		end,
		Drive = function(id: number, driver: (() -> CFrame?)?)
			Bodies.Drive(id, driver)
		end,
	}
	harpoonFx.OnThunk = thunked
	harpoonFx.OnSlam = slammed
	harpoonFx.OnLaunch = harpoonSounds.Launch
	harpoonFx.OnDrag = harpoonSounds.Drag
	harpoonFx.OnBite = harpoonSounds.Bite
	harpoonFx.OnRip = harpoonSounds.Rip
	harpoonFx.OnSeat = harpoonSounds.Seat
	harpoonFx.OnFinish = harpoonSounds.Finish

	ServerNetworkWeapons.Harpooned.On(
		function(
			characterId: number,
			_: number,
			origin: Vector3,
			way: Vector3,
			stop: number,
			ids: { number },
			alongs: { number }
		)
			local entity = CharacterCore.GetCharacterByInstanceId(characterId)
			local model = if entity then World:get(entity, Components.Model) :: Model? else nil
			if not model then return end
			if model == LocalPlayer.Character then
				local oldest = table.remove(pending, 1)
				if oldest then harpoonFx.Confirm(oldest.Handle, origin, way, stop, ids, alongs) end
				return
			end

			local tool = model:FindFirstChildOfClass("Tool")
			local held = if tool then GunsCore.FromToolName(tool.Name) else nil
			if not held or held.Spell ~= "Harpoon" then return end
			harpoonFx.Fire({
				Holder = model,
				Tool = tool,
				Gun = held,
				IsOwn = false,
				Muzzle = function()
					return toolMuzzle(tool)
				end,
				NearScale = 1,
				Origin = origin,
				Way = way,
				Stop = stop,
				Ids = ids,
				Alongs = alongs,
			})
		end
	)

	-- After the camera's and WeaponController's PreRender: the view, the aim and the held gun are this frame's.
	RunService.PreRender:Connect(frameLabel("HarpoonController", render))
end

return Ignis.Register(HarpoonController)

-- The Electric Guitar in every hand, in the match and the lobby's range (PlanWeapons.md, the tier 3 Mythic): slung
-- across the body, the left hand on the neck and the right over the strings (Client/Utils/guitarMotion), and every strum
-- drawn (Client/Utils/guitarFx): the pick crosses the strings and sparks fly off them, the guitar jolts, its strings
-- shiver (the model's own piece, on its Weld), its outline flashes, the fretting hand changes chord and the head bangs;
-- the wave runs out in the cone down the aim from the holder's feet as the server's front does (WeaponService's
-- Spells/Strum, RangeService), the pyro's charge fills the inlays from the body up the neck, a cell a strum, and on the
-- pyro its arc of fire rolls out over the cone on the server's beat, its jets bursting row by row as it passes, each
-- throwing what it kills out of it burning (Utils/blasts).
-- Every body a holder's strum hits throws a note and a zap (targetHits). The strums come from WeaponController
-- (SpellCasters.Strum), own and others', with the server's count, so every client knows which is the pyro. In first
-- person ViewmodelController draws it, posed from here (Posers.Guitar), its copy following the held tool's Welds,
-- transparency and glow. Both arms, the grip and the head are written after the Animator, on each client, for every
-- guitar it sees. Its sounds are Utils/guitarSounds', played on the same beats.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")
local Ignis = require(ReplicatedStorage.Packages.Ignis)
local CameraController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.CameraController)
local ViewmodelController = require(script.Parent.ViewmodelController)
local WeaponController = require(script.Parent.WeaponController)
local blasts = require(script.Parent.Parent.Utils.blasts)
local guitarFx = require(script.Parent.Parent.Utils.guitarFx)
local guitarMotion = require(script.Parent.Parent.Utils.guitarMotion)
local guitarSounds = require(script.Parent.Parent.Utils.guitarSounds)
local bodyFit = require(script.Parent.Parent.Utils.bodyFit)
local jointWrites = require(script.Parent.Parent.Utils.jointWrites)
local gunGrips = require(script.Parent.Parent.Utils.gunGrips)
local wornEquipment = require(script.Parent.Parent.Utils.wornEquipment)
local kitLayers = require(script.Parent.Parent.Utils.kitLayers)
local wholeTool = require(script.Parent.Parent.Utils.wholeTool)
local wornLooks = require(script.Parent.Parent.Utils.wornLooks)
local targetHits = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.targetHits)
local CharacterCore = require(ReplicatedStorage.GlobalShared.Core.CharacterCore)
local GuitarCore = require(ReplicatedStorage.GlobalShared.Core.GuitarCore)
local GunsCore = require(ReplicatedStorage.GlobalShared.Core.GunsCore)
local sightCast = require(ReplicatedStorage.GlobalShared.Utils.sightCast)
local Components = require(ReplicatedStorage.GlobalShared.ECS.Components)
local World = require(ReplicatedStorage.GlobalShared.ECS.Worlds.World)
local TData = require(ReplicatedStorage.Types.TData)
local frameLabel = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.frameLabel)

local LocalPlayer = Players.LocalPlayer
local RELEASE = GuitarCore.Tune.STRUM_RELEASE
local JET_LEAD = guitarSounds.Tune.JET_LEAD
local MOTION_TUNE = guitarMotion.Tune
local FLAT = Vector3.new(1, 0, 1)

local GuitarController = {}

-- A frame's seconds on the place's clock: the lobby's as they are, the match's scaled by its time scale
-- (WeaponRunController sets it).
GuitarController.GetDeltaTime = function(dt: number): number
	return dt
end

local Tune = table.freeze({
	-- The view's answer: a thump a strum and a shake on each row of jets for the holder (half in first person), and
	-- anybody's row within PYRO_SHAKE_REACH studs shaking it by how near.
	STRUM_SHAKE = 0.1,
	JET_SHAKE = 0.6,
	PYRO_SHAKE = 1.2,
	PYRO_SHAKE_REACH = 45,
	SHAKE_CLOSE = 0.5,
	SHAKE_ROUGHNESS = 0.07,
	STRUM_SHAKE_SECONDS = 0.1,
	JET_SHAKE_SECONDS = 0.22,
	-- The outline's glow is written on its surfaces as it moves this much: a write there makes the engine build the whole
	-- body again.
	GLOW_STEP = 0.04,
	-- How far out of the strings' face their sparks and light leave.
	FACE_OUT = 0.12,
	-- A body hit this long after its holder's strum throws a note (the wave is out in about a third of a second, its
	-- message back a round trip later).
	STRUCK_WINDOW = 0.9,
	-- A jet's blast as Utils/blasts keeps it, so what it kills is thrown out of it burning: its middle this far over the
	-- floor, this wide (the rows' jets are about 5 studs apart).
	BLAST_RISE = 1,
	BLAST_RADIUS = 4,
	-- In the holder's own first person a jet nearer its feet than CLOSE_JET is drawn CLOSE_JET_SCALE the size: the
	-- nearest rows burst under the eye, and at full size they buried the view for half a second.
	CLOSE_JET = 10,
	CLOSE_JET_SCALE = 0.5,
})

-- A strum whose pick is still to cross the strings (RELEASE after it, on the motion's clock): its count.
type TPick = { Count: number, At: number }

-- A pyro jet still to burst: where, when on the place's clock, whether it leads its row (its light, shake and sound),
-- whether it is this client's own, its size, and whether its row's sound has started (JET_LEAD before it bursts).
type TJetDue = { At: Vector3, Time: number, IsLead: boolean, IsOwn: boolean, Scale: number, IsSounded: boolean }

type THeld = {
	Character: Model,
	Tool: Tool,
	Handle: BasePart,
	Gun: TData.TGun,
	State: guitarMotion.TState,
	Torso: BasePart?,
	Root: BasePart?,
	Humanoid: Humanoid?,
	RightShoulder: Motor6D?,
	LeftShoulder: Motor6D?,
	Neck: Motor6D?,
	Grip: Weld?,
	Surfaces: { SurfaceAppearance },
	-- The outline's glow this frame, and as last written.
	Glow: number,
	Drawn: number,
	-- The strings' Weld off the Handle and its rest (at the tool's unit size, as every measure of the tool here is:
	-- it is grown with the body that holds it, bodyFit).
	Strings: Weld?,
	StringsRest: CFrame,
	-- The pyro's charge cells by inlay (Charge1 to Charge7), the inlays' and the meter's on the body's back (seen in
	-- first person, where the inlays are not: an unlit one shows its slot painted dark), and how many are lit.
	Cells: { { BasePart } },
	Lit: number,
	-- The strum point (the data's right hand) in the Handle's space, and the fretting hand's off it.
	Palm: Vector3,
	Fret: Vector3,
	-- The model box's middle (its Frame) in the Handle's space, where its fire's boxes are laid out from.
	Middle: Vector3,
	-- How many times an avatar's own size the holder's body is this frame: the motion is keyed for an avatar, and
	-- grown as it is written.
	Scale: number,
	Count: number,
	StrumAt: number,
	Pick: TPick?,
}

local helds: { [Model]: THeld } = {}
-- Every third-person holder this frame, for the arms written after the Animator.
local posed: { [Model]: true } = {}
local jetsDue: { TJetDue } = {}
-- The place's clock the waves and jets run on (GetDeltaTime's).
local clock = 0

-- ================================================================ Building

local function newHeld(character: Model, tool: Tool, gun: TData.TGun): THeld?
	local handle = wholeTool(tool)
	if not handle then return nil end
	local torso = character:FindFirstChild("Torso") :: BasePart?
	local surfaces = {}
	local cells: { { BasePart } } = table.create(GuitarCore.Tune.PYRO_EVERY - 1)
	for row = 1, GuitarCore.Tune.PYRO_EVERY - 1 do
		cells[row] = {}
	end
	for _, descendant in wornLooks.ToolDescendants(tool) do
		if descendant:IsA("SurfaceAppearance") then
			surfaces[#surfaces + 1] = descendant
		elseif descendant:IsA("BasePart") then
			local row = tonumber(string.match(descendant.Name, "^Charge(%d)$"))
			local list = if row then cells[row] else nil
			if not list then continue end
			list[#list + 1] = descendant
		end
	end
	local found = handle:FindFirstChild("Strings")
	local strings = if found and found:IsA("Weld") and found.Part1 then found else nil
	local unit = bodyFit.Unit(tool)
	local grips = gunGrips(gun, handle, tool)
	local model = wornLooks.ModelOf(tool)
	local frame = if model then model:FindFirstChild("Frame", true) else nil
	local middle = if frame and frame:IsA("BasePart")
		then handle.CFrame:PointToObjectSpace(frame.Position) / unit
		else Vector3.zero
	return {
		Character = character,
		Tool = tool,
		Handle = handle,
		Gun = gun,
		State = guitarMotion.New(),
		Torso = torso,
		Root = character:FindFirstChild("HumanoidRootPart") :: BasePart?,
		Humanoid = character:FindFirstChildOfClass("Humanoid"),
		RightShoulder = if torso then torso:FindFirstChild("Right Shoulder") :: Motor6D? else nil,
		LeftShoulder = if torso then torso:FindFirstChild("Left Shoulder") :: Motor6D? else nil,
		Neck = if torso then torso:FindFirstChild("Neck") :: Motor6D? else nil,
		Grip = nil,
		Surfaces = surfaces,
		Glow = -1,
		Drawn = -1,
		Strings = strings,
		StringsRest = if strings then bodyFit.Sized(strings.C0, 1 / unit) else CFrame.identity,
		Cells = cells,
		-- Unset, so the first frame writes every cell (the model builds them unseen).
		Lit = -1,
		Palm = grips.Right / unit,
		Fret = (grips.Left - grips.Right) / unit,
		Middle = middle,
		Scale = 1,
		Count = 0,
		StrumAt = -math.huge,
		Pick = nil,
	}
end

local function setLit(held: THeld, lit: number)
	if lit == held.Lit then return end
	held.Lit = lit
	for row, parts in held.Cells do
		local transparency = if row <= lit then 0 else 1
		for _, part in parts do
			part.Transparency = transparency
		end
	end
end

local function setStrings(held: THeld, across: number)
	local strings = held.Strings
	if not strings or not strings.Parent then return end
	-- The Handle's +Y runs across the strings (buildGunTool's frame: guitarMotion's). Written at the tool's size now: a
	-- Weld written at the size it was measured at stays there as the tool grows.
	local grown = bodyFit.Unit(held.Tool)
	local rest = bodyFit.Sized(held.StringsRest, grown)
	strings.C0 = if across ~= 0 then CFrame.new(0, across * grown, 0) * rest else rest
end

local function drop(character: Model)
	local held = helds[character]
	if not held then return end
	helds[character] = nil
	posed[character] = nil
	-- A tool handed back (a revive, the range) rests: its strings home, its inlays dark.
	setStrings(held, 0)
	setLit(held, 0)
	guitarSounds.Stop(character)
	local neck = held.Neck
	if neck and neck.Parent then neck.Transform = CFrame.identity end
	guitarFx.Drop(character)
end

-- ================================================================ Posing

local function isOwnView(held: THeld): boolean
	return held.Character == LocalPlayer.Character and ViewmodelController.IsActive
end

-- The Handle's frame where the guitar is drawn this frame and its part: first person's copy (`isOwn`), else the held
-- tool's own.
local function drawnHandle(held: THeld, isOwn: boolean): (CFrame?, BasePart?)
	if isOwn then return ViewmodelController.GetHandle(), ViewmodelController.GetHandlePart() end
	return held.Handle.CFrame, held.Handle
end

-- The strings under the strumming hand, +Y out of their face, on the guitar drawn with its Handle at `handle`,
-- `scale` times its unit size (the body's size, or 1 for first person's copy).
local function stringsAt(held: THeld, handle: CFrame, scale: number): CFrame
	local out = handle.XVector
	return kitLayers.Aimed(handle * (held.Palm * scale) + out * (Tune.FACE_OUT * scale), out)
end

-- Written every frame it moves: gunSpin writes the same strength as a gun's heat after each shot.
local function setGlow(held: THeld)
	local glow = guitarMotion.Glow(held.State)
	held.Glow = glow
	if math.abs(glow - held.Drawn) < Tune.GLOW_STEP then return end
	held.Drawn = glow
	for _, surface in held.Surfaces do
		surface.EmissiveStrength = glow
	end
end

local function shake(strength: number, seconds: number)
	local close = if ViewmodelController.IsActive then Tune.SHAKE_CLOSE else 1
	CameraController.Shake(strength * close, Tune.SHAKE_ROUGHNESS, seconds)
end

-- The pick crosses the strings: the sparks off them where the guitar is drawn, and the view's thump.
local function pick(held: THeld, picked: TPick, isOwn: boolean, handle: CFrame)
	local gun = held.Gun
	guitarFx.Strum(stringsAt(held, handle, if isOwn then 1 else held.Scale), picked.Count, isOwn, gun)
	guitarFx.Stoke(held.Character, picked.Count, gun)
	local isPyro = GuitarCore.IsPyro(picked.Count, gun)
	if not isPyro then guitarSounds.Strum(held.Character, picked.Count, handle.Position, held.Handle, gun) end
	if held.Character ~= LocalPlayer.Character then return end
	shake(if isPyro then Tune.PYRO_SHAKE else Tune.STRUM_SHAKE, Tune.STRUM_SHAKE_SECONDS)
end

local function stepHeld(held: THeld, dt: number)
	held.Scale = bodyFit.Of(held.Root)
	local state = held.State
	guitarMotion.Step(state, dt)
	setGlow(held)
	setStrings(held, guitarMotion.Strings(state))
	setLit(held, guitarMotion.Lit(state))

	local isOwn = isOwnView(held)
	posed[held.Character] = if isOwn then nil else true
	local handle, host = drawnHandle(held, isOwn)
	if not handle or not host then return end
	local picked = held.Pick
	if picked and state.Clock >= picked.At then
		held.Pick = nil
		pick(held, picked, isOwn, handle)
	end
	local isDue = guitarMotion.IsPyroDue(state)
	local drawn = if isOwn then 1 else held.Scale
	guitarFx.Held(
		held.Character,
		host,
		held.Middle * drawn,
		stringsAt(held, handle, drawn),
		held.Glow,
		isDue,
		state.Charge,
		isOwn,
		true
	)
end

-- Each jet whose beat has come bursts: its fire, a blast that throws what it kills burning, and on its row's lead the
-- view's answer.
local function stepJets()
	for index = #jetsDue, 1, -1 do
		local jet = jetsDue[index]
		if jet.IsLead and not jet.IsSounded and clock >= jet.Time - JET_LEAD then
			jet.IsSounded = true
			guitarSounds.Jet(jet.At)
		end
		if clock < jet.Time then continue end
		jetsDue[index] = jetsDue[#jetsDue]
		jetsDue[#jetsDue] = nil
		guitarFx.Jet(jet.At, clock, jet.IsLead, jet.Scale)
		blasts.Add(jet.At + Vector3.yAxis * Tune.BLAST_RISE, Tune.BLAST_RADIUS, guitarFx.Burn)
		if not jet.IsLead then continue end
		if jet.IsOwn then
			shake(Tune.JET_SHAKE, Tune.JET_SHAKE_SECONDS)
			continue
		end
		local distance = (Workspace.CurrentCamera.CFrame.Position - jet.At).Magnitude
		local share = 1 - distance / Tune.PYRO_SHAKE_REACH
		if share > 0 then shake(Tune.JET_SHAKE * share * share, Tune.JET_SHAKE_SECONDS) end
	end
end

-- Every character holding a guitar gets one; one whose tool is gone, or whose holder is down, is dropped.
local function track()
	for _, player in Players:GetPlayers() do
		local character = player.Character
		if not character then continue end
		local tool = character:FindFirstChildOfClass("Tool")
		local gun = if tool then GunsCore.FromToolName(tool.Name) else nil
		local held = helds[character]
		if held and held.Tool ~= tool then
			drop(character)
			held = nil
		end
		if not held and tool and gun and gun.Hold == "Guitar" then
			local made = newHeld(character, tool, wornEquipment.Shape(gun, player))
			if made then helds[character] = made end
		end
	end

	for character, held in helds do
		local humanoid = held.Humanoid
		if not character.Parent or not held.Tool.Parent or (humanoid and humanoid.Health <= 0) then drop(character) end
	end
end

local function render(frameDt: number)
	track()
	local dt = GuitarController.GetDeltaTime(frameDt)
	clock += dt
	for _, held in helds do
		stepHeld(held, dt)
	end
	if #jetsDue > 0 then stepJets() end
	guitarFx.Step(clock, dt)
end

-- The arm `shoulder` (its Motor6D) posed as `arm` (the arm part's frame in torso space) over the Animator.
local function setArm(shoulder: Motor6D?, torsoFrame: CFrame, arm: CFrame)
	if not shoulder then return end
	shoulder.Transform = (torsoFrame * shoulder.C0):Inverse() * torsoFrame * arm * shoulder.C1
end

-- After the Animator: the guitar slung across the body through the tool's grip weld, both arms on it (the right
-- strumming, the left on the neck) and the head banging to the strum.
local function animate()
	for character in posed do
		local held = helds[character]
		local torso = if held then held.Torso else nil
		if not held or not torso then continue end
		local state = held.State
		local torsoFrame = torso.CFrame
		-- Worked out for an avatar's own size, grown as it is written.
		local scale = held.Scale
		local strum = guitarMotion.Held(state)
		local rightHand = guitarMotion.StrumHand(state, strum)
		local leftHand = guitarMotion.FretHand(state, strum, held.Fret)
		local rightArm = bodyFit.Sized(guitarMotion.ArmFrame(MOTION_TUNE.RIGHT_SHOULDER, rightHand), scale)
		local leftArm = bodyFit.Sized(guitarMotion.ArmFrame(MOTION_TUNE.LEFT_SHOULDER, leftHand), scale)
		setArm(held.RightShoulder, torsoFrame, rightArm)
		setArm(held.LeftShoulder, torsoFrame, leftArm)
		local neck = held.Neck
		if neck then neck.Transform = CFrame.Angles(guitarMotion.Nod(state), 0, 0) end

		local grip = held.Grip
		if not grip or not grip.Parent then
			local arm = character:FindFirstChild("Right Arm")
			local found = if arm then arm:FindFirstChild("RightGrip") else nil
			grip = if found and found:IsA("Weld") then found else nil
			held.Grip = grip
		end
		if not grip then continue end
		-- In the torso's space, as the arm is.
		jointWrites.Grip(grip, rightArm, bodyFit.Sized(strum, scale) * CFrame.new(-held.Palm * scale))
	end
end

-- ViewmodelController's Poser for "Guitar": the held guitar's Handle and both hands as first person draws them, in the
-- view's space.
local function pose(tool: Tool): (CFrame?, Vector3?, Vector3?)
	local character = tool.Parent
	local held = if character and character:IsA("Model") then helds[character] else nil
	if not held or held.Tool ~= tool then return nil, nil, nil end
	local state = held.State
	local strum = guitarMotion.HeldFirstPerson(state)
	return strum * CFrame.new(-held.Palm),
		guitarMotion.StrumHandFirstPerson(state, strum),
		guitarMotion.FretHand(state, strum, held.Fret)
end

local function cast(origin: Vector3, direction: Vector3): (RaycastResult?, number)
	return sightCast(origin, direction, WeaponController.SightParams)
end

-- Strum number `count` of `gun` by `shooter` toward `target`: its stroke begins, its wave runs out from the holder's
-- feet down the aim now as the server's front does, and on the pyro its arc of fire rolls out behind it, its jets traced
-- along it.
local function strum(gun: TData.TGun, shooter: Model, target: Vector3, count: number, _: boolean)
	local held = helds[shooter]
	if not held then
		local tool = shooter:FindFirstChildOfClass("Tool")
		local made = if tool then newHeld(shooter, tool, gun) else nil
		if not made then return end
		held = made
		helds[shooter] = made
	end
	local root = held.Root
	if not root then return end

	-- A strum caught before the last one's pick crossed lands that one now.
	local waiting = held.Pick
	local isOwn = isOwnView(held)
	if waiting then
		local handle = drawnHandle(held, isOwn)
		held.Pick = nil
		if handle then pick(held, waiting, isOwn, handle) end
	end
	-- From the head as WeaponService shoots (the root's middle and EYE_HEIGHT), the feet under it as Spells/Strum has them.
	local head = root.Position + Vector3.yAxis * GunsCore.Tune.EYE_HEIGHT
	local feet = root.Position - Vector3.yAxis * 3
	local way = GuitarCore.Way(head, target, root.CFrame.LookVector)
	guitarMotion.Strum(held.State, count, gun)
	held.Gun = gun
	held.Count = count
	held.StrumAt = clock
	held.Pick = { Count = count, At = held.State.Clock + RELEASE }
	guitarFx.Wave(feet, way, count, isOwn, clock, gun)
	if not GuitarCore.IsPyro(count, gun) then return end
	guitarSounds.Pyro(shooter, root.Position)
	guitarFx.Fire(feet, way, isOwn, clock, gun)
	local isHolder = shooter == LocalPlayer.Character
	for _, jet in GuitarCore.Jets(feet, way, cast, gun) do
		local isNear = isOwn and ((jet.At - feet) * FLAT).Magnitude < Tune.CLOSE_JET
		jetsDue[#jetsDue + 1] = {
			At = jet.At,
			Time = clock + jet.Time,
			IsLead = jet.IsLead,
			IsOwn = isHolder,
			Scale = if isNear then Tune.CLOSE_JET_SCALE else 1,
			IsSounded = false,
		}
	end
end

-- A blow by character `attackerId` landed on a body whose chest is at `at`: a holder's strum throws a note off it.
local function struck(attackerId: number, at: Vector3, isKill: boolean)
	local entity = CharacterCore.GetCharacterByInstanceId(attackerId)
	local character = if entity then World:get(entity, Components.Model) :: Model? else nil
	local held = if character then helds[character] else nil
	if not held or clock - held.StrumAt > Tune.STRUCK_WINDOW then return end
	guitarFx.Struck(at, isKill)
end

GuitarController.OnCharacterRemoving = function(character: Model)
	drop(character)
end

GuitarController.OnStart = function()
	WeaponController.SpellCasters.Strum = strum
	ViewmodelController.Posers.Guitar = pose
	targetHits.Damaged:Connect(function(_, attackerId: number, _, chest: Vector3)
		struck(attackerId, chest, false)
	end)
	targetHits.Killed:Connect(function(_, killerId: number, _, _, chest: Vector3)
		struck(killerId, chest, true)
	end)
	-- After the camera's and WeaponController's PreRender: the view is this frame's.
	RunService.PreRender:Connect(frameLabel("GuitarController1", render))
	RunService.PreSimulation:Connect(frameLabel("GuitarController2", animate))
end

return Ignis.Register(GuitarController)

-- What the tricks share, a leaf so they never require EquipmentTricksController: their sounds, the camera's shake, the
-- floor, and the glow of the pieces' crystal (their SurfaceAppearances' emissive mask: equipment_models.rbxm writes it
-- at a rest strength, and each trick raises it while it is up and flares it as it goes off).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local BodyPoseController = require(script.Parent.Parent.BodyPoseController)
local CameraController = require(script.Parent.Parent.CameraController)
local EquipmentWearController = require(script.Parent.Parent.EquipmentWearController)
local SoundsCore = require(ReplicatedStorage.GlobalShared.Core.SoundsCore)
local TData = require(ReplicatedStorage.Types.TData)

local Local = {}

-- The local player's root while their body stands, written by EquipmentTricksController.
Local.SelfRoot = nil :: BasePart?

-- A body killed near `at` (its feet), for the Queen's Fangs' silk to be spun round: its middle's frame as it falls, how
-- tall it is, and Release, which takes it away whole once the silk hides it. nil where nothing has a corpse there (it
-- burst, or past the corpse cap). EquipmentTricksController.SetBodyTaker writes it (the match's EnemiesController, the
-- range's RangeController).
export type TBody = { Frame: () -> CFrame, Height: number, Release: () -> () }
Local.TakeBody = nil :: ((at: Vector3) -> TBody?)?

local Tune = table.freeze({
	-- Where the tricks' sounds live (Sounds.Equipment.Tyrant, Sounds.Equipment.Brood).
	SOUNDS = "Equipment.Tyrant",
	BROOD_SOUNDS = "Equipment.Brood",
	-- The camera this near its own head is in first person.
	FIRST_PERSON = 1.5,
	-- A shake is felt whole this near the local body, nothing this far.
	NEAR = 14,
	FAR = 90,
	-- Swings a shake makes over its seconds (BossController's).
	SWINGS = 3,
	-- A glow settles back toward its level this fast (a share a second), and pulses this many times a second while
	-- held.
	SETTLE = 6,
	PULSE_HZ = 1.6,
})

-- One SurfaceAppearance's glow: its strength at rest (as the model file has it), a level it is held at (nil: rest), how
-- much that level pulses, and a flare on top easing out.
type TGlow = {
	Rest: number,
	Hold: number?,
	Pulse: number,
	Level: number,
	FlarePeak: number,
	FlareAt: number,
	FlareSeconds: number,
}

-- By handle, never by appearance: a repaint (lookPaint) swaps the appearance a handle wears, and the glow goes on in
-- whichever it wears now.
local glows: { [BasePart]: TGlow } = {}

-- The moving parts of what `character` wears jolted as a trick goes off (EquipmentWearController's Joints: a stomp
-- slams the tail and snaps the jaw, a roar opens the jaw for `seconds` and lashes the tail).
function Local.Jolt(character: Model, jolt: "Stomp" | "Roar" | "ShieldBurst" | "ShieldGrown", seconds: number?)
	EquipmentWearController.Jolt(character, jolt, seconds)
end

-- What a trick has each wearer's head do (BodyPoseController.HeadOf): a point it turns toward, how much, and a nod.
function Local.SetHeadOf(headOf: (model: Model) -> (Vector3?, number, number))
	BodyPoseController.HeadOf = headOf
end

-- `character`'s body roars for a breath of `seconds`: the chest thrown back, the head rearing and shaking (roarPose).
function Local.Roar(character: Model, seconds: number)
	BodyPoseController.Roar(character, seconds)
end

-- A leg of `character`'s Spider Legs stabs at `target`: false when no leg is drawn to.
function Local.Stab(character: Model, target: Vector3): boolean
	return EquipmentWearController.Stab(character, target)
end

-- `character`'s legs rear and slam, the abdomen and fangs with them.
function Local.Impale(character: Model)
	EquipmentWearController.Impale(character)
end

-- A leg of `character`'s Spider Legs spears what is at `target` and holds it where `point` answers (world points each
-- frame; nil lets go). Returns the leg's side (1 right, -1 left) and the attachment at its blade's tip, or nil with
-- no leg drawn.
function Local.Skewer(character: Model, target: Vector3, point: () -> Vector3?): (number?, Attachment?)
	return EquipmentWearController.Skewer(character, target, point)
end

-- Whether `character` is drawn wearing the Spider Legs.
function Local.HasLegs(character: Model): boolean
	return EquipmentWearController.HasLegs(character)
end

-- `character`'s fangs spread and snap `seconds` later.
function Local.Bite(character: Model, seconds: number)
	EquipmentWearController.Bite(character, seconds)
end

-- `character`'s blade points now, into `into`.
function Local.Blades(character: Model, into: { Vector3 }): { Vector3 }
	return EquipmentWearController.Blades(character, into)
end

function Local.Hunger(character: Model, share: number)
	EquipmentWearController.Hunger(character, share)
end

function Local.Spin(character: Model)
	EquipmentWearController.Spin(character)
end

-- Plays the Brood set's cue `name` (Sounds.Equipment.Brood) at `at`.
function Local.PlayBrood(name: string, at: Vector3)
	SoundsCore.PlayWorldNamed(Tune.BROOD_SOUNDS, name, at)
end

-- The colour `character`'s piece doing `trick` has its glow painted, which its effects are thrown in (the kits'
-- Painted); nil for its own.
function Local.GlowOf(character: Model, trick: TData.TEquipmentTrick): Color3?
	return EquipmentWearController.GlowOf(character, trick)
end

-- The characters drawn wearing the piece that does `trick`, into `into`.
function Local.Wearing(trick: TData.TEquipmentTrick, into: { Model }): { Model }
	return EquipmentWearController.Wearing(trick, into)
end

-- The handles of `character`'s piece doing `trick`, by the accessory each is (a leg's "Left Leg").
function Local.HandlesOf(character: Model, trick: TData.TEquipmentTrick): { [string]: BasePart }
	local found = {}
	for _, surface in EquipmentWearController.SurfacesOf(character, trick) do
		local handle = surface.Parent
		local accessory = if handle then handle.Parent else nil
		if handle and accessory and handle:IsA("BasePart") then found[accessory.Name] = handle end
	end

	return found
end

-- Whether `character` is the local player's own, seen in first person (the camera in its head): a piece's own bursts
-- are drawn small there, beside the eye.
function Local.IsFirstPerson(character: Model): boolean
	if character ~= Players.LocalPlayer.Character then return false end
	local head = character:FindFirstChild("Head")
	if not head or not head:IsA("BasePart") then return false end
	return (Workspace.CurrentCamera.CFrame.Position - head.Position).Magnitude < Tune.FIRST_PERSON
end

-- Plays the trick's cue `name` at `at`: for what happens at a place and rings no longer than a body could move off it.
function Local.Play(name: string, at: Vector3)
	SoundsCore.PlayWorldNamed(Tune.SOUNDS, name, at)
end

-- Plays the trick's cue `name` riding `part`: a cue copied to a point stays there while its wearer runs on and slides
-- into one ear (Sounds.md, "Where a one-shot is heard from").
function Local.PlayOn(name: string, part: BasePart)
	SoundsCore.PlayNamedOnPart(Tune.SOUNDS, name, part)
end

-- How strongly a blow at `at` is felt by the local body: 1 near, 0 far.
local function felt(at: Vector3): number
	local root = Local.SelfRoot
	local from = if root then root.Position else Workspace.CurrentCamera.CFrame.Position
	local distance = (from - at).Magnitude
	if distance <= Tune.NEAR then return 1 end
	local left = 1 - (distance - Tune.NEAR) / (Tune.FAR - Tune.NEAR)
	return if left > 0 then left * left else 0
end

-- The view shaken by `at` as `preset` says ({ magnitude, seconds }), as hard as it is felt there, `scale` times that.
function Local.Shake(at: Vector3, preset: { number }, scale: number?)
	local share = felt(at) * (scale or 1)
	if share <= 0 then return end
	local seconds = preset[2]
	CameraController.Shake(preset[1] * share, 4 * seconds / Tune.SWINGS, seconds)
end

-- The glow of the handle `surface` is on; nil for one on no handle. Its rest is read the first time, while no glow of
-- ours is on it.
local function glowOf(surface: SurfaceAppearance): TGlow?
	local handle = surface.Parent
	if not handle or not handle:IsA("BasePart") then return nil end
	local glow = glows[handle]
	if glow then return glow end
	local rest = surface.EmissiveStrength
	glow = { Rest = rest, Hold = nil, Pulse = 0, Level = rest, FlarePeak = 0, FlareAt = 0, FlareSeconds = 1 }
	glows[handle] = glow
	return glow
end

-- Whether `surface` is on the accessory `only` of its piece (nil: any).
local function isOn(surface: SurfaceAppearance, only: string?): boolean
	if not only then return true end
	local handle = surface.Parent
	local accessory = if handle then handle.Parent else nil
	return accessory ~= nil and accessory.Name == only
end

-- The crystal of `character`'s piece doing `trick` flares to `peak` over its level and eases back over `seconds`: all
-- of it, or its accessory `only` alone.
function Local.Flare(
	character: Model,
	trick: TData.TEquipmentTrick,
	peak: number,
	seconds: number,
	now: number,
	only: string?
)
	for _, surface in EquipmentWearController.SurfacesOf(character, trick) do
		if not isOn(surface, only) then continue end
		local glow = glowOf(surface)
		if not glow then continue end
		glow.FlarePeak, glow.FlareAt, glow.FlareSeconds = peak, now, seconds
	end
end

-- The crystal of `character`'s piece doing `trick` held at `level`, pulsing `pulse` either side; nil lets it settle to
-- rest. All of it, or its accessory `only` alone.
function Local.Hold(character: Model, trick: TData.TEquipmentTrick, level: number?, pulse: number?, only: string?)
	for _, surface in EquipmentWearController.SurfacesOf(character, trick) do
		if not isOn(surface, only) then continue end
		local glow = glowOf(surface)
		if not glow then continue end
		glow.Hold, glow.Pulse = level, pulse or 0
	end
end

-- Once a frame: every glow moved toward its level on the appearance its handle wears now, and the settled ones let go.
function Local.StepGlows(dt: number, now: number)
	local ease = 1 - math.exp(-Tune.SETTLE * dt)
	for handle, glow in glows do
		local surface = if handle.Parent then handle:FindFirstChildOfClass("SurfaceAppearance") else nil
		if not surface then
			glows[handle] = nil
			continue
		end
		local target = glow.Hold or glow.Rest
		glow.Level += (target - glow.Level) * ease
		local flare = 0
		local u = (now - glow.FlareAt) / glow.FlareSeconds
		if u < 1 then flare = glow.FlarePeak * (1 - u) * (1 - u) end
		local pulse = if glow.Hold then glow.Pulse * math.sin(now * Tune.PULSE_HZ * math.pi * 2) else 0
		surface.EmissiveStrength = math.max(glow.Level + pulse + flare, 0)
		if not glow.Hold and u >= 1 and math.abs(glow.Level - glow.Rest) < 0.01 then
			surface.EmissiveStrength = glow.Rest
			glows[handle] = nil
		end
	end
end

return Local

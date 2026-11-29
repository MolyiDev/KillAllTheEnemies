-- A boss kit's effect templates as they are thrown (trexFx, spiderFx): each template (one Attachment of named
-- ParticleEmitters under the kit's folder) cloned under Workspace.Terrain, moved to a burst and emitted there.
-- Two engine facts are kept here so no kit has to remember them:
--   An emitter moved and fired twice in one frame draws only one of the bursts (VFX.md 6), and ror and ree do not
--   show it. So a template is as many copies as one frame asks of it: every Place hands out the next copy that frame
--   has not thrown from, and EndFrame gives them all back. Never keep what Place returned past the frame.
--   A boss's intro holds the match at time scale 0 and its effects play through it, so a kit's copies run on the
--   scale its owner gives each frame (SetTimeScale), not the match's (burstLayers.Clone's do).
local Workspace = game:GetService("Workspace")
local burstLayers = require(script.Parent.burstLayers)

local kitLayers = {}

export type TLayers = burstLayers.TLayers
export type TKit = {
	-- The kit's folder in the place; nil until its owner has found it whole.
	Templates: Instance?,
	-- The layers lying on the floor, grown by a copy's size itself; the rest are thrown that much faster.
	FloorSized: { [string]: boolean },
	-- Each template's copies, and how many this frame has taken: by template name, and name with size for a grown one.
	Copies: { [string]: { TLayers } },
	Turns: { [string]: number },
	-- Every emitter of the kit and its authored TimeScale, which the owner's scale is laid over.
	AuthoredScales: { [ParticleEmitter]: number },
	TimeScale: number,
}

-- The most copies of one template thrown from different places in one frame; past it two bursts share a copy and one
-- of them is lost.
local COPIES = 24
local UP = Vector3.yAxis

function kitLayers.New(floorSized: { [string]: boolean }): TKit
	return { Templates = nil, FloorSized = floorSized, Copies = {}, Turns = {}, AuthoredScales = {}, TimeScale = 1 }
end

-- `at` with +Y along `up` (any turn round it).
function kitLayers.Aimed(at: Vector3, up: Vector3): CFrame
	local y = if up.Magnitude > 1e-4 then up.Unit else UP
	local side = if math.abs(y.Y) < 0.95 then UP else Vector3.xAxis
	local x = y:Cross(side).Unit
	return CFrame.fromMatrix(at, x, y, x:Cross(y))
end

-- A copy of `template` that is its caller's own, never handed out by Place: for light held on one spot over many
-- frames (an eye socket). `size` grows or shrinks it: the layers lying on the floor by `size`, the rest thrown `size`
-- times as fast (the square root of it as big), so a stamp twice the size reaches twice as far.
function kitLayers.CopyOf(kit: TKit, template: Instance, size: number?): TLayers
	local attachment = template:Clone() :: Attachment
	local emitters = {}
	local floorSized = kit.FloorSized
	for _, child in attachment:GetChildren() do
		if not child:IsA("ParticleEmitter") then continue end
		emitters[child.Name] = child
		kit.AuthoredScales[child] = child.TimeScale
		child.TimeScale = child.TimeScale * kit.TimeScale
		if not size or size == 1 then continue end
		local isOnFloor = floorSized[child.Name]
		local grow = if isOnFloor then size else math.sqrt(size)
		local keys = {}
		for i, key in child.Size.Keypoints do
			keys[i] = NumberSequenceKeypoint.new(key.Time, key.Value * grow, key.Envelope * grow)
		end
		child.Size = NumberSequence.new(keys)
		if not isOnFloor then child.Speed = NumberRange.new(child.Speed.Min * size, child.Speed.Max * size) end
	end
	attachment.Parent = Workspace.Terrain
	return { Attachment = attachment, Emitters = emitters }
end

-- The next copy of template `name` (grown to `size`) this frame has not thrown from, made the first time a frame
-- needs that many.
local function take(kit: TKit, key: string, name: string, size: number?): TLayers
	local list = kit.Copies[key]
	if not list then
		list = {}
		kit.Copies[key] = list
	end
	local index = (kit.Turns[key] or 0) + 1
	kit.Turns[key] = index
	local found = list[index]
	if found then return found end
	if index > COPIES then return list[(index - 1) % COPIES + 1] end

	found = kitLayers.CopyOf(kit, (kit.Templates :: Instance):FindFirstChild(name) :: Instance, size)
	list[index] = found
	return found
end

-- A copy of template `name` put at `at` (its +Y along `up`), to emit from now: this frame's own, so a second Place of
-- the same template this frame draws too.
function kitLayers.Place(kit: TKit, name: string, at: Vector3, up: Vector3?): TLayers
	local found = take(kit, name, name, nil)
	found.Attachment.CFrame = if up then kitLayers.Aimed(at, up) else CFrame.new(at)
	return found
end

-- Place of a copy grown to `size`.
function kitLayers.PlaceSized(kit: TKit, name: string, size: number, at: Vector3, up: Vector3?): TLayers
	local found = if size == 1 then take(kit, name, name, nil) else take(kit, `{name}{size}`, name, size)
	found.Attachment.CFrame = if up then kitLayers.Aimed(at, up) else CFrame.new(at)
	return found
end

-- Runs every copy's particles at `scale` (0 holds them where they are; an emitter runs no faster than 1). Written
-- only when it changes.
function kitLayers.SetTimeScale(kit: TKit, scale: number)
	local clamped = math.clamp(scale, 0, 1)
	if clamped == kit.TimeScale then return end
	kit.TimeScale = clamped
	for emitter, authored in kit.AuthoredScales do
		emitter.TimeScale = authored * clamped
	end
end

-- The frame's last throw is behind it: every copy is free for the next. Called once a frame, after everything the
-- kit emits that frame.
function kitLayers.EndFrame(kit: TKit)
	table.clear(kit.Turns)
end

return kitLayers

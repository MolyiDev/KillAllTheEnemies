-- What the ride's toad does to the floor and the air (the Toad Ride movement, over toadHop's cues): bog water slapped
-- out from under it as it lands and a thin ring of it, its two wet feet printed and drying, water kicked off its toes
-- as it leaves, drops and the lantern's sap light hung along the leap, its croak's rings. The look is on templates at
-- ReplicatedStorage.Effects.ToadRideFx, a place instance, not Rojo, made by Assets/effects/toadride (its README.md). A
-- template the place lacks draws nothing. No --!native: this is engine calls end to end.
local Debris = game:GetService("Debris")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local burstLayers = require(script.Parent.burstLayers)
local fxBudget = require(script.Parent.fxBudget)
local kitLayers = require(script.Parent.kitLayers)

local toadRideFx = {}

type TLayers = kitLayers.TLayers

local KIT = "ToadRideFx"
local UP = Vector3.yAxis
-- The print's picture (Assets/effects/toadride/toad_print.py).
local PRINT_IMAGE = "rbxassetid://115455150050936"
local PRINT_WIDTH, PRINT_DEPTH = 1.75, 2.25

local Tune = table.freeze({
	-- Off each hand and foot, thrown out this far from straight up (its tangent); and under the belly.
	SLAP = { Spray = NumberRange.new(3, 4), Shade = NumberRange.new(1, 2) },
	SLAP_OUT = 0.85,
	PUFF = { Leaves = NumberRange.new(1, 2), Mist = NumberRange.new(1, 2) },
	RIPPLE = { Ring = NumberRange.new(1, 1) },
	SHOVE = { Spray = NumberRange.new(3, 4), Shade = NumberRange.new(1, 2) },
	SLAM = {
		Slit = NumberRange.new(5, 6),
		DarkSlit = NumberRange.new(3, 4),
		Crown = NumberRange.new(14, 18),
		CrownShade = NumberRange.new(7, 9),
		Globs = NumberRange.new(4, 5),
		Leaves = NumberRange.new(3, 5),
		Mist = NumberRange.new(3, 4),
	},
	CROAK = { Rings = NumberRange.new(1, 1), Spit = NumberRange.new(2, 3) },
	-- A second ring this long after a croak's first.
	CROAK_ECHO = 0.3,
	-- A burst's size goes by these steps, so its copies stay few.
	SIZE_STEP = 0.25,
	DRIP_RATE = 16,
	MOTES_RATE = 20,
	-- Nothing that streams is fed past this from the camera.
	STREAM_RANGE = 90,
	LIFT = 0.06,
	PRINTS = 24,
	PRINT_RANGE = 90,
	PRINT_HOLD = 0.9,
	PRINT_FADE = 1,
	PRINT_STEPS = 5,
	PRINT_LIFT = 0.02,
	PRINT_LIFT_STEP = 0.0015,
	PRINT_THICKNESS = 0.05,
})
local PARKED = CFrame.new(0, -2000, 0)

type TPrint = { Part: BasePart, Texture: Texture, At: number, Step: number }
-- What streams off one toad: its feet's drops and its lantern's light.
export type TStream = { Drips: { TLayers }, Motes: TLayers?, IsOn: boolean }

local kit = kitLayers.New({ Ring = true })
local prints: { TPrint } = {}
local nextPrint = 1
local lying = 0
local folder: Folder? = nil
local echoes: { { At: number, Place: CFrame, Name: string } } = {}
-- The world it draws in: the Workspace, or a shop card's (SetWorld: its WorldModel and its camera).
local drawnIn = {
	Root = nil :: WorldRoot?,
	Camera = nil :: Camera?,
}

-- Where its distances from the camera are measured from.
local function eye(): Vector3
	local camera = drawnIn.Camera or Workspace.CurrentCamera
	return camera.CFrame.Position
end

local function template(name: string): Instance?
	local found = kit.Templates
	if not found or not found.Parent then
		local effects = ReplicatedStorage:FindFirstChild("Effects")
		found = if effects then effects:FindFirstChild(KIT) else nil
		kit.Templates = found
	end
	return if found then found:FindFirstChild(name) else nil
end

local function burst(
	name: string,
	counts: { [string]: NumberRange },
	at: Vector3,
	up: Vector3,
	size: number,
	more: number
)
	if not template(name) then return end
	local stepped = math.max(math.round(size / Tune.SIZE_STEP), 1) * Tune.SIZE_STEP
	local layers = kitLayers.PlaceSized(kit, name, stepped, at, up)
	for layer, range in counts do
		burstLayers.Emit(layers, layer, math.max(math.round(burstLayers.Roll(range) * more), 1))
	end
end

local function layPrint(at: Vector3, normal: Vector3, ahead: Vector3)
	if (at - eye()).Magnitude > Tune.PRINT_RANGE then return end
	local along = ahead - normal * ahead:Dot(normal)
	if along.Magnitude < 0.01 then return end
	local index = nextPrint
	nextPrint = index % Tune.PRINTS + 1
	local mark = prints[index]
	if not mark then
		local holder = folder
		if not holder then
			holder = Instance.new("Folder")
			holder.Name = "ToadPrints"
			holder.Parent = drawnIn.Root or Workspace
			folder = holder
		end
		local part = Instance.new("Part")
		part.Name = "ToadPrint"
		part.Anchored = true
		part.CanCollide = false
		part.CanQuery = false
		part.CanTouch = false
		part.CastShadow = false
		part.Transparency = 1
		part.Size = Vector3.new(PRINT_WIDTH, Tune.PRINT_THICKNESS, PRINT_DEPTH)
		part.CFrame = PARKED
		local texture = Instance.new("Texture")
		texture.Face = Enum.NormalId.Top
		texture.Texture = PRINT_IMAGE
		texture.StudsPerTileU, texture.StudsPerTileV = PRINT_WIDTH, PRINT_DEPTH
		texture.Transparency = 1
		texture.Parent = part
		part.Parent = holder
		mark = { Part = part, Texture = texture, At = 0, Step = Tune.PRINT_STEPS }
		prints[index] = mark
	end
	if mark.Step >= Tune.PRINT_STEPS then
		lying += 1
	end

	-- A Top face's picture has its top row at the part's +Z, so the toes are turned ahead by facing that way.
	local lift = Tune.PRINT_LIFT + index * Tune.PRINT_LIFT_STEP - Tune.PRINT_THICKNESS / 2
	mark.Part.CFrame = CFrame.fromMatrix(at + normal * lift, normal:Cross(along.Unit), normal)
	mark.Texture.Transparency = 0
	mark.At, mark.Step = os.clock(), 0
end

-- Its two feet (their middles' places and the way their toes point) pressed wet into the floor, with nothing thrown:
-- a landing its own rider sees in first person, where the toad is hidden.
function toadRideFx.Press(normal: Vector3, feet: { CFrame })
	for _, foot in feet do
		layPrint(foot.Position, normal, foot.LookVector)
	end
end

local function slap(at: Vector3, normal: Vector3, strength: number, paws: { Vector3 }, size: number)
	for _, paw in paws do
		local out = paw - at
		out -= normal * out:Dot(normal)
		if out.Magnitude < 0.05 then continue end
		burst("Slap", Tune.SLAP, paw + normal * 0.1, normal + out.Unit * Tune.SLAP_OUT, size, strength)
	end
end

-- A landing on the floor `at` (under its belly), `strength` hard (1 a whole hop's): water slapped out from under its
-- `paws`, its two feet (their middles' places and the way their toes point) pressed wet into the floor.
function toadRideFx.Land(at: Vector3, normal: Vector3, strength: number, paws: { Vector3 }, feet: { CFrame })
	local size = 0.7 + 0.3 * strength
	slap(at, normal, strength, paws, 1)
	burst("Puff", Tune.PUFF, at + normal * 0.2, normal, size, strength)
	burst("Ripple", Tune.RIPPLE, at + normal * Tune.LIFT, normal, size, 1)
	toadRideFx.Press(normal, feet)
end

-- A landing off a jump.
function toadRideFx.Slam(at: Vector3, normal: Vector3, strength: number, paws: { Vector3 }, feet: { CFrame })
	slap(at, normal, strength * 1.25, paws, 1.25)
	burst("Slam", Tune.SLAM, at + normal * 0.2, normal, 0.6 + 0.3 * strength, 1)
	burst("Ripple", Tune.RIPPLE, at + normal * Tune.LIFT, normal, 0.6 + 0.6 * strength, 1)
	toadRideFx.Press(normal, feet)
end

-- Its toes leaving the floor at `feet`, the water going `back`.
function toadRideFx.Shove(feet: { Vector3 }, back: Vector3, strength: number)
	for _, at in feet do
		burst("Shove", Tune.SHOVE, at + UP * 0.1, (back + UP * 0.7).Unit, 1, strength)
	end
end

-- A croak out of `mouth` (its look the way out), or the young one's answer.
function toadRideFx.Croak(mouth: CFrame, isYoung: boolean)
	local name = if isYoung then "Peep" else "Croak"
	burst(name, Tune.CROAK, mouth.Position, mouth.LookVector, 1, 1)
	if not isYoung then table.insert(echoes, { At = os.clock() + Tune.CROAK_ECHO, Place = mouth, Name = name }) end
end

-- Its prints laid in `root` (a shop card's WorldModel) and its distances measured from `camera`: for a card's own copy
-- of this module. A viewport draws no particles, and the card's budget emits none.
function toadRideFx.SetWorld(root: WorldRoot, camera: Camera)
	drawnIn.Root, drawnIn.Camera = root, camera
	local holder = folder
	if holder then holder.Parent = root end
end

function toadRideFx.NewStream(): TStream
	return { Drips = {}, Motes = nil, IsOn = false }
end

-- What streamed off a toad that is gone: let go, its last drops dying away.
function toadRideFx.DropStream(stream: TStream)
	local motes = stream.Motes
	if not motes then return end
	stream.Motes = nil
	for _, layers in { motes, stream.Drips[1], stream.Drips[2] } do
		for _, emitter in layers.Emitters do
			emitter.Enabled = false
		end
		Debris:AddItem(layers.Attachment, 1.5)
	end
	stream.Drips = {}
end

local function feed(layers: TLayers?, rate: number)
	if not layers then return end
	for _, emitter in layers.Emitters do
		if emitter.Rate ~= rate then emitter.Rate = rate end
		local isOn = rate > 0
		if emitter.Enabled ~= isOn then emitter.Enabled = isOn end
	end
end

-- What streams off it this frame: `isUp` in the air, its `toes` and its `lantern`.
function toadRideFx.Stream(stream: TStream, isUp: boolean, toes: { Vector3 }, lantern: Vector3)
	if not stream.Motes then
		local motes, drip = template("Motes"), template("Drip")
		if not motes or not drip then return end
		stream.Motes = kitLayers.CopyOf(kit, motes)
		stream.Drips = { kitLayers.CopyOf(kit, drip), kitLayers.CopyOf(kit, drip) }
	end
	local isNear = (lantern - eye()).Magnitude < Tune.STREAM_RANGE
	local isOn = isUp and isNear
	if not isOn and not stream.IsOn then return end
	stream.IsOn = isOn
	local scale = if isOn then fxBudget.Scale() else 0
	local motes = stream.Motes
	if motes then
		motes.Attachment.CFrame = CFrame.new(lantern)
		feed(motes, Tune.MOTES_RATE * scale)
	end
	for index, drip in stream.Drips do
		drip.Attachment.CFrame = CFrame.new(toes[index])
		feed(drip, Tune.DRIP_RATE * scale)
	end
end

-- Dries what has lain long enough, throws what waits, and gives the frame's copies back: once a frame, after every
-- toad's own.
function toadRideFx.Step()
	local now = os.clock()
	for index = #echoes, 1, -1 do
		local echo = echoes[index]
		if now < echo.At then continue end
		burst(echo.Name, Tune.CROAK, echo.Place.Position, echo.Place.LookVector, 1, 1)
		table.remove(echoes, index)
	end
	kitLayers.EndFrame(kit)
	if lying == 0 then return end

	for _, mark in prints do
		if mark.Step >= Tune.PRINT_STEPS then continue end
		local since = now - mark.At - Tune.PRINT_HOLD
		if since <= 0 then continue end
		local step = math.min(math.floor(since / Tune.PRINT_FADE * Tune.PRINT_STEPS) + 1, Tune.PRINT_STEPS)
		if step == mark.Step then continue end
		mark.Step = step
		mark.Texture.Transparency = step / Tune.PRINT_STEPS
		if step < Tune.PRINT_STEPS then continue end
		lying -= 1
		mark.Part.CFrame = PARKED
	end
end

return toadRideFx

-- The Ghost Axe as it is seen (minotaurFx's kit, VFX.md 66): a ghost of the Double Axe's own model that comes up out
-- of the floor in front of its caster and stands over them, growing in jumps (it gathers, then pops a size bigger
-- and hot, GhostAxeCore's JUMPS times), a rectangle on the floor under where it will lie growing with it (drawn as
-- an enemy's line warning is: its outline pulsing, its fill sweeping to full as it grows, its edge a fence of rising
-- pixels), then the axe tipped back a beat and brought down flat onto the rectangle: a
-- burst where its head lands, pillars of pixels and the floor broken up along its edges, a glowing gash down its
-- middle, and the ghost breaking up.
-- The axe is as long as its rectangle and its blades as wide, so what it covers is what it crushes.
-- A drawn thing is written only when it changes: the rectangle while the axe grows or its caster moves.
-- The rectangle is minotaurFx's warning, drawn as an enemy's line warning is.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local floorWarning = require(script.Parent.floorWarning)
local minotaurFx = require(script.Parent.minotaurFx)
local DataCore = require(ReplicatedStorage.GlobalShared.Core.DataCore)
local GunsCore = require(ReplicatedStorage.GlobalShared.Core.GunsCore)
local GhostAxeCore = require(ReplicatedStorage.GlobalShared.Core.GhostAxeCore)
local EWeaponsIds = require(ReplicatedStorage.Types.Enums.Data.EWeaponsIds)
local ETelegraphs = require(ReplicatedStorage.Types.Enums.ETelegraphs)

local ghostAxeFx = {}

-- Called as an axe lands: its caster, the rectangle's middle on the floor, its flat way, length and half width.
ghostAxeFx.OnLanded =
	nil :: ((casterId: number, middle: Vector3, way: Vector3, length: number, halfWidth: number) -> ())?
-- Called as an axe jumps a size: its caster and which jump it is (1 to GhostAxeCore's JUMPS).
ghostAxeFx.OnJumped = nil :: ((casterId: number, jump: number) -> ())?

local AxeTune = GhostAxeCore.Tune
local Look = floorWarning.Look
local UP = Vector3.yAxis

local Tune = table.freeze({
	RISE = {
		Pool = NumberRange.new(1, 1),
		Slit = NumberRange.new(2, 3),
		Bars = NumberRange.new(5, 7),
		Embers = NumberRange.new(10, 14),
		Shade = NumberRange.new(4, 6),
	},
	BREAK = { Pixels = NumberRange.new(4, 6), Shade = NumberRange.new(2, 3), Embers = NumberRange.new(4, 6) },
	-- A jump's pop: its first frame long bars up the haft, light and dark.
	JUMP = {
		Slit = NumberRange.new(3, 4),
		DarkSlit = NumberRange.new(1, 2),
		Bars = NumberRange.new(4, 6),
		Embers = NumberRange.new(6, 9),
		Shade = NumberRange.new(3, 5),
	},
	FENCE = { Pixels = NumberRange.new(1, 1) },
	PILLAR = {
		Core = NumberRange.new(1, 1),
		Pixels = NumberRange.new(4, 6),
		Shade = NumberRange.new(2, 3),
		Dust = NumberRange.new(1, 2),
	},
	ERUPT = {
		Chips = NumberRange.new(3, 5),
		Puffs = NumberRange.new(2, 3),
		Sparks = NumberRange.new(3, 5),
		Flames = NumberRange.new(3, 5),
	},
	-- The ghost: the Double Axe's mesh with no texture, glowing and see-through (GHOST_CLEAR), inside a shell of the
	-- same mesh SHELL times as big whose rim shimmers. It flickers FLICKER of its clearness. A deep red-orange: Neon
	-- adds light, and the ember it was first drawn in came out gold against the sky (a gun's colour, and the coins').
	GHOST_COLOR = Color3.fromRGB(240, 70, 34),
	SHELL_COLOR = Color3.fromRGB(255, 150, 80),
	HOT_COLOR = Color3.fromRGB(255, 248, 215),
	-- Its heat is a pale ember, never white: held white-hot (and nearly solid) through a jump's flash, the Neon ghost
	-- was a white slab on every jump and burnt out over sand (VFX.md 68, white only on the first frame). White-hot only
	-- while a jump's heat is over JUMP_WHITE (its first frames), and over the fall's last FALL_WHITE.
	FLASH_COLOR = Color3.fromRGB(255, 108, 50),
	JUMP_WHITE = 0.8,
	FALL_WHITE = 0.15,
	GHOST_CLEAR = 0.45,
	SHELL = 1.05,
	FLICKER = 0.08,
	-- It comes up out of the floor over RISE_SECONDS, past where it stands and back; standing, its butt hovers HOVER
	-- studs over the floor (times the caster's size), it leans LEAN radians back over its caster and sways SWAY at
	-- SWAY_RATE, bobbing BOB studs.
	RISE_SECONDS = 0.32,
	RISE_OVERSHOOT = 1.6,
	HOVER = 1.4,
	LEAN = 0.2,
	SWAY = 0.035,
	SWAY_RATE = 2.3,
	BOB = 0.3,
	-- A jump: over the JUMP_WIND before it the axe gathers (JUMP_SQUEEZE of its size smaller, JUMP_GLOW of the way to
	-- its heat), then pops to its new size over JUMP_SECONDS, JUMP_OVERSHOOT past it and back, hot for
	-- JUMP_FLASH (JUMP_SOLID of its see-through gone, the rectangle's outline as hot),
	-- rocked JUMP_ROCK radians further back and hopped JUMP_HOP studs (times the caster's size), its
	-- embers thrown off (JUMP_EMBERS for the first, as many again for each after) and a light at its foot (JUMP_LIGHT
	-- of a blow's for the first, JUMP_LIGHT_MORE more a jump). The last jump keeps READY_HEAT of its heat: the axe is
	-- ready.
	JUMP_WIND = 0.16,
	JUMP_SQUEEZE = 0.07,
	JUMP_GLOW = 0.4,
	JUMP_SECONDS = 0.2,
	JUMP_OVERSHOOT = 2.6,
	JUMP_FLASH = 0.24,
	JUMP_SOLID = 0.45,
	JUMP_ROCK = 0.16,
	JUMP_HOP = 0.9,
	JUMP_EMBERS = 14,
	JUMP_LIGHT = 0.22,
	JUMP_LIGHT_MORE = 0.14,
	READY_HEAT = 0.35,
	-- Coming down: tipped a further WIND radians back over the first WIND_SHARE of the fall, then down faster and
	-- faster onto the floor.
	WIND = 0.3,
	WIND_SHARE = 0.34,
	-- Embers off it a second while it stands, by how grown it is (the least, the most).
	MOTE_RATE = NumberRange.new(10, 44),
	FLAME_RATE = NumberRange.new(6, 30),
	-- The rectangle is a floor warning in the class's colour (floorWarning, minotaurFx.WARNING: it pops in, its outline
	-- pulses faster as the axe grows,
	-- its fill sweeps to full as it finishes growing, it heats as the axe falls and flashes as it lands). Its edge also
	-- throws a fence of pixels (FENCE_RATE a second by how grown the axe is, FENCE_JUMP at once at a jump, FENCE_LAND as
	-- it lands).
	FENCE_RATE = NumberRange.new(14, 40),
	FENCE_JUMP = 14,
	FENCE_LAND = 22,
	-- Landed, the ghost lies white-hot for LIE_SECONDS, then breaks up over BREAK_SECONDS, its light thrown from
	-- BREAK_POINTS places along it.
	LIE_SECONDS = 0.1,
	BREAK_SECONDS = 0.3,
	BREAK_POINTS = 6,
	-- The blow: a burst where the head lands (HEAD_AT of the rectangle's length from its near end), HEAD_RADIUS of
	-- its half width out; pillars of pixels burst up along both long edges every PILLAR_EVERY studs (PILLARS_MOST in
	-- all), the wave running from the caster's end to the far one at WAVE_SPEED studs a second, each PILLAR_SIZE big
	-- (the near end, the far one; a size of the kit's `Pillar`, times the axe's size); the floor broken up
	-- outside both edges every BANK_EVERY studs and across the far end, bigger toward the head (the first of
	-- BANK_WIDTHS widths at the near end), standing BANK_HOLD; its bricks thrown from BRICK_POINTS places.
	HEAD_AT = 0.76,
	HEAD_RADIUS = 1.15,
	PILLAR_EVERY = 4,
	WAVE_SPEED = 240,
	PILLAR_SIZE = NumberRange.new(0.6, 1.5),
	PILLARS_MOST = 16,
	BANK_EVERY = 3.6,
	BANK_OUT = 0.9,
	BANK_LEAN = 1.6,
	BANK_HOLD = 1,
	BANK_WIDTHS = 5,
	BANK_SHAPES = 4,
	BRICK_POINTS = 3,
	BRICKS_EACH = 4,
	-- The gash it cuts: a row of glowing squares down the rectangle's middle in pieces GASH_EVERY studs long, laid as
	-- the wave passes, GASH_WIDTH across at the caster's end to the far one (times the axe's size); the head's crater
	-- burns on SMOULDER seconds.
	GASH_EVERY = 3,
	GASH_WIDTH = NumberRange.new(0.6, 1.5),
	SMOULDER = 1.5,
})

type TAxe = {
	Root: BasePart,
	-- How many times their own body the caster is, how long the axe grows, and its rectangle at full size.
	Size: number,
	GrowSeconds: number,
	Length: number,
	HalfWidth: number,
	From: number,
	-- The jumps it has made, the age it made the last at, and the share of its full size it was drawn at as it did.
	Jumps: number,
	JumpAge: number,
	JumpFrom: number,
	-- Game seconds since it rose, and since it was brought down (nil while it stands).
	Age: number,
	FallAge: number?,
	FallSeconds: number,
	-- The way its caster's own client aims it (nil: the way the body faces).
	Aim: Vector3?,
	-- The feet it stands at, the flat way it will fall, and the rectangle's length and half width now (all fixed once it
	-- is brought down).
	Feet: Vector3,
	Way: Vector3,
	Long: number,
	Half: number,
	-- Landed: the os.clock it did.
	LandedAt: number?,
	Body: BasePart?,
	Shell: BasePart?,
	MeshSize: Vector3,
	Motes: minotaurFx.TRider?,
	Rect: floorWarning.TFlat,
	-- The fence's pixels owed (a rate over frames of any length).
	FenceOwed: number,
}

local axes: { [number]: TAxe } = {}
local random = Random.new()

-- The Double Axe's mesh as a ghost: its own model's Body (GunsCore), stripped of its picture; nil while the place
-- lacks the model.
local function ghostParts(): (BasePart?, BasePart?, Vector3)
	local gun = DataCore.Weapons.ById[EWeaponsIds.DoubleAxe]
	local model = if gun then GunsCore.GetModel(gun) else nil
	local source = if model then model:FindFirstChild("Body") else nil
	if not source or not source:IsA("BasePart") then return nil, nil, Vector3.one end

	local function ghost(material: Enum.Material, color: Color3, clear: number): BasePart
		local part = source:Clone()
		part:ClearAllChildren()
		if part:IsA("MeshPart") then part.TextureID = "" end
		part.Material = material
		part.Color = color
		part.Transparency = clear
		part.Anchored = true
		part.CanCollide = false
		part.CanQuery = false
		part.CanTouch = false
		part.CastShadow = false
		return part
	end
	local body = ghost(Enum.Material.Neon, Tune.GHOST_COLOR, 1)
	local shell = ghost(Enum.Material.ForceField, Tune.SHELL_COLOR, 0)
	body.Name, shell.Name = "GhostAxe", "GhostAxeShell"
	body.Parent, shell.Parent = minotaurFx.Folder(), minotaurFx.Folder()
	return body, shell, source.Size
end

-- 0 to 1 past 1 and back: `overshoot` is how hard.
local function backOut(share: number, overshoot: number): number
	local t = share - 1
	return 1 + (overshoot + 1) * t * t * t + overshoot * t * t
end

-- A ghost axe rises over character `casterId` (their `root`): it grows for `growSeconds` to a rectangle `length` long
-- and `halfWidth` either side, starting `from` ahead of their feet; `size` is how many times their own body they are.
function ghostAxeFx.Raise(
	casterId: number,
	root: BasePart,
	growSeconds: number,
	length: number,
	halfWidth: number,
	from: number,
	size: number
)
	ghostAxeFx.Drop(casterId)
	local body, shell, meshSize = ghostParts()
	local feet = minotaurFx.Floor(root.Position)
	local look = root.CFrame.LookVector
	local way = Vector3.new(look.X, 0, look.Z)
	way = if way.Magnitude > 1e-3 then way.Unit else Vector3.zAxis
	local motes = if body then minotaurFx.Ride("GhostMotes", body, body.Size, CFrame.identity) else nil
	axes[casterId] = {
		Root = root,
		Size = size,
		GrowSeconds = growSeconds,
		Length = length,
		HalfWidth = halfWidth,
		From = from,
		Jumps = 0,
		JumpAge = -math.huge,
		JumpFrom = AxeTune.START,
		Age = 0,
		FallAge = nil,
		FallSeconds = AxeTune.SLAM_SECONDS,
		Aim = nil,
		Feet = feet,
		Way = way,
		Long = 0,
		Half = 0,
		LandedAt = nil,
		Body = body,
		Shell = shell,
		MeshSize = meshSize,
		Motes = motes,
		Rect = floorWarning.NewFlat("GhostRect", ETelegraphs.Line, 0, minotaurFx.Folder()),
		FenceOwed = 0,
	}
	minotaurFx.Burst("GhostRise", Tune.RISE, feet + way * from, UP, minotaurFx.Sized(size))
end

-- The caster's own client aims `casterId`'s axe along the flat unit `way` while it stands.
function ghostAxeFx.Aim(casterId: number, way: Vector3)
	local axe = axes[casterId]
	if axe and not axe.FallAge then axe.Aim = way end
end

-- How grown `casterId`'s standing axe is (0 to 1), or nil when they have none standing.
function ghostAxeFx.Growth(casterId: number): number?
	local axe = axes[casterId]
	if not axe or axe.FallAge then return nil end
	return GhostAxeCore.Growth(axe.Age, axe.GrowSeconds)
end

-- `casterId`'s axe is brought down: from `feet` along the flat unit `way` onto a rectangle starting `from` ahead,
-- `length` long and `halfWidth` either side, landing in `seconds`.
function ghostAxeFx.Slam(
	casterId: number,
	feet: Vector3,
	way: Vector3,
	from: number,
	length: number,
	halfWidth: number,
	seconds: number
)
	local axe = axes[casterId]
	if not axe or axe.FallAge then return end
	axe.FallAge = axe.Age
	axe.FallSeconds = seconds
	axe.Feet = minotaurFx.Floor(feet)
	axe.Way = way
	axe.From = from
	axe.Long = length
	axe.Half = halfWidth
end

-- The rectangle `casterId`'s falling axe comes down on is made the one the server deals: `from` ahead of the feet,
-- `length` long and `halfWidth` either side.
function ghostAxeFx.Fit(casterId: number, from: number, length: number, halfWidth: number)
	local axe = axes[casterId]
	if not axe or not axe.FallAge or axe.LandedAt then return end
	axe.From = from
	axe.Long = length
	axe.Half = halfWidth
end

local function release(axe: TAxe)
	local body, shell = axe.Body, axe.Shell
	if body then body:Destroy() end
	if shell then shell:Destroy() end
	local motes = axe.Motes
	if motes then minotaurFx.Unride(motes, 0) end
	floorWarning.FreeFlat(axe.Rect)
end

-- Gone at once, with nothing dealt.
function ghostAxeFx.Drop(casterId: number)
	local axe = axes[casterId]
	if not axe then return end
	axes[casterId] = nil
	release(axe)
end

-- The rectangle drawn from the axe's feet along its way: its outline at `scale`, `bodyClear` clear in `bodyTint`,
-- its fill swept `filled` of the way along it in `sweepTint` (floorWarning.FillTint's).
local function drawRect(
	axe: TAxe,
	scale: number,
	bodyTint: Color3,
	bodyClear: number,
	filled: number,
	sweepTint: Color3
)
	if axe.Long <= 0 or axe.Half <= 0 then return end
	local way = axe.Way
	local frame = CFrame.fromMatrix(axe.Feet + way * axe.From, UP:Cross(way), UP)
	floorWarning.DrawFlat(axe.Rect, frame, axe.Long, axe.Half * 2, scale, bodyTint, bodyClear, filled, sweepTint, 0)
end

-- `count` of the fence's pixels thrown up off the rectangle's outline at points round it.
local function fence(axe: TAxe, count: number)
	local feet, way, long, half = axe.Feet, axe.Way, axe.Long, axe.Half
	if long <= 0 or half <= 0 then return end
	local side = Vector3.new(-way.Z, 0, way.X)
	local near = feet + way * axe.From
	local around = 2 * (long + 2 * half)
	for _ = 1, count do
		-- A point round the outline, the long sides and the ends by their lengths.
		local along = random:NextNumber(0, around)
		local at
		if along < long then
			at = near + way * along - side * half
		elseif along < 2 * long then
			at = near + way * (along - long) + side * half
		elseif along < 2 * long + 2 * half then
			at = near + side * (along - 2 * long - half)
		else
			at = near + way * long + side * (along - 2 * long - 3 * half)
		end
		minotaurFx.Burst("Fence", Tune.FENCE, at, UP)
	end
end

-- The ghost posed: its butt at `pivot`, its haft `tilt` radians off upright toward the axe's way, `long` long, the
-- ghost `clear` see-through in `color`.
local function pose(axe: TAxe, pivot: Vector3, tilt: number, long: number, clear: number, color: Color3)
	local body, shell = axe.Body, axe.Shell
	if not body or not shell then return end
	local way = axe.Way
	local side = Vector3.new(-way.Z, 0, way.X)
	local haft = UP * math.cos(tilt) + way * math.sin(tilt)
	local scale = long / axe.MeshSize.X
	local size = axe.MeshSize * scale
	-- The model's own frame: +X down the haft to the butt, +Y across the blades, its faces along Z.
	local frame = CFrame.fromMatrix(pivot + haft * (long / 2), -haft, side)
	if body.Size ~= size then
		body.Size = size
		shell.Size = size * Tune.SHELL
		local motes = axe.Motes
		if motes then minotaurFx.Refit(motes, size, CFrame.identity) end
	end
	body.CFrame = frame
	shell.CFrame = frame
	if body.Transparency ~= clear then body.Transparency = clear end
	if body.Color ~= color then body.Color = color end
end

-- The floor an axe landed along its rectangle (from `near`, `long` along the flat unit `way`, `half` either side, the
-- floor in `color`) breaks: outside both edges and across the far end, bigger toward the head (the blow's force is
-- the head's), and its bricks thrown; in `into` (another world's pools: minotaurFx.TRubble) or the match's.
function ghostAxeFx.BreakFloor(
	near: Vector3,
	way: Vector3,
	long: number,
	half: number,
	color: Color3,
	into: minotaurFx.TRubble?
)
	local side = Vector3.new(-way.Z, 0, way.X)
	local chunks = minotaurFx.Chunks()
	if #chunks > 0 then
		local shapes = Tune.BANK_SHAPES
		local out = half + Tune.BANK_OUT
		local banks = math.max(math.floor(long / Tune.BANK_EVERY), 1)
		for index = 0, banks do
			local share = index / banks
			local along = near + way * (long * share)
			local first = math.floor(share * (Tune.BANK_WIDTHS - 0.01)) * shapes
			for sign = -1, 1, 2 do
				minotaurFx.PushSlab(
					chunks[math.min(first + random:NextInteger(1, shapes), #chunks)],
					color,
					along + way * random:NextNumber(-0.7, 0.7) + side * (sign * (out + random:NextNumber(-0.2, 0.5))),
					along + UP * Tune.BANK_LEAN,
					long * share / Tune.WAVE_SPEED,
					Tune.BANK_HOLD + random:NextNumber(0, 0.5),
					into
				)
			end
		end
		local far = near + way * long
		local cap = (Tune.BANK_WIDTHS - 2) * shapes
		for across = -1, 1 do
			minotaurFx.PushSlab(
				chunks[math.min(cap + random:NextInteger(1, shapes), #chunks)],
				color,
				far + way * (Tune.BANK_OUT + 0.6 - math.abs(across) * 0.5) + side * (across * half * 0.7),
				far - way * 4 + UP * Tune.BANK_LEAN,
				long / Tune.WAVE_SPEED,
				Tune.BANK_HOLD + random:NextNumber(0.2, 0.6),
				into
			)
		end
	end
	for index = 1, Tune.BRICK_POINTS do
		local at = near + way * (long * (index - 0.5) / Tune.BRICK_POINTS)
		minotaurFx.Bricks(at, color, Tune.BRICKS_EACH, nil, nil, into)
	end
end

-- The axe has landed along its rectangle: the blow where its head came down, the blades of light and the broken
-- floor along its edges, its bricks.
local function land(casterId: number, axe: TAxe)
	local feet, way, long, half = axe.Feet, axe.Way, axe.Long, axe.Half
	local side = Vector3.new(-way.Z, 0, way.X)
	local near = feet + way * axe.From
	local middle = near + way * (long / 2)
	local size = long / axe.Length * axe.Size
	local _, color = minotaurFx.Floor(middle)
	minotaurFx.Blow({
		At = near + way * (long * Tune.HEAD_AT),
		Radius = half * Tune.HEAD_RADIUS,
		Smoulder = Tune.SMOULDER,
	})

	-- The gash down its middle, wider toward the head, laid with the wave.
	local pieces = math.max(math.floor(long / Tune.GASH_EVERY), 1)
	local scale = math.clamp(size, 0.5, 2)
	local last = minotaurFx.Floor(near)
	for index = 1, pieces do
		local share = index / pieces
		local point = minotaurFx.Floor(near + way * (long * share) + side * random:NextNumber(-0.25, 0.25))
		local width = (Tune.GASH_WIDTH.Min + (Tune.GASH_WIDTH.Max - Tune.GASH_WIDTH.Min) * share) * scale
		local from = long * (share - 1 / pieces) / Tune.WAVE_SPEED
		minotaurFx.Prints(last, point, width, from, long * share / Tune.WAVE_SPEED)
		last = point
	end

	-- Pillars of pixels and a kick of rock up both long edges, the wave running out from the caster's end.
	local count = math.clamp(math.floor(long / Tune.PILLAR_EVERY), 1, Tune.PILLARS_MOST // 2)
	for index = 0, count do
		local share = index / count
		local along = near + way * (long * share)
		local big = (Tune.PILLAR_SIZE.Min + (Tune.PILLAR_SIZE.Max - Tune.PILLAR_SIZE.Min) * share)
			* math.clamp(size, 0.5, 2)
			* random:NextNumber(0.8, 1.2)
		for sign = -1, 1, 2 do
			local at = minotaurFx.Floor(along + side * (half * sign))
			minotaurFx.Later("Pillar", Tune.PILLAR, at, UP, minotaurFx.Sized(big), long * share / Tune.WAVE_SPEED)
			if index % 2 == 0 then minotaurFx.Burst("Erupt", Tune.ERUPT, at, UP) end
		end
	end

	ghostAxeFx.BreakFloor(near, way, long, half, color)

	fence(axe, Tune.FENCE_LAND)

	local landed = ghostAxeFx.OnLanded
	if landed then landed(casterId, middle, way, long, half) end
end

-- One axe, `dt` game seconds on. False once it is gone.
local function stepAxe(casterId: number, axe: TAxe, dt: number): boolean
	local root = axe.Root
	if not root.Parent then return false end
	axe.Age += dt
	local age = axe.Age
	local now = os.clock()
	local hover = Tune.HOVER * axe.Size

	local landedAt = axe.LandedAt
	if landedAt then
		-- Lying white-hot, then breaking up; the rectangle's flash fading under it.
		local since = now - landedAt
		-- The warning's flash: white-hot, swelling a little and fading.
		local t = math.clamp(since / Look.IMPACT_SECONDS, 0, 1)
		local swell, tint, clear = floorWarning.Impact(minotaurFx.WARNING, t)
		drawRect(axe, swell, tint, clear, 0, tint)
		local broken = math.clamp((since - Tune.LIE_SECONDS) / Tune.BREAK_SECONDS, 0, 1)
		local body = axe.Body
		if body and broken < 1 then
			pose(
				axe,
				axe.Feet + axe.Way * axe.From,
				math.pi / 2,
				axe.Long,
				0.2 + 0.8 * broken,
				Tune.HOT_COLOR:Lerp(Tune.FLASH_COLOR, broken)
			)
		elseif body then
			-- Its light is thrown from along it as it goes.
			local near = axe.Feet + axe.Way * axe.From
			for index = 1, Tune.BREAK_POINTS do
				local at = near + axe.Way * (axe.Long * (index - 0.5) / Tune.BREAK_POINTS) + UP * 1.2
				minotaurFx.Burst("GhostBreak", Tune.BREAK, at, UP)
			end
			body:Destroy()
			local shell = axe.Shell
			if shell then shell:Destroy() end
			axe.Body, axe.Shell = nil, nil
			local motes = axe.Motes
			if motes then minotaurFx.Unride(motes, 0) end
			axe.Motes = nil
		end
		return since < math.max(Look.IMPACT_SECONDS, Tune.LIE_SECONDS + Tune.BREAK_SECONDS)
	end

	local fallAge = axe.FallAge
	if fallAge then
		-- Tipped back a beat, then down faster and faster onto the rectangle.
		local share = math.clamp((age - fallAge) / math.max(axe.FallSeconds, 1e-3), 0, 1)
		local wind = Tune.WIND_SHARE
		local tilt = if share < wind
			then -Tune.LEAN - Tune.WIND * math.sin(share / wind * math.pi / 2)
			else -Tune.LEAN - Tune.WIND + (math.pi / 2 + Tune.LEAN + Tune.WIND) * ((share - wind) / (1 - wind)) ^ 3
		local lift = hover * (1 - share) + axe.MeshSize.Z * (axe.Long / axe.MeshSize.X) * 0.5 * share
		pose(
			axe,
			axe.Feet + axe.Way * axe.From + UP * lift,
			tilt,
			axe.Long,
			Tune.GHOST_CLEAR * (1 - share * 0.5),
			-- Heating as it comes down, white-hot only over its last moment.
			Tune.GHOST_COLOR
				:Lerp(Tune.FLASH_COLOR, Tune.READY_HEAT ^ 2 + (1 - Tune.READY_HEAT ^ 2) * share * share)
				:Lerp(Tune.HOT_COLOR, math.clamp((share - 1 + Tune.FALL_WHITE) / Tune.FALL_WHITE, 0, 1))
		)
		-- Full, heating toward white as it comes down.
		local hot = Look.WARN_HEAT * share
		local color = minotaurFx.WARNING
		drawRect(
			axe,
			1,
			floorWarning.Pulse(axe.Rect, color, dt, Look.PULSE_HZ_END, hot),
			0,
			1,
			floorWarning.FillTint(color, hot)
		)
		if share >= 1 then
			axe.LandedAt = now
			land(casterId, axe)
		end
		return true
	end

	-- Standing over its caster, growing in jumps: where they stand, the way they aim.
	local jumps = GhostAxeCore.Jumps(age, axe.GrowSeconds)
	local hasJumped = jumps > axe.Jumps
	if hasJumped then
		-- From the size it is drawn at now, mid-gather.
		axe.JumpFrom = axe.Long / axe.Length
		axe.Jumps = jumps
		axe.JumpAge = age
	end
	local growth = jumps / AxeTune.JUMPS
	local since = age - axe.JumpAge
	local popShare = math.clamp(since / Tune.JUMP_SECONDS, 0, 1)
	local pop = backOut(popShare, Tune.JUMP_OVERSHOOT)
	local hop = math.sin(popShare * math.pi)
	local isFull = jumps >= AxeTune.JUMPS
	local heat = math.max(1 - since / Tune.JUMP_FLASH, if isFull then Tune.READY_HEAT else 0, 0)
	-- Gathering for the next one.
	local nextAt = (jumps + 1) / AxeTune.JUMPS * axe.GrowSeconds
	local wind = if isFull then 0 else math.clamp((age - (nextAt - Tune.JUMP_WIND)) / Tune.JUMP_WIND, 0, 1)
	wind = wind * wind * (3 - 2 * wind)
	local share = (axe.JumpFrom + (GhostAxeCore.Share(growth) - axe.JumpFrom) * pop) * (1 - Tune.JUMP_SQUEEZE * wind)
	local long, half = axe.Length * share, axe.HalfWidth * share
	local aim = axe.Aim
	if not aim then
		local look = root.CFrame.LookVector
		local flat = Vector3.new(look.X, 0, look.Z)
		aim = if flat.Magnitude > 1e-3 then flat.Unit else axe.Way
	end
	axe.Feet = minotaurFx.Floor(root.Position)
	axe.Way = aim
	axe.Long, axe.Half = long, half

	local rise = math.clamp(age / Tune.RISE_SECONDS, 0, 1)
	local up = backOut(rise, Tune.RISE_OVERSHOOT)
	local flicker = Tune.FLICKER * math.sin(now * 31) * math.sin(now * 17)
	local tilt = -Tune.LEAN + Tune.SWAY * math.sin(now * Tune.SWAY_RATE) - Tune.JUMP_ROCK * heat * heat
	local lift = hover + Tune.BOB * math.sin(now * Tune.SWAY_RATE * 1.7) + Tune.JUMP_HOP * axe.Size * hop
	local pivot = axe.Feet + aim * axe.From + UP * (lift - long * (1 - up))
	local glow = math.max(heat * heat, Tune.JUMP_GLOW * wind)
	pose(
		axe,
		pivot,
		tilt,
		long,
		(Tune.GHOST_CLEAR + (1 - Tune.GHOST_CLEAR) * (1 - rise)) * (1 - Tune.JUMP_SOLID * heat) + flicker,
		Tune.GHOST_COLOR
			:Lerp(Tune.FLASH_COLOR, glow)
			:Lerp(Tune.HOT_COLOR, math.clamp((heat - Tune.JUMP_WHITE) / (1 - Tune.JUMP_WHITE), 0, 1))
	)
	-- The warning: popped in, its outline pulsing faster as the axe grows and flaring with each jump, its fill swept
	-- along it to full as the axe finishes growing.
	local seen = 1 - floorWarning.PopClear(age)
	local charged = math.clamp(age / axe.GrowSeconds, 0, 1)
	local hot = Look.WARN_HEAT * heat
	local color = minotaurFx.WARNING
	drawRect(
		axe,
		floorWarning.PopScale(age),
		floorWarning.Pulse(axe.Rect, color, dt, floorWarning.PulseHz(charged), hot),
		1 - seen,
		charged,
		floorWarning.FillTint(color, hot)
	)
	-- Its edge, a fence of pixels rising faster as it grows; a jump throws a ring of them at once.
	local rate = Tune.FENCE_RATE.Min + (Tune.FENCE_RATE.Max - Tune.FENCE_RATE.Min) * growth
	local owed = axe.FenceOwed + rate * dt * seen
	local count = math.floor(owed)
	axe.FenceOwed = owed - count
	fence(axe, if hasJumped then count + Tune.FENCE_JUMP else count)

	local motes = axe.Motes
	if motes then
		local span = Tune.MOTE_RATE.Max - Tune.MOTE_RATE.Min
		minotaurFx.Feed(motes, "Embers", Tune.MOTE_RATE.Min + span * growth, dt)
		minotaurFx.Feed(motes, "Flames", Tune.FLAME_RATE.Min + (Tune.FLAME_RATE.Max - Tune.FLAME_RATE.Min) * growth, dt)
		-- A jump throws its embers off all at once.
		if hasJumped then minotaurFx.Feed(motes, "Embers", Tune.JUMP_EMBERS * jumps, 1) end
	end
	if not hasJumped then return true end

	local foot = axe.Feet + aim * axe.From
	minotaurFx.Burst("GhostRise", Tune.JUMP, foot, UP, minotaurFx.Sized(axe.Size * share))
	minotaurFx.Flash(foot + UP * hover, Tune.JUMP_LIGHT + Tune.JUMP_LIGHT_MORE * (jumps - 1))
	local jumped = ghostAxeFx.OnJumped
	if jumped then jumped(casterId, jumps) end
	return true
end

-- Every axe, `dt` game seconds on; `timeScale` is the match's.
function ghostAxeFx.Step(dt: number, timeScale: number)
	for casterId, axe in axes do
		if stepAxe(casterId, axe, dt) then continue end
		axes[casterId] = nil
		release(axe)
	end
	minotaurFx.Step(timeScale)
end

return ghostAxeFx

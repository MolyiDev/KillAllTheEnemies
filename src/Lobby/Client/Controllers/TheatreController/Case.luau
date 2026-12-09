--!nonstrict
-- The theatre's glass case as each show dresses it (tools/lobby/theatre.py builds it; Maps.md section 14): its neon
-- (the Accent* parts) in the show's colour, eased in with a flash and breathing; the frost that comes over the glass
-- between two shows and clears off the next; a glint run across the panes as a show comes on; and a hatch's rim
-- flaring as something drops through it, a puff of dust falling out of it. The surfaces (the marquee, the backdrop, the
-- hologram) are Screens'. Everything here is written only while it moves: a still case costs nothing a frame.
local Players = game:GetService("Players")
local fxBudget = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.fxBudget)

local Case = {}

local Tune = table.freeze({
	-- The accent's ease into a new colour, the flash's fade and the breath of the neon at rest (share of the way to
	-- white, and its period).
	ACCENT_EASE = 0.6,
	FLASH_SECONDS = 0.5,
	BREATH = 0.12,
	BREATH_SECONDS = 3.2,
	-- The frost: its seconds to come over the glass and to clear, how see-through it gets at its thickest.
	FROST_ON = 0.45,
	FROST_OFF = 0.7,
	FROST_MOST = 0.12,
	-- The glint across the panes: seconds across, its lean and width.
	GLINT_SECONDS = 0.75,
	GLINT_LEAN = math.rad(24),
	GLINT_WIDTH = 1.4,
	GLINT_MOST = 0.35,
	-- A hatch's rim flare and the dust that falls out of it.
	HATCH_SECONDS = 0.6,
	HATCH_DUST = 14,
})

local WHITE = Color3.new(1, 1, 1)
local DUST_COLOR = Color3.fromRGB(190, 192, 204)

export type TCase = {
	Model: Model,
	Stage: BasePart,
	Accents: { BasePart },
	Hatches: { { Rims: { BasePart }, Plate: BasePart, Under: Vector3, At: number } },
	Panes: { BasePart },
	Frosts: { BasePart },
	Glint: BasePart,
	Dust: ParticleEmitter,
	-- What it is drawn as now, and what is easing.
	AccentFrom: Color3,
	AccentTo: Color3,
	AccentAt: number,
	FlashAt: number,
	Flash: number,
	FrostFrom: number,
	FrostTo: number,
	FrostAt: number,
	Frost: number,
	GlintAt: number,
	Drawn: Color3?,
}

local function progress(now: number, at: number, seconds: number): number
	return math.clamp((now - at) / seconds, 0, 1)
end

local function easeOut(t: number): number
	return 1 - (1 - t) ^ 3
end

-- A see-through plate in front of `pane` on its stage side, matching it: the frost.
local function frostFor(pane: BasePart, parent: Instance): BasePart
	local frost = Instance.new("Part")
	frost.Name = pane.Name .. "Frost"
	frost.Anchored = true
	frost.CanCollide = false
	frost.CanQuery = false
	frost.CanTouch = false
	frost.CastShadow = false
	frost.Material = Enum.Material.SmoothPlastic
	frost.Color = WHITE
	frost.Transparency = 1
	frost.Size = Vector3.new(pane.Size.X, pane.Size.Y, 0.05)
	-- Just behind the pane, inside the case.
	frost.CFrame = pane.CFrame * CFrame.new(0, 0, pane.Size.Z / 2 + 0.05)
	frost.Parent = parent
	return frost
end

-- The case in `model` (Theatre.Case), its frost and glint made beside its glass; nil when the model is not the
-- generator's.
function Case.New(model: Model): TCase?
	local stage = model:FindFirstChild("Stage")
	if not stage then return nil end

	local accents, panes, hatches = {}, {}, {}
	for _, child in model:GetDescendants() do
		if not child:IsA("BasePart") then continue end
		if string.sub(child.Name, 1, 6) == "Accent" then
			table.insert(accents, child)
		elseif string.match(child.Name, "^Glass%a+$") then
			table.insert(panes, child)
		end
	end
	for index = 1, 9 do
		local hatch = model:FindFirstChild("Hatch" .. index)
		if not hatch then break end
		local rims = {}
		for _, child in hatch:GetChildren() do
			if child:IsA("BasePart") and string.sub(child.Name, 1, 3) == "Rim" then table.insert(rims, child) end
		end
		local plate = hatch:FindFirstChild("Plate") :: BasePart
		hatches[index] = { Rims = rims, Plate = plate, Under = plate.Position, At = -math.huge }
		for _, rim in rims do
			table.insert(accents, rim)
		end
	end

	local effects = Instance.new("Folder")
	effects.Name = "TheatreCase"
	effects.Parent = model
	local frosts = {}
	for index, pane in panes do
		frosts[index] = frostFor(pane, effects)
	end
	local glint = Instance.new("Part")
	glint.Name = "Glint"
	glint.Anchored = true
	glint.CanCollide = false
	glint.CanQuery = false
	glint.CanTouch = false
	glint.CastShadow = false
	glint.Material = Enum.Material.Neon
	glint.Color = WHITE
	glint.Transparency = 1
	glint.Parent = effects
	-- The dust a hatch lets fall: one emitter, moved to the hatch and thrown (one hatch a frame at most).
	local holder = Instance.new("Attachment")
	holder.Name = "Dust"
	holder.Parent = stage
	local dust = Instance.new("ParticleEmitter")
	dust.Name = "HatchDust"
	dust.Enabled = false
	dust.Texture = "rbxasset://textures/particles/smoke_main.dds"
	dust.Color = ColorSequence.new(DUST_COLOR)
	dust.LightInfluence = 0.6
	dust.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.6), NumberSequenceKeypoint.new(1, 2.2) })
	dust.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.35),
		NumberSequenceKeypoint.new(0.4, 0.6),
		NumberSequenceKeypoint.new(1, 1),
	})
	dust.Lifetime = NumberRange.new(0.6, 1.1)
	dust.Speed = NumberRange.new(4, 9)
	dust.SpreadAngle = Vector2.new(35, 35)
	dust.EmissionDirection = Enum.NormalId.Bottom
	dust.Acceleration = Vector3.new(0, 6, 0)
	dust.Drag = 3
	dust.Rotation = NumberRange.new(0, 360)
	dust.RotSpeed = NumberRange.new(-60, 60)
	dust.Parent = holder

	local first = if accents[1] then accents[1].Color else WHITE
	local case: TCase = {
		Model = model,
		Stage = stage,
		Accents = accents,
		Hatches = hatches,
		Panes = panes,
		Frosts = frosts,
		Glint = glint,
		Dust = dust,
		AccentFrom = first,
		AccentTo = first,
		AccentAt = -math.huge,
		FlashAt = -math.huge,
		Flash = 0,
		FrostFrom = 0,
		FrostTo = 0,
		FrostAt = -math.huge,
		Frost = -1,
		GlintAt = -math.huge,
		Drawn = nil,
	}
	return case
end

-- The case's neon eases into `color`, flaring as it does.
function Case.SetAccent(case: TCase, color: Color3, now: number)
	if color == case.AccentTo then return end
	local into = easeOut(progress(now, case.AccentAt, Tune.ACCENT_EASE))
	case.AccentFrom = case.AccentFrom:Lerp(case.AccentTo, into)
	case.AccentTo = color
	case.AccentAt = now
	Case.Flash(case, 0.8, now)
end

-- The neon flares toward white by `amount` (0 to 1), dying over FLASH_SECONDS.
function Case.Flash(case: TCase, amount: number, now: number)
	local left = case.Flash * (1 - progress(now, case.FlashAt, Tune.FLASH_SECONDS))
	case.Flash = math.max(left, amount)
	case.FlashAt = now
end

-- The frost comes over the glass (`isOn`) or clears off it.
function Case.Frost(case: TCase, isOn: boolean, now: number)
	local to = if isOn then 1 else 0
	if to == case.FrostTo then return end
	local seconds = if case.FrostTo > case.FrostFrom then Tune.FROST_ON else Tune.FROST_OFF
	local share = easeOut(progress(now, case.FrostAt, seconds))
	case.FrostFrom = case.FrostFrom + (case.FrostTo - case.FrostFrom) * share
	case.FrostTo = to
	case.FrostAt = now
end

-- Seconds the frost takes to come over the glass.
Case.FROST_ON = Tune.FROST_ON

-- A light run across the panes, left to right as the plaza sees them.
function Case.Glint(case: TCase, now: number)
	case.GlintAt = now
end

-- Hatch `index` lets something through: its rim flares and a puff of dust falls out of it.
function Case.Open(case: TCase, index: number, now: number)
	local hatch = case.Hatches[index]
	if not hatch then return end
	hatch.At = now
	local holder = case.Dust.Parent :: Attachment
	holder.WorldPosition = hatch.Under - Vector3.yAxis * 0.4
	fxBudget.Emit(case.Dust, Tune.HATCH_DUST, holder.WorldPosition)
end

-- The hatch nearest `at` (flat), and how far.
function Case.HatchNear(case: TCase, at: Vector3): (number?, number)
	local best, bestDistance = nil, math.huge
	for index, hatch in case.Hatches do
		local off = hatch.Under - at
		local distance = Vector2.new(off.X, off.Z).Magnitude
		if distance < bestDistance then
			best, bestDistance = index, distance
		end
	end
	return best, bestDistance
end

-- Whether the case has anything still moving at `now`.
local function isMoving(case: TCase, now: number): boolean
	return now - case.AccentAt < Tune.ACCENT_EASE
		or now - case.FlashAt < Tune.FLASH_SECONDS
		or now - case.FrostAt < math.max(Tune.FROST_ON, Tune.FROST_OFF)
		or now - case.GlintAt < Tune.GLINT_SECONDS
end

-- A frame at `now`: the neon (breathing), the frost, the glint and the hatches.
function Case.Step(case: TCase, now: number)
	-- The neon: its colour, the flash over it and a slow breath, written when it changes by a step the eye sees.
	local into = easeOut(progress(now, case.AccentAt, Tune.ACCENT_EASE))
	local color = case.AccentFrom:Lerp(case.AccentTo, into)
	local flash = case.Flash * (1 - progress(now, case.FlashAt, Tune.FLASH_SECONDS))
	local breath = Tune.BREATH * (0.5 + 0.5 * math.sin(now * 2 * math.pi / Tune.BREATH_SECONDS))
	local drawn = color:Lerp(WHITE, math.max(flash, breath * 0.6))
	local last = case.Drawn
	if
		not last
		or math.abs(last.R - drawn.R) + math.abs(last.G - drawn.G) + math.abs(last.B - drawn.B) > 0.012
		or isMoving(case, now)
	then
		case.Drawn = drawn
		for _, part in case.Accents do
			part.Color = drawn
		end
		for _, hatch in case.Hatches do
			local flare = 1 - progress(now, hatch.At, Tune.HATCH_SECONDS)
			if flare <= 0 then continue end
			for _, rim in hatch.Rims do
				rim.Color = drawn:Lerp(WHITE, flare)
			end
		end
	end

	-- The frost.
	local seconds = if case.FrostTo > case.FrostFrom then Tune.FROST_ON else Tune.FROST_OFF
	local frost = case.FrostFrom + (case.FrostTo - case.FrostFrom) * easeOut(progress(now, case.FrostAt, seconds))
	if frost ~= case.Frost then
		case.Frost = frost
		local transparency = 1 - (1 - Tune.FROST_MOST) * frost
		local tint = WHITE:Lerp(color, 0.18)
		for _, part in case.Frosts do
			part.Transparency = transparency
			part.Color = tint
		end
	end

	-- The glint: a leaning bar of light run across all the panes, faded in and out at its ends.
	local glint = case.Glint
	local share = progress(now, case.GlintAt, Tune.GLINT_SECONDS)
	if share < 1 and #case.Panes > 0 then
		local left, right = math.huge, -math.huge
		local pane = case.Panes[1]
		for _, each in case.Panes do
			local x = each.Position.X
			left = math.min(left, x - each.Size.X / 2)
			right = math.max(right, x + each.Size.X / 2)
		end
		-- Left to right as the plaza sees them: the plaza looks down +Z, so its left is +X.
		local x = right + (left - right) * easeOut(share)
		glint.Size = Vector3.new(Tune.GLINT_WIDTH, pane.Size.Y * 1.05, 0.04)
		glint.CFrame = CFrame.new(x, pane.Position.Y, pane.Position.Z - pane.Size.Z / 2 - 0.03)
			* CFrame.Angles(0, 0, Tune.GLINT_LEAN)
		glint.Transparency = 1 - Tune.GLINT_MOST * math.sin(share * math.pi)
	elseif glint.Transparency < 1 then
		glint.Transparency = 1
	end
end

-- The case's own pieces taken down (the frost, the glint).
function Case.Destroy(case: TCase)
	local folder = case.Model:FindFirstChild("TheatreCase")
	if folder then folder:Destroy() end
	local holder = case.Dust.Parent
	if holder then holder:Destroy() end
end

return Case

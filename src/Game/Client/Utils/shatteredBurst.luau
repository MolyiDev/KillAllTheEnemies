-- What the shattered giants' blows throw out, in the layers of the shipped bosses' (the breaker's strikes, VFX.md 51 and 131; deepLayers in the Molten
-- Giant's light): a heart gone in a blink with a few long bars, some of them dark; voxels of every size that jump out and hang, a third of them unlit; streaks
-- that end dark; the floor's own rubble and dust. Asked for in coreGiantLayers' names, whose other layers are thrown as they are. By how near the
-- player's eye it lands: one at the lens keeps small voxels alone, for a cube or a puff there would lie over half the view while there is a blow to
-- read. In a scene all of it is thrown: its camera frames it.
local coreGiantLayers = require(script.Parent.coreGiantLayers)
local creatureFx = require(script.Parent.creatureFx)
local dinoFx = require(script.Parent.dinoFx)
local houseFire = require(script.Parent.Parent.Parent.GlobalClient.Utils.houseFire)
local nearView = require(script.Parent.Parent.Parent.GlobalClient.Utils.nearView)

local shatteredBurst = {}

local BLOCK = creatureFx.SPRITES.BLOCK
local numbers, ramp = creatureFx.Numbers, creatureFx.Ramp
local VIOLET, Flame = coreGiantLayers.VIOLET, houseFire.Flame

local Tune = table.freeze({
	-- Nearer than this the small ones alone.
	NEAR = 28,
	NEAR_SHARE = 0.5,
})

-- Voxels of every size round `size`: one size reads as confetti.
local function sizes(size: number): NumberSequence
	local own = size * 0.45
	return NumberSequence.new({
		NumberSequenceKeypoint.new(0, size, own),
		NumberSequenceKeypoint.new(0.7, size * 0.85, own * 0.8),
		NumberSequenceKeypoint.new(1, 0),
	})
end

local throw, warm = dinoFx.NewThrower("ShatteredBurst", 6, function(layer)
	for name, color in
		{
			Bars = ramp(VIOLET.Pale, VIOLET.Hue),
			ShadeBars = ramp(VIOLET.Deep, VIOLET.Cool),
			FireBars = ramp(Flame.Hot, Flame.Amber, Flame.Orange),
		}
	do
		local isDark = name == "ShadeBars"
		layer(name, BLOCK, function(emitter)
			emitter.SpreadAngle = Vector2.new(85, 85)
			emitter.Orientation = Enum.ParticleOrientation.VelocityParallel
			emitter.Squash = numbers({ 0, -3.6, 1, -2.8 })
			emitter.Lifetime = NumberRange.new(0.06, 0.1)
			emitter.Speed = NumberRange.new(80, 160)
			emitter.Drag = 11
			emitter.Size = numbers({ 0, 1.2, 1, 0.4 })
			emitter.Color = color
			emitter.LightEmission = if isDark then 0 else 1
			emitter.Brightness = if isDark then 1 else 1.7
		end)
	end
	for name, color in
		{
			Streaks = ramp(VIOLET.Pale, VIOLET.Hue, VIOLET.Deep, VIOLET.Cool),
			FireStreaks = ramp(Flame.Yellow, Flame.Orange, Flame.Red, Flame.Burnt),
		}
	do
		layer(name, BLOCK, function(emitter)
			emitter.SpreadAngle = Vector2.new(58, 58)
			emitter.Orientation = Enum.ParticleOrientation.VelocityParallel
			emitter.Squash = numbers({ 0, -2.4, 1, -1.1 })
			emitter.Lifetime = NumberRange.new(0.26, 0.44)
			emitter.Speed = NumberRange.new(55, 105)
			emitter.Drag = 1.6
			emitter.Acceleration = Vector3.new(0, -40, 0)
			emitter.Size = numbers({ 0, 1.15, 0.6, 0.85, 1, 0.1 })
			emitter.Color = color
			emitter.LightEmission = 0.8
			emitter.Brightness = 1.6
		end)
	end
	-- Its body: out fast, stopped, and falling as they go.
	for name, look in
		{
			Voxels = { ramp(VIOLET.Pale, VIOLET.Hue, VIOLET.Deep, VIOLET.Cool), 1.3, 0.4, 1.5 },
			VoxelsShade = { ramp(VIOLET.Deep, VIOLET.Cool), 1.2, 0, 1 },
			-- By the lens.
			Near = { ramp(VIOLET.Pale, VIOLET.Hue, VIOLET.Deep), 0.42, 0.4, 1.4 },
		} :: { [string]: { any } }
	do
		layer(name, BLOCK, function(emitter)
			emitter.SpreadAngle = Vector2.new(80, 80)
			emitter.Lifetime = NumberRange.new(0.45, 0.85)
			emitter.Speed = NumberRange.new(18, 58)
			emitter.Drag = 4.6
			emitter.Acceleration = Vector3.new(0, -30, 0)
			emitter.Size = sizes(look[2])
			emitter.Color = look[1]
			emitter.LightEmission = look[3]
			emitter.Brightness = look[4]
		end)
	end
	-- The heart of a small blow: a spark, never a plate.
	layer("Hit", BLOCK, function(emitter)
		emitter.Lifetime = NumberRange.new(0.06, 0.08)
		emitter.Speed = NumberRange.new(0)
		emitter.Size = numbers({ 0, 1.9, 0.5, 1.2, 1, 0.2 })
		emitter.Color = ramp(VIOLET.Pale, VIOLET.Hue)
		emitter.LightEmission = 1
		emitter.Brightness = 1.5
		emitter.ZOffset = 1
	end)
	-- Lava thrown up in a crown, heavy, a dark skin on it before it lands.
	layer("Gush", BLOCK, function(emitter)
		emitter.SpreadAngle = Vector2.new(26, 26)
		emitter.Lifetime = NumberRange.new(0.7, 1.15)
		emitter.Speed = NumberRange.new(18, 46)
		emitter.Acceleration = Vector3.new(0, -66, 0)
		emitter.Size = sizes(1.2)
		emitter.Color = coreGiantLayers.Ramps.Lava
		emitter.LightEmission = 0.4
		emitter.Brightness = 1.5
	end)
	-- The floor broken small, in its own colour, and what drips off what was molten.
	layer("Rubble", BLOCK, function(emitter)
		emitter.SpreadAngle = Vector2.new(58, 58)
		emitter.Lifetime = NumberRange.new(0.6, 1)
		emitter.Speed = NumberRange.new(14, 40)
		emitter.Acceleration = Vector3.new(0, -70, 0)
		emitter.Size = sizes(0.8)
		emitter.LightEmission = 0
		coreGiantLayers.Dusty(emitter)
	end)
	layer("RubbleNear", BLOCK, function(emitter)
		emitter.SpreadAngle = Vector2.new(58, 58)
		emitter.Lifetime = NumberRange.new(0.5, 0.8)
		emitter.Speed = NumberRange.new(12, 32)
		emitter.Acceleration = Vector3.new(0, -70, 0)
		emitter.Size = sizes(0.32)
		emitter.LightEmission = 0
		coreGiantLayers.Dusty(emitter)
	end)
	layer("Drip", BLOCK, function(emitter)
		emitter.SpreadAngle = Vector2.new(14, 14)
		emitter.Lifetime = NumberRange.new(0.6, 0.9)
		emitter.Speed = NumberRange.new(1, 5)
		emitter.Acceleration = Vector3.new(0, -56, 0)
		emitter.Size = sizes(0.7)
		emitter.Color = coreGiantLayers.Ramps.Lava
		emitter.LightEmission = 0.5
		emitter.Brightness = 1.4
	end)
end, 3)

-- What each of coreGiantLayers' is thrown as here: { layer, how many for one }.
local AS: { [string]: { { any } } } = table.freeze({
	VioletBars = { { "Bars", 0.45 }, { "ShadeBars", 0.2 }, { "Voxels", 0.4 } },
	VioletStreaks = { { "Streaks", 0.8 } },
	Violet = { { "Voxels", 0.8 }, { "VoxelsShade", 0.3 } },
	VioletShade = { { "VoxelsShade", 0.9 } },
	Chunks = { { "Voxels", 1.1 }, { "VoxelsShade", 0.6 } },
	FireBars = { { "FireBars", 0.5 } },
	FireStreaks = { { "FireStreaks", 0.8 } },
	Grit = { { "Rubble", 1 } },
	Drop = { { "Drip", 2 } },
	VioletHit = { { "Hit", 1 } },
	Splinters = { { "Near", 1 } },
	VioletChips = { { "Near", 1 } },
}) :: any
-- What fills the view from near.
local BIG: { [string]: boolean } = table.freeze({
	Voxels = true,
	Rubble = true,
	Streaks = true,
	FireStreaks = true,
	FireBars = true,
	Lava = true,
	Skin = true,
	Gush = true,
	VoxelsShade = true,
	Bars = true,
	ShadeBars = true,
	Dust = true,
	Press = true,
	Soot = true,
	VioletGlow = true,
	FireGlow = true,
	VioletCore = true,
	FireCore = true,
}) :: any
local GUSH = table.freeze({ { "Gush", 1 } })
-- What is thrown there in its place; nothing for the rest of them.
local SMALL: { [string]: string } = table.freeze({
	Voxels = "Near",
	VoxelsShade = "Near",
	Rubble = "RubbleNear",
	Gush = "Drip",
})
local own, theirs = {}, {}

-- As coreGiantLayers.Throw: `layers` ({ name, count } each) out of `at`, round `way`.
function shatteredBurst.Throw(at: Vector3, way: Vector3?, layers: { { any } })
	table.clear(own)
	table.clear(theirs)
	local isNear = (at - nearView.Eye()).Magnitude < Tune.NEAR
	local near = 0
	for _, asked in layers do
		local as = if asked[1] == "Gush" then GUSH else AS[asked[1]]
		if not as then
			if not (isNear and BIG[asked[1]]) then table.insert(theirs, asked) end
			continue
		end
		for _, part in as do
			local count = part[2] * asked[2]
			if isNear and BIG[part[1]] then
				local small = SMALL[part[1]]
				if small == "Near" then
					near += count * Tune.NEAR_SHARE
				elseif small then
					table.insert(own, { small, math.ceil(count * Tune.NEAR_SHARE) })
				end
			else
				table.insert(own, { part[1], math.max(math.round(count), 1) })
			end
		end
	end
	if near > 0 then table.insert(own, { "Near", math.ceil(near) }) end
	if #own > 0 then throw(at, way, own) end
	if #theirs > 0 then coreGiantLayers.Throw(at, way, theirs) end
end

-- Lava stood up in a crown `reach` round `at`, `count` cubes of it.
function shatteredBurst.Splash(at: Vector3, reach: number, count: number)
	for index = 1, 4 do
		local turn = index * math.pi / 2 + 0.6
		local out = Vector3.new(math.cos(turn), 0, math.sin(turn))
		shatteredBurst.Throw(at + out * reach * 0.7, out * 0.35 + Vector3.yAxis, { { "Gush", count / 4 } })
	end
end

-- One of its bursts' copies built a call, ahead of the fight: true once all are there.
shatteredBurst.Warm = warm :: () -> boolean

return shatteredBurst

-- What a potion drunk throws about (Effects.PotionDrinkFx, Assets/effects/potiondrink), in the potion's own colour: the
-- pad's flick, what the bottle sheds in the air, the slap in the palm, the fizz as its stopper comes out, the drops off
-- the lips, the burst as it takes hold and the empty bottle broken on the floor. potionDrink says when.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local GlobalUtils = script.Parent.Parent.Parent.GlobalClient.Utils
local fxBudget = require(GlobalUtils.fxBudget)
local fxPaint = require(GlobalUtils.fxPaint)
local kitLayers = require(GlobalUtils.kitLayers)

local potionDrinkFx = {}

-- The kit's own violet, moved to the potion's colour.
local KEY = Color3.fromRGB(170, 70, 245)
local COUNTS: { [string]: { [string]: number } } = table.freeze({
	Flick = { Core = 1, Ring = 1, Pixels = 9 },
	Catch = { Core = 1, Bars = 4, Pixels = 10 },
	Pop = { Core = 1, Ring = 1, Bars = 5, Pixels = 9, Fizz = 18 },
	Spit = { Pixels = 6 },
	Knock = { Pixels = 3 },
	Gulp = { Pixels = 5 },
	Power = { Core = 1, Glow = 1, Ring = 1, Rays = 9, Pixels = 26, Shade = 10, Glints = 10 },
	Smash = { Core = 1, Ring = 1, Glass = 16, Pixels = 11 },
})
-- The same seen from behind the drinker's own eyes, where they go off in the view's face: no flash, no rays, fewer pixels.
local VIEW_COUNTS: { [string]: { [string]: number } } = table.freeze({
	Catch = { Pixels = 7 },
	Pop = { Near = 12, Fizz = 7 },
	Spit = {},
	Power = { Pixels = 12, Glints = 10 },
})
local Tune = table.freeze({
	-- What a bottle in the air sheds a second.
	SHED = 60,
	-- The light it throws as it takes hold (VFX.md 86): a flash on the body, spreading as it dies.
	FLASH_BRIGHTNESS = 0.75,
	FLASH_RANGE = 15,
	FLASH_SECONDS = 0.45,
	-- In first person the burst goes off this far ahead of the body and under its middle, so it rises through the view.
	VIEW_AHEAD = 5,
	VIEW_UNDER = 2.4,
	-- Over the floor, so a flat ring never fights it for depth.
	LIFT = 0.08,
})

type TFlash = { Light: PointLight, Age: number }

local kit = kitLayers.New({ Ring = true })
local flashes: { TFlash } = {}

local function templates(): Instance?
	if not kit.Templates then
		local effects = ReplicatedStorage:FindFirstChild("Effects")
		kit.Templates = if effects then effects:FindFirstChild("PotionDrinkFx") else nil
	end

	return kit.Templates
end

-- `name` thrown at `at`, its +Y along `up`, in `color`; `isView`: before the drinker's own eyes.
function potionDrinkFx.Throw(name: string, at: Vector3, up: Vector3, color: Color3, isView: boolean?)
	local found = templates()
	if not found or not found:FindFirstChild(name) then return end
	kitLayers.Painted(kit, fxPaint.Of(KEY, color), function()
		local layers = kitLayers.Place(kit, name, at, up)
		local counts = if isView then VIEW_COUNTS[name] or COUNTS[name] else COUNTS[name]
		for layer, count in counts do
			local emitter = layers.Emitters[layer]
			if emitter then fxBudget.Emit(emitter, count, at) end
		end
	end)
end

-- The empty bottle broken at `at`, on the floor.
function potionDrinkFx.Smash(at: Vector3, color: Color3)
	potionDrinkFx.Throw("Smash", at + Vector3.yAxis * Tune.LIFT, Vector3.yAxis, color)
end

-- It takes hold of the body whose root is `root`: the burst out of its chest and its light.
function potionDrinkFx.Power(root: BasePart, color: Color3, isView: boolean?)
	local at = if isView
		then root.Position + root.CFrame.LookVector * Tune.VIEW_AHEAD - Vector3.yAxis * Tune.VIEW_UNDER
		else root.Position + Vector3.yAxis * 0.4
	potionDrinkFx.Throw("Power", at, Vector3.yAxis, color, isView)
	local light = Instance.new("PointLight")
	light.Color = color
	light.Brightness = Tune.FLASH_BRIGHTNESS
	light.Range = Tune.FLASH_RANGE
	light.Parent = root
	table.insert(flashes, { Light = light, Age = 0 })
end

-- A tail for `bottle`, shedding while its emitter is on; nil without the kit. It goes with the bottle.
function potionDrinkFx.Tail(bottle: BasePart, color: Color3): ParticleEmitter?
	local found = templates()
	local template = if found then found:FindFirstChild("Tail") else nil
	if not template then return nil end
	local tail = template:Clone()
	local paint = fxPaint.Of(KEY, color)
	if paint then fxPaint.Apply(tail, paint) end
	tail.Parent = bottle
	local emitter = tail:FindFirstChildOfClass("ParticleEmitter")
	if emitter then emitter.Rate = Tune.SHED * fxBudget.Share() end
	return emitter
end

-- One frame.
function potionDrinkFx.Step(dt: number)
	kitLayers.EndFrame(kit)
	for i = #flashes, 1, -1 do
		local flash = flashes[i]
		flash.Age += dt
		local left = 1 - flash.Age / Tune.FLASH_SECONDS
		if left <= 0 or not flash.Light.Parent then
			flash.Light:Destroy()
			table.remove(flashes, i)
			continue
		end
		flash.Light.Brightness = Tune.FLASH_BRIGHTNESS * left * left
		flash.Light.Range = Tune.FLASH_RANGE * (1.3 - 0.3 * left)
	end
end

return potionDrinkFx

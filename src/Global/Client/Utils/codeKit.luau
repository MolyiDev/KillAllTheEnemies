-- A kitLayers kit whose templates are described in code instead of kept in the place: a template is a name and its
-- layers, each an emitter dressed in the house look (VFX.md 30, 105: loose squares are studded voxels, puffs take their
-- sheet, nothing is lit by the world). It is thrown, sized and painted as any kit is, its copies kept apart: what these
-- throw (a crowd of young, a ring of crystals) is all round the player at once.
local burstLayers = require(script.Parent.burstLayers)
local fxPaint = require(script.Parent.fxPaint)
local houseFire = require(script.Parent.houseFire)
local kitLayers = require(script.Parent.kitLayers)
local voxels = require(script.Parent.voxels)

local codeKit = {}

codeKit.Sprites = table.freeze({
	-- Assets/effects/pistol/images.json.
	SOFT = "rbxassetid://131076345923453",
	BLOCK = voxels.BLOCK,
	PUFF = houseFire.Sprites.PUFF,
	FATFRAME = "rbxassetid://75984748419851",
})

-- Sets what a layer is besides its sprite.
export type TLayer = (emitter: ParticleEmitter) -> ()
export type TDescribe = (layer: (name: string, texture: string, set: TLayer) -> ()) -> ()
-- How many of each layer a throw has, from the fewest to the most.
export type TCounts = { [string]: NumberRange }

function codeKit.Numbers(keys: { number }): NumberSequence
	local points = table.create(#keys / 2)
	for index = 1, #keys, 2 do
		points[(index + 1) / 2] = NumberSequenceKeypoint.new(keys[index], keys[index + 1])
	end
	return NumberSequence.new(points)
end

-- `...` evenly along a life.
function codeKit.Ramp(...: Color3): ColorSequence
	local colors = { ... }
	local points = table.create(#colors)
	for index, color in colors do
		points[index] = ColorSequenceKeypoint.new((index - 1) / (#colors - 1), color)
	end
	return ColorSequence.new(points)
end

-- A kit of `templates`, by name; `floorSized` its layers that lie on the floor (kitLayers.New).
function codeKit.New(
	name: string,
	templates: { [string]: TDescribe },
	floorSized: { [string]: boolean }?
): kitLayers.TKit
	local kit = kitLayers.New(floorSized or {})
	local folder = Instance.new("Folder")
	folder.Name = name
	for templateName, describe in templates do
		local host = Instance.new("Attachment")
		host.Name = templateName
		describe(function(layerName: string, texture: string, set: TLayer)
			local emitter = Instance.new("ParticleEmitter")
			emitter.Name = layerName
			emitter.Texture = texture
			emitter.LightInfluence = 0
			emitter.Enabled = false
			emitter.Rate = 0
			emitter.EmissionDirection = Enum.NormalId.Top
			emitter.Rotation = if texture == codeKit.Sprites.PUFF then NumberRange.new(0, 360) else NumberRange.new(0)
			set(emitter)
			if texture == codeKit.Sprites.PUFF then houseFire.Sheet(emitter) end
			-- Now, not on the next frame: a copy is cloned from it the first time it is thrown.
			if texture == codeKit.Sprites.BLOCK then voxels.Paint(emitter) end
			emitter.Parent = host
		end)
		host.Parent = folder
	end
	kit.Templates = folder
	kitLayers.KeepApart(kit)
	return kit
end

-- Template `name` thrown at `at`, up or along `up`, as many of each layer as `counts` says, `size` times its own size.
function codeKit.Burst(kit: kitLayers.TKit, name: string, counts: TCounts, at: Vector3, up: Vector3?, size: number?)
	local layers = kitLayers.PlaceSized(kit, name, size or 1, at, up or Vector3.yAxis)
	for layer, range in counts do
		burstLayers.Emit(layers, layer, burstLayers.Roll(range))
	end
end

-- `run` with the kit's own colour `key` moved to `color` (nil: as it is).
function codeKit.Painted(kit: kitLayers.TKit, key: Color3, color: Color3?, run: () -> ())
	kitLayers.Painted(kit, fxPaint.Of(key, color), run)
end

return codeKit

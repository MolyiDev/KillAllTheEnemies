-- The Whip as it is seen, in the house look (VFX.md 30: glowing pixels), in the white-hot gold of its cracker (VFX.md
-- 46: a special with no element keeps its own colour; the cracker is the only thing on it that glows). At rest a spark
-- pops off the cracker now and then, so the sweet spot shows. A crack drags a ribbon of light behind the lash's end as
-- it is thrown, then breaks where the cracker turns over: a small blast in the Rocket Launcher's glow (VFX.md 51: a
-- white-hot flash, stretched bars of light, hot streaks flung on down the line, little pops, glints), light running
-- out down the lash to it, and, when it breaks near the floor, the sweet spot's light and dust on it. A body caught at
-- the sweet spot snaps (a flash, bars of light, pixels); one the lash only crossed shows a welt of sparks. Sizes in
-- first person are a quarter where they are in the face (VFX.md 46's CLOSE_SCALE).
-- The look is on templates at ReplicatedStorage.Effects.WhipFx, a place instance, not Rojo, made by Assets/effects/whip
-- (its README.md); a template the place lacks is skipped, so this ships before they are pasted.
-- No --!native: this is engine calls end to end.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local kitLayers = require(script.Parent.kitLayers)
local burstLayers = require(script.Parent.burstLayers)
local heldRide = require(script.Parent.heldRide)

local whipFx = {}

type TLayers = kitLayers.TLayers

local emit = burstLayers.Emit
local roll = burstLayers.Roll

local KIT = "WhipFx"

local Tune = table.freeze({
	-- Counts a burst throws, by template and layer (a NumberRange each, so no two match).
	CRACK = {
		Bloom = NumberRange.new(1, 1),
		Core = NumberRange.new(1, 1),
		Afterglow = NumberRange.new(1, 1),
		Rays = NumberRange.new(12, 16),
		-- A crack is every shot: the deep tones are swapped in, not added (VFX.md 68).
		DarkRays = NumberRange.new(5, 6),
		Streaks = NumberRange.new(10, 14),
		Pops = NumberRange.new(4, 6),
		Pixels = NumberRange.new(6, 8),
		Shade = NumberRange.new(3, 4),
		Glints = NumberRange.new(5, 7),
	},
	MARK = {
		Wash = NumberRange.new(1, 1),
		Puffs = NumberRange.new(4, 6),
		Grit = NumberRange.new(6, 9),
		Scuff = NumberRange.new(1, 1),
	},
	SNAP = {
		Core = NumberRange.new(1, 1),
		Rays = NumberRange.new(5, 7),
		Pixels = NumberRange.new(5, 7),
		Shade = NumberRange.new(2, 3),
	},
	WELT = { Pixels = NumberRange.new(3, 5), Core = NumberRange.new(1, 1) },
	GLINT = { Glint = NumberRange.new(1, 1), Pixels = NumberRange.new(1, 2) },
	-- First person draws a quarter of the size near the eye (VFX.md 46); the crack itself is far down the line, so it
	-- keeps more of its size there.
	CLOSE_SCALE = 0.25,
	CLOSE_CRACK = 0.7,
	-- The light running out down the lash as it breaks: from FLASH_FROM of the way along to the cracker, lit at once
	-- and fading over FLASH_SECONDS.
	FLASH_FROM = 0.35,
	FLASH_SECONDS = 0.12,
	-- A spark off the cracker every this many seconds at rest (fewest, most).
	GLINT_SECONDS = NumberRange.new(0.35, 0.8),
})

-- A holder's ribbon: two attachments moved onto the lash's end each frame (the cracker, and a little back along the
-- lash), the Trail between them.
type TRibbon = { Carrier: Weld, Root: Attachment, Tip: Attachment, Trail: Trail, IsOn: boolean }

-- A crack's light along the lash: a Beam between two attachments, fading.
type TFlash = { Beam: Beam, From: Attachment, To: Attachment, BornAt: number, Width: number }

local kit = kitLayers.New({ Wash = true, Scuff = true })
local ribbons: { [any]: TRibbon } = {}
local flashes: { TFlash } = {}
local spareFlashes: { TFlash } = {}
local random = Random.new()

local function templates(): Instance?
	local found = kit.Templates
	if found and found.Parent then return found end
	local effects = ReplicatedStorage:FindFirstChild("Effects")
	local folder = if effects then effects:FindFirstChild(KIT) else nil
	kit.Templates = folder
	return folder
end

-- A copy of template `name` placed at `at` (+Y along `up`), grown to `size`, or nil when the place lacks it.
local function place(name: string, at: Vector3, up: Vector3?, size: number?): TLayers?
	local folder = templates()
	if not folder or not folder:FindFirstChild(name) then return nil end
	return kitLayers.PlaceSized(kit, name, size or 1, at, up)
end

local function burst(name: string, counts: { [string]: NumberRange }, at: Vector3, up: Vector3?, size: number?)
	local layers = place(name, at, up, size)
	if not layers then return end
	for layer, range in counts do
		emit(layers, layer, roll(range))
	end
end

-- ================================================================ The lash

-- The ribbon behind the lash's end of the whip held by `key` (a character), lit while the lash is thrown
-- (whipMotion.IsLashing), so the throw's path shows and a walk with the whip does not trail: `tip` the cracker and
-- `behind` a point a little back along the lash, where they are drawn this frame on `host` (the Handle the whip is
-- drawn with, where it stands as they are read).
function whipFx.Lash(key: any, host: BasePart, tip: Vector3, behind: Vector3)
	local folder = templates()
	local template = if folder then folder:FindFirstChild("Ribbon") else nil
	if not template or not template:IsA("Trail") then return end
	local ribbon = ribbons[key]
	if not ribbon then
		local carrier, carried = heldRide.Carrier("WhipRibbon")
		local rootAttachment = Instance.new("Attachment")
		rootAttachment.Name = "WhipRibbonRoot"
		rootAttachment.Parent = carrier
		local tipAttachment = Instance.new("Attachment")
		tipAttachment.Name = "WhipRibbonTip"
		tipAttachment.Parent = carrier
		local trail = template:Clone()
		trail.Attachment0 = rootAttachment
		trail.Attachment1 = tipAttachment
		trail.Enabled = false
		trail.Parent = Workspace.Terrain
		ribbon = { Carrier = carried, Root = rootAttachment, Tip = tipAttachment, Trail = trail, IsOn = false }
		ribbons[key] = ribbon
	end

	-- Placed before it is lit, so it never streaks from where it was last.
	heldRide.Carry(ribbon.Carrier, host)
	local unhost = host.CFrame:Inverse()
	ribbon.Root.CFrame = CFrame.new(unhost * behind)
	ribbon.Tip.CFrame = CFrame.new(unhost * tip)
	if ribbon.IsOn then return end
	ribbon.IsOn = true
	ribbon.Trail.Enabled = true
end

-- The ribbon of `key`'s whip goes out (its trail fades on its own).
function whipFx.LashOff(key: any)
	local ribbon = ribbons[key]
	if not ribbon or not ribbon.IsOn then return end
	ribbon.IsOn = false
	ribbon.Trail.Enabled = false
end

-- The holder `key` has put the whip away: its ribbon goes.
function whipFx.Drop(key: any)
	local ribbon = ribbons[key]
	if not ribbon then return end
	ribbons[key] = nil
	ribbon.Trail:Destroy()
	local carrier = ribbon.Carrier.Part1
	if carrier then carrier:Destroy() end
end

-- A spare flash, or a new one from the kit's Flash Beam; nil while the place lacks it.
local function takeFlash(): TFlash?
	local spare = table.remove(spareFlashes)
	if spare then return spare end
	local folder = templates()
	local template = if folder then folder:FindFirstChild("Flash") else nil
	if not template or not template:IsA("Beam") then return nil end
	local from, to = Instance.new("Attachment"), Instance.new("Attachment")
	from.Parent = Workspace.Terrain
	to.Parent = Workspace.Terrain
	local beam = template:Clone()
	beam.Attachment0 = from
	beam.Attachment1 = to
	beam.Parent = Workspace.Terrain
	return { Beam = beam, From = from, To = to, BornAt = 0, Width = beam.Width1 }
end

-- The cracker has broken at `at`, the lash's end pointing along `way` (unit) and its knot at `knot`; `floor` the floor
-- under it (nil when it breaks high over it) and `radius` how far the sweet spot reaches across. `isClose`: the
-- holder's own first person.
function whipFx.Crack(at: Vector3, way: Vector3, knot: Vector3, floor: Vector3?, radius: number, isClose: boolean)
	burst("Crack", Tune.CRACK, at, way, if isClose then Tune.CLOSE_CRACK else 1)
	if floor then burst("Mark", Tune.MARK, floor, Vector3.yAxis, radius / 4) end

	local flash = takeFlash()
	if not flash then return end
	flash.From.WorldPosition = knot:Lerp(at, Tune.FLASH_FROM)
	flash.To.WorldPosition = at
	flash.BornAt = os.clock()
	flash.Beam.Enabled = true
	flashes[#flashes + 1] = flash
end

-- A body caught by the crack at `at` (its chest): snapped at the sweet spot (`isTip`), else a welt where the lash
-- crossed it. The ring faces along the crack's `way`.
function whipFx.Struck(at: Vector3, way: Vector3, isTip: boolean)
	if isTip then
		burst("Snap", Tune.SNAP, at, way)
	else
		burst("Welt", Tune.WELT, at, way)
	end
end

-- A spark off the cracker at `at`.
function whipFx.Glint(at: Vector3, isClose: boolean)
	burst("Glint", Tune.GLINT, at, Vector3.yAxis, if isClose then Tune.CLOSE_SCALE else 1)
end

-- Seconds to the cracker's next spark at rest.
function whipFx.GlintGap(): number
	return random:NextNumber(Tune.GLINT_SECONDS.Min, Tune.GLINT_SECONDS.Max)
end

local function stepFlashes(now: number)
	for index = #flashes, 1, -1 do
		local flash = flashes[index]
		local share = (now - flash.BornAt) / Tune.FLASH_SECONDS
		if share < 1 then
			flash.Beam.Transparency = NumberSequence.new(share, 1)
			flash.Beam.Width0 = flash.Width * 0.3 * (1 - share)
			flash.Beam.Width1 = flash.Width * (1 - share * 0.5)
			continue
		end
		flash.Beam.Enabled = false
		flashes[index] = flashes[#flashes]
		flashes[#flashes] = nil
		spareFlashes[#spareFlashes + 1] = flash
	end
end

function whipFx.Step()
	if #flashes > 0 then stepFlashes(os.clock()) end
	kitLayers.EndFrame(kit)
end

return whipFx

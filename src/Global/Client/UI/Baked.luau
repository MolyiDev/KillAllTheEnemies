--!nonstrict
-- The gloss look's faces drawn as baked pictures (tools/uibake/bake.py, BakedLooks): one 9-slice ImageLabel where the
-- live face is a dozen frames, strokes and gradients, each a layout and a draw on a phone (performance/phone, round
-- 10). The corner cells hold what is fixed in px (the rounded corners, the rim and edge, the lights along the top and
-- bottom) and the middle stretches both ways with the ramp and the glass, which are shares of the height: one picture
-- fits a look at any size, and its corners scale with the UIScales over it as the live look's do.
--
-- A look is keyed by its part and its fields as the Luau that builds them. One with no picture is drawn live, and
-- Studio prints it once as `[BAKE-MISS] <key>@<design height>` for bake.py to bake at that height.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local vide = require(ReplicatedStorage.Packages.vide)
local BakedLooks = require(script.Parent.BakedLooks)
local PixelSnap = require(script.Parent.PixelSnap)

local create = vide.create
local derive = vide.derive

local Baked = {}

-- True while bake.py renders the live faces it bakes: every face live, and what an overlay draws left out.
Baked.IsBaking = false

type TLook = {
	Page: number,
	Offset: Vector2,
	Size: Vector2,
	Slice: Rect,
	SliceScale: number,
}

local looks: { [string]: TLook } = {}
-- Each atlas page's image; offline renders (rur) draw the pages' files instead (Baked.UseFiles).
local pages: { string } = table.clone(BakedLooks.Pages)
local isReported: { [string]: boolean } = {}
local isReporting = RunService:IsStudio()

local function load(baked: typeof(BakedLooks))
	table.clear(looks)
	for key, entry in baked.Looks do
		local page, x, y, w, h, density, left, top, right, bottom = table.unpack(entry)
		looks[key] = table.freeze({
			Page = page,
			Offset = Vector2.new(x, y),
			Size = Vector2.new(w, h),
			Slice = Rect.new(left, top, right, bottom),
			SliceScale = 1 / density,
		})
	end
end
load(BakedLooks)

-- A look's key: `part` and its fields as the Luau a bake rebuilds them from, `name = value` pairs in the order given,
-- a Color3 as its whole RGB.
function Baked.Fields(part: string, list: { { any } }): string
	local out = table.create(#list)
	for index, pair in list do
		local value = pair[2]
		local text
		if typeof(value) == "Color3" then
			text = string.format(
				"Color3.fromRGB(%d, %d, %d)",
				math.round(value.R * 255),
				math.round(value.G * 255),
				math.round(value.B * 255)
			)
		elseif type(value) == "string" then
			text = string.format("%q", value)
		elseif type(value) == "number" then
			text = string.format("%.4g", value)
		else
			text = tostring(value)
		end
		out[index] = `{pair[1]} = {text}`
	end

	return `{part}\{ {table.concat(out, ", ")} \}`
end

-- Draws every face from `baked` (a BakedLooks table not yet uploaded) and its pages' files under `folder` (a file://
-- URL), for an offline render of a bake. Before any face is built.
function Baked.UsePreview(baked: typeof(BakedLooks), folder: string)
	load(baked)
	table.clear(pages)
	for page in baked.Pages do
		pages[page] = `{folder}/BakedPage{page}.png`
	end
end

-- Prints a look with no picture once, with the design height its frame is laid out at (its size over the UIScales on
-- it), for bake.py to bake it at.
local function report(key: string, frame: Frame)
	if isReported[key] then return end
	isReported[key] = true
	local scale = PixelSnap.Scale(frame)
	local function printHeight(): boolean
		local height = math.round(frame.AbsoluteSize.Y / math.max(scale(), 0.01))
		if height < 1 then return false end
		print(`[BAKE-MISS] {key}@{height}`)
		return true
	end
	task.defer(function()
		if printHeight() then return end
		local connection
		-- Disconnected with the frame when it is destroyed.
		connection = frame:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
			if printHeight() then connection:Disconnect() end
		end)
	end)
end

-- The baked look of `key` laid over another at `strength` (a source, 0 to 1): how a face warms from one colour to the
-- next without being drawn live. Nothing at 0, or where it has no picture. In a frame that sizes itself it goes beside
-- the baked picture, never in it as Baked.Face's `overlay` (Components' tagPlate).
function Baked.Layer(key: string, strength: () -> number): Instance?
	local look = looks[key]
	if Baked.IsBaking then return nil end
	return create("ImageLabel")({
		Name = "Lit",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		ZIndex = 0,
		Visible = function()
			return look ~= nil and strength() > 0.005
		end,
		ImageTransparency = function()
			return 1 - strength()
		end,
		ScaleType = Enum.ScaleType.Slice,
		Image = if look then pages[look.Page] else "",
		ImageRectOffset = if look then look.Offset else nil,
		ImageRectSize = if look then look.Size else nil,
		SliceCenter = if look then look.Slice else nil,
		SliceScale = if look then look.SliceScale else nil,
		if isReporting and not look
			then vide.action(function(label: Instance)
				report(key, label :: any)
			end)
			else nil,
	})
end

-- The face of a part for `fields` (a source of its Baked.Fields key, nil where the face cannot be baked: a field that
-- changes without end). Returns what goes in the outer frame: its BackgroundTransparency, the baked picture with
-- `overlay` in it (what a picture stretched both ways cannot hold: a reflection across the width), and the live face
-- from `live` (its UIGradient, face and border) wherever no picture fits. `fields` may be a plain key, for a face that
-- never changes: it is drawn once, one way or the other, with no derive or effect.
function Baked.Face(fields: string | () -> string?, live: () -> { Instance }, overlay: (() -> any)?): { any }
	if type(fields) == "string" then
		local still = if Baked.IsBaking then nil else looks[fields]
		if still then
			return {
				BackgroundTransparency = 1,
				create("ImageLabel")({
					Name = "Baked",
					Size = UDim2.fromScale(1, 1),
					BackgroundTransparency = 1,
					ZIndex = 0,
					ScaleType = Enum.ScaleType.Slice,
					Image = pages[still.Page],
					ImageRectOffset = still.Offset,
					ImageRectSize = still.Size,
					SliceCenter = still.Slice,
					SliceScale = still.SliceScale,
					if overlay then overlay() else nil,
				}),
			}
		end
		return {
			BackgroundTransparency = 0,
			if isReporting and not Baked.IsBaking
				then vide.action(function(frame: Instance)
					report(fields, frame :: Frame)
				end)
				else nil,
			live(),
		}
	end

	local look = derive(function(): TLook?
		if Baked.IsBaking then return nil end
		local key = fields()
		return if key then looks[key] else nil
	end)
	local isBaked = derive(function(): boolean
		return look() ~= nil
	end)

	return {
		BackgroundTransparency = function()
			return if isBaked() then 1 else 0
		end,
		-- Read once the tree stands, and again as the look changes (a card that goes from one accent to another).
		if isReporting and not Baked.IsBaking
			then vide.action(function(frame: Instance)
				vide.effect(function()
					local key = fields()
					if key and not look() then report(key, frame :: Frame) end
				end)
			end)
			else nil,
		vide.show(isBaked, function()
			return create("ImageLabel")({
				Name = "Baked",
				Size = UDim2.fromScale(1, 1),
				BackgroundTransparency = 1,
				ZIndex = 0,
				ScaleType = Enum.ScaleType.Slice,
				Image = function()
					local found = look()
					return if found then pages[found.Page] else ""
				end,
				ImageRectOffset = function()
					local found = look()
					return if found then found.Offset else Vector2.zero
				end,
				ImageRectSize = function()
					local found = look()
					return if found then found.Size else Vector2.zero
				end,
				SliceCenter = function()
					local found = look()
					return if found then found.Slice else Rect.new()
				end,
				SliceScale = function()
					local found = look()
					return if found then found.SliceScale else 1
				end,
				if overlay then overlay() else nil,
			})
		end),
		vide.show(function()
			return not isBaked()
		end, live),
	}
end

return Baked

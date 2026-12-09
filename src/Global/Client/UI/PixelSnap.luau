--!nonstrict
-- Thin lines and edges held at whole screen px under the UIScales over them (UI.md, "Lines and borders in whole
-- pixels"). A thickness goes in a float (a stroke's Thickness, a Scale), never an Offset, which is a whole design px.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local vide = require(ReplicatedStorage.Packages.vide)

local source = vide.source

local PixelSnap = {}

type TTracker = {
	Scales: { UIScale },
	Scale: vide.Source<number>,
	IsQueued: boolean,
}

-- The trackers under each UIScale, so one that springs (a press's punch) updates only its own.
local trackersUnder: { [UIScale]: { [TTracker]: boolean } } = setmetatable({}, { __mode = "k" }) :: any
-- Each watched UIScale's Scale, read once a change: every tracker under one that springs works its product out again
-- every frame, and a property read is an engine call (performance/18).
local scaleValues: { [UIScale]: number } = setmetatable({}, { __mode = "k" }) :: any

local function recompute(tracker: TTracker)
	local scale = 1
	for _, uiScale in tracker.Scales do
		scale *= scaleValues[uiScale] or uiScale.Scale
	end
	if scale ~= tracker.Scale() then tracker.Scale(scale) end
end

local function watch(uiScale: UIScale): { [TTracker]: boolean }
	local trackers = trackersUnder[uiScale]
	if trackers then return trackers end
	trackers = setmetatable({}, { __mode = "k" }) :: any
	trackersUnder[uiScale] = trackers
	scaleValues[uiScale] = uiScale.Scale
	-- Disconnected with the UIScale when it is destroyed.
	uiScale:GetPropertyChangedSignal("Scale"):Connect(function()
		scaleValues[uiScale] = uiScale.Scale
		for tracker in trackers do
			recompute(tracker)
		end
	end)
	return trackers
end

-- A UIScale scales its parent and everything under it, so the chain is every UIScale child of the instance and of its
-- ancestors up to the LayerCollector.
local function rebuild(tracker: TTracker, instance: Instance)
	tracker.IsQueued = false
	for _, uiScale in tracker.Scales do
		local trackers = trackersUnder[uiScale]
		if trackers then trackers[tracker] = nil end
	end
	table.clear(tracker.Scales)

	local node: Instance? = instance
	while node and not node:IsA("LayerCollector") do
		local uiScale = node:FindFirstChildOfClass("UIScale")
		if uiScale then
			table.insert(tracker.Scales, uiScale)
			watch(uiScale)[tracker] = true
		end
		node = node.Parent
	end

	recompute(tracker)
end

-- The product of the UIScales over `instance`, followed as they change. The chain is looked up again whenever the
-- instance moves (deferred, so a tree assembled bottom-up is walked once it stands); a UIScale added above it later,
-- with nothing moving, is not seen.
function PixelSnap.Scale(instance: Instance): () -> number
	local tracker: TTracker = {
		Scales = {},
		Scale = source(1),
		IsQueued = false,
	}
	local function queue()
		if tracker.IsQueued then return end
		tracker.IsQueued = true
		task.defer(rebuild, tracker, instance)
	end

	-- Disconnected with the instance when it is destroyed.
	instance.AncestryChanged:Connect(queue)
	queue()

	return tracker.Scale
end

-- `px` design px as a Thickness under `scale` that draws a whole number of screen px, never under one.
function PixelSnap.Whole(px: number, scale: number): number
	scale = math.max(scale, 0.01)
	return math.max(1, math.round(px * scale)) / scale
end

-- Bands laid from a frame's edge inward, `px` their design px outermost first: how far in each band's inner side
-- stands, in whole screen px, as Thicknesses under `scale`. A band drawn as an Inner stroke that thick, the bands
-- further out over it, shows only its own band.
function PixelSnap.Bands(px: { number }, scale: number): { number }
	scale = math.max(scale, 0.01)
	local reaches = table.create(#px)
	local reach = 0
	for index, width in px do
		reach += math.max(1, math.round(width * scale))
		reaches[index] = reach / scale
	end
	return reaches
end

return PixelSnap

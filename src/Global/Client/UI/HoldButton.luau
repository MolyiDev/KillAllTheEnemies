-- A press held until it fills, the one way anything is held (HOLD TO SKIP under a scene, HOLD TO CLOSE on the save's
-- notice): the clock that fills as it is held, ticking up, and drains back once let go short; and what a button wears
-- for it, a white wash over its face with a bar along its bottom as it fills, then a flash and a ring as it goes
-- through. The owner steps the clock on its frame and says what a press that went through does (OnDone). Its words name
-- the key where it is said, HOLD [SPACE] TO SKIP (Words).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local vide = require(ReplicatedStorage.Packages.vide)
local Components = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Components)
local KeyWords = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.KeyWords)
local Lettered = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Lettered)
local Motion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Motion)
local Pad = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Pad)
local Theme = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Theme)
local Translate = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Translate)
local uiSounds = require(StarterPlayer.StarterPlayerScripts.GlobalClient.Utils.uiSounds)

local create = vide.create
local derive = vide.derive
local source = vide.source
local Palette = Theme.Palette
local Progress = Motion.Progress

-- Px at 1080 and seconds.
local Look = table.freeze({
	WASH_TRANSPARENCY = 0.82,
	BAR = 5,
	FLASH = 0.35,
	FLASH_PEAK = 0.85,
	FLASH_CORNER = 4,
	RING = 0.5,
	RING_GROWTH = 18,
	RING_CORNER = 6,
	RING_STROKE = 2,
})

export type TSpec = {
	-- Seconds a hold takes to fill, and to drain once let go short; the ticks heard on the way up.
	Seconds: number,
	DrainSeconds: number,
	Ticks: number,
	-- Whether a hold can start now (the plate is up, its vote not sent yet).
	CanHold: () -> boolean,
	-- The hold went through, as it fills.
	OnDone: () -> (),
}

export type TClock = {
	-- 0 to 1: how full the hold is, written each step.
	Fill: () -> number,
	-- When the last hold went through (UiClock), -math.huge before any.
	DoneAt: () -> number,
	Hold: (isHeld: boolean) -> (),
	Step: (now: number, dt: number) -> (),
	-- Back to empty, for a plate coming up again.
	Reset: () -> (),
}

export type TWords = {
	-- The sentence with its key in it ("HOLD {key} TO SKIP"), and with none to name (a touch screen, an unbound key):
	-- both marked for translation (Translate.Mark).
	Text: string,
	Plain: string,
	-- An Enum.KeyCode or a source of one or nil.
	Key: any,
	PadKey: any,
	Size: number,
	Tracking: number,
	Color: Color3 | () -> Color3,
	Visible: (() -> boolean)?,
	ZIndex: number,
}

local HoldButton = {}

function HoldButton.Clock(spec: TSpec): TClock
	local fill = source(0)
	local doneAt = source(-math.huge)
	local heldAt: number? = nil
	local fillValue = 0
	local ticks = 0
	-- The owner's clock as of its last step: a hold starts from it, so any clock the owner steps on works.
	local lastNow = 0

	local clock = {} :: TClock
	clock.Fill = fill
	clock.DoneAt = doneAt

	-- A let go always lets go; a hold starts only while one can.
	function clock.Hold(isHeld: boolean)
		if not isHeld then
			heldAt = nil
			return
		end
		if heldAt or not spec.CanHold() then return end
		heldAt = lastNow - fillValue * spec.Seconds
		ticks = math.floor(fillValue * spec.Ticks)
	end

	function clock.Step(now: number, dt: number)
		lastNow = now
		if heldAt then
			fillValue = math.clamp((now - heldAt) / spec.Seconds, 0, 1)
			local tick = math.floor(fillValue * spec.Ticks)
			if tick > ticks then
				ticks = tick
				if tick < spec.Ticks then uiSounds.Count(tick - 1, spec.Ticks, 2) end
			end
			if fillValue >= 1 then
				heldAt = nil
				doneAt(now)
				spec.OnDone()
			end
		elseif spec.CanHold() and fillValue > 0 then
			fillValue = math.max(fillValue - dt / spec.DrainSeconds, 0)
		end
		-- Written only as it moves: every piece drawn off it reruns on a write.
		if fillValue ~= fill() then fill(fillValue) end
	end

	function clock.Reset()
		heldAt = nil
		fillValue = 0
		ticks = 0
		fill(0)
	end

	return clock
end

-- The finger's and the mouse's half of a hold, among a button's props: down holds, up lets go.
function HoldButton.Pointer(clock: TClock): any
	local function isPointer(input: InputObject): boolean
		local kind = input.UserInputType
		return kind == Enum.UserInputType.Touch or kind == Enum.UserInputType.MouseButton1
	end
	return {
		InputBegan = function(input: InputObject)
			-- Not a finger sliding in, which fires InputBegan too.
			if input.UserInputState ~= Enum.UserInputState.Begin then return end
			if isPointer(input) then clock.Hold(true) end
		end,
		InputEnded = function(input: InputObject)
			if isPointer(input) then clock.Hold(false) end
		end,
	}
end

-- A hold's words with its key among them (KeyWords), centred in the frame they are given to; and how wide they are, for
-- a plate cut to them.
function HoldButton.Words(spec: TWords): (Frame, () -> number)
	local row, said = KeyWords.Row({
		Text = function(): string
			return Translate.T(spec.Text)
		end,
		Plain = function(): string
			return Translate.T(spec.Plain)
		end,
		Key = spec.Key,
		PadKey = spec.PadKey,
		Draw = function(text: () -> string, order: number): Frame
			return Lettered.Tracked({
				LayoutOrder = order,
				Text = text,
				IsVerbatim = true,
				Size = spec.Size,
				Tracking = spec.Tracking,
				Color = spec.Color,
				Visible = function(): boolean
					return text() ~= ""
				end,
				ZIndex = spec.ZIndex,
			})
		end,
		Row = { Name = "Words", Visible = spec.Visible, ZIndex = spec.ZIndex },
	})

	local width = derive(function(): number
		local key = said.Key()
		local gap = if key then KeyWords.GAP else 0
		local total = 0
		for _, text in { said.Before(), said.After() } do
			if text ~= "" then
				total += Lettered.TrackedWidth(text, spec.Size, spec.Tracking) + gap
			end
		end
		if not key then return total end
		return total + (if Pad.IsActive() then KeyWords.PAD_KEY else Components.WordKeyWidth(key))
	end)

	return row, width
end

-- Drawn over a button's face, as its children at `zIndex` and over: the wash and the bar in `color` as it fills, and
-- the flash as it goes through. `now` is the owner's UiClock source.
function HoldButton.Face(clock: TClock, now: () -> number, color: Color3, zIndex: number): any
	return {
		create("Frame")({
			Name = "FillWindow",
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			ClipsDescendants = true,
			ZIndex = zIndex,
			create("Frame")({
				Name = "Wash",
				Size = function()
					return UDim2.fromScale(clock.Fill(), 1)
				end,
				BackgroundColor3 = Palette.White,
				BackgroundTransparency = Look.WASH_TRANSPARENCY,
				BorderSizePixel = 0,
			}),
			create("Frame")({
				Name = "Bar",
				AnchorPoint = Vector2.new(0, 1),
				Position = UDim2.fromScale(0, 1),
				Size = function()
					return UDim2.new(clock.Fill(), 0, 0, Look.BAR)
				end,
				BackgroundColor3 = color,
				BorderSizePixel = 0,
			}),
		}),
		create("Frame")({
			Name = "Flash",
			Size = UDim2.fromScale(1, 1),
			BackgroundColor3 = Palette.White,
			BorderSizePixel = 0,
			ZIndex = zIndex + 3,
			BackgroundTransparency = function()
				local left = 1 - Progress(now(), clock.DoneAt(), Look.FLASH)
				return 1 - Look.FLASH_PEAK * left * left
			end,
			create("UICorner")({ CornerRadius = UDim.new(0, Look.FLASH_CORNER) }),
		}),
	}
end

-- The ring that grows out round the button as the hold goes through, in `color`: a child of the button, beside its
-- face.
function HoldButton.Ring(clock: TClock, now: () -> number, color: Color3): Frame
	return create("Frame")({
		Name = "Ring",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		BackgroundTransparency = 1,
		Visible = function()
			return now() - clock.DoneAt() < Look.RING
		end,
		Size = function()
			local grown = math.round(Look.RING_GROWTH * Motion.Out(Progress(now(), clock.DoneAt(), Look.RING)))
			return UDim2.new(1, grown * 2, 1, grown * 2)
		end,
		create("UICorner")({ CornerRadius = UDim.new(0, Look.RING_CORNER) }),
		create("UIStroke")({
			Color = color,
			Thickness = Look.RING_STROKE,
			Transparency = function()
				return Progress(now(), clock.DoneAt(), Look.RING)
			end,
		}),
	})
end

return HoldButton

--!nonstrict
-- A health bar over something in the world, in a BillboardGui at the HUD's scale: the player's own over his head
-- (PlayerBar), a squadmate's over theirs (Teammates), and HealthBar's over a thing the squad keeps alive (the Gem Drill:
-- DrillPanel.Overhead). No number on it: GDD 9 and 16 forbid numeric HP over heads. In first person the head is the
-- camera, so his hides and Hotbar shows the bar instead.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local vide = require(ReplicatedStorage.Packages.vide)
local Components = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Components)
local Motion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Motion)
local UiFade = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.UiFade)
local PlayerBar = require(script.Parent.PlayerBar)
local Types = require(script.Parent.Types)

local create = vide.create
local derive = vide.derive

-- The bar, in px at a 1080-tall screen; the billboard draws in screen pixels, so it takes the HUD's scale by hand. One
-- length whatever the max health: a bought HEALTH level adds a part, not length.
local WIDTH = 204
local HEIGHT = 27
-- Round the bar inside the billboard, which clips: for the bar's thump, the ring it throws as a level lands and the
-- chips a blow throws off it (the ones thrown down fly about 40).
local ROOM = 48

-- A bar that eases (TOver.ShownAt): it grows in from IN_SCALE over IN seconds, fading in over the first FADE_IN; going,
-- it holds HOLD (the last blow is seen landing), then shrinks to OUT_SCALE and fades over OUT.
local Ease = table.freeze({
	IN = 0.34,
	IN_SCALE = 0.45,
	FADE_IN = 0.16,
	HOLD = 0.35,
	OUT = 0.26,
	OUT_SCALE = 0.7,
})

local Overhead = {}

Overhead.WIDTH = WIDTH
Overhead.HEIGHT = HEIGHT

-- How long an eased bar takes to go, from its HiddenAt.
Overhead.LEAVE_SECONDS = Ease.HOLD + Ease.OUT

-- Above the head's centre: half the 1.2-stud head, and air. The bar's middle stands here, raised along the camera's up
-- (StudsOffset): raised in world space, a bar off the middle of a camera looking down drifts sideways off its head.
Overhead.OFFSET = Vector3.new(0, 1.9, 0)

-- What one billboard holds: its name, the part it rides and its bar's middle off that part, the most studs off the
-- camera it is drawn (nil: at any), its bar's size in px (nil: his), whether it may be up (UiFade's fade on top), and
-- its bar, built with the props given. A bar given ShownAt and HiddenAt (UiClock times, stamped by its owner, who keeps
-- state.Now running for the gesture) eases in and out (Ease): up while ShownAt is the later.
export type TOver = {
	Name: string,
	Adornee: () -> BasePart?,
	Offset: Vector3,
	MaxDistance: number?,
	Width: number?,
	Height: number?,
	IsUp: () -> boolean,
	ShownAt: (() -> number)?,
	HiddenAt: (() -> number)?,
	Bar: (props: { [any]: any }) -> Frame,
}

-- His bar over his head.
function Overhead.Build(state: Types.THudState): BillboardGui
	local isUp = function(): boolean
		return state.Head() ~= nil and not state.IsFirstPerson() and not state.IsDown() and state.Phase() ~= "Ended"
	end

	return Overhead.Over(state, {
		Name = "OwnHealth",
		Adornee = state.Head,
		Offset = Overhead.OFFSET,
		IsUp = isUp,
		Bar = function(props)
			return PlayerBar.Own(state, WIDTH, HEIGHT, isUp, props)
		end,
	})
end

function Overhead.Over(state: Types.THudState, over: TOver): BillboardGui
	local width, height = over.Width or WIDTH, over.Height or HEIGHT
	local shownAt, hiddenAt = over.ShownAt, over.HiddenAt
	-- Whether it was last shown or hidden, and the seconds since, held once its gesture is over, so nothing reading them
	-- is worked out again each frame. Both nil for a bar that does not ease.
	local isShown, age
	if shownAt and hiddenAt then
		isShown = derive(function(): boolean
			return shownAt() > hiddenAt()
		end)
		age = derive(function(): number
			if isShown() then return math.min(state.Now() - shownAt(), Ease.IN) end
			return math.min(state.Now() - hiddenAt(), Overhead.LEAVE_SECONDS)
		end)
	end

	-- How far it is in (0 to 1), and its size.
	local presence = function(): number
		if not age then return 1 end
		if isShown() then return Motion.Out(Motion.Progress(age(), 0, Ease.FADE_IN)) end
		return 1 - Motion.Progress(age(), 0, Ease.OUT, Ease.HOLD)
	end
	local scale = function(): number
		if not age then return 1 end
		if isShown() then return Motion.Lerp(Ease.IN_SCALE, 1, Motion.OutBack(Motion.Progress(age(), 0, Ease.IN))) end
		return Motion.Lerp(1, Ease.OUT_SCALE, Motion.Accelerate(Motion.Progress(age(), 0, Ease.OUT, Ease.HOLD)))
	end

	return create("BillboardGui")({
		Name = over.Name,
		ResetOnSpawn = false,
		AlwaysOnTop = true,
		LightInfluence = 0,
		StudsOffset = over.Offset,
		MaxDistance = over.MaxDistance or math.huge,
		Adornee = over.Adornee,
		Size = function()
			local hudScale = state.Scale()
			return UDim2.fromOffset(
				math.round((width + 2 * ROOM) * hudScale),
				math.round((height + 2 * ROOM) * hudScale)
			)
		end,
		Enabled = function()
			if not over.IsUp() or not UiFade.IsUp() then return false end
			return not age or isShown() or age() < Overhead.LEAVE_SECONDS
		end,
		Components.FadeGroup("Fade", function(): number
			return UiFade.Shown() * presence()
		end, { Size = UDim2.fromScale(1, 1) }, {
			-- Sized 1 / scale so that after its UIScale it fills the billboard, with the bar's px in design px.
			create("Frame")({
				Name = "Root",
				BackgroundTransparency = 1,
				Size = function()
					local hudScale = state.Scale()
					return UDim2.fromScale(1 / hudScale, 1 / hudScale)
				end,
				create("UIScale")({ Scale = state.Scale }),
				create("Frame")({
					Name = "Ease",
					AnchorPoint = Vector2.new(0.5, 0.5),
					Position = UDim2.fromScale(0.5, 0.5),
					Size = UDim2.new(1, -2 * ROOM, 1, -2 * ROOM),
					BackgroundTransparency = 1,
					if age then create("UIScale")({ Scale = scale }) else nil,
					over.Bar({
						AnchorPoint = Vector2.new(0.5, 0.5),
						Position = UDim2.fromScale(0.5, 0.5),
						Size = UDim2.fromScale(1, 1),
					}),
				}),
			}),
		}),
	})
end

return Overhead

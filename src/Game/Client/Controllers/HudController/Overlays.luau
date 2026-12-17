--!nonstrict
-- What lies over the play: the edge flashed on a kill, a hit, a heal, a wave done or being down, and the shock of
-- going down.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local vide = require(ReplicatedStorage.Packages.vide)
local UiFade = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.UiFade)
local Types = require(script.Parent.Types)

local create = vide.create
local derive = vide.derive

-- The edge washes the world, never the HUD: under every screen-space layer (the debug panel -4, the damage numbers
-- -3, the edge marks -2, the HUD's roots -2 and up), so what is read stays sharp on the colour. Over the shock's dim,
-- so going down's red holds on the dark.
local VIGNETTE_DISPLAY_ORDER = -5
-- The shock's dim, so YOU DIED stands sharp on it. Its darkest.
local SHOCK_DISPLAY_ORDER = -6
local SHOCK_DIM = 0.72
-- How far in the edge reaches, as a share of the screen's height on every side, and its strength along the way (share
-- of the way in, of the rim's): a bright rim and a long soft tail, measured off the reference's kill flash (0.25 at
-- the rim, 0.1 at 15% in, nothing past 45%).
local EDGE_REACH = 0.45
local EDGE_FALLOFF = NumberSequence.new({
	NumberSequenceKeypoint.new(0, 0),
	NumberSequenceKeypoint.new(0.055, 0.3),
	NumberSequenceKeypoint.new(0.22, 0.5),
	NumberSequenceKeypoint.new(0.44, 0.67),
	NumberSequenceKeypoint.new(0.67, 0.8),
	NumberSequenceKeypoint.new(0.89, 0.95),
	NumberSequenceKeypoint.new(1, 1),
})

local Overlays = {}

-- The edge's colour from its sources' strengths and colours, each weighed by its strength squared, so the strongest
-- holds the colour and one fading hands it on without a jump; a blow over a kill's white reads pink-red. Strength is
-- the strongest's. Any source may be 0. Pairs of arguments, not a table: it runs every frame.
function Overlays.EdgeMix(
	kill: number,
	killColor: Color3,
	heal: number,
	healColor: Color3,
	waveDone: number,
	waveColor: Color3,
	red: number,
	redColor: Color3,
	down: number,
	downColor: Color3
): (number, Color3)
	local strength = math.max(kill, heal, waveDone, red, down)
	if strength <= 0 then return 0, redColor end
	local kw, hw, ww, rw, dw = kill * kill, heal * heal, waveDone * waveDone, red * red, down * down
	local total = kw + hw + ww + rw + dw
	local r = killColor.R * kw + healColor.R * hw + waveColor.R * ww + redColor.R * rw + downColor.R * dw
	local g = killColor.G * kw + healColor.G * hw + waveColor.G * ww + redColor.G * rw + downColor.G * dw
	local b = killColor.B * kw + healColor.B * hw + waveColor.B * ww + redColor.B * rw + downColor.B * dw

	return strength, Color3.new(r / total, g / total, b / total)
end

-- One edge of the vignette: its colour fading from the screen's edge inward.
local function edge(state: Types.THudState, rotation: number, props: { [any]: any }): Frame
	return create("Frame")({
		BackgroundColor3 = state.VignetteColor,
		BorderSizePixel = 0,
		BackgroundTransparency = function()
			return 1 - state.Vignette()
		end,
		Visible = function()
			return state.Vignette() > 0
		end,
		create("UIGradient")({
			Rotation = rotation,
			Transparency = EDGE_FALLOFF,
		}),
		props,
	})
end

function Overlays.Vignette(state: Types.THudState): ScreenGui
	return create("ScreenGui")({
		Name = "Vignette",
		ResetOnSpawn = false,
		-- The whole screen, not the safe area: IgnoreGuiInset alone stops at a phone's notch and rounded corners.
		ScreenInsets = Enum.ScreenInsets.None,
		DisplayOrder = VIGNETTE_DISPLAY_ORDER,
		-- Off while the edge is clear: a ScreenGui with nothing showing is switched off. Derived, so a flash's every
		-- frame does not write it.
		Enabled = derive(function(): boolean
			return UiFade.IsUp() and state.Vignette() > 0
		end),
		-- The sides are sized off the height (RelativeYY), so the edge reaches as far in on a phone's wide screen.
		UiFade.Group({
			edge(state, 0, { SizeConstraint = Enum.SizeConstraint.RelativeYY, Size = UDim2.fromScale(EDGE_REACH, 1) }),
			edge(state, 180, {
				AnchorPoint = Vector2.new(1, 0),
				Position = UDim2.fromScale(1, 0),
				SizeConstraint = Enum.SizeConstraint.RelativeYY,
				Size = UDim2.fromScale(EDGE_REACH, 1),
			}),
			edge(state, 90, { Size = UDim2.fromScale(1, EDGE_REACH) }),
			edge(state, 270, {
				AnchorPoint = Vector2.new(0, 1),
				Position = UDim2.fromScale(0, 1),
				Size = UDim2.fromScale(1, EDGE_REACH),
			}),
		}),
	})
end

-- The screen dimmed black by the shock of going down, clearing as the camera reaches a squadmate. A boss's intro fades
-- it with every screen's UI.
function Overlays.Shock(state: Types.THudState): ScreenGui
	return create("ScreenGui")({
		Name = "Shock",
		ResetOnSpawn = false,
		ScreenInsets = Enum.ScreenInsets.None,
		DisplayOrder = SHOCK_DISPLAY_ORDER,
		-- Derived, as the vignette's: the dim clearing does not write it each frame.
		Enabled = derive(function(): boolean
			return UiFade.IsUp() and state.Shock() > 0
		end),
		UiFade.Group({
			create("Frame")({
				Name = "Dim",
				Size = UDim2.fromScale(1, 1),
				BackgroundColor3 = Color3.new(),
				BorderSizePixel = 0,
				BackgroundTransparency = function()
					return 1 - SHOCK_DIM * state.Shock()
				end,
			}),
		}),
	})
end

return Overlays

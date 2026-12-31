--!nonstrict
-- The UI's building blocks, all in Theme's look: square, opaque, edged in their own colour. Plain functions that
-- return vide trees: a reactive property is passed as a source (a function), a static one as a value. `props` is
-- applied after the defaults (vide defers nested property tables), so a caller overrides any default by naming it.
--
-- The view files are nonstrict: a vide tree mixes properties and children in one table, which strict mode reads as
-- an array of whatever its first child is and rejects. The state they read is typed in Types.luau, strictly.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local UserInputService = game:GetService("UserInputService")
local vide = require(ReplicatedStorage.Packages.vide)
local SoundsCore = require(ReplicatedStorage.GlobalShared.Core.SoundsCore)
local KeyImages = require(ReplicatedStorage.GlobalShared.Utils.KeyImages)
local Baked = require(script.Parent.Baked)
local Breath = require(script.Parent.Breath)
local Hand = require(script.Parent.Hand)
local Icons = require(script.Parent.Icons)
local Pad = require(script.Parent.Pad)
local PixelSnap = require(script.Parent.PixelSnap)
local TextFit = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.TextFit)
local Theme = require(script.Parent.Theme)
local Translate = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Translate)

local create = vide.create
-- Where a shut screen's build may wait for the next frame (Breath): as each of these pieces is begun.
local breathe = Breath.Point
local action = vide.action
local Color = Theme.Color
local Font = Theme.Font
local Palette = Theme.Palette

type TProps = { [any]: any }

local NO_PROPS = table.freeze({})
-- A word key's word, and the least room either side of it.
local WORD_KEY_TEXT = 20
local WORD_KEY_PAD = 10
local WORD_KEY_HEIGHT = 38
local WORD_KEY_MOST = 140
-- The share of a pad glyph's picture its button fills, and how far and how fast it dips while held.
local PAD_GLYPH_SHARE = 0.75
local PAD_GLYPH_DIP = 0.18
local PAD_GLYPH_DIP_PERIOD = 0.12
local PAD_GLYPH_DIP_DAMPING = 0.45
-- GamepadController's tab sticker (34) and its gap off the tab (10).
local PAD_STICKER = 34
local PAD_STICKER_GAP = 10
local PAD_TAB_SHIFT = PAD_STICKER + PAD_STICKER_GAP
local PAD_TAB_SHIFT_PERIOD = 0.25
-- The designer's look, measured off his art (UIMatt.md, In-Game HUD; drawn at twice 1080, so his 2 px are 1 here).
-- Every size handed to these is his OUTER drawn rect, stroke included, so his rects can be used as they are.
local Look = table.freeze({
	-- Panels in the glass look (picked 2026-12-01 off Assets/ui/panels/preview): a dark rim, a 2 px violet edge lit at
	-- its top, a pane of light across the top of the face, a reflection, a line inset round the face, a violet glow.
	PANEL_CORNER = 8,
	PANEL_RIM = Color3.fromRGB(7, 4, 18),
	-- The face's top, and a little way down where its lift is gone (a card's warm toward its accent from these).
	PANEL_FACE_TOP = Color3.fromRGB(36, 27, 70),
	PANEL_FACE_HIGH = Color3.fromRGB(22, 16, 46),
	PANEL_GLOW_BLUR = 40,
	PANEL_GLOW_DROP = 6,
	PANEL_GLOW_TRANSPARENCY = 0.6,
	PANEL_GLASS = Color3.fromRGB(190, 170, 255),
	PANEL_GLASS_TOP = 0.78,
	PANEL_GLASS_REACH = 0.55,
	PANEL_GLASS_REACH_TALL = 0.21,
	PANEL_LIP = 0.25,
	PANEL_UNDER = 0.35,
	PANEL_INSET = 7,
	PANEL_INSET_LINE = 1,
	PANEL_INSET_TRANSPARENCY = 0.86,
	PANEL_REFLECTION = 0.06,
	-- How far up a window's sides its lights reach, as a share of its height: less on the tall ones.
	PANEL_REACH = 0.12,
	PANEL_REACH_TALL = 0.035,
	-- Cards: a 3 px edge of their accent round a dark rim, the panels' face warming toward the accent at the bottom, a
	-- name plate, an accent glow.
	CARD_EDGE = 3,
	CARD_FACE = Color3.fromRGB(16, 11, 34),
	CARD_TINT_MID = 0.08,
	GLOW_BLUR = 20,
	GLOW_DROP = 4,
	GLOW_TRANSPARENCY = 0.7,
	-- Slabs (SKIP WAVE, the countdown, the money packs): a 1 px dark rim, a 2 px hot pink edge, a glossy face.
	-- Plaques (keys, the vote count): a grey edge round an ink square.
	PLAQUE_EDGE = Color3.fromRGB(122, 120, 130),
	PLAQUE_FACE = Color3.fromRGB(13, 10, 28),
	-- Corner brackets: white, a rounded bend.
	BRACKET_THICKNESS = 1.5,
	BRACKET_RADIUS = 3,
	BRACKET_CLOSED_RADIUS = 12,
	BRACKET_LENGTH = 20,
	BRACKET_TRANSPARENCY = 0.6,
	BRACKET_SLACK = 2,
	-- How far every set stands off what it frames, and how much more under the hand: one distance on every screen.
	BRACKET_OUTSET = 6,
	BRACKET_OPEN = 2,
	-- Brackets closed round what is picked: one whole outline, as bright as the weapons screen's ring was.
	BRACKET_CLOSED_TRANSPARENCY = 0.05,
	-- The lobby's flat slabs (UIMatt.md, Lobby HUD): the face's share left under the top edge, how far down the face
	-- that shade holds and where it is gone, the marks' share of the face and their leg, the brackets' leg.
	FLAT_RIM = 0.3,
	FLAT_EDGE_LIGHT = 0.5,
	FLAT_TOP_LIGHT = 0.3,
	FLAT_BOTTOM = 0.6,
	FLAT_BRACKET_LENGTH = 20,
	-- The gloss look (Slab, FlatSlab, Card, Plaque): every corner is rounded and the lights inside follow it.
	GLOSS_CORNER = 6,
	GLOSS_RIM = 1,
	GLOSS_EDGE = 2,
	GLOSS_GLOW_BLUR = 24,
	GLOSS_GLOW_TRANSPARENCY = 0.45,
	-- The rim light and shade (Components.RimLight): their thickness, how see-through at their strongest, and how far up
	-- a face's sides they reach, as a share of its height (only the edge and its corners).
	GLOSS_LINE = 2,
	GLOSS_LIP = 0.35,
	GLOSS_UNDER = 0.6,
	GLOSS_REACH = 0.07,
	CARD_CORNER = 6,
	-- An edge in an accent (every card's, a panel's in its own colour): its top this far toward white, the accent itself
	-- this far down, its bottom this share of the accent. A card's rim outside it is this share.
	EDGE_LIGHT = 0.6,
	EDGE_MIDDLE = 0.15,
	EDGE_DEEP = 0.5,
	CARD_RIM = 0.22,
	-- The pane of light across a card's top, in the accent this far toward white: how see-through at the top, and how
	-- far down it is gone (less on a tall card).
	CARD_GLASS_LIGHT = 0.6,
	CARD_GLASS = 0.8,
	CARD_GLASS_REACH = 0.55,
	CARD_GLASS_REACH_TALL = 0.25,
	CARD_GLOW_BLUR = 30,
	CARD_GLOW_TRANSPARENCY = 0.6,
	CARD_REFLECTION = 0.05,
	CARD_REACH = 0.12,
	CARD_REACH_TALL = 0.04,
	-- A card's name plate: how far toward white its top, the share of the accent left at its bottom, and where down it
	-- is the accent itself.
	CARD_PLATE_LIGHT = 0.3,
	CARD_PLATE_DEEP = 0.55,
	CARD_PLATE_MIDDLE = 0.35,
	CARD_LIP = 0.3,
	CARD_UNDER = 0.45,
	PLAQUE_CORNER = 4,
	PLAQUE_LIP = 0.8,
	-- A key named by a word: a pale cap standing on its darker side, this many px of it seen under the cap.
	WORD_KEY_BOTTOM = Color3.fromRGB(214, 210, 232),
	WORD_KEY_SIDE = Color3.fromRGB(126, 118, 158),
	WORD_KEY_CORNER = 6,
	WORD_KEY_DEPTH = 5,
	-- The word tags (Components.Tag): their corner and edge; strong, the rim's share of the accent and the rim light and
	-- shade; quiet, its face's tint toward the accent, its rim light, its word this far toward white. A flash takes a
	-- strong face this far toward white.
	TAG_CORNER = 4,
	TAG_EDGE = 1,
	TAG_RIM = 0.3,
	TAG_LIP = 0.3,
	TAG_UNDER = 0.55,
	TAG_QUIET_TINT = 0.1,
	TAG_QUIET_LIP = 0.75,
	TAG_QUIET_WORD = 0.12,
	TAG_FLASH = 0.6,
	-- A tag's word, the padding each side of it, the gap before it and its picture, as shares of the tag's height.
	TAG_TEXT = 0.6,
	TAG_PAD = 0.5,
	TAG_GAP = 0.22,
	TAG_ICON = 0.62,
	-- An unpicked button's plate (Components.DarkPlate): a violet edge lighter at its top, an ink face lifted at its top.
	DARK_CORNER = 5,
	DARK_EDGE = 2,
	DARK_RIM_TOP = Color3.fromRGB(78, 62, 124),
	DARK_RIM_BOTTOM = Color3.fromRGB(46, 36, 78),
	DARK_FACE_TOP = Color3.fromRGB(27, 20, 50),
	DARK_FACE_BOTTOM = Color3.fromRGB(10, 7, 21),
	DARK_LIP = 0.78,
	DARK_UNDER = 0.6,
	-- A well sunk into a panel (Components.Well): its corner, the shadow its top lip throws across the floor (a share of
	-- its height and how dark at the lip), the light catching its lower lip, its edge.
	WELL_CORNER = 8,
	WELL_SHADOW_REACH = 0.3,
	WELL_SHADOW = 0.35,
	WELL_LIP_LIGHT = 0.72,
	WELL_LIP_SHADE = 0.25,
	WELL_REACH = 0.1,
})
-- A well's floor, in shadow at the top and lifted toward the light at the bottom, and its edge, dark where the lip
-- hides it and lit where it catches the light. Dark ramps, so both go through Components.Gradient's split.
local WELL_FLOOR = table.freeze({
	{ 0, Color3.fromRGB(6, 4, 15) },
	{ 0.45, Color3.fromRGB(11, 8, 25) },
	{ 1, Color3.fromRGB(19, 14, 40) },
})
local WELL_EDGE = table.freeze({
	{ 0, Color3.fromRGB(16, 11, 36) },
	{ 0.5, Color3.fromRGB(52, 38, 100) },
	{ 1, Color3.fromRGB(120, 92, 210) },
})
-- The slab's kinds in the gloss look: the rim, the edge's light top, the face's top, its full colour a third down and
-- its bottom, the glow.
local GLOSS = table.freeze({
	Go = table.freeze({
		Rim = Color3.fromRGB(6, 58, 36),
		Edge = Color3.fromRGB(170, 255, 210),
		Top = Color3.fromRGB(95, 240, 166),
		Bottom = Color3.fromRGB(12, 137, 86),
		Mid = Color3.fromRGB(51, 217, 128),
		Glow = Color3.fromRGB(51, 217, 128),
	}),
	Gold = table.freeze({
		Rim = Color3.fromRGB(84, 50, 8),
		Edge = Color3.fromRGB(255, 240, 180),
		Top = Color3.fromRGB(255, 224, 138),
		Bottom = Color3.fromRGB(201, 122, 18),
		Mid = Color3.fromRGB(255, 193, 59),
		Glow = Color3.fromRGB(255, 193, 59),
	}),
	Pink = table.freeze({
		Rim = Color3.fromRGB(80, 8, 42),
		Edge = Color3.fromRGB(255, 176, 210),
		Top = Color3.fromRGB(255, 122, 184),
		Bottom = Color3.fromRGB(196, 19, 95),
		Mid = Color3.fromRGB(255, 46, 139),
		Glow = Color3.fromRGB(255, 46, 139),
	}),
	Violet = table.freeze({
		Rim = Color3.fromRGB(36, 20, 92),
		Edge = Color3.fromRGB(214, 196, 255),
		Top = Color3.fromRGB(182, 155, 255),
		Bottom = Color3.fromRGB(90, 50, 200),
		Mid = Color3.fromRGB(140, 90, 255),
		Glow = Color3.fromRGB(140, 90, 255),
	}),
	Red = table.freeze({
		Rim = Color3.fromRGB(70, 10, 18),
		Edge = Color3.fromRGB(255, 186, 190),
		Top = Color3.fromRGB(255, 138, 144),
		Bottom = Color3.fromRGB(158, 30, 42),
		Mid = Color3.fromRGB(230, 60, 72),
		Glow = Color3.fromRGB(255, 84, 96),
	}),
	Steel = table.freeze({
		Rim = Color3.fromRGB(38, 48, 66),
		Edge = Color3.fromRGB(238, 244, 252),
		Top = Color3.fromRGB(214, 228, 245),
		Bottom = Color3.fromRGB(93, 110, 140),
		Mid = Color3.fromRGB(158, 186, 217),
		Glow = Color3.fromRGB(158, 186, 217),
	}),
	Off = table.freeze({
		Rim = Color3.fromRGB(16, 14, 28),
		Edge = Color3.fromRGB(120, 114, 150),
		Top = Color3.fromRGB(84, 78, 112),
		Bottom = Color3.fromRGB(32, 28, 50),
		Mid = Color3.fromRGB(56, 50, 82),
		Glow = Color3.new(),
	}),
})
-- The brackets closing round what is picked: the legs run in on a spring that never carries past the meeting, so the
-- outline is drawn and stops there, with no swell, thickening or flash after it (the user, 2026-11-30: "remove the
-- punch after it").
local Merge = table.freeze({
	PERIOD = 0.4,
	DAMPING = 1,
})
-- The panels' face, and the cards' under their accent: ink lifted toward violet at its top, deeper at its bottom.
local PANEL_FACE = table.freeze({
	{ 0, Look.PANEL_FACE_TOP },
	{ 0.18, Look.PANEL_FACE_HIGH },
	{ 0.6, Color3.fromRGB(16, 11, 34) },
	{ 1, Color3.fromRGB(12, 8, 27) },
})
-- The panels' edge, lit at its top (drawn over white, so its keys are the colours themselves).
local PANEL_EDGE = ColorSequence.new({
	ColorSequenceKeypoint.new(0, Color3.fromRGB(206, 186, 255)),
	ColorSequenceKeypoint.new(0.12, Color3.fromRGB(150, 104, 255)),
	ColorSequenceKeypoint.new(0.6, Color3.fromRGB(92, 56, 196)),
	ColorSequenceKeypoint.new(1, Color3.fromRGB(52, 30, 120)),
})
-- A reflection streak's fade along its length: gone at both ends, strongest a third of the way down.
local REFLECTION_FADE = NumberSequence.new({
	NumberSequenceKeypoint.new(0, 1),
	NumberSequenceKeypoint.new(0.3, 0),
	NumberSequenceKeypoint.new(0.55, 0.15),
	NumberSequenceKeypoint.new(1, 1),
})

-- The baked faces' keys of the parts that take no fields (Baked.Fields).
local DARK_PLATE_KEY = Baked.Fields("DarkPlate", {})
local DARK_PLATE_PLAIN_KEY = Baked.Fields("DarkPlate", { { "HasRimLight", false } })
local PLAQUE_KEY = Baked.Fields("Plaque", {})

local Components = {}

-- The gloss kinds' colours, for a face drawn by hand (the players' health bar).
Components.GLOSS = GLOSS

-- The corner brackets' look, in design px, for what draws them by hand (the pad's marker).
Components.BRACKET = table.freeze({
	RADIUS = Look.BRACKET_RADIUS,
	LENGTH = Look.BRACKET_LENGTH,
	OUTSET = Look.BRACKET_OUTSET,
	OPEN = Look.BRACKET_OPEN,
})
-- A panel's face low down, for what is laid over a panel to fade things into it (the settings list's veils).
Components.PANEL_FACE = Color3.fromRGB(13, 9, 29)

-- A block's edge: a lighter tint of its own colour. `color` and `transparency` may be sources.
function Components.Edge(color: any?, transparency: any?): UIStroke
	return create("UIStroke")({
		Color = color or Color.Edge,
		Transparency = transparency or 0,
		Thickness = Theme.EDGE_THICKNESS,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		LineJoinMode = Enum.LineJoinMode.Miter,
	})
end

-- Ink round a letter of `size`, for text that sits straight on the arena or on a colour it could lose against. `floor`
-- is the thinnest it may be, in design px, for small letters on screens drawn smaller than 1080.
function Components.Ink(size: number, floor: number?): UIStroke
	return create("UIStroke")({
		Color = Color.Ink,
		Thickness = math.max(floor or 1, math.round(size * Theme.INK_SHARE)),
		ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual,
		LineJoinMode = Enum.LineJoinMode.Miter,
	})
end

-- An opaque ink block with an edge. Pass an Edge in `props` for a coloured one, or `hasEdge = false` for none.
function Components.Block(props: TProps, hasEdge: boolean?): Frame
	breathe()
	return create("Frame")({
		BackgroundColor3 = Color.Ink,
		BorderSizePixel = 0,
		if hasEdge ~= false then Components.Edge() else nil,
		props,
	})
end

-- Every button's hover and click sound (bags of takes under Sounds.UI). Connected in an action rather than as event
-- properties, which the caller's own MouseEnter / Activated would replace; the connections go with the button. Button
-- puts it on its own; a button made without Button takes it as a child.
Components.ButtonSounds = action(function(instance: Instance)
	local button = instance :: GuiButton
	button.MouseEnter:Connect(function()
		if not Hand.IsReachable(button) then return end
		SoundsCore.PlayHover()
	end)
	button.Activated:Connect(function()
		SoundsCore.PlayClick()
	end)
end)

-- A Block that can be clicked. No AutoButtonColor: the caller decides what a hover looks like.
function Components.Button(props: TProps): TextButton
	breathe()
	return create("TextButton")({
		BackgroundColor3 = Color.Ink,
		BorderSizePixel = 0,
		AutoButtonColor = false,
		Text = "",
		Components.ButtonSounds,
		props,
	})
end

function Components.Text(props: TProps): TextLabel
	breathe()
	return create("TextLabel")({
		BackgroundTransparency = 1,
		FontFace = Font.Bold,
		TextColor3 = Color.Text,
		TextSize = 21,
		props,
	})
end

-- The key that does it, as its keycap picture (KeyImages). `keyCode` is an Enum.KeyCode, or a
-- source of one or nil; nil draws nothing.
function Components.KeyCap(keyCode: any, size: number, props: TProps?): ImageLabel
	local image = if type(keyCode) == "function"
		then function(): string
			local current = keyCode()
			return if current then KeyImages.GetForKeyCode(current) else ""
		end
		else KeyImages.GetForKeyCode(keyCode)
	return create("ImageLabel")({
		Size = UDim2.fromOffset(size, size),
		BackgroundTransparency = 1,
		Image = image,
		ImageColor3 = Color.Text,
		ScaleType = Enum.ScaleType.Fit,
		props or NO_PROPS,
	})
end

-- A fill bar. `fraction` is a 0..1 source; `trail`, when given, draws a pale chip behind the fill for what was just
-- lost, so a hit reads as a bite out of the bar rather than a jump.
function Components.Bar(props: TProps, fraction: () -> number, color: any, trail: (() -> number)?): Frame
	return create("Frame")({
		BackgroundColor3 = Color.Surface,
		BorderSizePixel = 0,
		if trail
			then create("Frame")({
				Name = "Trail",
				BackgroundColor3 = Color.Trail,
				BorderSizePixel = 0,
				Size = function()
					return UDim2.fromScale(math.clamp(trail(), 0, 1), 1)
				end,
			})
			else nil,
		create("Frame")({
			Name = "Fill",
			BackgroundColor3 = color,
			BorderSizePixel = 0,
			Size = function()
				return UDim2.fromScale(math.clamp(fraction(), 0, 1), 1)
			end,
		}),
		props,
	})
end

-- A gem drawn as a turned square: no art to load, and it reads as a gem at 16 pixels. Small, unclipped and never
-- hit-tested, so none of UI.md's rotation traps apply.
function Components.GemMark(props: TProps): Frame
	breathe()
	return create("Frame")({
		Size = UDim2.fromOffset(16, 16),
		AnchorPoint = Vector2.new(0.5, 0.5),
		Rotation = 45,
		BackgroundColor3 = Color.Ink,
		BorderSizePixel = 0,
		props,
	})
end

-- ============================== The designer's look (UIMatt.md) ==============================

-- Reads a spec field that may be a source.
local function read(value: any): any
	return if type(value) == "function" then value() else value
end

-- The frame colour and the keys that scale it down to `keys` (see Components.Gradient).
local function split(keys: { { any } }): (Color3, ColorSequence)
	local r, g, b = 1 / 255, 1 / 255, 1 / 255
	for _, key in keys do
		local color: Color3 = key[2]
		r, g, b = math.max(r, color.R), math.max(g, color.G), math.max(b, color.B)
	end

	local points = table.create(#keys)
	for index, key in keys do
		local color: Color3 = key[2]
		points[index] = ColorSequenceKeypoint.new(key[1], Color3.new(color.R / r, color.G / g, color.B / b))
	end

	return Color3.new(r, g, b), ColorSequence.new(points)
end

-- A vertical colour ramp, `keys` a list of { position, Color3 } (or a source of one): the frame's BackgroundColor3
-- and its UIGradient, to be put among the frame's props. A gradient multiplies the frame's colour, and Roblox blends
-- gradient keys in squared space at 8 bits, which crushes a dark key's channels (11 renders as 0, rur's images.md).
-- So the frame takes the brightest of each channel and the keys only scale it down, where 8 bits are plenty.
function Components.Gradient(keys: any): { any }
	if type(keys) ~= "function" then
		local color, sequence = split(keys)
		return {
			BackgroundColor3 = color,
			create("UIGradient")({ Rotation = 90, Color = sequence }),
		}
	end

	local parts = vide.derive(function()
		local color, sequence = split(keys())
		return { Color = color, Sequence = sequence }
	end)
	return {
		BackgroundColor3 = function()
			return parts().Color
		end,
		create("UIGradient")({
			Rotation = 90,
			Color = function()
				return parts().Sequence
			end,
		}),
	}
end

-- Components.Gradient for a face that may be drawn baked (Baked.Face): the frame's colour, set on it either way, and a
-- builder of its UIGradient, made only while the face is drawn live.
local function liveGradient(keys: any): (any, () -> UIGradient)
	if type(keys) ~= "function" then
		local color, sequence = split(keys)
		return color, function()
			return create("UIGradient")({ Rotation = 90, Color = sequence })
		end
	end

	local parts = vide.derive(function()
		local color, sequence = split(keys())
		return { Color = color, Sequence = sequence }
	end)
	return function(): Color3
		return parts().Color
	end, function()
		return create("UIGradient")({
			Rotation = 90,
			Color = function()
				return parts().Sequence
			end,
		})
	end
end

-- Content on its way back out of a fade's group (FadeGroup), one a frame: every root of the HUD is up again in the same
-- step after a scene, and all of them laid out in one frame held it (21 ms on a PC).
local goingHome: { () -> () } = {}
local isSendingHome = false

local function sendHome(send: () -> ())
	table.insert(goingHome, send)
	if isSendingHome then return end
	isSendingHome = true
	task.defer(function()
		while goingHome[1] do
			task.spawn(table.remove(goingHome, 1) :: () -> ())
			if goingHome[1] then task.wait() end
		end
		isSendingHome = false
	end)
end

-- `content` laid in a frame of `props`, drawn straight while it stands still and through a CanvasGroup only while
-- `shown` is under 1: a group re-renders its whole texture on any change inside it, so at rest every hover and punch
-- would redraw the panel. Returns both frames, for the caller to place.
function Components.FadeGroup(name: string, shown: () -> number, props: TProps, content: { any }): { Instance }
	breathe()
	local isFading = vide.derive(function(): boolean
		return shown() < 1
	end)
	-- Where the content stands: in the group while it fades, and until its turn to go home.
	local isAway = vide.source(vide.untrack(isFading))
	local still = create("Frame")({
		Name = `{name}Still`,
		BackgroundTransparency = 1,
		props,
	})
	-- Off until its fade starts: a screen's panels come in one after another, and all of them laid out and their words
	-- shaped in the frame it opens was most of that frame.
	local hasBegun = vide.derive(function(): boolean
		return shown() > 0
	end)
	local fading = create("CanvasGroup")({
		Name = `{name}Fading`,
		BackgroundTransparency = 1,
		Visible = function()
			return hasBegun() and (isFading() or isAway())
		end,
		GroupTransparency = function()
			return 1 - shown()
		end,
		props,
	})
	-- Moving the content is the dear part (every object in it leaves the tree and comes back: 30 ms for the shop's on a
	-- PC), so it waits for the answer to settle: as a screen opens or shuts, `shown` reads 1 for a moment between its
	-- state and its clock, and each such moment moved it there and back. Deferred, it is still this frame.
	local function settle()
		isAway(vide.untrack(isFading))
	end
	local isSettling = false
	vide.effect(function()
		isFading()
		if isSettling then return end
		isSettling = true
		task.defer(function()
			isSettling = false
			if vide.untrack(isFading) then
				settle()
			else
				sendHome(settle)
			end
		end)
	end)
	create("Frame")({
		Name = name,
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		Parent = function()
			return if isAway() then fading else still
		end,
		content,
	})

	return { still, fading }
end

-- A UICorner of `radius` px, square on `squareSide` ("Left", "Right", "Top" or "Bottom"; nil rounds all four): where
-- a piece meets another flush. Square, it sets the four corners one by one and never CornerRadius, which writes all
-- four, since vide sets a table's properties in no fixed order.
function Components.Corner(radius: number, squareSide: string?): UICorner
	if not squareSide then return create("UICorner")({ CornerRadius = UDim.new(0, radius) }) end

	local round = UDim.new(0, radius)
	local square = UDim.new()
	return create("UICorner")({
		TopLeftRadius = if squareSide == "Left" or squareSide == "Top" then square else round,
		TopRightRadius = if squareSide == "Right" or squareSide == "Top" then square else round,
		BottomRightRadius = if squareSide == "Right" or squareSide == "Bottom" then square else round,
		BottomLeftRadius = if squareSide == "Left" or squareSide == "Bottom" then square else round,
	})
end

-- Whether a sheen is crossing. Out of the renderer while it is not (it is invisible at both ends anyway): a layer at
-- full transparency is still drawn (UI.md 5g). Derived, so it is written only as it starts and ends.
local function isSheenCrossing(travel: () -> number): () -> boolean
	return vide.derive(function(): boolean
		local t = travel()
		return t > 0 and t < 1
	end)
end

local function sheenTransparency(travel: () -> number): () -> number
	return function(): number
		return 1 - 0.65 * math.sin(math.pi * travel())
	end
end

-- The band itself, over whatever white piece it is put in.
local function sheenGradient(travel: () -> number, rotation: number): UIGradient
	return create("UIGradient")({
		Rotation = rotation,
		Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(0.42, 1),
			NumberSequenceKeypoint.new(0.5, 0),
			NumberSequenceKeypoint.new(0.58, 1),
			NumberSequenceKeypoint.new(1, 1),
		}),
		Offset = function()
			local t = travel()
			return Vector2.new(-1 + 2 * (1 - (1 - t) * (1 - t)), 0)
		end,
	})
end

-- A band of white light swept once across its parent as `travel` runs 0 to 1: a surface catching the light as it comes
-- alive. Its strength rides an envelope over the sweep, nothing at either end, so it never sits at a flat alpha and pops
-- off when the sweep settles (UI.md, "A SWEPT band's travel"). A UIGradient turns in its frame's 0-1 space, so on a
-- wide face its 20 degrees lie almost flat: `aspect` (width / height) turns it back to lean 20 degrees on the screen.
function Components.Sheen(travel: () -> number, zIndex: number, aspect: number?): Frame
	return create("Frame")({
		Name = "Sheen",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Palette.White,
		BorderSizePixel = 0,
		ZIndex = zIndex,
		Visible = isSheenCrossing(travel),
		BackgroundTransparency = sheenTransparency(travel),
		create("UICorner")({ CornerRadius = UDim.new(0, 2) }),
		sheenGradient(travel, if aspect then math.deg(math.atan(math.tan(math.rad(20)) / aspect)) else 20),
	})
end

-- The same light across a picture with no face behind it, cut to its shape: `white` is the picture's white twin
-- (rendered/build.py's WHITE pictures), laid over it by `props`.
function Components.PictureSheen(white: string | () -> string?, travel: () -> number, props: TProps): ImageLabel
	return Components.Picture(white, {
		Name = "Sheen",
		Visible = isSheenCrossing(travel),
		ImageTransparency = sheenTransparency(travel),
		sheenGradient(travel, 20),
		props,
	})
end

-- A flat glyph from the atlas (Icons.Cells), white, tinted by `ImageColor3` in `props`. Only Roblox's own marks (Robux,
-- Plus) are drawn this way, as Roblox draws them; every other icon is a Picture.
function Components.Icon(name: string, props: TProps): ImageLabel
	breathe()
	return create("ImageLabel")({
		BackgroundTransparency = 1,
		Image = Icons.IMAGE,
		ImageRectOffset = Icons.Cells[name],
		ImageRectSize = Icons.CELL_SIZE,
		ScaleType = Enum.ScaleType.Fit,
		props,
	})
end

-- The square an Icon is drawn in so that its glyph's longer side comes out `longest` px (icons.py pads each cell).
function Components.GlyphBox(longest: number): UDim2
	local side = math.round(longest / Icons.GLYPH_SHARE)
	return UDim2.fromOffset(side, side)
end

-- A rendered icon (an EIcons name), drawn in its own colours. ImageColor3 multiplies them, so it is only for the white
-- marks (Check, Arrow, Replay, Skip), which take a colour as a flat glyph did, and for darkening a picture that is off.
-- `name` may be a source, for a spot whose picture changes (nil draws nothing); the pictures span several atlases, so
-- the Image follows it.
function Components.Picture(name: string | () -> string?, props: TProps): ImageLabel
	breathe()
	if type(name) == "string" then
		local picture = Icons.Pictures[name]
		return create("ImageLabel")({
			BackgroundTransparency = 1,
			Image = picture.Image,
			ImageRectOffset = picture.Offset,
			ImageRectSize = Icons.PICTURE_CELL_SIZE,
			ScaleType = Enum.ScaleType.Fit,
			props,
		})
	end

	local picture = vide.derive(function()
		local current = name()
		return if current then Icons.Pictures[current] else nil
	end)

	return create("ImageLabel")({
		BackgroundTransparency = 1,
		Image = function()
			local current = picture()
			return if current then current.Image else ""
		end,
		ImageRectOffset = function()
			local current = picture()
			return if current then current.Offset else Vector2.zero
		end,
		ImageRectSize = Icons.PICTURE_CELL_SIZE,
		ScaleType = Enum.ScaleType.Fit,
		props,
	})
end

-- The square a Picture is drawn in so that its longer side comes out `longest` px.
function Components.PictureBox(longest: number): UDim2
	local side = math.round(longest / Icons.PICTURE_SHARE)
	return UDim2.fromOffset(side, side)
end

-- Whether `name` is one of Roblox's own marks, drawn flat (Icon) rather than as a Picture.
function Components.IsFlatMark(name: string): boolean
	return Icons.Pictures[name] == nil and Icons.Cells[name] ~= nil
end

-- A mark `longest` px: a rendered Picture (an EIcons name), or one of Roblox's own flat marks (Plus) in `tint` (a
-- colour or a source of one), white where nil. For a spot that may hold either: a chip, a tag, a slab's glyph.
function Components.Mark(name: string, longest: number, tint: any?, props: TProps?): ImageLabel
	if not Components.IsFlatMark(name) then
		return Components.Picture(name, { Size = Components.PictureBox(longest), props or NO_PROPS })
	end

	return Components.Icon(name, {
		Size = Components.GlyphBox(longest),
		ImageColor3 = tint or Palette.White,
		props or NO_PROPS,
	})
end

-- How far brackets have closed round what is picked: `share` 0 (corners) to 1 (the legs met), and `isSealed` from the
-- meeting until it is let go, while one whole outline stands in for the four quarters.
local function merge(isClosed: () -> boolean): (() -> number, () -> boolean)
	local closed = Hand.Spring(function(): number
		return if isClosed() then 1 else 0
	end, Merge.PERIOD, Merge.DAMPING)
	local isSealed = vide.source(false)
	vide.effect(function()
		local value = closed()
		local goal = isClosed()
		vide.untrack(function()
			local sealed = goal and (isSealed() or value >= 0.99)
			if sealed ~= isSealed() then isSealed(sealed) end
		end)
	end)

	local share = vide.derive(function(): number
		if isSealed() then return 1 end
		return math.clamp(closed(), 0, 1)
	end)

	return share, isSealed
end

-- A bracket's line, drawn outside the frame it is put in. `transparency` may be a source.
local function bracketStroke(thickness: number, transparency: any, legs: UIGradient?): UIStroke
	return create("UIStroke")({
		Color = Palette.White,
		Thickness = thickness,
		Transparency = transparency,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		legs,
	})
end

-- What leaves an L of a square outline: its stroke shown up to a quarter of the way along the diagonal from the L's
-- bend, which is the middle of both sides that meet there (and the px the stroke stands outside the frame).
local BRACKET_LEGS = NumberSequence.new({
	NumberSequenceKeypoint.new(0, 0),
	NumberSequenceKeypoint.new(0.255, 0),
	NumberSequenceKeypoint.new(0.265, 1),
	NumberSequenceKeypoint.new(1, 1),
})

-- The four corners of a set that never closes, each a square outline twice its leg, faded past the legs by a gradient.
-- Never seen through clipping windows: Roblox stops clipping inside a turned frame, so a card that wobbles showed four
-- whole squares (the Gold packs, 2026-12-30).
local function openBrackets(leg: number, thickness: number, transparency: any): { Frame }
	local side = 2 * (leg - thickness)
	local corners = table.create(4)
	for corner = 0, 3 do
		local anchor = Vector2.new(corner % 2, corner // 2)
		local inward = Vector2.one - 2 * anchor
		corners[corner + 1] = create("Frame")({
			AnchorPoint = anchor,
			-- A stroke in from the corner, so the stroke drawn outside it lands on that corner.
			Position = UDim2.new(anchor.X, inward.X * thickness, anchor.Y, inward.Y * thickness),
			Size = UDim2.fromOffset(side, side),
			BackgroundTransparency = 1,
			create("UICorner")({ CornerRadius = UDim.new(0, Look.BRACKET_RADIUS) }),
			bracketStroke(
				thickness,
				transparency,
				create("UIGradient")({
					Rotation = math.deg(math.atan2(inward.Y, inward.X)),
					Transparency = BRACKET_LEGS,
				})
			),
		})
	end

	return corners
end

-- The four corners of a set that closes and the whole outline it seals into, and how closed it is (`merge`). Each L is
-- the corner of a rounded outline twice its leg, seen through a window one leg square that grows to a quarter of the
-- frame. The windows clip, so what wears such a set must never turn (`openBrackets`).
local function closingBrackets(
	leg: number,
	thickness: number,
	transparency: any,
	isClosed: () -> boolean
): ({ Frame }, () -> number)
	local slack = Look.BRACKET_SLACK
	local share, isSealed = merge(isClosed)
	-- What the four corners share while they close, worked out once rather than once a corner: the window (half the
	-- frame and the slack at the end, so the four tile it and meet in the middle), the outline seen through it (twice
	-- the window less its slack, so its far corners stay out of the window however far it has grown, and once the
	-- window is a quarter of the frame the four outlines are one outline the frame's size), and the stroke, brightening
	-- toward the picked look.
	local window = vide.derive(function(): UDim2
		local t = share()
		local px = leg * (1 - t) + slack
		return UDim2.new(0.5 * t, px, 0.5 * t, px)
	end)
	local outline = vide.derive(function(): UDim2
		local px = -2 * slack - 2 * thickness * share()
		return UDim2.new(2, px, 2, px)
	end)
	local strokeAlpha = vide.derive(function(): number
		local t = share()
		return read(transparency) * (1 - t) + Look.BRACKET_CLOSED_TRANSPARENCY * t
	end)
	-- Closing, the corners round out toward the pieces' own rounding, so the outline runs parallel to their edge.
	local radius = vide.derive(function(): UDim
		local t = math.clamp(share(), 0, 1)
		return UDim.new(0, Look.BRACKET_RADIUS + (Look.BRACKET_CLOSED_RADIUS - Look.BRACKET_RADIUS) * t)
	end)
	local isParted = function(): boolean
		return not isSealed()
	end

	local pieces = table.create(5)
	for corner = 0, 3 do
		local anchor = Vector2.new(corner % 2, corner // 2)
		local inward = Vector2.one - 2 * anchor
		-- The outline sits a stroke in from the bracket's corner, so the stroke drawn outside it lands on that corner.
		-- The window reaches BRACKET_SLACK past it: a stroke ending on the window's edge is shaved off whenever a
		-- screen scaled under 1080 puts that edge on a fraction of a pixel (the top legs went at 720).
		local inset = thickness + slack
		pieces[corner + 1] = create("Frame")({
			AnchorPoint = anchor,
			Position = UDim2.new(anchor.X, -inward.X * slack, anchor.Y, -inward.Y * slack),
			Size = window,
			BackgroundTransparency = 1,
			ClipsDescendants = true,
			Visible = isParted,
			create("Frame")({
				AnchorPoint = anchor,
				Position = UDim2.new(anchor.X, inward.X * inset, anchor.Y, inward.Y * inset),
				Size = outline,
				BackgroundTransparency = 1,
				create("UICorner")({ CornerRadius = radius }),
				bracketStroke(thickness, strokeAlpha),
			}),
		})
	end
	-- Sealed, one outline instead of four quarters, so no join is ever drawn.
	pieces[5] = create("Frame")({
		Name = "Whole",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.new(1, -2 * thickness, 1, -2 * thickness),
		BackgroundTransparency = 1,
		Visible = isSealed,
		create("UICorner")({ CornerRadius = UDim.new(0, Look.BRACKET_CLOSED_RADIUS) }),
		bracketStroke(thickness, Look.BRACKET_CLOSED_TRANSPARENCY),
	})

	return pieces, share
end

-- The four corner brackets standing off a panel: a frame BRACKET_OUTSET px bigger than its parent on every side, with
-- an L at each corner whose bend is rounded, as his are. `rise` (a source, 0 to 1: the hand's rise, nil for none) opens
-- them BRACKET_OPEN more. Every set in both places stands the same distance off what it frames, so no caller picks one.
-- `transparency` may be a source; `length` is each leg's, in px.
--
-- `isClosed` (a source) closes them round what is picked: the four legs run along the edges and meet in the middle of
-- each side as one whole outline, which then seals. Let go, the outline parts at the same four places and the legs run
-- back to the corners. A set given it must never turn (`closingBrackets`). `stroke` is the line's thickness in px, the
-- set's own by default.
function Components.Brackets(
	rise: (() -> number)?,
	transparency: any?,
	length: number?,
	isClosed: (() -> boolean)?,
	stroke: number?
): Frame
	local alpha = transparency or Look.BRACKET_TRANSPARENCY
	local leg = length or Look.BRACKET_LENGTH
	local thickness = stroke or Look.BRACKET_THICKNESS
	local pieces, share
	if isClosed then
		pieces, share = closingBrackets(leg, thickness, alpha, isClosed)
	else
		pieces = openBrackets(leg, thickness, alpha)
	end
	-- Whole px off the frame, derived so a hover's spring writes the size only as it crosses a pixel.
	-- Picked, the outline stands as far off as the hand opens the brackets, never further: the room every screen leaves
	-- for a press (UI.md, "the check") holds it, and at the resting distance it crowded the piece's own edge and inset
	-- line (the user, 2026-11-30).
	local outset = if rise or share
		then vide.derive(function(): number
			local open = Look.BRACKET_OPEN
				* math.max(if rise then rise() else 0, if share then math.clamp(share(), 0, 1) else 0)
			return math.round(Look.BRACKET_OUTSET + open)
		end)
		else nil

	return create("Frame")({
		Name = "Brackets",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = if outset
			then function()
				local px = outset()
				return UDim2.new(1, px * 2, 1, px * 2)
			end
			else UDim2.new(1, Look.BRACKET_OUTSET * 2, 1, Look.BRACKET_OUTSET * 2),
		BackgroundTransparency = 1,
		ZIndex = 0,
		pieces,
	})
end

-- A spec's Brackets as Components.Brackets takes them: true for still brackets, or a source of the hand's rise that
-- opens them.
local function riseOf(brackets: any): (() -> number)?
	return if type(brackets) == "function" then brackets else nil
end

-- The face inset by `edge` in a frame painted the face's own colours (`keys`), so where the face's edges snap a
-- pixel further in than the border's bands (PixelSnap) the gap is face, not a seam. The bands are drawn over it.
-- `squareSide` as Components.Corner's.
local function face(edge: number, corner: number, keys: any, props: TProps, squareSide: string?): Frame
	return create("Frame")({
		Name = "Face",
		Position = UDim2.fromOffset(edge, edge),
		Size = UDim2.new(1, -2 * edge, 1, -2 * edge),
		BorderSizePixel = 0,
		Components.Corner(math.max(corner - edge, 1), squareSide),
		Components.Gradient(keys),
		props,
	})
end

-- A band's vertical ramp (`keys` as Components.Gradient's, or a source of them): the stroke's Color and its UIGradient,
-- split the same way so a dark key keeps its channels.
local function ramp(keys: any): (any, UIGradient)
	local parts = vide.derive(function()
		local color, sequence = split(read(keys))
		return { Color = color, Sequence = sequence }
	end)
	return function(): Color3
		return parts().Color
	end,
		create("UIGradient")({
			Rotation = 90,
			Color = function()
				return parts().Sequence
			end,
		})
end

type TBand = {
	Name: string,
	Px: number,
	Color: any,
	Transparency: any?,
	Gradient: UIGradient?,
}

-- A frame's edge as `bands` (a gloss slab's dark rim, then its edge), outermost first, each an Inner stroke of a frame
-- laid over the face, reaching a whole number of screen px from the edge (PixelSnap). Each stroke reaches from the
-- edge to its band's inner side and the bands before it are drawn over it, so it shows only its own band. `zIndex` (2
-- by default) puts it over a face standing higher among its siblings; `squareSide` as Components.Corner's; `inside` adds
-- what stands just inside the bands, given the scale and the reaches.
local function border(
	corner: number,
	bands: { TBand },
	zIndex: number?,
	squareSide: string?,
	inside: ((scale: () -> number, reaches: () -> { number }) -> Instance)?
): Frame
	local overlay = create("Frame")({
		Name = "Border",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		ZIndex = zIndex or 2,
		Components.Corner(corner, squareSide),
	})
	local scale = PixelSnap.Scale(overlay)
	local px = table.create(#bands)
	for index, band in bands do
		px[index] = band.Px
	end
	local reaches = vide.derive(function(): { number }
		return PixelSnap.Bands(px, scale())
	end)

	for index, band in bands do
		create("UIStroke")({
			Name = band.Name,
			Color = band.Color,
			Transparency = band.Transparency or 0,
			Thickness = vide.derive(function(): number
				return reaches()[index]
			end),
			BorderStrokePosition = Enum.BorderStrokePosition.Inner,
			ZIndex = #bands - index + 1,
			Parent = overlay,
			band.Gradient,
		})
	end

	if inside then inside(scale, reaches).Parent = overlay end

	return overlay
end

-- A frame's edge drawn as `bands` (`{ Name, Px, Color, Transparency?, Gradient? }`, outermost first), each a whole
-- number of screen px under any UIScale, round the frame's `corner`: put it in a frame painted the face's own colour,
-- in place of an edge frame with the face inset in it, which snaps unevenly below 1080 (UI.md, "Lines and borders in
-- whole pixels"). `zIndex` as border's.
function Components.Border(corner: number, bands: { TBand }, zIndex: number?): Frame
	return border(corner, bands, zIndex)
end

-- A line `px` design px thick drawn a whole number of screen px thick under any UIScale (PixelSnap), across its frame:
-- `props` places and sizes the frame as the line was (its height `px`, or its width with `isVertical`), and the line
-- keeps to the side its AnchorPoint names (a lip anchored to its parent's bottom stays on it); `color` and
-- `transparency` (either may be a source) paint it. A frame that thin snaps to a row more or less, or none, by where
-- it lands. Never in a frame sized by AutomaticSize: the line's Scale size inside a Scale-sized frame grew a price's
-- automatic width to the whole card. `fade` is its transparency along its length, over `transparency`.
function Components.Hairline(
	px: number,
	color: any,
	transparency: any,
	props: TProps,
	isVertical: boolean?,
	fade: NumberSequence?
): Frame
	local holder = create("Frame")({
		Name = "Line",
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		props,
	})
	local scale = PixelSnap.Scale(holder)
	local anchor: Vector2 = props.AnchorPoint or Vector2.zero
	local side = if isVertical then anchor.X else anchor.Y
	create("Frame")({
		AnchorPoint = if isVertical then Vector2.new(side, 0) else Vector2.new(0, side),
		Position = if isVertical then UDim2.fromScale(side, 0) else UDim2.fromScale(0, side),
		Size = function()
			local share = PixelSnap.Whole(px, scale()) / px
			return if isVertical then UDim2.fromScale(share, 1) else UDim2.fromScale(1, share)
		end,
		BackgroundColor3 = color,
		BackgroundTransparency = transparency or 0,
		BorderSizePixel = 0,
		ZIndex = props.ZIndex or 1,
		Parent = holder,
		if fade then create("UIGradient")({ Rotation = if isVertical then 90 else 0, Transparency = fade }) else nil,
	})

	return holder
end

-- A colour toward black: `share` of it kept.
local function shade(color: Color3, share: number): Color3
	return Color3.new(color.R * share, color.G * share, color.B * share)
end

-- Light (`isTop`) or shade along a face's top or bottom edge, gone `reach` of its height up the sides (see RimLight).
-- `fade` (a source, 0 to 1) fades it whole over its own shape.
local function edgeLight(
	color: Color3,
	transparency: number,
	isTop: boolean,
	reach: number,
	fade: (() -> number)?
): UIStroke
	return create("UIStroke")({
		Name = if isTop then "Lip" else "Under",
		Color = color,
		Thickness = Look.GLOSS_LINE,
		Transparency = fade or 0,
		BorderStrokePosition = Enum.BorderStrokePosition.Inner,
		create("UIGradient")({
			Rotation = if isTop then 90 else -90,
			Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, transparency),
				NumberSequenceKeypoint.new(reach * 0.25, transparency),
				NumberSequenceKeypoint.new(reach, 1),
				NumberSequenceKeypoint.new(1, 1),
			}),
		}),
	})
end

-- Light (`isTop`) or shade along a face's top or bottom edge as a stroke drawn inside the face's own border
-- (`BorderStrokePosition.Inner`), so it follows the face's UICorner exactly: an inset highlight on a rounded button.
-- Its gradient keeps it to the edge and its two corners, gone GLOSS_REACH up the sides (the user picked that over a
-- light fading a third of the way down, 2026-11-30). Put it on the face itself. A bar inset from the sides left a gap
-- at each end that showed it was a frame, and a frame inset by the stroke's thickness left a line of the face above it.
function Components.RimLight(color: Color3, transparency: number, isTop: boolean): UIStroke
	return edgeLight(color, transparency, isTop, Look.GLOSS_REACH)
end

-- A thin line `inset` px inside a face's border in `color`, `thickness` px, drawn by a stroke pulled in by its offset,
-- so it rounds with the face: the line round the inside of a panel. Put it on the face itself.
local function insetLine(inset: number, color: any, transparency: number, thickness: number, props: TProps?): UIStroke
	return create("UIStroke")({
		Name = "Inset",
		Color = color,
		Thickness = thickness,
		Transparency = transparency,
		BorderStrokePosition = Enum.BorderStrokePosition.Inner,
		BorderOffset = UDim.new(0, -inset),
		props,
	})
end

-- A pane of light across the top `reach` of a face (a share of its height), in `color` (a source or a colour), `top`
-- its transparency at the very top.
local function glassPane(reach: number, top: number, corner: number, color: any): Frame
	return create("Frame")({
		Name = "Glass",
		Size = UDim2.fromScale(1, reach),
		BackgroundColor3 = color,
		BorderSizePixel = 0,
		create("UICorner")({ CornerRadius = UDim.new(0, corner) }),
		create("UIGradient")({
			Rotation = 90,
			Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, top),
				NumberSequenceKeypoint.new(0.35, top + (1 - top) * 0.55),
				NumberSequenceKeypoint.new(1, 1),
			}),
		}),
	})
end

-- A still reflection on a face's upper left, as on a pane of glass: a wide streak and a thin one leaning 25 degrees,
-- each faded out at both ends, kept to the face's upper half. Never the whole height: a flat fade laid over a panel
-- low down (the settings list's veils) cut through one that was.
local function reflection(strength: number): Frame
	local function streak(x: number, width: number, alpha: number): Frame
		return create("Frame")({
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(x, 0.27),
			Size = UDim2.fromScale(width, 0.42),
			Rotation = 25,
			BackgroundColor3 = Palette.White,
			BackgroundTransparency = 1 - strength * alpha,
			BorderSizePixel = 0,
			create("UIGradient")({ Rotation = 90, Transparency = REFLECTION_FADE }),
		})
	end

	return create("Frame")({
		Name = "Reflection",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		streak(0.19, 0.08, 1),
		streak(0.26, 0.018, 0.6),
	})
end

-- The reflection laid over a baked face (Baked.Face's overlay), where it stood on the live face `edge` px in: a
-- picture baked narrow cannot hold what changes across its width.
local function reflectionOver(edge: number, strength: number): Frame
	return create("Frame")({
		Name = "Over",
		Position = UDim2.fromOffset(edge, edge),
		Size = UDim2.new(1, -2 * edge, 1, -2 * edge),
		BackgroundTransparency = 1,
		reflection(strength),
	})
end

-- An edge's ramp in `accent`: lit at its top, the accent a little way down, deep at its bottom.
local function accentEdge(accent: Color3): { { any } }
	return {
		{ 0, accent:Lerp(Palette.White, Look.EDGE_LIGHT) },
		{ Look.EDGE_MIDDLE, accent },
		{ 1, shade(accent, Look.EDGE_DEEP) },
	}
end

-- A panel's edge band: the glass look's violet, or `stroke`'s colour (a source or a colour) where a panel asks for its
-- own.
local function panelEdge(stroke: any): TBand
	if stroke == nil then
		return {
			Name = "Edge",
			Px = Look.GLOSS_EDGE,
			Color = Palette.White,
			Gradient = create("UIGradient")({ Rotation = 90, Color = PANEL_EDGE }),
		}
	end

	local color, gradient = ramp(function(): { { any } }
		return accentEdge(read(stroke))
	end)
	return { Name = "Edge", Px = Look.GLOSS_EDGE, Color = color, Gradient = gradient }
end

-- A window or a surface (every screen's panel, the WAVE plate, the boss strip, the money plate, the head tags), in
-- the glass look the user picked (2026-12-01, `tools/uimatt/Panels.story.luau`): a dark rim, a violet edge lit at
-- its top, a smooth face (no streak texture: its lines fought the light), a pane of light across its top, a
-- reflection, a strong lip, a line inset round the face, a violet glow. `spec` fields may be sources: Stroke (the
-- edge's colour, where a panel has its own), Glow (the glow's colour, violet by default), GlowTransparency, Brackets
-- (true, or the hand's rise to open them by; nil for none), BracketLength, BracketsClosed (true while it is picked:
-- the brackets close into one outline), Tall (true for one hundreds of px high: its lights reach less far down),
-- Small (true for one about 34 px high: a picture of its own, a taller one's squeezed to it showed a seam across its
-- middle), HasInsetLine (false to leave out the line inset round the face; a source turns it on and off), LitStroke
-- and Lit (a colour the edge warms to, and how far, 0 to 1, a source: a second baked face over the first, where a
-- Stroke that is a source is drawn live), HasRimLight (false to leave out the lip and the shade; never a source).
-- `props` is the outer Frame's; children are placed against it.
function Components.Panel(spec: TProps, props: TProps): Frame
	breathe()
	local corner = Look.PANEL_CORNER
	local edge = Look.GLOSS_RIM + Look.GLOSS_EDGE
	local hasRimLight = spec.HasRimLight ~= false
	local reach = if spec.Tall then Look.PANEL_REACH_TALL else Look.PANEL_REACH
	local backColor, backGradient = liveGradient(PANEL_FACE)
	local function keyOf(stroke: any): string
		local list = {}
		if stroke then table.insert(list, { "Stroke", stroke }) end
		if spec.Tall then table.insert(list, { "Tall", true }) end
		if spec.Small then table.insert(list, { "Small", true }) end
		if spec.HasInsetLine == false then table.insert(list, { "HasInsetLine", false }) end
		if not hasRimLight then table.insert(list, { "HasRimLight", false }) end
		return Baked.Fields("Panel", list)
	end
	local function fields(): string?
		if type(spec.Stroke) == "function" or type(spec.HasInsetLine) == "function" then return nil end
		return keyOf(spec.Stroke)
	end
	return create("Frame")({
		BorderSizePixel = 0,
		BackgroundColor3 = backColor,
		create("UICorner")({ CornerRadius = UDim.new(0, corner) }),
		create("UIShadow")({
			Name = "Glow",
			BlurRadius = UDim.new(0, Look.PANEL_GLOW_BLUR),
			Color = spec.Glow or Palette.Violet,
			Offset = UDim2.fromOffset(0, Look.PANEL_GLOW_DROP),
			Spread = UDim2.new(),
			Transparency = spec.GlowTransparency or Look.PANEL_GLOW_TRANSPARENCY,
			ZIndex = -1,
		}),
		Baked.Face(fields, function()
			return {
				backGradient(),
				face(edge, corner, PANEL_FACE, {
					glassPane(
						if spec.Tall then Look.PANEL_GLASS_REACH_TALL else Look.PANEL_GLASS_REACH,
						Look.PANEL_GLASS_TOP,
						corner - edge,
						Look.PANEL_GLASS
					),
					if Baked.IsBaking then nil else reflection(Look.PANEL_REFLECTION),
					if hasRimLight then edgeLight(Palette.White, Look.PANEL_LIP, true, reach) else nil,
					if hasRimLight then edgeLight(Color3.new(), Look.PANEL_UNDER, false, reach) else nil,
					if spec.HasInsetLine ~= false
						then insetLine(
							Look.PANEL_INSET,
							Palette.White,
							Look.PANEL_INSET_TRANSPARENCY,
							Look.PANEL_INSET_LINE,
							if type(spec.HasInsetLine) == "function" then { Enabled = spec.HasInsetLine } else nil
						)
						else nil,
				}),
				border(corner, {
					{ Name = "Rim", Px = Look.GLOSS_RIM, Color = Look.PANEL_RIM },
					panelEdge(spec.Stroke),
				}),
			}
		end, function()
			return {
				if spec.LitStroke then Baked.Layer(keyOf(spec.LitStroke), spec.Lit) else nil,
				reflectionOver(edge, Look.PANEL_REFLECTION),
			}
		end),
		if spec.Brackets
			then Components.Brackets(riseOf(spec.Brackets), nil, spec.BracketLength, spec.BracketsClosed)
			else nil,
		props,
	})
end

-- A well sunk into a panel (the reel's trough): the floor darker than the panel and in shadow under its top lip, the
-- lip's shadow falling across the floor, the edge dark at the top and lit along the bottom where the lower lip catches
-- the light. The inverse of a raised plate's light, so it reads as cut in, not stood on. `spec` fields may be sources:
-- Transparency (0 to 1, everything of it; 0 by default). `props` is the outer Frame's; put what stands in it in a frame
-- `Components.WELL_EDGE` px in, clipping if it must, rounded to `WELL_CORNER - WELL_EDGE`. The lights stand over it.
Components.WELL_EDGE = 1
Components.WELL_CORNER = Look.WELL_CORNER
function Components.Well(spec: TProps, props: TProps): Frame
	breathe()
	local corner = Look.WELL_CORNER
	local function fade(): number
		return read(spec.Transparency) or 0
	end
	local edgeColor, edgeRamp = ramp(WELL_EDGE)

	return create("Frame")({
		BorderSizePixel = 0,
		BackgroundTransparency = fade,
		create("UICorner")({ CornerRadius = UDim.new(0, corner) }),
		Components.Gradient(WELL_FLOOR),
		create("Frame")({
			Name = "Shadow",
			Size = UDim2.fromScale(1, Look.WELL_SHADOW_REACH),
			BackgroundColor3 = Color3.new(),
			BackgroundTransparency = fade,
			BorderSizePixel = 0,
			create("UICorner")({ CornerRadius = UDim.new(0, corner) }),
			create("UIGradient")({
				Rotation = 90,
				Transparency = NumberSequence.new({
					NumberSequenceKeypoint.new(0, Look.WELL_SHADOW),
					NumberSequenceKeypoint.new(0.4, Look.WELL_SHADOW + (1 - Look.WELL_SHADOW) * 0.6),
					NumberSequenceKeypoint.new(1, 1),
				}),
			}),
		}),
		-- Over what stands in the well: the shade under its top lip and the light along its lower one.
		create("Frame")({
			Name = "Lips",
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			ZIndex = 8,
			create("UICorner")({ CornerRadius = UDim.new(0, corner) }),
			edgeLight(Color3.new(), Look.WELL_LIP_SHADE, true, Look.WELL_REACH, fade),
			edgeLight(Palette.White, Look.WELL_LIP_LIGHT, false, Look.WELL_REACH, fade),
		}),
		border(corner, {
			{ Name = "Edge", Px = Components.WELL_EDGE, Color = edgeColor, Transparency = fade, Gradient = edgeRamp },
		}, 9),
		props,
	})
end

-- A plate's ramp in `accent` from `from` to `to` of its height, laid over a frame that covers just that much: lit at
-- its top, the accent a third down, deep at its bottom.
local function plateRange(accent: Color3, from: number, to: number): { { any } }
	local light = accent:Lerp(Palette.White, Look.CARD_PLATE_LIGHT)
	local deep = shade(accent, Look.CARD_PLATE_DEEP)
	local middle = Look.CARD_PLATE_MIDDLE
	local function at(t: number): Color3
		return if t <= middle then light:Lerp(accent, t / middle) else accent:Lerp(deep, (t - middle) / (1 - middle))
	end
	if from < middle and to > middle then
		return { { 0, at(from) }, { (middle - from) / (to - from), accent }, { 1, at(to) } }
	end
	return { { 0, at(from) }, { 1, at(to) } }
end

-- A plate's ramp in `accent` over the top `share` of it (1 the whole plate).
local function plateKeys(accent: Color3, share: number): { { any } }
	return plateRange(accent, 0, share)
end

-- A card's plate across the top `px` of its face (a day's header): lit at its top, square where it meets what is
-- under it and round only at the card's own corners, with a soft shade along its foot. A UICorner rounds all four
-- corners, so a square bottom half lies over the rounded plate, its ramp the plate's bottom half.
local function headerPlate(px: any, corner: number, accent: () -> Color3): Frame
	return create("Frame")({
		Name = "Header",
		Size = function()
			return UDim2.new(1, 0, 0, read(px))
		end,
		BorderSizePixel = 0,
		ZIndex = 2,
		create("UICorner")({ CornerRadius = UDim.new(0, corner) }),
		Components.Gradient(function()
			return plateKeys(accent(), 1)
		end),
		-- The face's own lip is under the plate: the plate carries it.
		Components.RimLight(Palette.White, Look.CARD_LIP, true),
		create("Frame")({
			Name = "Foot",
			AnchorPoint = Vector2.new(0, 1),
			Position = UDim2.fromScale(0, 1),
			Size = UDim2.fromScale(1, 0.5),
			BorderSizePixel = 0,
			Components.Gradient(function()
				return plateRange(accent(), 0.5, 1)
			end),
			Components.RimLight(Color3.new(), Look.GLOSS_UNDER, false),
		}),
	})
end

-- His accent card (HEAL ALL, the upgrade and ability cards, the hotbar slots, every ItemCard, the order rows, the shop's
-- hero and bundles) in the glass look: the panels' smooth face round the card's own accent edge (lit at its top, a dark
-- rim outside it), a pane of light in the accent across its top, a strong lip and a shade, the name plate, the accent's
-- glow, and on a big card (Wide or Tall) the panels' reflection. No line inside it, and no reflection on a small card:
-- one ran behind the pictures and met the band at a line of its own (the user, 2026-11-30). `spec` fields may be
-- sources: Accent, Tint (how far the bottom warms toward the accent, 0 to 1), Band (px of name plate at the bottom, nil
-- for none; may be a source), Header (px of plate across the top, nil for none; may be a source), Glow /
-- GlowTransparency (the accent's glow by default), Brackets, BracketLength, BracketTransparency, BracketsClosed, Edge
-- (px, where his is not the cards' 3), Wide (true for one hundreds of px wide), Tall (true for one hundreds of px
-- high), Face (the dark of the face, where his is not the cards' own). `props` is the outer Frame's, sized to his
-- drawn rect.
-- An Accent that is a source is drawn live, piece by piece, unless it only ever goes from one colour to another
-- (IsStepped, true or a source): then each colour is a baked picture. One that fades is baked with LitAccent (the colour
-- it goes to) and Lit (how far, 0 to 1, a source), with its Glow given apart.
function Components.Card(spec: TProps, props: TProps): Frame
	breathe()
	local edge = spec.Edge or Look.CARD_EDGE
	local band = spec.Band
	local corner = Look.CARD_CORNER
	local inset = Look.GLOSS_RIM + edge
	local faceCorner = math.max(corner - inset, 2)
	local reach = if spec.Tall then Look.CARD_REACH_TALL else Look.CARD_REACH
	local function faceKeys(): { { any } }
		local accent = read(spec.Accent)
		local dark = spec.Face or Look.CARD_FACE
		local warm = dark:Lerp(accent, read(spec.Tint) or 0.25)
		-- The lift is a few px whatever the card's height: on one hundreds of px tall a share of it is a band.
		local lift = if spec.Tall then 0.3 else 1
		return {
			{ 0, Look.PANEL_FACE_TOP:Lerp(accent, 0.1) },
			{ 0.18 * lift, Look.PANEL_FACE_HIGH:Lerp(accent, 0.04) },
			{ 0.45, dark:Lerp(accent, Look.CARD_TINT_MID) },
			{ if band and read(band) > 0 then 0.74 else 0.99, warm },
			{ 1, warm },
		}
	end
	local function accentOf(): Color3
		return read(spec.Accent)
	end
	local edgeColor, edgeRamp = ramp(function(): { { any } }
		return accentEdge(read(spec.Accent))
	end)
	local backColor, backGradient = liveGradient(faceKeys)
	local isWide = spec.Wide or spec.Tall
	local function keyOf(color: Color3): string
		local list = { { "Accent", color } }
		if spec.Tint then table.insert(list, { "Tint", spec.Tint }) end
		if band then table.insert(list, { "Band", band }) end
		if spec.Header then table.insert(list, { "Header", spec.Header }) end
		if spec.Edge then table.insert(list, { "Edge", spec.Edge }) end
		if spec.Face then table.insert(list, { "Face", spec.Face }) end
		if spec.Wide then table.insert(list, { "Wide", true }) end
		if spec.Tall then table.insert(list, { "Tall", true }) end
		return Baked.Fields("Card", list)
	end
	local function fields(): string?
		if type(spec.Accent) == "function" and not read(spec.IsStepped) then return nil end
		if type(spec.Tint) == "function" or type(band) == "function" then return nil end
		if type(spec.Header) == "function" or type(spec.Face) == "function" then return nil end
		return keyOf(read(spec.Accent))
	end
	return create("Frame")({
		BorderSizePixel = 0,
		BackgroundColor3 = backColor,
		create("UICorner")({ CornerRadius = UDim.new(0, corner) }),
		create("UIShadow")({
			Name = "Glow",
			BlurRadius = UDim.new(0, Look.CARD_GLOW_BLUR),
			Color = spec.Glow or spec.Accent,
			Offset = UDim2.fromOffset(0, Look.GLOW_DROP),
			Spread = UDim2.new(),
			Transparency = spec.GlowTransparency or Look.CARD_GLOW_TRANSPARENCY,
			ZIndex = -1,
		}),
		Baked.Face(
			fields,
			function()
				return {
					backGradient(),
					face(inset, corner, faceKeys, {
						glassPane(
							if spec.Tall then Look.CARD_GLASS_REACH_TALL else Look.CARD_GLASS_REACH,
							Look.CARD_GLASS,
							faceCorner,
							function()
								return read(spec.Accent):Lerp(Palette.White, Look.CARD_GLASS_LIGHT)
							end
						),
						if isWide and not Baked.IsBaking then reflection(Look.CARD_REFLECTION) else nil,
						if spec.Header then headerPlate(spec.Header, faceCorner, accentOf) else nil,
						-- The name plate, lit at its top, square where it meets the picture and round only at the
						-- card's own corners: a rounded plate rounded its top corners too (the user, 2026-11-30). A
						-- UICorner rounds all four, so a square top half lies over the rounded plate, its ramp the top
						-- half of the plate's.
						if band
							then create("Frame")({
								Name = "Band",
								AnchorPoint = Vector2.new(0, 1),
								Position = UDim2.fromScale(0, 1),
								Size = function()
									return UDim2.new(1, 0, 0, read(band))
								end,
								Visible = function()
									return read(band) > 0
								end,
								BorderSizePixel = 0,
								create("UICorner")({ CornerRadius = UDim.new(0, faceCorner) }),
								Components.Gradient(function()
									return plateKeys(read(spec.Accent), 1)
								end),
								create("Frame")({
									Name = "Top",
									Size = UDim2.fromScale(1, 0.5),
									BorderSizePixel = 0,
									Components.Gradient(function()
										return plateKeys(read(spec.Accent), 0.5)
									end),
									Components.RimLight(Palette.White, Look.GLOSS_LIP, true),
								}),
							})
							else nil,
						edgeLight(Palette.White, Look.CARD_LIP, true, reach),
						edgeLight(Color3.new(), Look.CARD_UNDER, false, reach),
					}),
					border(corner, {
						{
							Name = "Rim",
							Px = Look.GLOSS_RIM,
							Color = function()
								return shade(read(spec.Accent), Look.CARD_RIM)
							end,
						},
						{
							Name = "Edge",
							Px = edge,
							Color = edgeColor,
							Gradient = edgeRamp,
						},
					}),
				}
			end,
			if isWide or spec.LitAccent
				then function()
					return {
						if spec.LitAccent then Baked.Layer(keyOf(spec.LitAccent), spec.Lit) else nil,
						if isWide then reflectionOver(inset, Look.CARD_REFLECTION) else nil,
					}
				end
				else nil
		),
		if spec.Brackets
			then Components.Brackets(
				riseOf(spec.Brackets),
				spec.BracketTransparency or 0.65,
				spec.BracketLength or 23,
				spec.BracketsClosed
			)
			else nil,
		props,
	})
end

-- The gloss look round `look` (a source of a GLOSS-shaped table: Rim, Edge, Top, Mid, Bottom, Glow): a dark rim, an
-- edge lit at the top, a face lit at the top, in its full colour a third down and deep at the bottom, a rim light
-- hugging its rounded top and a shade its bottom, the glow in its own colour. No line inside the face: on a button it
-- boxed the word in, one more outline beside the rim, the edge and the brackets (the user, 2026-12-08). `spec` fields:
-- GlowTransparency, Brackets, BracketLength, BracketTransparency, BracketsClosed, SquareSide (as Components.Corner's),
-- HasRimLight (false drops the rim light and shade: SKIP WAVE, the user, 2026-12-12).
local function gloss(look: () -> { [string]: Color3 }, fields: () -> string?, spec: TProps, props: TProps): Frame
	local corner = Look.GLOSS_CORNER
	local squareSide = spec.SquareSide
	local hasRimLight = spec.HasRimLight ~= false
	local function faceKeys(): { { any } }
		local kind = look()
		return { { 0, kind.Top }, { 0.3, kind.Mid }, { 1, kind.Bottom } }
	end
	local edgeColor, edgeRamp = ramp(function(): { { any } }
		local kind = look()
		return { { 0, kind.Edge }, { 1, kind.Bottom } }
	end)
	local backColor, backGradient = liveGradient(faceKeys)
	return create("Frame")({
		BorderSizePixel = 0,
		BackgroundColor3 = backColor,
		Components.Corner(corner, squareSide),
		create("UIShadow")({
			Name = "Glow",
			BlurRadius = UDim.new(0, Look.GLOSS_GLOW_BLUR),
			Color = function()
				return look().Glow
			end,
			Offset = UDim2.fromOffset(0, Look.GLOW_DROP),
			Spread = UDim2.new(),
			Transparency = spec.GlowTransparency or Look.GLOSS_GLOW_TRANSPARENCY,
			ZIndex = -1,
		}),
		Baked.Face(fields, function()
			return {
				backGradient(),
				-- The face within the rim and the edge, as it stood inside the edge's own frame.
				face(Look.GLOSS_RIM + Look.GLOSS_EDGE, corner, faceKeys, {
					if hasRimLight then Components.RimLight(Palette.White, Look.GLOSS_LIP, true) else nil,
					if hasRimLight then Components.RimLight(Color3.new(), Look.GLOSS_UNDER, false) else nil,
				}, squareSide),
				border(corner, {
					{
						Name = "Rim",
						Px = Look.GLOSS_RIM,
						Color = function()
							return look().Rim
						end,
					},
					{
						Name = "Edge",
						Px = Look.GLOSS_EDGE,
						Color = edgeColor,
						Gradient = edgeRamp,
					},
				}, nil, squareSide),
			}
		end),
		if spec.Brackets
			then Components.Brackets(
				riseOf(spec.Brackets),
				spec.BracketTransparency or 0.45,
				spec.BracketLength or 21,
				spec.BracketsClosed
			)
			else nil,
		props,
	})
end

-- A slab kind's full colour (a third down its face): what words lettered on it take, so their block is its deep tone.
function Components.SlabColor(kind: string): Color3
	return GLOSS[kind].Mid
end

-- His glossy slab (SKIP WAVE, the countdown, the money packs, every button) in the gloss look, in its kind's own
-- colour all through. `spec` fields may be sources: Kind ("Go", "Gold", "Pink", "Violet", "Steel", "Red" or "Off"),
-- GlowTransparency, Brackets, BracketsClosed, SquareSide (the side it meets another piece flush on, as
-- Components.Corner's); HasRimLight (false for none) may not. `props` is the outer Frame's, sized to his drawn rect.
function Components.Slab(spec: TProps, props: TProps): Frame
	breathe()
	return gloss(function()
		return GLOSS[read(spec.Kind) or "Go"] or GLOSS.Go
	end, function(): string?
		if type(spec.SquareSide) == "function" then return nil end
		local list = { { "Kind", read(spec.Kind) or "Go" } }
		if spec.SquareSide then table.insert(list, { "SquareSide", spec.SquareSide }) end
		if spec.HasRimLight == false then table.insert(list, { "HasRimLight", false }) end
		return Baked.Fields("Slab", list)
	end, spec, props)
end

-- His lobby slab (WEAPONS, PLAY, CLASSES, COLORS' swatches): the gloss look in `spec.Face`'s colour. `spec` fields
-- may be sources: GlowTransparency, Brackets (true, or the hand's rise), BracketTransparency, BracketsClosed. `props`
-- is the outer Frame's, sized to his drawn rect.
function Components.FlatSlab(spec: TProps, props: TProps): Frame
	breathe()
	local color: Color3 = spec.Face
	local look = table.freeze({
		Rim = shade(color, Look.FLAT_RIM),
		Edge = color:Lerp(Palette.White, Look.FLAT_EDGE_LIGHT),
		Top = color:Lerp(Palette.White, Look.FLAT_TOP_LIGHT),
		Mid = color,
		Bottom = shade(color, Look.FLAT_BOTTOM),
		Glow = color,
	})
	local key = Baked.Fields("FlatSlab", { { "Face", color } })
	return gloss(function()
		return look
	end, function(): string?
		return key
	end, {
		GlowTransparency = spec.GlowTransparency,
		Brackets = spec.Brackets,
		BracketTransparency = spec.BracketTransparency,
		BracketLength = Look.FLAT_BRACKET_LENGTH,
		BracketsClosed = spec.BracketsClosed,
	}, props)
end

-- An unpicked button's plate (a tab not on show, a choice not picked, TRY, REROLL): lit from above as the gloss look
-- is, a violet edge lighter at its top round an ink face lifted at its top, the rim lights. Picked, what glides or
-- lies over it is a Slab. The user liked it on the party mock's tiles and asked for it on every unpicked button
-- (2026-11-30). `spec` fields may be sources: Glow (a colour; none by default), GlowTransparency, Brackets (true, or the
-- hand's rise), BracketLength, BracketTransparency, BracketsClosed; HasRimLight (false for none) may not. `props` is the
-- outer Frame's, sized to the drawn rect.
function Components.DarkPlate(spec: TProps, props: TProps): Frame
	breathe()
	local hasRimLight = spec.HasRimLight ~= false
	local faceKeys = { { 0, Look.DARK_FACE_TOP }, { 1, Look.DARK_FACE_BOTTOM } }
	local edgeColor, edgeRamp = ramp({ { 0, Look.DARK_RIM_TOP }, { 1, Look.DARK_RIM_BOTTOM } })
	local backColor, backGradient = liveGradient(faceKeys)
	return create("Frame")({
		BorderSizePixel = 0,
		BackgroundColor3 = backColor,
		create("UICorner")({ CornerRadius = UDim.new(0, Look.DARK_CORNER) }),
		if spec.Glow
			then create("UIShadow")({
				Name = "Glow",
				BlurRadius = UDim.new(0, Look.GLOW_BLUR),
				Color = spec.Glow,
				Offset = UDim2.fromOffset(0, Look.GLOW_DROP),
				Spread = UDim2.new(),
				Transparency = spec.GlowTransparency or Look.GLOW_TRANSPARENCY,
				ZIndex = -1,
			})
			else nil,
		Baked.Face(function(): string?
			return if hasRimLight then DARK_PLATE_KEY else DARK_PLATE_PLAIN_KEY
		end, function()
			return {
				backGradient(),
				face(Look.DARK_EDGE, Look.DARK_CORNER, faceKeys, {
					if hasRimLight then Components.RimLight(Palette.White, Look.DARK_LIP, true) else nil,
					if hasRimLight then Components.RimLight(Color3.new(), Look.DARK_UNDER, false) else nil,
				}),
				border(Look.DARK_CORNER, {
					{ Name = "Edge", Px = Look.DARK_EDGE, Color = edgeColor, Gradient = edgeRamp },
				}),
			}
		end),
		if spec.Brackets
			then Components.Brackets(
				riseOf(spec.Brackets),
				spec.BracketTransparency,
				spec.BracketLength,
				spec.BracketsClosed
			)
			else nil,
		props,
	})
end

-- His grey-edged ink square (the vote count, the keybind badges), a faint rim light along its top. `props` is the outer
-- Frame's.
function Components.Plaque(props: TProps): Frame
	breathe()
	return create("Frame")({
		BackgroundColor3 = Look.PLAQUE_FACE,
		BorderSizePixel = 0,
		create("UICorner")({ CornerRadius = UDim.new(0, Look.PLAQUE_CORNER) }),
		Baked.Face(function(): string?
			return PLAQUE_KEY
		end, function()
			return {
				face(1, Look.PLAQUE_CORNER, { { 0, Look.PLAQUE_FACE }, { 1, Look.PLAQUE_FACE } }, {
					Components.RimLight(Palette.White, Look.PLAQUE_LIP, true),
				}),
				border(Look.PLAQUE_CORNER, {
					{ Name = "Edge", Px = 1, Color = Look.PLAQUE_EDGE },
				}),
			}
		end),
		props,
	})
end

-- One word tag of Components.Tag's `spec`, square on `squareSide` where it meets the other half of a pair. A pair's
-- half (`isHalf`) draws no edge (the pair draws one round both halves) and no frame under its face, which fills it.
local function tagPlate(spec: TProps, squareSide: string?, isHalf: boolean, props: TProps): Frame
	local isQuiet = spec.IsQuiet == true
	local tall = spec.Height or 30
	local corner = Look.TAG_CORNER
	local fade = spec.Transparency or 0
	-- Most tags never change colour: those are painted once, with no derive or effect each.
	local isLive = type(spec.Accent) == "function" or type(spec.Flash) == "function" or type(spec.IsInk) == "function"
	local function painted(paint: () -> any): any
		return if isLive then vide.derive(paint) else paint()
	end
	local function accent(): Color3
		local color = read(spec.Accent)
		local flash = if isQuiet then 0 else read(spec.Flash) or 0
		return if flash > 0 then color:Lerp(Palette.White, Look.TAG_FLASH * flash) else color
	end
	local keys = painted(function(): { { any } }
		local color = accent()
		if isQuiet then
			return { { 0, Look.DARK_FACE_TOP:Lerp(color, Look.TAG_QUIET_TINT) }, { 1, Look.DARK_FACE_BOTTOM } }
		end
		return plateKeys(color, 1)
	end)
	local wordColor = painted(function(): Color3
		if not isQuiet then return if read(spec.IsInk) then Palette.Ink else Palette.White end
		local color = read(spec.Accent):Lerp(Palette.White, Look.TAG_QUIET_WORD)
		local flash = read(spec.Flash) or 0
		return if flash > 0 then color:Lerp(Palette.White, flash) else color
	end)

	local function edge(): Frame?
		if isHalf then return nil end
		local band
		if isQuiet then
			local edgeColor, edgeRamp = ramp(painted(function(): { { any } }
				return accentEdge(accent())
			end))
			band = { Name = "Edge", Px = Look.TAG_EDGE, Color = edgeColor, Gradient = edgeRamp, Transparency = fade }
		else
			band = {
				Name = "Rim",
				Px = Look.TAG_EDGE,
				Color = painted(function(): Color3
					return shade(accent(), Look.TAG_RIM)
				end),
				Transparency = fade,
			}
		end
		return border(corner, { band }, 3, squareSide)
	end

	-- The key names the height: a tag is too short for a picture made at another (bake.py's cells).
	local function keyOf(color: Color3): string
		local list: { { any } } = { { "Accent", color }, { "Height", tall } }
		if isQuiet then table.insert(list, { "IsQuiet", true }) end
		return Baked.Fields("Tag", list)
	end
	local canBake = not isHalf and squareSide == nil and fade == 0
	local fields: any
	if canBake and type(spec.Accent) ~= "function" then
		fields = keyOf(spec.Accent)
	elseif canBake and spec.IsStepped then
		fields = function(): string?
			return if read(spec.IsStepped) then keyOf(read(spec.Accent)) else nil
		end
	end

	local isFixed = spec.Width ~= nil
	local pad = spec.Pad or math.round(tall * Look.TAG_PAD)
	local padding = if type(pad) == "function"
		then function(): UDim
			return UDim.new(0, pad())
		end
		else UDim.new(0, pad)
	local backColor, backGradient = liveGradient(keys)
	local function live(): { any }
		return {
			if isHalf then nil else backGradient(),
			face(if isHalf then 0 else Look.TAG_EDGE, corner, keys, {
				BackgroundTransparency = fade,
				ZIndex = 1,
				edgeLight(
					Palette.White,
					if isQuiet then Look.TAG_QUIET_LIP else Look.TAG_LIP,
					true,
					Look.GLOSS_REACH,
					spec.Transparency
				),
				if isQuiet
					then nil
					else edgeLight(Color3.new(), Look.TAG_UNDER, false, Look.GLOSS_REACH, spec.Transparency),
			}, squareSide),
			edge(),
		}
	end
	-- A strong tag's flash is its whitened face laid over the baked one (a key: its accent never changes), beside that
	-- picture and never inside it: a layer of Scale size in another made the self-sized tag as wide as its page for as
	-- long as the flash showed (UI.md). ZIndex 1: over the picture, under the word.
	local flashOver = if type(fields) == "string"
			and type(spec.Flash) == "function"
			and not isQuiet
		then Baked.Layer(keyOf(spec.Accent:Lerp(Palette.White, Look.TAG_FLASH)), spec.Flash)
		else nil
	if flashOver then flashOver.ZIndex = 1 end

	return create("Frame")({
		Name = "Tag",
		AutomaticSize = if isFixed then Enum.AutomaticSize.None else Enum.AutomaticSize.X,
		Size = if type(spec.Width) == "function"
			then function(): UDim2
				return UDim2.fromOffset(spec.Width(), tall)
			end
			else UDim2.fromOffset(spec.Width or 0, tall),
		-- Baked.Face's own to set where the face may be baked.
		BackgroundTransparency = if fields then nil elseif isHalf then 1 else fade,
		BackgroundColor3 = if isHalf then nil else backColor,
		BorderSizePixel = 0,
		ZIndex = 4,
		Components.Corner(corner, squareSide),
		if fields then Baked.Face(fields, live) else live(),
		flashOver,
		create("Frame")({
			Name = "Content",
			AutomaticSize = if isFixed then Enum.AutomaticSize.None else Enum.AutomaticSize.X,
			Size = if isFixed then UDim2.fromScale(1, 1) else UDim2.fromOffset(0, tall),
			BackgroundTransparency = 1,
			ZIndex = 4,
			create("UIPadding")({ PaddingLeft = padding, PaddingRight = padding }),
			create("UIListLayout")({
				FillDirection = Enum.FillDirection.Horizontal,
				HorizontalAlignment = Enum.HorizontalAlignment.Center,
				VerticalAlignment = Enum.VerticalAlignment.Center,
				SortOrder = Enum.SortOrder.LayoutOrder,
				Padding = UDim.new(0, math.round(tall * Look.TAG_GAP)),
			}),
			if spec.Icon
				then Components.Mark(spec.Icon, math.round(tall * Look.TAG_ICON), wordColor, {
					LayoutOrder = 1,
					ImageTransparency = fade,
					Visible = spec.HasIcon,
					ZIndex = 4,
				})
				else nil,
			create("TextLabel")({
				Name = "Word",
				LayoutOrder = 2,
				AutomaticSize = Enum.AutomaticSize.X,
				Size = UDim2.fromOffset(0, tall),
				BackgroundTransparency = 1,
				FontFace = Font.Display,
				TextSize = spec.TextSize or math.round(tall * Look.TAG_TEXT),
				TextColor3 = wordColor,
				TextTransparency = fade,
				TextYAlignment = Enum.TextYAlignment.Center,
				Text = spec.Text,
				AutoLocalize = if spec.AutoLocalize == false then false else nil,
				ZIndex = 4,
			}),
		}),
		props,
	})
end

-- A small word tag in the plate look (picked off `tools/uimatt/Tags.story.luau`, 2026-12-01). Strong, for what a thing
-- is (a rarity, CLASS, BOSS, BEST VALUE, CLAIMED): the card's name plate made a tag, lit at the top, deep at the foot, a
-- dark rim. Quiet (`IsQuiet`), for what is said of it (BITES, 3 ITEMS, a gun's traits): an ink face round a lit edge in
-- the accent, the word in the accent. Every edge is inside the tag, so a strong tag and a quiet one beside it are one
-- size: an edge drawn outside made the bare one read smaller. No glow, inset line or brackets on a piece this small.
-- `spec` fields that may be sources: Accent, Text, IsInk (ink letters on a bright accent, white otherwise), Flash (0 to
-- 1 toward white: a grant's punch), Transparency (fades it whole); one that moves with a clock goes in a derive, or the
-- tag repaints every step. Plain: IsQuiet, Height (px, 30 by default), Width (px: a fixed width, the word centred; nil,
-- as wide as its word), IsStepped (true, or a source, while an Accent that is a source stands at one of a few colours: it
-- is baked then), TextSize and Pad (px each side of the word; either may be a source, to fit a narrow slot),
-- Icon (an EIcons picture before the word), HasIcon (a source: whether it shows now; nil, always), AutoLocalize (false
-- for a number rewritten often). `props` is the outer Frame's.
function Components.Tag(spec: TProps, props: TProps?): Frame
	breathe()
	return tagPlate(spec, nil, false, props or NO_PROPS)
end

-- Two words as one tag: `spec.Text` strong ("+15,000", "+ HEAVY SNIPER") and `spec.Kind` quiet (GEMS, UNCOMMON) in one
-- accent, under one edge, so they read as one piece. `spec` as Components.Tag's (Flash whitens the strong half only).
-- `spec.Plate`, a frame of the pair's height with no corner or edge of its own, stands in for the strong half (a title's
-- lettered plate): the pair rounds it and edges it with the other half. `spec.Width` and `spec.KindWidth` (px, or
-- sources) fix the halves' widths: a pair unrolled by a clip needs both, since the engine draws nothing of an
-- AutomaticSize frame while its middle is outside its clip.
function Components.TagPair(spec: TProps, props: TProps?): Frame
	local tall = spec.Height or 30
	local isFixed = spec.Width ~= nil and spec.KindWidth ~= nil
	local function half(isQuiet: boolean): Frame
		if not isQuiet and spec.Plate then
			spec.Plate.LayoutOrder = 1
			Components.Corner(Look.TAG_CORNER, "Right").Parent = spec.Plate
			return spec.Plate
		end
		local each = table.clone(spec)
		each.Text = if isQuiet then spec.Kind else spec.Text
		each.Width = if isQuiet then spec.KindWidth or spec.Width else spec.Width
		each.IsQuiet = isQuiet
		each.Flash = if isQuiet then nil else spec.Flash
		return tagPlate(each, if isQuiet then "Left" else "Right", true, { LayoutOrder = if isQuiet then 2 else 1 })
	end
	local edgeColor, edgeRamp = ramp(function(): { { any } }
		return accentEdge(read(spec.Accent))
	end)

	return create("Frame")({
		Name = "Pair",
		AutomaticSize = if isFixed then Enum.AutomaticSize.None else Enum.AutomaticSize.X,
		Size = if isFixed
			then function(): UDim2
				return UDim2.fromOffset(read(spec.Width) + read(spec.KindWidth), tall)
			end
			else UDim2.fromOffset(0, tall),
		BackgroundTransparency = 1,
		ZIndex = 4,
		create("Frame")({
			Name = "Halves",
			AutomaticSize = Enum.AutomaticSize.X,
			Size = UDim2.fromOffset(0, tall),
			BackgroundTransparency = 1,
			create("UIListLayout")({
				FillDirection = Enum.FillDirection.Horizontal,
				VerticalAlignment = Enum.VerticalAlignment.Center,
				SortOrder = Enum.SortOrder.LayoutOrder,
			}),
			half(false),
			half(true),
		}),
		border(Look.TAG_CORNER, {
			{
				Name = "Edge",
				Px = Look.TAG_EDGE,
				Color = edgeColor,
				Gradient = edgeRamp,
				Transparency = spec.Transparency,
			},
		}, 5),
		props or NO_PROPS,
	})
end

-- The corner a piece points with (an edge mark's, the results' tag's): a square turned so a corner points the way, put
-- behind the piece with its middle just inside the piece's edge. It is lit toward its tip by a gradient in the square's
-- own space, so any angle works. `spec`: Accent, Degrees (where it points: 0 right, 90 down, -90 up) and Light (0 to 1,
-- whitens the tip), each a value or a source; Size, the square's side in px (it stands out about 0.7 of it).
function Components.Pointer(spec: TProps, props: TProps): Frame
	return create("Frame")({
		Name = "Pointer",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Size = UDim2.fromOffset(spec.Size, spec.Size),
		BorderSizePixel = 0,
		BackgroundColor3 = Palette.White,
		Rotation = function()
			return read(spec.Degrees) - 45
		end,
		create("UICorner")({ CornerRadius = UDim.new(0, 3) }),
		create("UIGradient")({
			Rotation = 45,
			Color = function()
				local color = read(spec.Accent)
				local tip = color:Lerp(Palette.White, 0.55 + 0.4 * (read(spec.Light) or 0))
				return ColorSequence.new({
					ColorSequenceKeypoint.new(0, color:Lerp(Color3.new(), 0.4)),
					ColorSequenceKeypoint.new(0.55, color),
					ColorSequenceKeypoint.new(1, tip),
				})
			end,
		}),
		create("UIStroke")({
			Thickness = 1,
			Transparency = 0.2,
			Color = function()
				return read(spec.Accent):Lerp(Color3.new(), 0.6)
			end,
		}),
		props,
	})
end

-- The number row by its digit, whatever the board prints for it, and the keys whose names are too long for a cap by a
-- short word (any key can be bound to an action, KeybindsCore).
local DIGITS = table.freeze({
	[Enum.KeyCode.One] = "1",
	[Enum.KeyCode.Two] = "2",
	[Enum.KeyCode.Three] = "3",
	[Enum.KeyCode.Four] = "4",
	[Enum.KeyCode.Five] = "5",
	[Enum.KeyCode.Six] = "6",
	[Enum.KeyCode.Seven] = "7",
	[Enum.KeyCode.Eight] = "8",
	[Enum.KeyCode.Nine] = "9",
	[Enum.KeyCode.Zero] = "0",
	[Enum.KeyCode.Space] = "SPACE",
	[Enum.KeyCode.MouseLeftButton] = "LMB",
	[Enum.KeyCode.MouseRightButton] = "RMB",
	[Enum.KeyCode.MouseMiddleButton] = "MMB",
	[Enum.KeyCode.LeftShift] = "SHIFT",
	[Enum.KeyCode.RightShift] = "SHIFT",
	[Enum.KeyCode.LeftControl] = "CTRL",
	[Enum.KeyCode.RightControl] = "CTRL",
	[Enum.KeyCode.LeftAlt] = "ALT",
	[Enum.KeyCode.RightAlt] = "ALT",
	[Enum.KeyCode.CapsLock] = "CAPS",
	[Enum.KeyCode.Return] = "ENTER",
	[Enum.KeyCode.Backspace] = "BACK",
	[Enum.KeyCode.Escape] = "ESC",
})

-- The letter the player's board prints on the key (AZERTY's A for KeyCode.Q), or the key's name.
function Components.KeyLabel(keyCode: Enum.KeyCode): string
	local digit = DIGITS[keyCode]
	if digit then return digit end
	local printed = UserInputService:GetStringForKeyCode(keyCode)
	return string.upper(if printed ~= "" then printed else keyCode.Name)
end

-- A pad's button as its glyph (KeyImages.GetForPad, in the pad's brand), shown only while the player is on a pad. `keyCode` is an Enum.KeyCode or a
-- source of one or nil; `size` is the button's drawn side, and the picture is drawn bigger round it, as the art's
-- button fills only PAD_GLYPH_SHARE of it. The art cuts the letter out of the button, so an ink disc behind fills it.
-- At rest it is still; it dips while its button is held and springs back as it is let go.
function Components.PadGlyph(keyCode: any, size: number, props: TProps?): Frame
	local current = function(): Enum.KeyCode?
		return read(keyCode)
	end
	local dip = Hand.Spring(function(): number
		local key = current()
		return if key and Pad.IsDown(key)() then 1 else 0
	end, PAD_GLYPH_DIP_PERIOD, PAD_GLYPH_DIP_DAMPING)

	return create("Frame")({
		Name = "PadKey",
		Size = UDim2.fromOffset(size, size),
		BackgroundTransparency = 1,
		Visible = function()
			return Pad.IsActive() and current() ~= nil
		end,
		-- The dip shrinks a face held at the middle, so it goes in about its middle wherever the glyph is anchored or
		-- laid out (a UIScale on the glyph itself shrinks it toward its anchor).
		create("Frame")({
			Name = "Face",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			create("UIScale")({
				Scale = function()
					return 1 - PAD_GLYPH_DIP * dip()
				end,
			}),
			create("Frame")({
				Name = "Fill",
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(0.5, 0.5),
				Size = UDim2.fromScale(0.5, 0.5),
				BackgroundColor3 = Look.PLAQUE_FACE,
				BorderSizePixel = 0,
				create("UICorner")({ CornerRadius = UDim.new(0.5, 0) }),
			}),
			create("ImageLabel")({
				Name = "Glyph",
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(0.5, 0.5),
				Size = UDim2.fromScale(1 / PAD_GLYPH_SHARE, 1 / PAD_GLYPH_SHARE),
				BackgroundTransparency = 1,
				ScaleType = Enum.ScaleType.Fit,
				ZIndex = 2,
				Image = function(): string
					Pad.Brand()
					local key = current()
					return if key then KeyImages.GetForPad(key) else ""
				end,
			}),
		}),
		props or NO_PROPS,
	})
end

-- On a pad, a row that fills its panel edge to edge (the classes' ability cards, the equipment's slot tabs) is drawn in
-- toward its middle to this share of its width, so its shoulder keys stand beside it inside the panel.
Components.PAD_SQUEEZE = 0.8

-- 0 to 1 as the pad is picked up, sliding: how far a full row is drawn in (Components.Squeezed).
function Components.PadSqueeze(): () -> number
	return Hand.Spring(function(): number
		return if Pad.IsActive() then 1 else 0
	end, PAD_TAB_SHIFT_PERIOD)
end

-- `x` (a piece's middle) drawn in toward `middle` as far as `squeeze` (PadSqueeze) says, and the scale the piece is
-- drawn at there.
function Components.Squeezed(x: number, middle: number, squeeze: number): (number, number)
	local scale = 1 - (1 - Components.PAD_SQUEEZE) * squeeze
	return middle + (x - middle) * scale, scale
end

-- Where a squeezed row's shoulder key stands (GamepadController's "Slot" sticker, which finds it by its PadSlot* name):
-- off its end on `Side` (-1 left, 1 right) as a tab row's keys stand off theirs, at `Y` (its middle), for a row
-- reaching `Half` px either side of `Middle` unsqueezed and drawn in by `Squeeze` (PadSqueeze).
export type TPadSlot = {
	Name: string,
	Middle: number,
	Half: number,
	Y: number,
	Side: number,
	Squeeze: () -> number,
}

function Components.PadSlot(spec: TPadSlot): Frame
	return create("Frame")({
		Name = `PadSlot{spec.Name}`,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = function()
			local _, scale = Components.Squeezed(0, 0, spec.Squeeze())
			local reach = spec.Half * scale + PAD_STICKER_GAP + PAD_STICKER / 2
			return UDim2.fromOffset(math.round(spec.Middle + spec.Side * reach), spec.Y)
		end,
		Size = UDim2.fromOffset(PAD_STICKER, PAD_STICKER),
		BackgroundTransparency = 1,
		ZIndex = 20,
	})
end

-- How far right a screen's tab row stands on a pad, 0 to PAD_TAB_SHIFT px, sliding as the pad is picked up or put
-- down: the room for LB's picture before the first tab (GamepadController's sticker and its gap), inside the panel.
function Components.PadTabShift(): () -> number
	return Hand.Spring(function(): number
		return if Pad.IsActive() then PAD_TAB_SHIFT else 0
	end, PAD_TAB_SHIFT_PERIOD)
end

-- A keybind badge, his grey-edged ink square with the key's letter. `key` is an Enum.KeyCode or a source of one or
-- nil; nil hides it. With `padKey` (the same, for a pad) it is that button's glyph while the player is on a pad.
function Components.KeyBadge(key: any, size: number, props: TProps?, padKey: any?): Frame
	breathe()
	if padKey ~= nil then
		return create("Frame")({
			Name = "Key",
			Size = UDim2.fromOffset(size, size),
			BackgroundTransparency = 1,
			-- No key on a pad, never a second Visible over the badge's own: a key changing there wrote the badge's last, and
			-- the cap came back behind the glyph.
			Components.KeyBadge(function(): Enum.KeyCode?
				return if Pad.IsActive() then nil else read(key)
			end, size),
			Components.PadGlyph(padKey, size),
			props or NO_PROPS,
		})
	end

	local name = if type(key) == "function"
		then function(): string
			local current = key()
			return if current then Components.KeyLabel(current) else ""
		end
		elseif key then Components.KeyLabel(key)
		else ""
	return Components.Plaque({
		Size = UDim2.fromOffset(size, size),
		Visible = function()
			return read(key) ~= nil and not Pad.IsTouch()
		end,
		create("TextLabel")({
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			FontFace = Font.Display,
			-- A key's name, never translated: a lone letter sent to translation comes back as a word.
			AutoLocalize = false,
			-- A letter fills the cap; a word (SPACE, LMB) is drawn down to fit across it.
			TextSize = function()
				local length = utf8.len(read(name)) or 1
				return math.round(size * math.min(0.63, 1.5 / math.max(length, 1)))
			end,
			TextColor3 = Palette.White,
			Text = name,
			ZIndex = 2,
		}),
		props or NO_PROPS,
	})
end

-- How wide WordKey draws `keyCode`'s cap: square for a letter, as wide as its word for SPACE, WORD_KEY_MOST at most.
function Components.WordKeyWidth(keyCode: Enum.KeyCode): number
	local width = math.ceil(TextFit.Width(Components.KeyLabel(keyCode), WORD_KEY_TEXT))
	return math.clamp(width + 2 * WORD_KEY_PAD, WORD_KEY_HEIGHT, WORD_KEY_MOST)
end

-- A key among words (SPACE, a rebound E) as a cap as wide as its name (WordKeyWidth), where a KeyBadge's square draws a
-- word at a third of the cap: the letters are smaller only for a name past the widest cap. Pale with ink letters, as a
-- real key: on a badge's ink plaque the cap was lost against a dark plate, and its name read as one more word of the
-- sentence. `key` as KeyBadge's; not drawn on a pad or a touch screen.
function Components.WordKey(key: any, props: TProps?): Frame
	local room = WORD_KEY_MOST - 2 * WORD_KEY_PAD
	local name = function(): string
		local current = read(key)
		return if current then Components.KeyLabel(current) else ""
	end

	return create("Frame")({
		Name = "Key",
		Size = function()
			local current = read(key)
			return UDim2.fromOffset(if current then Components.WordKeyWidth(current) else 0, WORD_KEY_HEIGHT)
		end,
		Visible = function()
			return read(key) ~= nil and not Pad.IsTouch() and not Pad.IsActive()
		end,
		BackgroundColor3 = Look.WORD_KEY_SIDE,
		BorderSizePixel = 0,
		create("UICorner")({ CornerRadius = UDim.new(0, Look.WORD_KEY_CORNER) }),
		create("Frame")({
			Name = "Cap",
			Size = UDim2.new(1, 0, 1, -Look.WORD_KEY_DEPTH),
			BackgroundColor3 = Palette.White,
			BorderSizePixel = 0,
			create("UICorner")({ CornerRadius = UDim.new(0, Look.WORD_KEY_CORNER) }),
			create("UIGradient")({
				Rotation = 90,
				Color = ColorSequence.new(Palette.White, Look.WORD_KEY_BOTTOM),
			}),
		}),
		create("TextLabel")({
			Size = UDim2.new(1, 0, 1, -Look.WORD_KEY_DEPTH),
			BackgroundTransparency = 1,
			FontFace = Font.Display,
			-- A key's name, never translated.
			AutoLocalize = false,
			TextSize = function()
				local width = TextFit.Width(name(), WORD_KEY_TEXT)
				return if width <= room then WORD_KEY_TEXT else math.floor(WORD_KEY_TEXT * room / width)
			end,
			TextColor3 = Palette.Ink,
			Text = name,
			ZIndex = 2,
		}),
		props or NO_PROPS,
	})
end

-- A word with its letters spaced `tracking` px further apart than the font sets them, as his slab words are. The
-- letters are white; `props` is the row's (a TextColor3 there colours nothing: pass `Color`, a Color3 or a source, and
-- `TextTransparency`). The row sits at ZIndex 4, over a slab's face, unless `props` says otherwise.
function Components.Tracked(text: string, size: number, tracking: number, font: Font, props: TProps): Frame
	breathe()
	local color = props.Color or Palette.White
	local transparency = props.TextTransparency or 0
	local letters = {}
	local count = 0
	-- By character, not byte: a letter may be more than one. Translated whole before it is cut, each letter then kept
	-- from the engine's own translation.
	for _, code in utf8.codes(Translate.T(text)) do
		count += 1
		letters[count] = create("TextLabel")({
			LayoutOrder = count,
			AutoLocalize = false,
			AutomaticSize = Enum.AutomaticSize.X,
			Size = UDim2.fromOffset(0, size),
			BackgroundTransparency = 1,
			FontFace = font,
			TextSize = size,
			TextColor3 = color,
			TextTransparency = transparency,
			TextYAlignment = Enum.TextYAlignment.Top,
			Text = utf8.char(code),
		})
	end

	local rest = table.clone(props)
	rest.Color = nil
	rest.TextTransparency = nil
	return create("Frame")({
		AutomaticSize = Enum.AutomaticSize.X,
		Size = UDim2.fromOffset(0, size),
		BackgroundTransparency = 1,
		ZIndex = 4,
		create("UIListLayout")({
			FillDirection = Enum.FillDirection.Horizontal,
			SortOrder = Enum.SortOrder.LayoutOrder,
			Padding = UDim.new(0, tracking),
		}),
		letters,
		rest,
	})
end

-- 12345 -> "12,345".
function Components.Commas(value: number): string
	local text = tostring(math.floor(value))
	local formatted, count = string.gsub(text, "^(-?%d+)(%d%d%d)", "%1,%2")

	while count > 0 do
		formatted, count = string.gsub(formatted, "^(-?%d+)(%d%d%d)", "%1,%2")
	end

	return formatted
end

return Components

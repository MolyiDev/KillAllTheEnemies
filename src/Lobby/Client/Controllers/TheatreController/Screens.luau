--!nonstrict
-- The theatre's three surfaces on this client (SurfaceGuis in PlayerGui, one vide mount): the marquee across the
-- header (the offer's name over its shop card's face), the back wall's niche (that face big, the offer's mark floating
-- in it) and the hologram on the middle pane, worked by pointing at it as the leaderboards' boards are: arrows to
-- switch shows, BUY (OWNED once it is) and the sound's toggle, off until asked. Every surface fades in from dark as a
-- show comes on. Nothing here decides: the controller hands the state in and takes the presses back (TActions), and
-- hands in the shop's card faces (TFaces), so a story draws the surfaces without the shop's controller.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local vide = require(ReplicatedStorage.Packages.vide)
local Components = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Components)
local Hand = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Hand)
local Theme = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Theme)
local UiClock = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.UiClock)
local ShopCore = require(ReplicatedStorage.GlobalShared.Core.ShopCore)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)

local create = vide.create
local source = vide.source
local derive = vide.derive
local show = vide.show
local switch = vide.switch

local Screens = {}

local WHITE = Color3.new(1, 1, 1)
local INK = Color3.fromRGB(10, 10, 16)
-- Design px a stud on every surface.
local PX = 60

local Tune = table.freeze({
	-- Every surface fades in from dark as a show comes on, over these seconds (round four: a tube's stutter on each
	-- change was not liked).
	FADE = 0.45,
	-- The marquee's words and marks, shares of its face's height, and the light crossing them.
	TITLE = 0.7,
	MARK = 0.86,
	SWEEP = 0.9,
	SWEEP_EVERY = 4.5,
	-- The hologram, in the house's square shapes (round three: rounded panes and round dots were "too rounded"): its
	-- pieces' fill and rim, the scan line's period, the arrows' and the toggle's sizes, BUY's, the dots'.
	FILL = 0.74,
	RIM = 3,
	SCAN_SECONDS = 3.2,
	ARROW = 124,
	TOGGLE = 104,
	BUY = Vector2.new(440, 112),
	DOT = 16,
	-- The UI's corner brackets: round each button (legs and stroke), round the whole projection (and its inset).
	BRACKET = 26,
	BRACKET_STROKE = 3,
	FRAME_BRACKET = 90,
	FRAME_STROKE = 6,
	FRAME_INSET = 26,
	-- The backdrop's mark, and how far it bobs.
	BACK_MARK = 430,
	BOB = 10,
	BOB_SECONDS = 3.4,
})

-- What the surfaces show: the offer on show (nil: the case is dark), its colour, when it came on (UiClock), whether it
-- is owned, whether the sound is off, which show of how many, and whether the case is watched (its pieces move).
export type TState = {
	Offer: vide.Source<string?>,
	Accent: vide.Source<Color3>,
	ChangedAt: vide.Source<number>,
	IsOwned: vide.Source<boolean>,
	IsMuted: vide.Source<boolean>,
	Index: vide.Source<number>,
	Count: number,
	IsActive: vide.Source<boolean>,
	Now: vide.Source<number>,
}

export type TFaces = {
	Face: (name: string, size: Vector2, center: Vector2, isActive: () -> boolean) -> { Instance },
	LookOf: (name: string) -> { Accent: Color3, Picture: string }?,
}

export type TActions = {
	Previous: () -> (),
	Next: () -> (),
	Buy: () -> (),
	ToggleSound: () -> (),
}

function Screens.NewState(count: number): TState
	return {
		Offer = source(nil),
		Accent = source(WHITE),
		ChangedAt = source(-math.huge),
		IsOwned = source(false),
		IsMuted = source(true),
		Index = source(1),
		Count = count,
		IsActive = source(false),
		Now = source(0),
	}
end

-- How dark a surface still is `since` seconds after a show came on: 1 at the change, 0 once faded in, eased out.
local function darkAt(since: number): number
	local u = math.clamp(since / Tune.FADE, 0, 1)
	return (1 - u) * (1 - u)
end

-- A cover of ink over a whole surface, fading off as a show comes on.
local function fadeCover(state: TState, zIndex: number)
	return create("Frame")({
		Name = "Fade",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = INK,
		BorderSizePixel = 0,
		ZIndex = zIndex,
		BackgroundTransparency = function()
			return 1 - darkAt(state.Now() - state.ChangedAt())
		end,
	})
end

local function surface(name: string, face: BasePart, canvas: Vector2, brightness: number, children)
	return create("SurfaceGui")({
		Name = name,
		Adornee = face,
		Face = Enum.NormalId.Front,
		ResetOnSpawn = false,
		LightInfluence = 0,
		Brightness = brightness,
		SizingMode = Enum.SurfaceGuiSizingMode.FixedSize,
		CanvasSize = canvas,
		MaxDistance = 140,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		children,
	})
end

-- The offers that have a card face to draw (switch needs each by name).
local FACED = table.freeze({
	"LichBundle",
	"MinotaurBundle",
	"GargoyleBundle",
	"BogMonsterBundle",
	"WitchBundle",
	"SharkLauncher",
})

-- The offer on show's card face, `canvas` px, rebuilt for each show.
local function cardFace(state: TState, faces: TFaces, canvas: Vector2)
	local builders = {}
	for _, name in FACED do
		builders[name] = function()
			return faces.Face(name, canvas, canvas / 2, state.IsActive)
		end
	end
	return switch(state.Offer)(builders)
end

-- The offer on show's mark (a class's emblem), or nil: the launcher's show is the launcher itself.
local function markOf(state: TState, faces: TFaces): () -> string?
	return derive(function()
		local name = state.Offer()
		if not name or name == "SharkLauncher" then return nil end
		local look = faces.LookOf(name)
		return if look then look.Picture else nil
	end)
end

-- The mark drawn while `picture` has one, following it from one show's to the next (`props` the picture's).
local function shownMark(picture: () -> string?, props)
	return show(function()
		return picture() ~= nil
	end, function()
		-- Read on as the mark changes; the one it came on with for the pass in which it goes.
		local first = picture() :: string
		return Components.Picture(function()
			return picture() or first
		end, props)
	end)
end

local function label(props)
	return create("TextLabel")({
		BackgroundTransparency = 1,
		FontFace = Theme.Font.Display,
		TextColor3 = WHITE,
		AutoLocalize = false,
		props,
	})
end

-- ============================== The marquee ==============================

local function marqueeSurface(state: TState, face: BasePart, faces: TFaces)
	local canvas = Vector2.new(math.round(face.Size.X * PX), math.round(face.Size.Y * PX))
	local sweep = derive(function()
		local into = (state.Now() - state.ChangedAt()) % Tune.SWEEP_EVERY
		return if into < Tune.SWEEP then -1 + 2 * into / Tune.SWEEP else -1
	end)
	-- The offer's whole name in one size: a bundle's is its class's ("MINOTAUR"), a gun's both words ("SHARK
	-- LAUNCHER"), round three's.
	local title = derive(function()
		local name = state.Offer()
		local offer = if name then ShopCore.ByName[name] else nil
		if not offer then return "" end
		if offer.Subtitle and offer.Subtitle ~= "BUNDLE" then return `{offer.Title} {offer.Subtitle}` end
		return offer.Title
	end)
	local picture = markOf(state, faces)
	local markSize = math.round(canvas.Y * Tune.MARK)
	local function mark(order: number)
		return shownMark(picture, { LayoutOrder = order, Size = UDim2.fromOffset(markSize, markSize) })
	end

	return surface("TheatreMarquee", face, canvas, 1.6, {
		fadeCover(state, 30),
		create("Frame")({
			Name = "Ground",
			Size = UDim2.fromScale(1, 1),
			BackgroundColor3 = INK,
			BorderSizePixel = 0,
			cardFace(state, faces, canvas),
			-- A darker band behind the words so they read on any face.
			create("Frame")({
				Name = "Shade",
				Size = UDim2.fromScale(1, 1),
				BackgroundColor3 = INK,
				BackgroundTransparency = 0.15,
				BorderSizePixel = 0,
				ZIndex = 5,
				create("UIGradient")({
					Transparency = NumberSequence.new({
						NumberSequenceKeypoint.new(0, 0.85),
						NumberSequenceKeypoint.new(0.3, 0.25),
						NumberSequenceKeypoint.new(0.7, 0.25),
						NumberSequenceKeypoint.new(1, 0.85),
					}),
				}),
			}),
		}),
		create("Frame")({
			Name = "Words",
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			Visible = function()
				return state.Offer() ~= nil
			end,
			ZIndex = 10,
			create("Frame")({
				Name = "Row",
				Size = UDim2.fromScale(1, 1),
				BackgroundTransparency = 1,
				ZIndex = 10,
				create("UIListLayout")({
					FillDirection = Enum.FillDirection.Horizontal,
					HorizontalAlignment = Enum.HorizontalAlignment.Center,
					VerticalAlignment = Enum.VerticalAlignment.Center,
					Padding = UDim.new(0, math.round(canvas.Y * 0.2)),
					SortOrder = Enum.SortOrder.LayoutOrder,
				}),
				mark(1),
				label({
					Name = "Title",
					LayoutOrder = 2,
					AutomaticSize = Enum.AutomaticSize.X,
					Size = UDim2.fromOffset(0, canvas.Y),
					Text = title,
					TextSize = math.round(canvas.Y * Tune.TITLE),
					ZIndex = 10,
					create("UIStroke")({ Color = state.Accent, Thickness = 5 }),
					create("UIGradient")({
						Color = function()
							local accent = state.Accent()
							return ColorSequence.new({
								ColorSequenceKeypoint.new(0, WHITE),
								ColorSequenceKeypoint.new(0.42, WHITE),
								ColorSequenceKeypoint.new(0.5, accent:Lerp(WHITE, 0.5)),
								ColorSequenceKeypoint.new(0.58, WHITE),
								ColorSequenceKeypoint.new(1, WHITE),
							})
						end,
						Offset = function()
							return Vector2.new(sweep(), 0)
						end,
					}),
				}),
				mark(4),
			}),
		}),
	})
end

-- ============================== The backdrop ==============================

local function backdrop(state: TState, face: BasePart, faces: TFaces)
	local canvas = Vector2.new(math.round(face.Size.X * PX), math.round(face.Size.Y * PX))
	local picture = markOf(state, faces)
	-- Under full light the card's face drew a flat sheet of its colour that the show was lost against: dimmed.
	return surface("TheatreBackdrop", face, canvas, 0.7, {
		fadeCover(state, 30),
		create("Frame")({
			Name = "Ground",
			Size = UDim2.fromScale(1, 1),
			BackgroundColor3 = INK,
			BorderSizePixel = 0,
			cardFace(state, faces, canvas),
			-- The offer's mark, big and faint behind the show, bobbing.
			shownMark(picture, {
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = function()
					local bob = Tune.BOB * math.sin(state.Now() * 2 * math.pi / Tune.BOB_SECONDS)
					return UDim2.new(0.5, 0, 0.5, bob)
				end,
				Size = UDim2.fromOffset(Tune.BACK_MARK, Tune.BACK_MARK),
				ImageTransparency = 0.35,
				ZIndex = 8,
			}),
		}),
	})
end

-- ============================== The hologram ==============================

-- A pane of the hologram: see-through in the show's colour, rimmed bright.
local function pane(state: TState, props)
	return create("Frame")({
		BackgroundColor3 = state.Accent,
		BackgroundTransparency = Tune.FILL,
		BorderSizePixel = 0,
		create("UIStroke")({
			Color = function()
				return state.Accent():Lerp(WHITE, 0.45)
			end,
			Thickness = Tune.RIM,
			Transparency = 0.1,
		}),
		create("UIGradient")({
			Rotation = 90,
			Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 0),
				NumberSequenceKeypoint.new(1, 0.5),
			}),
		}),
		props,
	})
end

-- A pressable piece of the hologram: pointed at it grows, pressed it pops, with the house's button sounds.
local function holoButton(state: TState, name: string, size: Vector2, at: UDim2, press: () -> (), children)
	local hand = Hand.React("Operate")
	return create("TextButton")({
		Name = name,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = at,
		Size = UDim2.fromOffset(size.X, size.Y),
		BackgroundTransparency = 1,
		AutoButtonColor = false,
		Text = "",
		ZIndex = 20,
		Components.ButtonSounds,
		Activated = function()
			hand.Commit()
			press()
		end,
		hand.Events,
		create("UIScale")({ Scale = hand.Scale }),
		Components.Brackets(hand.Rise, 0.2, Tune.BRACKET, nil, Tune.BRACKET_STROKE),
		pane(state, {
			Name = "Pane",
			Size = UDim2.fromScale(1, 1),
			ZIndex = 20,
		}),
		children,
	})
end

local function hologram(state: TState, actions: TActions, face: BasePart)
	local canvas = Vector2.new(math.round(face.Size.X * PX), math.round(face.Size.Y * PX))
	local since = derive(function()
		return state.Now() - state.ChangedAt()
	end)
	local function arrow(isLeft: boolean)
		return holoButton(
			state,
			if isLeft then "Previous" else "Next",
			Vector2.new(Tune.ARROW, Tune.ARROW),
			UDim2.new(if isLeft then 0 else 1, if isLeft then 90 else -90, 0.5, 0),
			if isLeft then actions.Previous else actions.Next,
			{
				Components.Picture(EIcons.Arrow, {
					AnchorPoint = Vector2.new(0.5, 0.5),
					Position = UDim2.fromScale(0.5, 0.5),
					Size = UDim2.fromOffset(Tune.ARROW * 0.7, Tune.ARROW * 0.7),
					Rotation = if isLeft then 180 else 0,
					ImageColor3 = function()
						return state.Accent():Lerp(WHITE, 0.6)
					end,
					ZIndex = 22,
				}),
			}
		)
	end
	local price = derive(function()
		local name = state.Offer()
		local offer = if name then ShopCore.ByName[name] else nil
		return if offer then Components.Commas(offer.Robux) else ""
	end)

	return surface("TheatreHologram", face, canvas, 1.5, {
		create("CanvasGroup")({
			Name = "Projection",
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			-- Fading in with each show.
			GroupTransparency = function()
				if state.Offer() == nil then return 1 end
				return 0.05 + 0.95 * darkAt(since())
			end,
			-- The scan line passing down the projection.
			create("Frame")({
				Name = "Scan",
				AnchorPoint = Vector2.new(0, 0.5),
				Position = function()
					return UDim2.fromScale(0, (state.Now() % Tune.SCAN_SECONDS) / Tune.SCAN_SECONDS)
				end,
				Size = UDim2.new(1, 0, 0, 4),
				BackgroundColor3 = function()
					return state.Accent():Lerp(WHITE, 0.6)
				end,
				BackgroundTransparency = 0.7,
				BorderSizePixel = 0,
				ZIndex = 2,
			}),
			-- The whole projection in the UI's corner brackets.
			create("Frame")({
				Name = "Frame",
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(0.5, 0.5),
				Size = UDim2.new(1, -2 * Tune.FRAME_INSET, 1, -2 * Tune.FRAME_INSET),
				BackgroundTransparency = 1,
				ZIndex = 3,
				Components.Brackets(nil, 0.15, Tune.FRAME_BRACKET, nil, Tune.FRAME_STROKE),
			}),
			arrow(true),
			arrow(false),
			-- Which show of how many, over BUY.
			create("Frame")({
				Name = "Dots",
				AnchorPoint = Vector2.new(0.5, 1),
				Position = UDim2.new(0.5, 0, 1, -Tune.BUY.Y - 40),
				Size = UDim2.fromOffset(400, Tune.DOT),
				BackgroundTransparency = 1,
				ZIndex = 20,
				create("UIListLayout")({
					FillDirection = Enum.FillDirection.Horizontal,
					HorizontalAlignment = Enum.HorizontalAlignment.Center,
					Padding = UDim.new(0, 14),
				}),
				vide.indexes(function()
					local list = {}
					for index = 1, state.Count do
						list[index] = index
					end
					return list
				end, function(index: () -> number)
					return create("Frame")({
						Size = UDim2.fromOffset(Tune.DOT, Tune.DOT),
						BackgroundColor3 = function()
							return if state.Index() == index() then state.Accent():Lerp(WHITE, 0.5) else WHITE
						end,
						BackgroundTransparency = function()
							return if state.Index() == index() then 0 else 0.7
						end,
						BorderSizePixel = 0,
						ZIndex = 21,
					})
				end),
			}),
			-- BUY with its price, or OWNED.
			holoButton(state, "Buy", Tune.BUY, UDim2.new(0.5, 0, 1, -Tune.BUY.Y / 2 - 22), actions.Buy, {
				create("Frame")({
					Name = "Row",
					Size = UDim2.fromScale(1, 1),
					BackgroundTransparency = 1,
					ZIndex = 22,
					create("UIListLayout")({
						FillDirection = Enum.FillDirection.Horizontal,
						HorizontalAlignment = Enum.HorizontalAlignment.Center,
						VerticalAlignment = Enum.VerticalAlignment.Center,
						Padding = UDim.new(0, 14),
						SortOrder = Enum.SortOrder.LayoutOrder,
					}),
					label({
						Name = "Word",
						LayoutOrder = 1,
						AutomaticSize = Enum.AutomaticSize.X,
						Size = UDim2.fromOffset(0, Tune.BUY.Y),
						Text = function()
							return if state.IsOwned() then "OWNED" else "BUY"
						end,
						TextSize = 58,
						ZIndex = 22,
						create("UIStroke")({ Color = state.Accent, Thickness = 4 }),
					}),
					show(function()
						return not state.IsOwned()
					end, function()
						return Components.Icon("Robux", {
							LayoutOrder = 2,
							Size = UDim2.fromOffset(46, 46),
							ImageColor3 = WHITE,
							ZIndex = 22,
						})
					end),
					show(function()
						return not state.IsOwned()
					end, function()
						return label({
							Name = "Price",
							LayoutOrder = 3,
							AutomaticSize = Enum.AutomaticSize.X,
							Size = UDim2.fromOffset(0, Tune.BUY.Y),
							Text = price,
							TextSize = 58,
							ZIndex = 22,
							create("UIStroke")({ Color = state.Accent, Thickness = 4 }),
						})
					end),
				}),
			}),
			-- The sound's toggle: a note, struck through while the sound is off.
			holoButton(
				state,
				"Sound",
				Vector2.new(Tune.TOGGLE, Tune.TOGGLE),
				-- Inside the projection's top right bracket.
				UDim2.new(1, -Tune.TOGGLE / 2 - 64, 0, Tune.TOGGLE / 2 + 64),
				actions.ToggleSound,
				{
					Components.Picture(EIcons.Music, {
						AnchorPoint = Vector2.new(0.5, 0.5),
						Position = UDim2.fromScale(0.5, 0.5),
						Size = UDim2.fromOffset(Tune.TOGGLE * 0.68, Tune.TOGGLE * 0.68),
						ImageTransparency = function()
							return if state.IsMuted() then 0.35 else 0
						end,
						ZIndex = 22,
					}),
					create("Frame")({
						Name = "Off",
						AnchorPoint = Vector2.new(0.5, 0.5),
						Position = UDim2.fromScale(0.5, 0.5),
						Size = UDim2.fromOffset(9, Tune.TOGGLE * 0.82),
						Rotation = 45,
						BackgroundColor3 = WHITE,
						BorderSizePixel = 0,
						Visible = state.IsMuted,
						ZIndex = 23,
						create("UIStroke")({ Color = state.Accent, Thickness = 3 }),
					}),
				}
			),
		}),
	})
end

-- The three surfaces on the case `model` (Theatre.Case), in `gui`. Returns what unmounts them.
function Screens.Mount(model: Model, gui: Instance, state: TState, actions: TActions, faces: TFaces): () -> ()
	local marquee = model:FindFirstChild("Marquee")
	local marqueeFace = if marquee then marquee:FindFirstChild("Face") else nil
	local backdropFace = model:FindFirstChild("Backdrop")
	local hologramFace = model:FindFirstChild("Hologram")
	return vide.mount(function()
		local guis = {}
		if marqueeFace then table.insert(guis, marqueeSurface(state, marqueeFace, faces)) end
		if backdropFace then table.insert(guis, backdrop(state, backdropFace, faces)) end
		if hologramFace then table.insert(guis, hologram(state, actions, hologramFace)) end
		return guis
	end, gui)
end

-- A frame's clock for the surfaces (UiClock), written only while the case is watched.
function Screens.Step(state: TState)
	if not state.IsActive() then return end
	state.Now(UiClock.Now())
end

return Screens

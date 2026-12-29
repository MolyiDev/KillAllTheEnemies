--!nonstrict
-- One player's row on the list: their head, name (before it an owner's or a YouTuber's mark, a crown for VIP or busts
-- for a friend, then a donor's bill), level and Gems, and this player's own row tinted pink with a line down its edge.
-- It is dealt in with the board's wave and its numbers count up; a player joining opens a slot with a flash and one
-- green ring, one leaving fades and their slot closes; a climb lifts it over the rows it passes, a climb or a level
-- risen sends the light across it, a level stamps down, Gems roll. Pressed, another player's row opens a drawer: ADD
-- FRIEND and INSPECT, Roblox's own prompts. Nothing is decided here.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local vide = require(ReplicatedStorage.Packages.vide)
local Components = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Components)
local Hand = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Hand)
local Heading = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Heading)
local Lettered = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Lettered)
local Motion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Motion)
local ScreenMotion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.ScreenMotion)
local TextFit = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.TextFit)
local Theme = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Theme)
local Parts = require(script.Parent.Parts)
local Types = require(script.Parent.Types)
local DonationsCore = require(ReplicatedStorage.GlobalShared.Core.DonationsCore)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)

local create = vide.create
local derive = vide.derive
local Palette = Theme.Palette
local Font = Theme.Font
local Progress = Motion.Progress
local Layout = Parts.Layout
local Timing = Parts.Timing

local ROW_WIDTH = Layout.WIDTH - 2 * Layout.PAD
local GEM_BLUE = Theme.Color.Gem
-- The own row's tint, strongest at its left edge.
local OWN_TINT = NumberSequence.new({
	NumberSequenceKeypoint.new(0, 0.7),
	NumberSequenceKeypoint.new(0.5, 0.86),
	NumberSequenceKeypoint.new(1, 0.93),
})
-- How far along the row its own line shows: whole down the left edge and round its corners, then fading slowly into
-- the row along its top and bottom, eased as a button's rim light is (Components.RimLight), gone a third of the way.
local OWN_BAR_REACH = NumberSequence.new({
	NumberSequenceKeypoint.new(0, 0),
	NumberSequenceKeypoint.new((Layout.ROW_CORNER + 1) / ROW_WIDTH, 0),
	NumberSequenceKeypoint.new(0.1, 0.45),
	NumberSequenceKeypoint.new(0.2, 0.8),
	NumberSequenceKeypoint.new(0.34, 1),
	NumberSequenceKeypoint.new(1, 1),
})
-- A picked row's face, as a DarkPlate's lifted ink; a row lifted over others as it climbs, the panel's face lit.
local PICKED_FACE = Color3.fromRGB(46, 36, 78)
local LIFTED_FACE = Color3.fromRGB(34, 26, 62)
-- A drawer button's width over its height, about, for the glint's lean.
local BUTTON_ASPECT = 4

-- What the board hands each row: whether the lobby has opened and the seconds since (the controller's clock), the
-- row's top in the list, its width, how far it is lifted over the rows it passes, and how far its drawer is open.
export type TBoard = {
	IsEntered: () -> boolean,
	Elapsed: () -> number,
	Y: () -> number,
	-- The row's width: narrower while the list's scrollbar is up.
	Width: () -> number,
	Lift: () -> number,
	Drawer: () -> number,
}

local Row = {}

-- `name` as it fits `room` px at `size`: whole, or cut short with an ellipsis.
local function cutTo(name: string, size: number, room: number): string
	if TextFit.Width(name, size) <= room then return name end
	local length = utf8.len(name) or #name
	for keep = length - 1, 1, -1 do
		local cut = string.sub(name, 1, (utf8.offset(name, keep + 1) or #name + 1) - 1) .. "…"
		if TextFit.Width(cut, size) <= room then return cut end
	end

	return "…"
end

local function label(props: { [any]: any }): TextLabel
	return create("TextLabel")({
		BackgroundTransparency = 1,
		FontFace = Font.Display,
		TextColor3 = Palette.White,
		TextYAlignment = Enum.TextYAlignment.Center,
		ZIndex = 4,
		props,
	})
end

-- A button in the drawer: `kind` a source of a Slab kind ("Go", "Off") for a gloss slab, nil for a dark plate; its
-- word may be a source. `dealt` grows it in as the drawer opens. Words only: with a picture beside it, ADD FRIEND ran
-- past its button's edges in a row this narrow (2026-11-30).
local function drawerButton(
	spec: {
		Name: string,
		Kind: (() -> string)?,
		Text: any,
		IsLive: () -> boolean,
		IsUp: () -> boolean,
		Dealt: () -> number,
		OnPress: () -> (),
		-- The button's middle across the drawer and its width, which follow the row's.
		Center: () -> number,
		Width: () -> number,
	}
): TextButton
	local hand = Hand.React("Operate", spec.IsLive)
	local height = Layout.BUTTON_HEIGHT
	local plateProps = {
		Name = "Plate",
		Size = UDim2.fromScale(1, 1),
		ZIndex = 5,
		Hand.WashLayer(hand, 6, 4),
		Components.Sheen(hand.Glint, 6, BUTTON_ASPECT),
		label({
			Name = "Word",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.new(0.5, 0, 0.5, 1),
			Size = UDim2.new(1, 0, 0, Layout.BUTTON_TEXT),
			TextSize = Layout.BUTTON_TEXT,
			Text = spec.Text,
			ZIndex = 7,
		}),
	}

	return Components.Button({
		Name = spec.Name,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = function()
			return UDim2.fromOffset(math.round(spec.Center()), Layout.BUTTON_Y + height / 2)
		end,
		Size = function()
			return UDim2.fromOffset(math.floor(spec.Width()), height)
		end,
		BackgroundTransparency = 1,
		ZIndex = 5,
		Interactable = spec.IsUp,
		Activated = function()
			hand.Commit()
			if spec.IsLive() then spec.OnPress() end
		end,
		hand.Events,
		create("UIScale")({
			Scale = function()
				return (Timing.FROM + (1 - Timing.FROM) * spec.Dealt()) * hand.Scale()
			end,
		}),
		if spec.Kind
			-- No line inset round the face: on a button this small it ran over the word.
			then Components.Slab({ Kind = spec.Kind, Brackets = hand.Rise }, plateProps)
			else Components.DarkPlate({ Brackets = hand.Rise }, plateProps),
	})
end

-- The drawer under a picked row: ADD FRIEND (FRIENDS once they are, SENT once asked) and INSPECT.
local function drawer(
	state: Types.TPlayerListState,
	actions: Types.TPlayerListActions,
	entry: Types.TEntry,
	open,
	width: () -> number
)
	local isUp = derive(function(): boolean
		return state.Picked() == entry.UserId and entry.LeftAt() == math.huge
	end)
	local isAsked = function(): boolean
		return entry.RequestedAt() > -math.huge
	end
	local canAdd = function(): boolean
		return not entry.IsFriend() and not isAsked()
	end
	-- Two buttons side by side over the row's width, BUTTON_GAP apart, each standing in from the row's ends as far as
	-- its brackets reach open under the hand, so they stay inside the row.
	local side = Components.BRACKET.OUTSET + Components.BRACKET.OPEN
	local half = function(): number
		return (width() - Layout.BUTTON_GAP - 2 * side) / 2
	end
	-- The buttons grow in as the drawer opens, the second a beat behind.
	local function dealt(delay: number): () -> number
		return function(): number
			return Motion.Decelerate(math.clamp((open() - delay) / (1 - delay), 0, 1))
		end
	end

	return create("Frame")({
		Name = "Drawer",
		Position = UDim2.fromOffset(Layout.ROW_MARGIN, Layout.ROW_MARGIN + Layout.ROW_HEIGHT),
		Size = function()
			return UDim2.fromOffset(width(), math.round(Layout.DRAWER * open()))
		end,
		BackgroundTransparency = 1,
		ClipsDescendants = true,
		Visible = function()
			return open() > 0
		end,
		ZIndex = 5,
		drawerButton({
			Name = "AddFriend",
			Center = function()
				return side + half() / 2
			end,
			Width = half,
			Kind = function()
				return if canAdd() then "Go" else "Off"
			end,
			Text = function()
				if entry.IsFriend() then return "FRIENDS" end
				return if isAsked() then "SENT" else "ADD FRIEND"
			end,
			IsLive = canAdd,
			IsUp = isUp,
			Dealt = dealt(0),
			OnPress = function()
				actions.AddFriend(entry.UserId)
			end,
		}),
		drawerButton({
			Name = "Inspect",
			Center = function()
				return width() - side - half() / 2
			end,
			Width = half,
			Text = "INSPECT",
			IsLive = isUp,
			IsUp = isUp,
			Dealt = dealt(0.25),
			OnPress = function()
				actions.Inspect(entry.UserId)
			end,
		}),
	})
end

-- The row of `entry`, placed in the list's canvas.
function Row.Build(
	state: Types.TPlayerListState,
	actions: Types.TPlayerListActions,
	entry: Types.TEntry,
	board: TBoard
): Frame
	local now = state.Now
	local isSelf = entry.IsSelf
	local hand = Hand.React("Operate", function()
		return not isSelf
	end)

	-- Dealt in with the board's wave as the lobby opens, each row a step after the one above it, its numbers counting up.
	local dealAt = derive(function(): number
		return ScreenMotion.Deal(0, entry.Place(), nil, nil, Timing.DEAL_CAP)
	end)
	local dealt = derive(function(): number
		return ScreenMotion.Piece(board.IsEntered(), board.Elapsed(), dealAt())
	end)
	local counted = derive(function(): number
		return ScreenMotion.Count(board.IsEntered(), board.Elapsed(), dealAt())
	end)
	-- 0 to 1 as a newcomer's row lands in its opening slot; 1 for those already here.
	local arrivedAt = function(): number
		return entry.JoinedAt() + Timing.ARRIVE
	end
	local joined = derive(function(): number
		return Motion.Out(Progress(now(), arrivedAt(), Timing.APPEAR))
	end)
	local leaving = derive(function(): number
		return Progress(now(), entry.LeftAt(), Timing.LEAVE_FADE)
	end)
	local shown = derive(function(): number
		return math.min(Motion.Out(dealt()), joined()) * (1 - leaving())
	end)
	-- The flash and the ring as a newcomer's row opens; the light crossing on a climb or a level risen.
	local flashed = derive(function(): number
		local t = now()
		if t < arrivedAt() then return 1 end
		return Progress(t, arrivedAt(), Timing.FLASH)
	end)
	local ringed = derive(function(): number
		return Progress(now(), arrivedAt(), Timing.RING)
	end)
	local climbed = derive(function(): number
		local t = now()
		local at = math.max(entry.ClimbedAt(), entry.LevelAt())
		local travel = Progress(t, at, Timing.CLIMB)
		return if travel > 0 and travel < 1 then travel else 1
	end)
	local stamped = derive(function(): number
		return Progress(now(), entry.LevelAt(), Timing.STAMP)
	end)
	local levelGlow = derive(function(): number
		return Progress(now(), entry.LevelAt() + Timing.STAMP, Timing.LEVEL_GLOW)
	end)
	local gemsRolled = derive(function(): number
		local t = Progress(now(), entry.GemsAt(), Timing.ROLL)
		local from, to = entry.GemsFrom(), entry.Gems()
		return math.floor((from + (to - from) * Motion.Out(t)) * counted() + 0.5)
	end)
	local gemsGain = derive(function(): number
		if entry.Gems() <= entry.GemsFrom() then return 0 end
		return 1 - Progress(now(), entry.GemsAt(), Timing.ROLL + Timing.GEMS_GLOW)
	end)
	local gemsPunch = derive(function(): number
		if entry.Gems() <= entry.GemsFrom() then return 0 end
		return Motion.Bump(Progress(now(), entry.GemsAt(), Timing.GEMS_PUNCH))
	end)
	local isDonor = derive(function(): boolean
		return entry.DonorTier() > 0
	end)
	-- The badge's picture, nil for none. A friend's busts give way to all else, a donor's bill too: the name needs the room.
	local badge = derive(function(): string?
		local mark = entry.Mark()
		if mark then return mark.Icon end
		if entry.IsVip() then return EIcons.Crown end
		return if entry.IsFriend() and not isDonor() then EIcons.Friends else nil
	end)
	-- A donor's bill stands after the badge, or in its place with none.
	local donorX = derive(function(): number
		return Layout.NAME_X + if badge() then Layout.BADGE + Layout.DONOR_GAP else 0
	end)
	-- The name starts after both, and ends short of the level column.
	local nameX = derive(function(): number
		if isDonor() then return donorX() + Layout.DONOR + Layout.BADGE_GAP end
		return Layout.NAME_X + if badge() then Layout.BADGE + Layout.BADGE_GAP else 0
	end)
	local isPicked = derive(function(): boolean
		return state.Picked() == entry.UserId
	end)

	local face = create("TextButton")({
		Name = "Face",
		Position = UDim2.fromOffset(Layout.ROW_MARGIN, Layout.ROW_MARGIN),
		Size = function()
			return UDim2.fromOffset(board.Width(), Layout.ROW_HEIGHT)
		end,
		BackgroundColor3 = PICKED_FACE,
		BackgroundTransparency = function()
			return if isPicked() then 0.35 else 1
		end,
		BorderSizePixel = 0,
		AutoButtonColor = false,
		Text = "",
		ZIndex = 2,
		Interactable = not isSelf,
		Activated = function()
			hand.Commit()
			actions.Pick(entry.UserId)
		end,
		if isSelf then nil else Components.ButtonSounds,
		hand.Events,
		create("UICorner")({ CornerRadius = UDim.new(0, Layout.ROW_CORNER) }),
		if isSelf
			then {
				create("Frame")({
					Name = "Own",
					Size = UDim2.fromScale(1, 1),
					BackgroundColor3 = Palette.Pink,
					BorderSizePixel = 0,
					ZIndex = 2,
					create("UICorner")({ CornerRadius = UDim.new(0, Layout.ROW_CORNER) }),
					create("UIGradient")({ Transparency = OWN_TINT }),
				}),
				-- The line down the left edge is a stroke inside the row's own rounded border, faded along the row by a
				-- gradient, so it wraps round the two left corners as the row does (a square bar beside a rounded row
				-- read as stuck on, then a 4 px one as too thick: the user, 2026-11-30).
				create("Frame")({
					Name = "OwnBar",
					Size = UDim2.fromScale(1, 1),
					BackgroundTransparency = 1,
					ZIndex = 3,
					create("UICorner")({ CornerRadius = UDim.new(0, Layout.ROW_CORNER) }),
					create("UIStroke")({
						Color = Palette.Pink,
						Thickness = Layout.OWN_BAR,
						BorderStrokePosition = Enum.BorderStrokePosition.Inner,
						create("UIGradient")({ Transparency = OWN_BAR_REACH }),
					}),
				}),
			}
			else nil,
		create("Frame")({
			Name = "Lift",
			Size = UDim2.fromScale(1, 1),
			BackgroundColor3 = LIFTED_FACE,
			BorderSizePixel = 0,
			ZIndex = 2,
			Visible = function()
				return board.Lift() > 0
			end,
			BackgroundTransparency = function()
				return 1 - board.Lift()
			end,
			create("UICorner")({ CornerRadius = UDim.new(0, Layout.ROW_CORNER) }),
			create("UIStroke")({
				Color = Palette.Gold,
				Thickness = 1.5,
				Transparency = function()
					return 1 - 0.7 * board.Lift()
				end,
			}),
		}),
		Hand.WashLayer(hand, 3, Layout.ROW_CORNER),
		Components.Sheen(climbed, 3, ROW_WIDTH / Layout.ROW_HEIGHT),
		create("Frame")({
			Name = "Flash",
			Size = UDim2.fromScale(1, 1),
			BackgroundColor3 = Palette.White,
			BorderSizePixel = 0,
			ZIndex = 8,
			Visible = function()
				return flashed() < 1
			end,
			BackgroundTransparency = function()
				local t = flashed()
				return 1 - Timing.FLASH_PEAK * (1 - t) * (1 - t)
			end,
			create("UICorner")({ CornerRadius = UDim.new(0, Layout.ROW_CORNER) }),
		}),
		Components.Plaque({
			Name = "Head",
			AnchorPoint = Vector2.new(0, 0.5),
			Position = UDim2.new(0, Layout.HEAD_X, 0.5, 0),
			Size = UDim2.fromOffset(Layout.HEAD_SIZE, Layout.HEAD_SIZE),
			ZIndex = 4,
			create("ImageLabel")({
				Name = "Headshot",
				Position = UDim2.fromOffset(2, 2),
				Size = UDim2.new(1, -4, 1, -4),
				BackgroundTransparency = 1,
				ZIndex = 5,
				Image = `rbxthumb://type=AvatarHeadShot&id={entry.UserId}&w=150&h=150`,
				create("UICorner")({ CornerRadius = UDim.new(0, 3) }),
			}),
		}),
		Lettered.Picture({
			Name = "Badge",
			Picture = badge,
			Longest = Layout.BADGE,
			LetterSize = Layout.NAME_TEXT,
			Weight = Lettered.GLYPH_WEIGHT,
			Color = Palette.Lavender,
			AnchorPoint = Vector2.new(0, 0.5),
			Position = UDim2.new(0, Layout.NAME_X, 0.5, 0),
			Visible = function()
				return badge() ~= nil
			end,
			ZIndex = 4,
		}),
		-- Built for a donor alone: few are.
		vide.show(isDonor, function()
			return Lettered.Picture({
				Name = "Donor",
				Picture = function()
					return DonationsCore.TIERS[math.max(entry.DonorTier(), 1)].Picture
				end,
				Longest = Layout.DONOR,
				LetterSize = Layout.NAME_TEXT,
				Weight = Lettered.GLYPH_WEIGHT,
				Color = Palette.Green,
				AnchorPoint = Vector2.new(0, 0.5),
				Position = function()
					return UDim2.new(0, donorX(), 0.5, 0)
				end,
				ZIndex = 4,
			})
		end),
		Lettered.Words({
			Name = "Name",
			AnchorPoint = Vector2.new(0, 0.5),
			Position = function()
				return UDim2.new(0, nameX(), 0.5, 0)
			end,
			Size = Layout.NAME_TEXT,
			Color = Palette.Lavender,
			TextXAlignment = Enum.TextXAlignment.Left,
			-- The player's name, never translated, cut short to the room left of the figures (less a badge and the
			-- scrollbar's room): shrunk to fit instead, a long one drew far under the least size.
			IsVerbatim = true,
			Text = function()
				local nameRight = board.Width()
					- (ROW_WIDTH - Layout.LEVEL_X + Layout.LEVEL_WIDTH / 2 + Layout.NAME_GAP)
				return cutTo(entry.Name, Layout.NAME_TEXT, nameRight - nameX())
			end,
			ZIndex = 4,
		}),
		Lettered.Words({
			Name = "Level",
			AnchorPoint = Vector2.new(0.5, 0.5),
			-- The figures hang off the row's right edge, so they ride in with it as the scrollbar takes its room.
			Position = UDim2.new(1, Layout.LEVEL_X - ROW_WIDTH, 0.5, 0),
			Size = Layout.FIGURE_TEXT,
			Color = function(): Color3
				return Palette.Pink:Lerp(Palette.Gold, levelGlow())
			end,
			IsVerbatim = true,
			ZIndex = 4,
			Text = function()
				if not entry.HasFigures() then return "-" end
				return tostring(math.max(math.floor(entry.Level() * counted() + 0.5), 1))
			end,
			create("UIScale")({
				Scale = function()
					local t = stamped()
					return Timing.STAMP_FROM - (Timing.STAMP_FROM - 1) * Motion.Decelerate(t)
				end,
			}),
		}),
		Lettered.Words({
			Name = "Gems",
			AnchorPoint = Vector2.new(1, 0.5),
			Position = UDim2.new(1, Layout.GEMS_RIGHT - ROW_WIDTH, 0.5, 0),
			Size = Layout.FIGURE_TEXT,
			TextXAlignment = Enum.TextXAlignment.Right,
			Color = function(): Color3
				return GEM_BLUE:Lerp(Palette.White, gemsGain())
			end,
			IsVerbatim = true,
			ZIndex = 4,
			Text = function()
				if not entry.HasFigures() then return "-" end
				return Parts.Gems(gemsRolled())
			end,
			create("UIScale")({
				Scale = function()
					return 1 + Timing.GEMS_PUNCH_SIZE * gemsPunch()
				end,
			}),
		}),
	})

	-- One ring as a newcomer's row opens, growing off it by pixels at one weight.
	local ring = create("Frame")({
		Name = "Ring",
		Position = function()
			local grow = math.round(Timing.RING_GROW * Motion.Decelerate(ringed()))
			return UDim2.fromOffset(Layout.ROW_MARGIN - grow, Layout.ROW_MARGIN - grow)
		end,
		Size = function()
			local grow = math.round(Timing.RING_GROW * Motion.Decelerate(ringed()))
			return UDim2.fromOffset(board.Width() + 2 * grow, Layout.ROW_HEIGHT + 2 * grow)
		end,
		BackgroundTransparency = 1,
		Visible = function()
			return ringed() > 0 and ringed() < 1
		end,
		ZIndex = 9,
		create("UICorner")({ CornerRadius = UDim.new(0, Layout.ROW_CORNER) }),
		create("UIStroke")({ Color = Palette.Green, Thickness = 2, Transparency = ringed }),
	})

	-- The line between this row and the one above it, cut to the row's width.
	local rule = create("Frame")({
		Name = "Separator",
		Position = UDim2.fromOffset(
			Layout.ROW_MARGIN,
			Layout.ROW_MARGIN - math.ceil((Layout.ROW_PITCH - Layout.ROW_HEIGHT) / 2)
		),
		Size = function()
			return UDim2.fromOffset(board.Width(), 4)
		end,
		BackgroundTransparency = 1,
		ClipsDescendants = true,
		Visible = function()
			return entry.Slot() > 1
		end,
		ZIndex = 1,
		Heading.Rule({ Width = ROW_WIDTH, Scale = state.PageScale }, {
			BackgroundTransparency = 0.8,
			ZIndex = 1,
		}),
	})

	local drop = function(): number
		return -ScreenMotion.Timing.PIECE_DROP * (1 - dealt()) - Timing.JOIN_DROP * (1 - joined())
	end

	return create("Frame")({
		Name = `Row{entry.UserId}`,
		BackgroundTransparency = 1,
		-- Lifted, a row climbing is drawn over the rows it passes.
		ZIndex = function()
			return if board.Lift() > 0 then 2 else 1
		end,
		Position = function()
			return UDim2.fromOffset(
				Layout.PAD - Layout.ROW_MARGIN,
				math.round(board.Y() + drop()) + Layout.LIST_ROOM - Layout.ROW_MARGIN
			)
		end,
		Size = function()
			return UDim2.fromOffset(
				board.Width() + 2 * Layout.ROW_MARGIN,
				math.round(Layout.ROW_HEIGHT + Layout.DRAWER * board.Drawer()) + 2 * Layout.ROW_MARGIN
			)
		end,
		Components.FadeGroup("Content", shown, { Size = UDim2.fromScale(1, 1) }, {
			face,
			ring,
			rule,
			drawer(state, actions, entry, board.Drawer, board.Width),
		}),
	})
end

return Row

--!nonstrict
-- The party's seats on the mission map, under the globe and level with EXIT: a place a player, the host's gold, a dim plus on
-- the ones still free (which opens the invite list), and INVITE beside them. A player sitting down pops, flashes and
-- throws one ring.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local vide = require(ReplicatedStorage.Packages.vide)
local Components = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Components)
local Hand = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Hand)
local Lettered = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Lettered)
local Motion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Motion)
local ScreenMotion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.ScreenMotion)
local Theme = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Theme)
local PadsCore = require(ReplicatedStorage.Shared.Core.PadsCore)
local Parts = require(script.Parent.Parts)
local Types = require(script.Parent.Parent.Types)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)

local create = vide.create
local derive = vide.derive
local Palette = Theme.Palette
local Label = Parts.Label
local Progress = Motion.Progress

-- Px at 1080 from the screen's top left. A seat and INVITE stand as tall as EXIT beside them (ExitButton).
local Layout = table.freeze({
	SEAT = 84,
	FIRST = Vector2.new(112, 1005),
	STEP = 100,
	PLUS_TEXT = 40,
	INVITE = Vector2.new(614, 1005),
	INVITE_SIZE = Vector2.new(250, 84),
	INVITE_TEXT = 34,
	INVITE_GLYPH = 56,
})
local Timing = table.freeze({ JOIN = 0.34, RING = 0.5, RING_GROW = 24, ROW = 4 })

local Seats = {}

-- The middle of seat `slot`.
function Seats.At(slot: number): Vector2
	return Layout.FIRST + Vector2.new(Layout.STEP * (slot - 1), 0)
end

-- A player's head filling its slab but for `inset` px.
function Seats.Head(userId: () -> number, inset: number): ImageLabel
	return create("ImageLabel")({
		Name = "Head",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.new(1, -inset, 1, -inset),
		BackgroundTransparency = 1,
		Image = function()
			local id = userId()
			return if id ~= 0 then `rbxthumb://type=AvatarHeadShot&id={id}&w=150&h=150` else ""
		end,
		ZIndex = 12,
	})
end

local function seat(
	state: Types.TLobbyState,
	actions: Types.TLobbyActions,
	slot: number,
	dealt: () -> number
): { Instance }
	local member = derive(function(): Types.TPartyMember?
		return state.Members()[slot]
	end)
	local isOffered = derive(function(): boolean
		return slot <= state.PickPlayers() or member() ~= nil
	end)
	local isFree = derive(function(): boolean
		return member() == nil and state.IsChoosing()
	end)
	local joined = function(seconds: number): number
		local mine = member()
		return if mine then Progress(state.Now(), mine.JoinedAt, seconds) else 1
	end
	local popped = derive(function(): number
		return joined(Timing.JOIN)
	end)
	local ringed = derive(function(): number
		return joined(Timing.RING)
	end)
	local hand = Hand.React("Operate", isFree)

	return create("Frame")({
		Name = `Seat{slot}`,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromOffset(Seats.At(slot).X, Seats.At(slot).Y),
		Size = UDim2.fromOffset(Layout.SEAT, Layout.SEAT),
		BackgroundTransparency = 1,
		Visible = isOffered,
		ZIndex = 5,
		create("UIScale")({
			Scale = function()
				return dealt() * (if popped() < 1 then 0.7 + 0.3 * Motion.OutBack(popped()) else 1)
			end,
		}),
		create("Frame")({
			Name = "Ring",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = function()
				local grow = 2 * math.round(Timing.RING_GROW * Motion.Decelerate(ringed()))
				return UDim2.new(1, grow, 1, grow)
			end,
			BackgroundTransparency = 1,
			Visible = function()
				return ringed() < 1
			end,
			create("UICorner")({ CornerRadius = UDim.new(0, 6) }),
			create("UIStroke")({ Color = Palette.Pink, Thickness = 3, Transparency = ringed }),
		}),
		Components.Button({
			Name = "Empty",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			Visible = isFree,
			Interactable = isFree,
			ZIndex = 5,
			Activated = function()
				hand.Commit()
				actions.OpenInvite()
			end,
			hand.Events,
			create("UIScale")({ Scale = hand.Scale }),
			Parts.Plaque({
				Size = UDim2.fromScale(1, 1),
				ZIndex = 5,
				Hand.WashLayer(hand, 5, 1),
				Components.Brackets(hand.Rise, function()
					return 1 - 0.55 * hand.Light()
				end, 12),
				Label({
					Size = UDim2.fromScale(1, 1),
					TextXAlignment = Enum.TextXAlignment.Center,
					TextYAlignment = Enum.TextYAlignment.Center,
					TextSize = Layout.PLUS_TEXT,
					TextColor3 = function()
						return Palette.Lavender:Lerp(Palette.White, hand.Light())
					end,
					TextTransparency = function()
						return 0.35 * (1 - hand.Light())
					end,
					Text = "+",
					ZIndex = 6,
				}),
			}),
		}),
		Components.Slab({ Kind = if slot == 1 then "Gold" else "Pink" }, {
			Name = "Taken",
			Size = UDim2.fromScale(1, 1),
			Visible = function()
				return member() ~= nil
			end,
			ZIndex = 6,
			Seats.Head(function(): number
				local mine = member()
				return if mine then mine.UserId else 0
			end, 8),
			create("Frame")({
				Name = "Flash",
				Size = UDim2.fromScale(1, 1),
				BackgroundColor3 = Palette.White,
				BorderSizePixel = 0,
				Visible = function()
					return ringed() < 0.8
				end,
				BackgroundTransparency = function()
					return 0.2 + 0.8 * math.min(ringed() / 0.8, 1)
				end,
				ZIndex = 13,
				create("UICorner")({ CornerRadius = UDim.new(0, 3) }),
			}),
		}),
	})
end

function Seats.Build(state: Types.TLobbyState, actions: Types.TLobbyActions, elapsed: () -> number): { any }
	local seats = table.create(PadsCore.MAX_PLAYERS)
	for slot = 1, PadsCore.MAX_PLAYERS do
		seats[slot] = seat(state, actions, slot, Parts.Dealt(state, elapsed, ScreenMotion.Deal(0, Timing.ROW, slot)))
	end
	local hasRoom = derive(function(): boolean
		return #state.Members() < state.PickPlayers()
	end)
	local hand = Hand.React("Operate", hasRoom)
	local dealt = Parts.Dealt(state, elapsed, ScreenMotion.Deal(0, Timing.ROW, PadsCore.MAX_PLAYERS + 1))
	local up = Hand.Spring(function(): number
		return if hasRoom() then 1 else 0
	end, 0.28)

	return {
		seats,
		Components.Button({
			Name = "Invite",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromOffset(Layout.INVITE.X, Layout.INVITE.Y),
			Size = UDim2.fromOffset(Layout.INVITE_SIZE.X, Layout.INVITE_SIZE.Y),
			BackgroundTransparency = 1,
			Visible = function()
				return up() > 0.02
			end,
			Interactable = hasRoom,
			ZIndex = 5,
			Activated = function()
				hand.Commit()
				actions.OpenInvite()
			end,
			hand.Events,
			create("UIScale")({
				Scale = function()
					return dealt() * math.max(up(), 0) * hand.Scale()
				end,
			}),
			Components.Slab({ Kind = "Violet", Brackets = true }, {
				Size = UDim2.fromScale(1, 1),
				ZIndex = 5,
				Hand.WashLayer(hand, 3, 10),
				Lettered.Picture({
					Picture = EIcons.Friends,
					Longest = Layout.INVITE_GLYPH,
					LetterSize = Layout.INVITE_TEXT,
					Color = Palette.Violet,
					AnchorPoint = Vector2.new(0.5, 0.5),
					Position = UDim2.new(0, 50, 0.5, 0),
					ZIndex = 11,
				}),
				Lettered.Words({
					Text = "INVITE",
					Size = Layout.INVITE_TEXT,
					Color = Palette.Violet,
					MaxWidth = 140,
					AnchorPoint = Vector2.new(0, 0.5),
					Position = UDim2.new(0, 88, 0.5, 0),
					ZIndex = 11,
				}),
			}),
		}),
	}
end

return Seats

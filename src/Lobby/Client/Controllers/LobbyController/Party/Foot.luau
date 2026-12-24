--!nonstrict
-- The panel's foot, one slab for whatever the mission on the page needs next: CREATE, his green slab, on one open; gold
-- with its price, narrower beside the level it asks for (levelPlate), on the next of the story still short of its level;
-- grey with the mission to finish first, which a press goes to; grey for one not in the game and for a friend, whose
-- host it is to press. As its padlock gives, the gold slab takes the whole width, turns into CREATE under a flash and
-- throws one ring. Its light crosses it every few seconds while the screen waits on it; it goes in while the server is
-- asked, and flashes and throws its ring again as the press goes through.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local vide = require(ReplicatedStorage.Packages.vide)
local Components = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Components)
local Hand = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Hand)
local Lettered = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Lettered)
local Motion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Motion)
local ScreenMotion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.ScreenMotion)
local Theme = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Theme)
local Translate = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Translate)
local MissionsCore = require(ReplicatedStorage.GlobalShared.Core.MissionsCore)
local uiSounds = require(StarterPlayer.StarterPlayerScripts.GlobalClient.Utils.uiSounds)
local Parts = require(script.Parent.Parts)
local Types = require(script.Parent.Parent.Types)
local TData = require(ReplicatedStorage.Types.TData)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)

local create = vide.create
local derive = vide.derive
local untrack = vide.untrack
local Palette = Theme.Palette
local Progress = Motion.Progress

-- What the slab is: a press for the party, one for Robux, one to the mission before, or words that say why not.
type TMode = "Create" | "Buy" | "Guest" | MissionsCore.TLock

-- Px at 1080 from the panel's top left.
local Layout = table.freeze({
	-- Across the panel's foot.
	PLACE = Vector2.new(30, 672),
	SIZE = Vector2.new(728, 84),
	TEXT = 44,
	CLOSED_TEXT = 36,
	TRACKING = 4,
	ARROW = 32,
	-- What a mission to finish first may take of the slab, and UNLOCK NOW of its narrower one beside the price.
	CLOSED_WIDTH = 610,
	UNLOCK_TEXT = 36,
	UNLOCK_WIDTH = 270,
	-- The level asked for, left of a mission's price: its plate, how far behind the slab it starts, its words and pips.
	LEVEL_SIZE = Vector2.new(232, 84),
	LEVEL_GAP = 22,
	LEVEL_BEHIND = 90,
	LEVEL_Y = 32,
	LEVEL_TEXT = 27,
	PIPS_Y = 62,
	PIPS_PAD = 18,
	PIP_HEIGHT = 12,
	PIP_GAP = 4,
})
local Gesture = table.freeze({
	-- CREATE is the last row of the panel's wave (ScreenMotion.Deal, under Page's two and Picks' two).
	ROW = 5,
	-- CREATE: its idle light, how far it goes in while the server is asked, its share of a button's reach (it is wide),
	-- the flash and the one ring as it goes through, the shake of a refusal.
	SHEEN = 0.7,
	REACH = 1 / 2,
	WIND = 0.03,
	FLASH = 0.35,
	FLASH_PEAK = 0.65,
	RING = 0.5,
	RING_GROW = 70,
	REFUSED = 0.35,
	REFUSED_SHAKE = 7,
	PENDING = 1.5,
	-- CREATE lit as it comes of an unlock: how much it swells. The slab making room for the level, and taking it back.
	READY_GROW = 0.07,
	SPLIT_PERIOD = 0.34,
	SPLIT_DAMPING = 0.9,
	-- The level's pips light one after another, from this long after the page starts to turn.
	PIPS_DELAY = 0.28,
	PIP_STEP = 0.045,
	PIP = 0.3,
})

local Foot = {}

-- How long the light takes to cross it.
Foot.SHEEN_SECONDS = Gesture.SHEEN

-- How far this player is from the level a mission asks for, beside its price: "LEVEL 3 / 5" over a pip a level. It comes
-- out from behind the slab as that makes room for it (`split`, 0 to 1), its pips lighting one after another.
local function levelPlate(
	state: Types.TLobbyState,
	mission: () -> TData.TMission,
	split: () -> number,
	dealt: () -> number
): Frame
	local size = Layout.LEVEL_SIZE
	local rest = Layout.PLACE + size / 2
	local width = size.X - 2 * Layout.PIPS_PAD
	-- Seconds since its pips started to light, as the screen came in or as its page did: held once the last is lit, so a
	-- plate at rest is never worked out again.
	local since = derive(function(): number
		local from = math.max(state.MissionAt(), state.ChoosingAt() + ScreenMotion.Deal(0.05, Gesture.ROW))
		local all = Gesture.PIP_STEP * mission().Level + Gesture.PIP
		return math.clamp(state.Now() - from - Gesture.PIPS_DELAY, 0, all)
	end)

	return create("Frame")({
		Name = "Level",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = function()
			return UDim2.fromOffset(rest.X + math.round(Layout.LEVEL_BEHIND * (1 - split())), rest.Y)
		end,
		Size = UDim2.fromOffset(size.X, size.Y),
		BackgroundTransparency = 1,
		Visible = function()
			return split() > 0.02
		end,
		ZIndex = 3,
		create("UIScale")({
			Scale = function()
				return dealt() * math.clamp(split(), 0, 1)
			end,
		}),
		Parts.Plaque({ Name = "Plate", Size = UDim2.fromScale(1, 1), ZIndex = 3 }),
		Lettered.Words({
			Name = "Word",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.new(0.5, 0, 0, Layout.LEVEL_Y),
			Text = function()
				return Translate.F("LEVEL {level} / {goal}", {
					level = math.min(state.Level(), mission().Level),
					goal = mission().Level,
				})
			end,
			IsVerbatim = true,
			Size = Layout.LEVEL_TEXT,
			MaxWidth = width,
			Color = Palette.Gold,
			ZIndex = 5,
		}),
		create("Frame")({
			Name = "Pips",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.new(0.5, 0, 0, Layout.PIPS_Y),
			Size = UDim2.fromOffset(width, Layout.PIP_HEIGHT),
			BackgroundTransparency = 1,
			ZIndex = 5,
			function()
				local goal = mission().Level
				return untrack(function(): { Instance }
					local pips = table.create(goal)
					for index = 1, goal do
						local lit = derive(function(): number
							if index > state.Level() then return 0 end
							return Motion.Out(Progress(since(), Gesture.PIP_STEP * index, Gesture.PIP))
						end)
						-- Cut from one width, so the gaps never drift by a pixel.
						local left = math.round((index - 1) * (width + Layout.PIP_GAP) / goal)
						local right = math.round(index * (width + Layout.PIP_GAP) / goal) - Layout.PIP_GAP
						pips[index] = create("Frame")({
							Name = `Pip{index}`,
							Position = UDim2.fromOffset(left, 0),
							Size = UDim2.new(0, right - left, 1, 0),
							BorderSizePixel = 0,
							-- It lights through white.
							BackgroundColor3 = function()
								local on = lit()
								if on <= 0 then return Parts.BAR_TRACK end
								return Palette.White:Lerp(Palette.Gold, on)
							end,
							ZIndex = 5,
							create("UICorner")({ CornerRadius = UDim.new(0, 2) }),
						})
					end
					return pips
				end)
			end,
		}),
	})
end

-- `lock` is the picked mission's (Parts.MissionLock).
function Foot.Build(
	state: Types.TLobbyState,
	actions: Types.TLobbyActions,
	elapsed: () -> number,
	lock: Parts.TMissionLock
): { Instance }
	local mission = derive(function(): TData.TMission
		return Parts.PickedMission(state)
	end)
	local mode = derive(function(): TMode
		if not state.IsHost() then return "Guest" end
		if not lock.IsLocked() then return "Create" end
		local standing = Parts.Standing(state)
		local shut = MissionsCore.LockOf(mission(), standing)
		-- Open, its padlock still to give: as it was before.
		if not shut then return if standing.Bought[mission().Name] then "Buy" else "Level" end
		return if MissionsCore.PriceFor(mission(), standing) then "Buy" else shut
	end)
	local isLive = derive(function(): boolean
		return mode() == "Create"
	end)
	local isBuy = derive(function(): boolean
		return mode() == "Buy"
	end)
	local hand = Hand.React("Operate", function(): boolean
		return isLive() or isBuy() or mode() == "Story"
	end)
	local dealt = Parts.Dealt(state, elapsed, ScreenMotion.Deal(0.05, Gesture.ROW))
	local word = derive(function(): string
		local now = mode()
		if now == "Guest" then return Translate.T("HOST IS PICKING") end
		if now == "Buy" then return Translate.T("UNLOCK NOW") end
		if now == "Soon" then return Translate.T("COMING SOON") end
		local gate = MissionsCore.GateOf(mission())
		if now == "Story" and gate then return Parts.GateWord(state, gate) end
		return Translate.F("LEVEL {level}", { level = mission().Level })
	end)
	-- Asked and not answered yet. The server answers by moving the pad on (or with Roblox's dialog), so a press it turned
	-- down is let go after a while rather than holding the slab in.
	local isPending = derive(function(): boolean
		local askedAt = math.max(state.CreatedAt(), state.BuyAskedAt())
		return state.IsChoosing() and state.Now() - askedAt < Gesture.PENDING
	end)
	local idle = derive(function(): number
		if not (isLive() or isBuy()) or isPending() then return 1 end
		return Progress(state.Now(), state.PartyCallAt(), Gesture.SHEEN)
	end)
	-- CREATE has just come of an unlock: when the slab is lit (-math.huge on any other page), and its sound.
	local readyAt = derive(function(): number
		return if lock.HasPopped() then lock.PoppedAt() + Parts.MissionUnlock.READY_AT else -math.huge
	end)
	Parts.OnChange(
		derive(function(): boolean
			return lock.HasPopped() and lock.Since() >= Parts.MissionUnlock.READY_AT
		end),
		function(isReady: boolean)
			if isReady then uiSounds.Play("Deal") end
		end
	)
	local litAt = derive(function(): number
		return math.max(state.CreatedAt(), readyAt())
	end)
	local flash = Parts.Since(state, litAt, Gesture.FLASH)
	-- The gold goes over to green in the white of the padlock going.
	local turning = Parts.Since(state, function(): number
		return if lock.HasPopped() then lock.PoppedAt() else -math.huge
	end, Gesture.FLASH)
	local white = derive(function(): number
		local lit = if flash() > 0 then Gesture.FLASH_PEAK * (1 - Motion.Out(flash())) else 0
		return math.max(lit, 1 - Motion.Out(turning()))
	end)
	local ringed = Parts.Since(state, litAt, Gesture.RING)
	local refused = Parts.Since(state, state.PartyRefusedAt, Gesture.REFUSED)
	local shake = derive(function(): number
		return math.round(Gesture.REFUSED_SHAKE * Motion.Shake(refused(), state.PartyRefusedAt()))
	end)
	-- The whole width (0), or its right part with the level beside it (1).
	local split = Hand.Spring(function(): number
		return if isBuy() then 1 else 0
	end, Gesture.SPLIT_PERIOD, Gesture.SPLIT_DAMPING)
	local kind = derive(function(): string
		return if isLive() then "Go" elseif isBuy() then "Gold" else "Off"
	end)
	local wordColor = function(): Color3
		if isLive() then return Palette.Green end
		return if isBuy() then Palette.Gold else Palette.Lavender
	end
	local size = Layout.SIZE
	local right = Layout.PLACE.X + size.X
	local middle = Layout.PLACE.Y + size.Y / 2
	local width = derive(function(): number
		return math.round(size.X - (Layout.LEVEL_SIZE.X + Layout.LEVEL_GAP) * split())
	end)
	local price = derive(function(): number
		local robux = MissionsCore.ROBUX[mission().Name]
		return if robux then robux.Price else 0
	end)

	local button = Components.Button({
		Name = "Create",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = function()
			return UDim2.fromOffset(right - width() / 2 + shake(), middle)
		end,
		Size = function()
			return UDim2.fromOffset(width(), size.Y)
		end,
		BackgroundTransparency = 1,
		ZIndex = 4,
		Activated = function()
			if isPending() then return end
			hand.Commit()
			local now = mode()
			local gate = MissionsCore.GateOf(mission())
			if now == "Buy" then
				actions.BuyMission()
			elseif now == "Story" and gate then
				actions.PickMission(gate.Id)
			else
				actions.StartParty()
			end
		end,
		hand.Events,
		create("UIScale")({
			Scale = function()
				local handScale = 1 + (hand.Scale() - 1) * Gesture.REACH
				local wind = if isPending() then 1 - Gesture.WIND else 1
				local lit = 1
					+ Gesture.READY_GROW * (if flash() > 0 and flash() < 1 then 1 - Motion.Out(flash()) else 0)
				return dealt() * handScale * wind * lit
			end,
		}),
		Components.Slab({
			Kind = kind,
			Brackets = true,
			GlowTransparency = function()
				return 0.6 - 0.3 * hand.Light()
			end,
		}, {
			Name = "Slab",
			Size = UDim2.fromScale(1, 1),
			Hand.WashLayer(hand, 3, 3),
			Components.Sheen(Hand.Sheen(hand, idle), 3, size.X / size.Y),
			create("Frame")({
				Name = "Flash",
				Size = UDim2.fromScale(1, 1),
				BackgroundColor3 = Palette.White,
				BorderSizePixel = 0,
				Visible = function()
					return white() > 0
				end,
				BackgroundTransparency = function()
					return 1 - white()
				end,
				ZIndex = 5,
				create("UICorner")({ CornerRadius = UDim.new(0, 3) }),
			}),
			create("Frame")({
				Name = "Word",
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(0.5, 0.5),
				AutomaticSize = Enum.AutomaticSize.X,
				Size = UDim2.fromOffset(0, Layout.TEXT),
				BackgroundTransparency = 1,
				ZIndex = 6,
				create("UIListLayout")({
					FillDirection = Enum.FillDirection.Horizontal,
					VerticalAlignment = Enum.VerticalAlignment.Center,
					SortOrder = Enum.SortOrder.LayoutOrder,
					Padding = UDim.new(0, 14),
				}),
				Lettered.Picture({
					Picture = EIcons.Lock,
					Longest = Layout.ARROW,
					LetterSize = Layout.CLOSED_TEXT,
					Color = wordColor,
					LayoutOrder = 1,
					Visible = function()
						return not isLive() and not isBuy() and state.IsHost()
					end,
					ZIndex = 6,
				}),
				Lettered.Tracked({
					Text = "CREATE",
					Size = Layout.TEXT,
					Tracking = Layout.TRACKING,
					Color = wordColor,
					LayoutOrder = 2,
					Visible = isLive,
					ZIndex = 6,
				}),
				Lettered.Words({
					Name = "Closed",
					Text = word,
					IsVerbatim = true,
					Size = Layout.CLOSED_TEXT,
					MaxWidth = Layout.CLOSED_WIDTH,
					Color = wordColor,
					LayoutOrder = 2,
					Visible = function()
						return not isLive() and not isBuy()
					end,
					ZIndex = 6,
				}),
				Lettered.Words({
					Name = "Unlock",
					Text = word,
					IsVerbatim = true,
					Size = Layout.UNLOCK_TEXT,
					MaxWidth = Layout.UNLOCK_WIDTH,
					Color = wordColor,
					LayoutOrder = 2,
					Visible = isBuy,
					ZIndex = 6,
				}),
				Lettered.Picture({
					Name = "Robux",
					Picture = "Robux",
					Longest = Layout.ARROW,
					LetterSize = Layout.CLOSED_TEXT,
					Color = wordColor,
					LayoutOrder = 3,
					Visible = isBuy,
					ZIndex = 6,
				}),
				Lettered.Words({
					Name = "Price",
					Text = function()
						return Components.Commas(price())
					end,
					IsVerbatim = true,
					Size = Layout.CLOSED_TEXT,
					Color = wordColor,
					LayoutOrder = 4,
					Visible = isBuy,
					ZIndex = 6,
				}),
				-- The arrow leans on toward where the party goes under the hand.
				create("Frame")({
					LayoutOrder = 5,
					Size = UDim2.fromOffset(Layout.ARROW + 8, Layout.ARROW),
					BackgroundTransparency = 1,
					Visible = isLive,
					Lettered.Picture({
						Picture = EIcons.Arrow,
						Longest = Layout.ARROW,
						LetterSize = Layout.TEXT,
						Color = wordColor,
						IsLetter = true,
						AnchorPoint = Vector2.new(0, 0.5),
						Position = function()
							return UDim2.new(0, math.round(6 * hand.Rise()), 0.5, 0)
						end,
						ZIndex = 6,
					}),
				}),
			}),
		}),
	}) :: TextButton

	-- One ring, growing off the slab by pixels at one weight as the press goes through, or as CREATE comes of an unlock.
	local ring = create("Frame")({
		Name = "Ring",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromOffset(Layout.PLACE.X + size.X / 2, middle),
		Size = function()
			local grow = math.round(Gesture.RING_GROW * Motion.Decelerate(ringed()))
			return UDim2.fromOffset(size.X + 2 * grow, size.Y + 2 * grow)
		end,
		BackgroundTransparency = 1,
		Visible = function()
			return ringed() > 0 and ringed() < 1
		end,
		ZIndex = 3,
		create("UICorner")({ CornerRadius = UDim.new(0, 8) }),
		create("UIStroke")({
			Color = Palette.Green,
			Thickness = 3,
			Transparency = ringed,
		}),
	})

	return {
		levelPlate(state, mission, split, dealt),
		button,
		ring,
	}
end

return Foot

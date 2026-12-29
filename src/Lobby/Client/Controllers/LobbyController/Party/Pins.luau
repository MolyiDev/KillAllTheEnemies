--!nonstrict
-- The missions on the planet (MissionMapController says where each stands): a badge a mission on a stem from its place, with
-- its picture and its word; picked, it grows into its colour and its brackets close; round the back, it waits on the
-- globe's rim pointing over the edge. One not open yet stands darkened behind its padlock, and can be pressed to read;
-- as it unlocks on its page the badge's own padlock gives with it, and the badge takes the hit.
-- Over them the friends' votes: each one's head flies from its seat onto the badge it votes for and hops over when they
-- change their mind; with everybody's on one they turn gold. The host sees them and picks. As the party is made,
-- corners fly in from far out onto the outline of the mission's badge, which takes the hit and goes.
--
-- A ScreenGui of its own: while the globe moves every badge is written each frame, and nothing beside them is laid out
-- again for it. Its empty part takes the hand that turns the globe.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local vide = require(ReplicatedStorage.Packages.vide)
local Components = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Components)
local Hand = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Hand)
local Motion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Motion)
local Theme = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Theme)
local UiClock = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.UiClock)
local MissionsCore = require(ReplicatedStorage.GlobalShared.Core.MissionsCore)
local PadsCore = require(ReplicatedStorage.Shared.Core.PadsCore)
local Parts = require(script.Parent.Parts)
local Seats = require(script.Parent.Seats)
local padlock = require(script.Parent.Parent.Parent.Parent.Utils.padlock)
local Types = require(script.Parent.Parent.Types)
local TData = require(ReplicatedStorage.Types.TData)

local create = vide.create
local derive = vide.derive
local source = vide.source
local Palette = Theme.Palette
local Progress = Motion.Progress

-- Px at 1080.
local Layout = table.freeze({
	DESIGN = Vector2.new(1920, 1080),
	BADGE = 104,
	PICTURE = 118,
	WORD = 29,
	WORD_TEXT = 22,
	LOCK = 52,
	POINTER = 34,
	STEM = 4,
	-- A vote's head, its room over a badge, and how close to the screen's left edge a badge is before its heads stand
	-- to the right of it.
	CHIP = 50,
	CHIP_GAP = 6,
	CHIP_LIFT = 12,
	EDGE = 300,
	EDGE_SHIFT = 34,
	-- The party made: how wide the corners come in from (they end on the badge's own outline), and their legs and line.
	LOCK_FROM = 525,
	LOCK_LEG = 40,
	LOCK_LINE = 4,
})
local Timing = table.freeze({
	-- The first badge comes up this long after the screen's start, each STAGGER after the one before: its stem, then it.
	BORN = 0.15,
	STAGGER = 0.09,
	STEM = 0.34,
	GROW_DELAY = 0.1,
	GROW = 0.32,
	RING = 0.5,
	RING_GROW = 44,
	PICK_PERIOD = 0.34,
	PICK_DAMPING = 0.72,
	PICK_SIZE = 0.18,
	PICK_PUNCH = 0.2,
	REFUSED = 0.35,
	-- The party made: the rest go at once; the corners land on the picked one, melt into its outline, and it goes with
	-- them before the dark is full (MissionMapController's LOCK and viewDark).
	GO = 0.22,
	LOCK_DELAY = 0.04,
	LOCK = 0.3,
	LOCK_MELT = 0.16,
	GO_PICKED = 0.48,
	-- A vote: the flight, how high it bends, the ring and squash as it lands.
	FLY = 0.5,
	FLY_LIFT = 110,
	LAND = 0.45,
	AGREE_STAGGER = 0.06,
})

local Pins = {}

local NOWHERE: Types.TMapPin = table.freeze({
	Place = Vector2.zero,
	Way = Vector2.xAxis,
	Badge = Vector2.zero,
	Hidden = 1,
})

local function badge(
	state: Types.TLobbyState,
	actions: Types.TLobbyActions,
	index: number,
	mission: TData.TMission,
	made: () -> number,
	chosen: () -> number
): { any }
	local accent = mission.Accent
	local pin = function(): Types.TMapPin
		return state.MapPins()[index] or NOWHERE
	end
	local isPicked = derive(function(): boolean
		return chosen() == mission.Id
	end)
	local lock = Parts.MissionLock(state, function(): number
		return mission.Id
	end)
	local isLocked = lock.IsLocked
	local since = derive(function(): number
		return state.Now() - state.ChoosingAt() - Timing.BORN - Timing.STAGGER * (index - 1)
	end)
	local isUp = derive(function(): boolean
		return state.MapPins()[index] ~= nil
	end)
	local stood = derive(function(): number
		if not state.IsChoosing() then return 1 end
		return Motion.Decelerate(Progress(since(), 0, Timing.STEM))
	end)
	local grown = derive(function(): number
		if not state.IsChoosing() then return 1 end
		return Motion.Decelerate(Progress(since(), Timing.GROW_DELAY, Timing.GROW))
	end)
	local away = derive(function(): number
		if state.IsChoosing() then return 1 end
		local delay = if isPicked() then Timing.GO_PICKED else 0
		return 1 - Motion.Accelerate(Progress(made(), delay, Timing.GO))
	end)
	local hidden = derive(function(): number
		return pin().Hidden
	end)
	-- Hand's: a bare spring heading back to 0 never settles.
	local rise = Hand.Spring(function(): number
		return if isPicked() then 1 else 0
	end, Timing.PICK_PERIOD, Timing.PICK_DAMPING)
	local punch, strike = Hand.Kick(Timing.PICK_PERIOD, 0.5)
	local hand = Hand.React("Take", function(): boolean
		return not isPicked()
	end)
	local ringAt = source(-math.huge)
	local function hit(isNow: boolean)
		if not isNow then return end
		strike(Timing.PICK_PUNCH)
		ringAt(UiClock.Now())
	end
	Parts.OnChange(isPicked, hit)
	Parts.OnChange(lock.HasPopped, hit)
	-- The corners coming in on it as the party is made (0 to 1), and the hit as they land.
	local locking = derive(function(): number
		return if isPicked() then Progress(made(), Timing.LOCK_DELAY, Timing.LOCK) else 0
	end)
	Parts.OnChange(
		derive(function(): boolean
			return locking() >= 1
		end),
		hit
	)
	local ringed = derive(function(): number
		local at = if state.IsChoosing() then math.max(ringAt(), state.ChoosingAt() + Timing.BORN) else ringAt()
		return Progress(state.Now(), at, Timing.RING)
	end)
	local size = derive(function(): number
		local base = grown() * away() * (1 - 0.14 * hidden()) * (1 + Timing.PICK_SIZE * rise())
		return math.max(base * hand.Scale() * (1 + punch()), 0)
	end)
	-- The host's own pick, on the map of the friends choosing with them.
	local isHosts = derive(function(): boolean
		if state.IsHost() or not state.IsChoosing() then return false end
		local pad = state.Pads[state.CurrentPad()]
		return pad ~= nil and pad.Mission() == mission.Id
	end)

	local stem = create("Frame")({
		Name = `Stem{mission.Name}`,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = function()
			local at = pin()
			local top = at.Place:Lerp(at.Badge, stood())
			local middle = (top + at.Place) / 2
			return UDim2.fromOffset(middle.X, middle.Y)
		end,
		Size = function()
			local at = pin()
			return UDim2.fromOffset(Layout.STEM, (at.Badge - at.Place).Magnitude * stood())
		end,
		Rotation = function()
			local way = pin().Badge - pin().Place
			return math.deg(math.atan2(way.Y, way.X)) + 90
		end,
		BackgroundColor3 = accent:Lerp(Palette.White, 0.35),
		BackgroundTransparency = function()
			return 1 - (1 - hidden()) ^ 2 * away()
		end,
		Visible = function()
			return isUp() and stood() > 0 and hidden() < 0.98 and away() > 0
		end,
		BorderSizePixel = 0,
		ZIndex = 1,
		create("UIGradient")({
			Rotation = 90,
			Transparency = NumberSequence.new(0, 0.45),
		}),
	})

	local button = Components.Button({
		Name = `Pin{mission.Name}`,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = function()
			local at = pin()
			local place = at.Place:Lerp(at.Badge, stood())
			return UDim2.fromOffset(place.X, place.Y)
		end,
		Size = UDim2.fromOffset(Layout.BADGE, Layout.BADGE),
		BackgroundTransparency = 1,
		Visible = function()
			return isUp() and size() > 0.05
		end,
		Interactable = state.IsChoosing,
		ZIndex = function()
			return if isPicked() then 4 else 2
		end,
		Activated = function()
			hand.Commit()
			actions.PickMission(mission.Id)
		end,
		hand.Events,
		create("UIScale")({ Scale = size }),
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
				return ringed() > 0 and ringed() < 1
			end,
			ZIndex = 1,
			create("UICorner")({ CornerRadius = UDim.new(0, 6) }),
			create("UIStroke")({ Color = accent, Thickness = 3, Transparency = ringed }),
		}),
		-- Round the back: it points over the edge at where it went.
		Components.Pointer({
			Accent = accent,
			Size = Layout.POINTER,
			Light = 0.3,
			Degrees = function()
				local way = pin().Way
				return math.deg(math.atan2(-way.Y, way.X))
			end,
		}, {
			Position = function()
				local way = pin().Way
				local flat = Vector2.new(way.X, -way.Y)
				if flat.Magnitude < 1e-3 then return UDim2.fromScale(0.5, 0.5) end
				flat = flat.Unit
				local reach = (Layout.BADGE / 2 - 4) / math.max(math.abs(flat.X), math.abs(flat.Y))
				return UDim2.new(0.5, flat.X * reach, 0.5, flat.Y * reach)
			end,
			Visible = function()
				return hidden() > 0.6
			end,
			ZIndex = 1,
		}),
		Components.DarkPlate({
			Glow = accent,
			GlowTransparency = function()
				return 0.72 - 0.3 * hand.Light()
			end,
		}, { Name = "Plate", Size = UDim2.fromScale(1, 1), ZIndex = 2, Hand.WashLayer(hand, 4, 2) }),
		create("Frame")({
			Name = "Lit",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			Visible = function()
				return rise() > 0.03
			end,
			ZIndex = 3,
			create("UIScale")({
				Scale = function()
					return math.clamp(rise(), 0, 1)
				end,
			}),
			Components.FlatSlab({
				Face = accent:Lerp(Color3.new(0.1, 0, 0.2), 0.22),
				GlowTransparency = 0.25,
			}, { Size = UDim2.fromScale(1, 1), ZIndex = 3 }),
			create("Frame")({
				Name = "Shut",
				Size = UDim2.fromScale(1, 1),
				BackgroundColor3 = Color3.fromRGB(12, 8, 26),
				BackgroundTransparency = 0.4,
				BorderSizePixel = 0,
				Visible = isLocked,
				ZIndex = 4,
				create("UICorner")({ CornerRadius = UDim.new(0, 3) }),
			}),
		}),
		create("Frame")({
			Name = "Corners",
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			ZIndex = 3,
			Components.Brackets(hand.Rise, function()
				return 0.6 - 0.3 * hand.Light()
			end, 14, isPicked),
		}),
		-- On the badge, so they stand round it wherever it is, take its hit and go with it. Never closed into an outline of
		-- their own: they end on the badge's.
		create("Frame")({
			Name = "Lock",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = function()
				local open = (Layout.LOCK_FROM - Layout.BADGE) * (1 - Motion.Decelerate(locking()))
				return UDim2.fromOffset(Layout.BADGE + math.round(open), Layout.BADGE + math.round(open))
			end,
			BackgroundTransparency = 1,
			Visible = function()
				return locking() > 0
			end,
			-- Over the picture, under the word.
			ZIndex = 6,
			-- As far off the badge as its closed outline stands.
			Components.Brackets(function(): number
				return 1
			end, function(): number
				local melted = Progress(made(), Timing.LOCK_DELAY + Timing.LOCK, Timing.LOCK_MELT)
				return 1 - Progress(locking(), 0, 0.4) * (1 - melted)
			end, Layout.LOCK_LEG, nil, Layout.LOCK_LINE),
		}),
		create("ImageLabel")({
			Name = "Picture",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.new(0.5, 0, 0.5, -3),
			Size = function()
				local grow = Layout.PICTURE * (1 + 0.16 * rise())
				return UDim2.fromOffset(grow, grow)
			end,
			BackgroundTransparency = 1,
			Image = mission.Picture,
			ImageColor3 = function()
				return if isLocked() then Parts.LOCKED else Palette.White
			end,
			ZIndex = 5,
		}),
		padlock.Build({
			Unlocking = lock.Unlocking,
			At = Vector2.new(Layout.BADGE / 2, Layout.BADGE / 2 - 6),
			Longest = Layout.LOCK,
			ZIndex = 6,
		}),
		create("Frame")({
			Name = "Flash",
			Size = UDim2.fromScale(1, 1),
			BackgroundColor3 = Palette.White,
			BorderSizePixel = 0,
			Visible = function()
				return ringed() > 0 and ringed() < 0.6
			end,
			BackgroundTransparency = function()
				return 0.35 + 0.65 * math.min(ringed() / 0.6, 1)
			end,
			ZIndex = 6,
			create("UICorner")({ CornerRadius = UDim.new(0, 3) }),
		}),
		Components.Tag({
			Accent = accent,
			Text = mission.Short,
			Height = Layout.WORD,
			TextSize = Layout.WORD_TEXT,
			IsInk = mission.Name ~= "Crystals",
			Transparency = derive(function(): number
				return math.clamp(hidden() * 2, 0, 1)
			end),
		}, {
			Name = "Word",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.new(0.5, 0, 1, 4),
			ZIndex = 7,
		}),
		Components.Tag(
			{ Accent = Palette.Gold, Text = "HOST", Height = Layout.WORD, TextSize = Layout.WORD_TEXT, IsInk = true },
			{
				Name = "Host",
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.new(0.5, 0, 0, -4),
				Visible = isHosts,
				ZIndex = 8,
			}
		),
	})

	return { stem, button }
end

-- Member `slot`'s vote: their head on the badge it is for.
local function vote(
	state: Types.TLobbyState,
	slot: number,
	made: () -> number,
	isAgreed: () -> boolean,
	agreedAt: () -> number
): any
	local member = derive(function(): Types.TPartyMember?
		local current = state.Members()[slot]
		return if current and current.Vote ~= 0 then current else nil
	end)
	-- Its place among the heads on its badge, from their middle.
	local lane = Hand.Spring(function(): number
		local mine = member()
		if not mine then return 0 end
		local before, count = 0, 0
		for index, other in state.Members() do
			if other.Vote ~= mine.Vote then continue end
			count += 1
			if index < slot then
				before += 1
			end
		end
		return before - (count - 1) / 2
	end, 0.3, 0.8)
	local function perch(id: number): Vector2
		for index, mission in MissionsCore.LIST do
			if mission.Id ~= id then continue end
			local at = state.MapPins()[index] or NOWHERE
			local grow = (1 - 0.24 * at.Hidden) * (if state.PickMission() == id then 1 + Timing.PICK_SIZE else 1)
			local aside = Layout.EDGE_SHIFT * math.clamp((Layout.EDGE - at.Badge.X) / 60, 0, 1)
			return at.Badge
				+ Vector2.new(
					aside + lane() * (Layout.CHIP + Layout.CHIP_GAP),
					-Layout.BADGE / 2 * grow - Layout.CHIP / 2 - Layout.CHIP_LIFT
				)
		end
		return Seats.At(slot)
	end
	local flown = derive(function(): number
		local mine = member()
		return if mine then Progress(state.Now(), mine.VotedAt, Timing.FLY) else 0
	end)
	local landed = derive(function(): number
		local mine = member()
		return if mine then Progress(state.Now(), mine.VotedAt, Timing.LAND, Timing.FLY - 0.02) else 0
	end)
	local agreed = derive(function(): number
		return Progress(state.Now(), agreedAt(), 0.5)
	end)
	local place = function(): Vector2
		local mine = member()
		if not mine then return Seats.At(slot) end
		local from = if mine.VoteFrom ~= 0 then perch(mine.VoteFrom) else Seats.At(slot)
		local u = flown()
		u = u * u * (3 - 2 * u)
		return from:Lerp(perch(mine.Vote), u) - Vector2.new(0, Timing.FLY_LIFT * math.sin(math.pi * u))
	end

	return create("Frame")({
		Name = `Vote{slot}`,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = function()
			local at = place()
			return UDim2.fromOffset(at.X, at.Y)
		end,
		Size = UDim2.fromOffset(Layout.CHIP, Layout.CHIP),
		BackgroundTransparency = 1,
		Visible = function()
			return member() ~= nil and (state.IsChoosing() or made() < Timing.GO)
		end,
		ZIndex = 8,
		create("UIScale")({
			Scale = function()
				local strike = math.max(0, 1 - landed() * 2.2)
				local squash = if landed() > 0 and landed() < 1 then 0.28 * strike * strike else 0
				local all = 0.22 * Motion.Bump(Progress(state.Now(), agreedAt(), 0.4, Timing.AGREE_STAGGER * slot))
				local gone = if state.IsChoosing() then 0 else Motion.Accelerate(Progress(made(), 0, Timing.GO))
				return (1 + 0.45 * math.sin(math.pi * flown()) - squash + all) * (1 - gone)
			end,
		}),
		create("Frame")({
			Name = "Ring",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = function()
				local t = if isAgreed() and agreed() < 1 then agreed() else landed()
				local grow = 2 * math.round(26 * Motion.Decelerate(t))
				return UDim2.new(1, grow, 1, grow)
			end,
			BackgroundTransparency = 1,
			Visible = function()
				return (landed() > 0 and landed() < 1) or (isAgreed() and agreed() < 1)
			end,
			create("UICorner")({ CornerRadius = UDim.new(0, 6) }),
			create("UIStroke")({
				Color = function()
					return if isAgreed() then Palette.Gold else Palette.White
				end,
				Thickness = 3,
				Transparency = function()
					return if isAgreed() and agreed() < 1 then agreed() else landed()
				end,
			}),
		}),
		Components.Slab({
			Kind = derive(function(): string
				return if isAgreed() then "Gold" else "Pink"
			end),
		}, {
			Size = UDim2.fromScale(1, 1),
			ZIndex = 8,
			Seats.Head(function(): number
				local mine = member()
				return if mine then mine.UserId else 0
			end, 6),
		}),
	})
end

function Pins.Build(state: Types.TLobbyState, actions: Types.TLobbyActions): ScreenGui
	-- Seconds since the party was made (0 until it is), and the mission picked: the host's, once it is made.
	local isMade = derive(function(): boolean
		return not state.IsChoosing() and state.CurrentPad() ~= 0
	end)
	local made = derive(function(): number
		return if isMade() then math.min(state.Now() - state.ChoosingAt(), 2) else 0
	end)
	local chosen = derive(function(): number
		local pad = if isMade() then state.Pads[state.CurrentPad()] else nil
		return if pad then pad.Mission() else state.PickMission()
	end)
	-- Everybody but the host is on one badge.
	local isAgreed = derive(function(): boolean
		local members = state.Members()
		local first = members[2]
		if not first or first.Vote == 0 then return false end
		local last = 0
		for index = 2, #members do
			if members[index].Vote ~= first.Vote then return false end
			last = math.max(last, members[index].VotedAt)
		end
		return state.Now() >= last + Timing.FLY
	end)
	local agreedAt = source(-math.huge)
	Parts.OnChange(isAgreed, function(isNow: boolean)
		agreedAt(if isNow then UiClock.Now() else -math.huge)
	end)

	local pieces = {}
	for index, mission in MissionsCore.LIST do
		pieces[index] = badge(state, actions, index, mission, made, chosen)
	end
	local votes = {}
	for slot = 2, PadsCore.MAX_PLAYERS do
		votes[slot - 1] = vote(state, slot, made, isAgreed, agreedAt)
	end

	return create("ScreenGui")({
		Name = "PartyPins",
		ResetOnSpawn = false,
		IgnoreGuiInset = true,
		ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		-- Over the globe and under the dark (viewDark, 3): the badges go dark with the planet they stand on, and are
		-- there for exactly as long as it is (MissionMapController's pins).
		DisplayOrder = 2,
		Enabled = derive(function(): boolean
			return #state.MapPins() > 0
		end),
		create("Frame")({
			Name = "Root",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromOffset(Layout.DESIGN.X, Layout.DESIGN.Y),
			BackgroundTransparency = 1,
			create("UIScale")({ Scale = state.PageScale }),
			-- Past the screen's edges whatever its shape: the hand that turns the globe. It also frees the mouse.
			create("TextButton")({
				Name = "Sky",
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(0.5, 0.5),
				Size = UDim2.fromScale(4, 4),
				BackgroundTransparency = 1,
				AutoButtonColor = false,
				Selectable = false,
				Modal = true,
				Text = "",
				ZIndex = 0,
				InputBegan = function(input: InputObject)
					local kind = input.UserInputType
					if kind ~= Enum.UserInputType.MouseButton1 and kind ~= Enum.UserInputType.Touch then return end
					actions.GrabMap(input)
				end,
			}),
			pieces,
			votes,
		}),
	})
end

return Pins

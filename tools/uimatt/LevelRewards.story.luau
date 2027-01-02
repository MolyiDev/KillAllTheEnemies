-- The lobby's level rewards screen with a fixed state, for rur:
--   rur-native render --headless --offline --rojo <lobby.project.json without its comments> \
--     --story tools/uimatt/LevelRewards.story.luau --viewport 1920x1080 --scale 1 --background 40,40,60 --time 2.5 \
--     --controls '{"Moment": "Rest"}' --dir <out>
-- Moment: Rest (level 23 at 40%, the free row claimed to 15, the premium row shut: 8 free rewards wait, 22 premium ones
-- behind UNLOCK), Enter (the screen opening 0.2 s in: the rows dealt, the road filling to level 23, the nodes lighting,
-- the CLAIMs growing in), ClaimAll (CLAIM ALL pressed 1.8 s in: the wind-up, then the cascade down the road with its
-- Gems thrown at where the HUD's pill would be), FarClaim (level 412 with 32 free rewards waiting: 14 strike as the
-- scroll rides them, the rest with the last), CaughtUp (the free row all claimed: CLAIM ALL PREMIUM, and the XP bar on
-- level 24), Unlock (the pass bought 1.8 s in: PREMIUM rings, the locks come off one
-- after another and their CLAIMs grow in), Premium (the pass owned, both rows claimed to 20 of 23), Far (level 412, to
-- show the road builds only what is in view), Refused (UNLOCK pressed with no pass made yet: it shakes), Close (shutting
-- 1.8 s in), Waiting (LV 4 while 1,255 XP waits in ORDERS), Snack (level 16 with 15's Gems and BOX SNACK waiting, the
-- premium row shut), SnackPremium (the same with the pass), SnackClaim (CLAIM ALL pressed on it), Slots (level 22: 20's
-- brew and shards waiting, 24's spin and 25's emote slot to come), SlotsPremium (the same with the pass), PotionSlot
-- (level 150 reached), Road (level 246: the Dragon's own row coming up), Prize (level 250 reached, its Dragon waiting), PrizeOwned (the
-- same, the Dragon theirs already: its Gems), PrizeClaimed (level 252, claimed), PrizeReveal (250's CLAIM pressed 1.8 s in: the card
-- strikes, the Dragon is revealed and waits over EQUIP and AWESOME!), for `rur-native sequence`. The group-owned images 403 offline, so they are swapped for the local
-- PNGs they were made from.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterPlayer = game:GetService("StarterPlayer")
local vide = require(ReplicatedStorage.Packages.vide)
local BakedLooks = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.BakedLooks)
local Icons = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Icons)
local GemPayout = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.GemPayout)
local PrizesCore = require(ReplicatedStorage.GlobalShared.Core.PrizesCore)
local LevelRewardsCore = require(ReplicatedStorage.Shared.Core.LevelRewardsCore)
local RevealScreen = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.RevealScreen)
local weaponReveal = require(StarterPlayer.StarterPlayerScripts.Client.Utils.weaponReveal)
local Parts = require(StarterPlayer.StarterPlayerScripts.Client.Controllers.LevelRewardsController.Parts)
local Screen = require(StarterPlayer.StarterPlayerScripts.Client.Controllers.LevelRewardsController.Screen)

local source = vide.source
local create = vide.create

local ROOT = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/ui/hud/"
local SWAPS = {
	[Icons.Pictures.Gem.Image] = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/ui/rendered/Pictures1.png",
	[Icons.Pictures.Potion.Image] = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/ui/rendered/Pictures2.png",
	[Icons.Pictures.Pointer.Image] = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/ui/rendered/Pictures3.png",
	[Icons.Pictures.UpArrow.Image] = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/ui/rendered/Pictures4.png",
	[Icons.Pictures.SurvivorVest.Image] = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/ui/rendered/Pictures5.png",
	[Icons.Pictures.BossSigil.Image] = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/ui/rendered/Pictures6.png",
	[Icons.Pictures.PassiveDoom.Image] = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/ui/rendered/Pictures7.png",
	[Icons.Pictures.AuraLichWhite.Image] = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/ui/rendered/Pictures8.png",
	[Icons.Pictures.WaveTally.Image] = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/ui/rendered/Pictures9.png",
	[Icons.Pictures.MeteorCrystal.Image] = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/ui/rendered/Pictures10.png",
	[Icons.Pictures.RelicGolemPebble.Image] = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/ui/rendered/Pictures11.png",
	[Icons.Pictures.RelicHuntersTally.Image] = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/ui/rendered/Pictures12.png",
	[Icons.Pictures.WeaponBoombox.Image] = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/ui/rendered/Pictures13.png",
	[Icons.Pictures.WeaponLaserCannon.Image] = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/ui/rendered/Pictures14.png",
	[Icons.Pictures.WeaponUmp45.Image] = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/ui/rendered/Pictures15.png",
	[Icons.Pictures.PassiveSceneStoneHeart.Image] = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/ui/rendered/Pictures16.png",
	[Icons.Pictures.EnemySlammerSilhouette.Image] = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/ui/rendered/Pictures17.png",
	[Icons.Pictures.LookWitchHat.Image] = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/ui/rendered/Pictures18.png",
	[Icons.Pictures.Shard.Image] = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/ui/rendered/Pictures19.png",
	[Icons.Pictures.ShoppingBagWhite.Image] = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/ui/rendered/Pictures24.png",
	[Icons.Pictures.GearWhite.Image] = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/ui/rendered/Pictures25.png",
	[Icons.IMAGE] = ROOT .. "Icons.png",
	[Icons.PANEL_TEXTURE] = ROOT .. "PanelTexture.png",
}
for page, image in BakedLooks.Pages do
	SWAPS[image] = `file:///home/molyi/Projects/KillAllTheMonsters/Assets/ui/baked/BakedPage{page}.png`
end
for page, image in Icons.PICTURE_PAGES do
	SWAPS[image] = `file:///home/molyi/Projects/KillAllTheMonsters/Assets/ui/rendered/Pictures{page}.png`
end

local MOMENT_AT = 0.2
local LATE_AT = 1.8
local WIND_UP = 0.3
local CASCADE = 0.09
local SHOWN = 14
-- The HUD's Gems glyph, in his 1920 x 1080.
local PILL = Vector2.new(960 - 154 + 55, 44)

local function swapImages(root: Instance)
	local function swap(instance: Instance)
		if instance:IsA("ImageLabel") or instance:IsA("ImageButton") then
			local path = SWAPS[instance.Image]
			if path then instance.Image = path end
		end
	end

	for _, instance in root:GetDescendants() do
		swap(instance)
	end
	root.DescendantAdded:Connect(swap)
end

local function noop() end

return {
	vide = vide,
	controls = {
		Moment = {
			"Rest",
			"First",
			"Tenth",
			"Enter",
			"ClaimAll",
			"FarClaim",
			"CaughtUp",
			"Unlock",
			"Premium",
			"Far",
			"Refused",
			"Close",
			"Waiting",
			"Snack",
			"SnackPremium",
			"SnackClaim",
			"Slots",
			"SlotsPremium",
			"PotionSlot",
			"Road",
			"Prize",
			"PrizeOwned",
			"PrizeClaimed",
			"PrizeReveal",
		},
	},
	story = function(props)
		local moment = props.controls.Moment()
		local isPrize = moment == "Prize" or moment == "PrizeOwned" or moment == "PrizeReveal"
		local isClaim = moment == "PrizeReveal"
			or moment == "ClaimAll"
			or moment == "FarClaim"
			or moment == "SnackClaim"
		local isSnack = moment == "Snack" or moment == "SnackPremium" or moment == "SnackClaim"
		local isSlots = moment == "Slots" or moment == "SlotsPremium"
		local isLate = isClaim or moment == "Unlock" or moment == "Close"
		local at = os.clock() + (if isLate then LATE_AT else MOMENT_AT)
		local opensAt = if moment == "Enter" then os.clock() + MOMENT_AT else os.clock() - 5
		local isFar = moment == "Far" or moment == "FarClaim"
		-- First: a player at level 4, level 5 and the emote it brings next. Tenth: the same before level 10.
		local level = if isFar
			then 412
			elseif moment == "First" then 4
			elseif moment == "Tenth" then 9
			elseif moment == "Waiting" then 4
			elseif isSnack then 16
			elseif isSlots then 22
			elseif moment == "PotionSlot" then 150
			elseif moment == "Road" then 246
			elseif isPrize then 250
			elseif moment == "PrizeClaimed" then 252
			else 23
		local free = if moment == "Far"
			then 405
			elseif moment == "FarClaim" then 380
			elseif moment == "Premium" then 20
			elseif moment == "CaughtUp" then 23
			elseif moment == "First" then 3
			elseif moment == "Tenth" then 8
			elseif moment == "Waiting" then 1
			elseif isSnack then 13
			elseif isSlots then 19
			elseif moment == "PotionSlot" then 148
			elseif moment == "Road" then 246
			elseif isPrize then 249
			elseif moment == "PrizeClaimed" then 252
			else 15
		local premium = if moment == "Premium"
			then 20
			elseif moment == "SnackPremium" then 13
			elseif moment == "SlotsPremium" then 19
			else 1
		local hasPremium = moment == "Premium" or moment == "SnackPremium" or moment == "SlotsPremium"
		local roadFrom = Parts.RoadStart(level, free, premium, hasPremium)
		-- Where the road opens: the first reward waiting (the next level when none does), a row under the window's top.
		local landing = if free < level then free + 1 else level + 1
		local placed = {
			RoadFrom = function()
				return roadFrom
			end,
		}
		local top = math.max(Parts.RowTop(placed :: any, landing - 1) - Parts.Layout.ROW_TOP, 0)
		local dealFrom = math.max(Parts.LevelAt(placed :: any, top), roadFrom)

		local state = {
			Scale = source(1),
			Now = source(os.clock()),
			Pulse = source(os.clock()),
			IsOpen = source(true),
			ToggledAt = source(opensAt),
			OpenedAt = source(opensAt),
			RoadFrom = source(roadFrom),
			DealFrom = source(dealFrom),
			DealTo = source(Parts.LevelAt(placed :: any, top + 520)),
			Level = source(level),
			Xp = source(if moment == "Waiting" then 73 else 40),
			WaitingXp = source(if moment == "Waiting" then 1255 else 0),
			Free = source(free),
			Premium = source(premium),
			HasPremium = source(hasPremium),
			IsRestricted = source(false),
			OwnedClasses = source(
				(
						if moment == "PrizeOwned" or moment == "PrizeClaimed"
							then { [Parts.Goal.Class.Id] = true }
							else {}
					) :: { [number]: boolean }
			),
			RevealedLevel = source(0),
			ShownFrom = source(dealFrom - 1),
			ShownTo = source(dealFrom + 6),
			PendingRow = source(-1),
			PendingLevel = source(0),
			PressedAt = source(-math.huge),
			Strikes = source({ Free = {}, Premium = {} }),
			UnlockedAt = source(-math.huge),
			RefusedRow = source(0),
			RefusedLevel = source(0),
			RefusedAt = source(-math.huge),
		}

		local glyphs = { Free = {}, Premium = {} }
		local window = nil
		local payouts = {}
		for slot = 1, 4 do
			payouts[slot] = GemPayout.Build(state.Scale, function(): Vector2?
				return PILL
			end)
		end
		local actions = {
			Close = noop,
			Claim = noop,
			ClaimAll = noop,
			Unlock = noop,
			MarkGlyph = function(row, level, glyph)
				glyphs[row][level] = glyph
			end,
			MarkWindow = function(frame: ScrollingFrame)
				window = frame
				frame:GetPropertyChangedSignal("CanvasPosition"):Connect(function()
					local scroll = frame.CanvasPosition.Y
					state.ShownFrom(Parts.LevelAt(state, scroll) - 1)
					state.ShownTo(Parts.LevelAt(state, scroll + 520) + 1)
				end)
			end,
		}

		if moment == "Close" then
			task.delay(LATE_AT, function()
				state.IsOpen(false)
				state.ToggledAt(os.clock())
			end)
		end

		-- The CLAIM ALL's answer: the free row claimed to the level, the cards striking down the road.
		local strikes = {}
		local nextPayout = 0
		local isAnswered = false
		local isUnlocked = false
		local isRefused = false
		local followFrom = 0
		local followUntil = -math.huge
		RunService.Heartbeat:Connect(function()
			local now = os.clock()
			state.Now(now)
			state.Pulse(now)
			if isClaim and now >= at and state.PendingRow() < 0 and not isAnswered then
				state.PendingRow(0)
				state.PendingLevel(level)
				state.PressedAt(now)
			end
			if isClaim and now >= at + WIND_UP and not isAnswered then
				isAnswered = true
				-- As the controller's: the first SHOWN strike one after another, the rest with the last of them.
				local claimed = { Free = {}, Premium = {} }
				for claimedLevel = free + 1, level do
					local order = math.min(claimedLevel - free, SHOWN)
					local strikeAt = now + CASCADE * (order - 1)
					claimed.Free[claimedLevel] = strikeAt
					if claimedLevel - free <= SHOWN then
						table.insert(strikes, { At = strikeAt, Level = claimedLevel })
					end
				end
				followFrom = now
				followUntil = now + CASCADE * (SHOWN - 1) + 0.3
				state.Strikes(claimed)
				state.Free(level)
				state.PendingRow(-1)
				if moment == "PrizeReveal" then
					local class = Parts.Goal.Class
					task.delay(0.45, function()
						state.RevealedLevel(level)
						weaponReveal.Play(
							{ Name = class.Name, Rarity = class.Rarity, Icon = class.Icon, Kind = "Class" },
							glyphs.Free[level],
							function()
								state.RevealedLevel(0)
							end,
							{ Choice = { Equip = noop, OnAsking = noop } }
						)
					end)
				end
			end
			-- As the controller's follow: the card striking 55% down the window.
			local frame = window
			if frame and now < followUntil then
				local position = math.clamp((now - followFrom) / CASCADE, 0, math.min(level - free, SHOWN) - 1)
				local wanted = math.max(Parts.RowMiddle(state, free + 1 + position) - 0.55 * 520, 0)
				local current = frame.CanvasPosition.Y
				frame.CanvasPosition = Vector2.new(0, current + (wanted - current) * 0.2)
			end
			while strikes[1] and now >= strikes[1].At do
				local job = table.remove(strikes, 1)
				local glyph = glyphs.Free[job.Level]
				local reward = LevelRewardsCore.RewardAt(job.Level, "Free", false)
				local gems = PrizesCore.AmountOf(reward, "Gems")
				if glyph and window and gems > 0 then
					nextPayout = nextPayout % #payouts + 1
					local low = window.AbsolutePosition
					local high = low + window.AbsoluteWindowSize
					local middle = glyph.AbsolutePosition + glyph.AbsoluteSize / 2
					local from = Vector2.new(math.clamp(middle.X, low.X, high.X), math.clamp(middle.Y, low.Y, high.Y))
					payouts[nextPayout].Burst(from, gems, now, noop)
				end
			end
			if moment == "Unlock" and now >= at and not isUnlocked then
				isUnlocked = true
				-- One batch, as the controller's apply: the cards read the moment as the row opens.
				vide.batch(function()
					state.HasPremium(true)
					state.UnlockedAt(now)
				end)
			end
			if moment == "Refused" and now >= at and not isRefused then
				isRefused = true
				state.RefusedRow(3)
				state.RefusedAt(now)
			end
			for _, payout in payouts do
				payout.Step(now)
			end
		end)

		local layers = {}
		for slot, payout in payouts do
			layers[slot] = payout.Layer
		end
		local root = create("Frame")({
			Name = "Screen",
			BackgroundTransparency = 1,
			Size = UDim2.fromScale(1, 1),
			create("Frame")({
				Name = "Root",
				Size = UDim2.fromOffset(1920, 1080),
				BackgroundTransparency = 1,
				Screen.Build(state, actions),
			}),
			layers,
		})
		swapImages(root)
		RevealScreen.Host = root
		task.defer(function()
			local frame = window
			if frame then frame.CanvasPosition = Vector2.new(0, top) end
		end)

		return root
	end,
}

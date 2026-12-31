-- The lobby's daily rewards screen with a fixed state, for rur to render beside the designer's Daily Rewards render
-- (Assets/ui/UIMatt/renders/11_Daily_Rewards.png, the same renderer and background):
--   rur-native render --headless --offline --rojo <lobby.project.json without its comments> \
--     --story tools/uimatt/DailyRewards.story.luau --viewport 1920x1080 --scale 1 --background 40,40,60 --time 2 \
--     --controls '{"Moment": "Rest"}' --dir <out>
-- Moment: Rest (his state: day 1 claimed, day 2 waiting, week 1), Enter (the screen opening 0.2 s in), Claim (day 3
-- pressed 0.2 s in, answered 0.1 s later: the wind-up, the burst, the Gems flying to where the HUD's pill is, the
-- stamp, tomorrow's wink), Week (week 2 picked 0.2 s in), Prize (day 7 waiting, claimed 0.2 s in: the gun spins, then
-- the screen turns to week 2 and day 8 winks), Owned (day 7 waiting
-- with its gun owned already, so it pays Gems), Refused (day 5 pressed), Ahead (day 2 waiting, week 4 looked at), Focus (opened 0.2 s
-- in from the weapons screen's DAY 7 slab: day 7's card pings twice), Snack (day 5 waiting: its Gems and a BOX SNACK),
-- SnackClaim (it claimed 0.2 s in), Grand (day 28 waiting: the longest number), Second (day 2's gun claimed 0.2 s in),
-- SecondOwned (bought already, so Gems), SecondWeek (day 9 waiting: Gems and a spin), Fourth (day 25 waiting: Gems, a
-- brew and shards, and day 28's boss shards), FourthClaim (day 4 claimed 0.2 s in), Horn and Cart (days 14 and 21 waiting:
-- a piece and a ride), HornClaim and CartClaim (each claimed 0.2 s in), HornOwned (day 14's held already, so Gems), for `rur-native sequence`. The
-- group-owned images 403 offline, so they are swapped for the local PNGs they were made from. The guns' meshes are
-- private, so the gun picture comes out empty here: judge it in a playtest.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterPlayer = game:GetService("StarterPlayer")
local vide = require(ReplicatedStorage.Packages.vide)
local BakedLooks = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.BakedLooks)
local Icons = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Icons)
local Showcase = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Showcase)
local RevealScreen = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.RevealScreen)
local weaponReveal = require(StarterPlayer.StarterPlayerScripts.Client.Utils.weaponReveal)
local DailyRewardsCore = require(ReplicatedStorage.Shared.Core.DailyRewardsCore)
local GemPayout = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.GemPayout)
local Screen = require(StarterPlayer.StarterPlayerScripts.Client.Controllers.DailyRewardsController.Screen)
local Shell = require(StarterPlayer.StarterPlayerScripts.Client.Controllers.DailyController.Shell)

local source = vide.source
-- The SPIN page's panel with one reel (its top and height), the shape the shell takes on the SPIN tab.
local SPIN_PANEL = Vector2.new(251, 560)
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
	[Icons.SHOWCASE] = ROOT .. "Showcase.png",
	[Icons.SHOWCASE_FLOOR] = ROOT .. "ShowcaseFloor.png",
}
local MOMENT_AT = 0.2
local ANSWER = 0.1
-- The HUD's Gems glyph at 1080 (LobbyController's Hud: the pill 154 left of the middle, its glyph 55 into it, 44 down
-- from the screen's top).
local PILL = Vector2.new(960 - 154 + 55, 44)

for page, image in BakedLooks.Pages do
	SWAPS[image] = `file:///home/molyi/Projects/KillAllTheMonsters/Assets/ui/baked/BakedPage{page}.png`
end
for page, image in Icons.PICTURE_PAGES do
	SWAPS[image] = `file:///home/molyi/Projects/KillAllTheMonsters/Assets/ui/rendered/Pictures{page}.png`
end
SWAPS["rbxassetid://131076345923453"] = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/effects/pistol/soft.png"

local function swapImages(root: Instance)
	local function swap(instance: Instance)
		if not (instance:IsA("ImageLabel") or instance:IsA("ImageButton")) then return end
		local function toLocal()
			local path = SWAPS[instance.Image]
			if path then instance.Image = path end
		end
		toLocal()
		-- One that changes its picture (day 7's pack, its gun out) names a page again.
		instance:GetPropertyChangedSignal("Image"):Connect(toLocal)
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
			"Enter",
			"Claim",
			"Week",
			"Prize",
			"Owned",
			"Refused",
			"Ahead",
			"Focus",
			"Snack",
			"SnackClaim",
			"Grand",
			"Second",
			"SecondOwned",
			"SecondWeek",
			"Fourth",
			"FourthClaim",
			"Horn",
			"HornClaim",
			"HornOwned",
			"Cart",
			"CartClaim",
		},
		-- Days away put the streak back a week: the header says it is safe.
		IsSlipped = false,
		-- Seconds a prize waits over EQUIP and AWESOME! before AWESOME! is pressed; 0: for good.
		Answer = 1.5,
		-- The art behind day 7's prize (Showcase.LOOKS); Game is the look the game draws.
		Look = { "Game", table.unpack(Showcase.LOOKS) },
	},
	story = function(props)
		local moment = props.controls.Moment()
		local look = props.controls.Look()
		Showcase.Looks.Prize = if look == "Game" then Showcase.GAME_LOOKS.Prize else look
		local at = os.clock() + MOMENT_AT
		local isPrize = moment == "Prize" or moment == "Owned"
		local isSecond = moment == "Second" or moment == "SecondOwned"
		local day = if isPrize
			then 7
			elseif moment == "Grand" then 28
			elseif moment == "Horn" or moment == "HornClaim" or moment == "HornOwned" then 14
			elseif moment == "Cart" or moment == "CartClaim" then 21
			elseif moment == "Claim" then 3
			elseif moment == "SecondWeek" then 9
			elseif moment == "Fourth" then 25
			elseif moment == "FourthClaim" then 4
			elseif moment == "Snack" or moment == "SnackClaim" then 5
			else 2
		-- The top prize a claim gives, by its day.
		local prize = DailyRewardsCore.TopOf(day)
		local isGiven = moment == "Prize" or moment == "Second" or moment == "HornClaim" or moment == "CartClaim"
		local topId = if prize and isGiven then prize.Id else 0

		local state = {
			Scale = source(1),
			Now = source(os.clock()),
			CallAt = source(-math.huge),
			IsOpen = source(true),
			ToggledAt = source(if moment == "Enter" or moment == "Focus" then at else -math.huge),
			Day = source(day),
			IsClaimable = source(true),
			OwnedPrizes = source(
				if moment == "Owned"
					then { [7] = true }
					elseif moment == "SecondOwned" then { [2] = true }
					elseif moment == "HornOwned" then { [14] = true }
					else {}
			),
			NextDayAt = source(os.clock() + 13 * 3600 + 24 * 60 + 58),
			SecondsLeft = source(13 * 3600 + 24 * 60 + 58),
			Week = source(math.ceil(day / 7)),
			WeekFrom = source(math.ceil(day / 7)),
			WeekAt = source(-math.huge),
			IsPending = source(false),
			PressedAt = source(-math.huge),
			ClaimedDay = source(0),
			ClaimedAt = source(-math.huge),
			ClaimedGems = source(0),
			ClaimedTop = source(0),
			IsTopOut = source(false),
			ReadyAt = source(if moment == "Enter" or moment == "Focus" then at else -math.huge),
			FocusDay = source(if moment == "Focus" then 7 else 0),
			Refused = source(0),
			RefusedAt = source(-math.huge),
		}

		local layer = create("Frame")({
			Name = "Layer",
			BackgroundTransparency = 1,
			Size = UDim2.fromOffset(1920, 1080),
		})
		local payout = GemPayout.Build(state.Scale, function()
			return PILL
		end)
		-- On the daily screen's panel, as DailyController shows it.
		local shell = {
			Scale = source(1),
			Now = state.Now,
			IsOpen = source(true),
			ToggledAt = state.ToggledAt,
			Tab = source(1),
			TabAt = source(-math.huge),
			CallAt = source(-math.huge),
			Refused = source(0),
			RefusedAt = source(-math.huge),
		}
		local morph = Shell.Morph(shell)
		local top = Shell.Top(morph, function(): Vector2
			return SPIN_PANEL
		end)
		local children, glyphs, gunPicture = Screen.Build(state, {
			Claim = noop,
			PickWeek = noop,
			Refuse = noop,
		}, Shell.Lift(top, 1, state.IsOpen))
		local back, middle, front = Shell.Build(shell, { Close = noop, PickTab = noop }, {
			Day = state.Day,
			HasSlipped = if props.controls.IsSlipped()
				then function(): boolean
					return state.IsClaimable()
				end
				else nil,
			FreePerDay = function(): number
				return 2
			end,
			IsWaiting = function(tab: number): boolean
				return tab == 2
			end,
			IsSpinning = function(): boolean
				return false
			end,
			Shake = function(): number
				return 0
			end,
			SpinShape = function(): Vector2
				return SPIN_PANEL
			end,
		}, morph, top, children)

		local isClaim = moment == "Claim"
			or moment == "SnackClaim"
			or moment == "FourthClaim"
			or isPrize
			or isSecond
			or isGiven
			or moment == "HornOwned"
		local gems = if moment == "Prize"
			then 2500
			elseif moment == "Owned" or moment == "HornClaim" then 5000
			elseif moment == "CartClaim" or moment == "HornOwned" then 7500
			elseif moment == "SnackClaim" or moment == "SecondOwned" then 1000
			elseif moment == "Second" then 250
			else 75
		local isAnswered, isReleased = false, false
		if moment == "Week" then
			state.WeekFrom(1)
			state.Week(2)
			state.WeekAt(at)
		elseif moment == "Refused" then
			state.Refused(5)
			state.RefusedAt(at)
		elseif moment == "Ahead" then
			state.WeekFrom(4)
			state.Week(4)
		elseif isClaim then
			state.IsPending(true)
			state.PressedAt(at)
		end

		RunService.Heartbeat:Connect(function()
			local now = os.clock()
			state.Now(now)
			-- The controller's call: the light across today's card every 2.6 s.
			if now - state.CallAt() >= 2.6 then state.CallAt(now) end
			if isClaim and not isAnswered and now >= at + ANSWER then
				isAnswered = true
				state.IsPending(false)
				state.IsClaimable(false)
				state.ClaimedDay(day)
				state.ClaimedGems(gems)
				state.ClaimedTop(topId)
				state.ClaimedAt(math.max(now, at + 0.14))
				if prize and topId ~= 0 then
					state.ClaimedAt(math.huge)
					state.IsTopOut(true)
					local sendHome
					sendHome = weaponReveal.Play(prize, gunPicture((day - 1) % 7 + 1), function()
						state.IsTopOut(false)
						state.ClaimedAt(os.clock())
					end, {
						Choice = {
							Equip = noop,
							-- Its answer, `Answer` seconds after the buttons can be pressed; 0 leaves it waiting.
							OnAsking = function(isAsking: boolean)
								local after = props.controls.Answer()
								if isAsking and after > 0 then task.delay(after, sendHome) end
							end,
						},
					})
				end
			end
			if isAnswered and not isReleased and now >= state.ClaimedAt() and gems > 0 then
				isReleased = true
				local glyph = glyphs[(day - 1) % 7 + 1]
				payout.Burst(glyph.AbsolutePosition + glyph.AbsoluteSize / 2, gems, now, noop)
			end
			-- What the controller does once day 7 has settled: the screen turns to week 2.
			if isAnswered and isPrize and state.Week() == 1 and now >= state.ClaimedAt() + Screen.TURN_SECONDS then
				state.WeekFrom(1)
				state.Week(2)
				state.WeekAt(now)
			end
			payout.Step(now)
		end)

		local root = create("Frame")({
			Name = "Root",
			BackgroundTransparency = 1,
			Size = UDim2.fromOffset(1920, 1080),
			create("Frame")({ Name = "Back", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, back }),
			create("Frame")({
				Name = "Pages",
				Size = UDim2.fromScale(1, 1),
				BackgroundTransparency = 1,
				ZIndex = 2,
				middle,
			}),
			create("Frame")({
				Name = "Front",
				Size = UDim2.fromScale(1, 1),
				BackgroundTransparency = 1,
				ZIndex = 3,
				front,
			}),
			create("Frame")({
				Name = "Flights",
				Size = UDim2.fromScale(1, 1),
				BackgroundTransparency = 1,
				ZIndex = 4,
				layer,
				payout.Layer,
			}),
		})
		swapImages(root)
		RevealScreen.Host = root
		return root
	end,
}

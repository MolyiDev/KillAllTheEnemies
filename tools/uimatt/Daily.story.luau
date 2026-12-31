-- The lobby's daily screen (DailyController: the shell and its DAILY and SPIN pages) with a fixed state, for rur:
--   rur-native render --headless --offline --rojo <lobby.project.json without its comments> \
--     --story tools/uimatt/Daily.story.luau --viewport 1920x1080 --scale 1 --background 40,40,60 --time 2 \
--     --controls '{"Moment": "Daily"}' --dir <out>
-- Moment: Daily (open on DAILY and settled: day 2 waiting, two free spins waiting, so the SPIN tab calls), Spin (open
-- on SPIN), ToSpin / ToDaily (the other tab picked 0.4 s in: the panel takes the new page's shape, the slab glides,
-- the words change places, a light runs down the rule, the pages swap), Enter (the screen opening 0.2 s in on DAILY),
-- Close (shutting 0.4 s in), Refused (on SPIN with the reel turning, DAILY pressed 0.4 s in), for `rur-native
-- sequence`; Claim and Tomorrow, GOOBER's lesson lighting today's card and the next (LobbyTutorialController).
-- It does what DailyController does on those moments. The group-owned images 403 offline, so they are
-- swapped for the local PNGs they were made from.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local StarterPlayer = game:GetService("StarterPlayer")
local vide = require(ReplicatedStorage.Packages.vide)
local Icons = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Icons)
local GemPayout = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.GemPayout)
local Spotlight = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Spotlight)
local Theme = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Theme)
local Controllers = StarterPlayer.StarterPlayerScripts.Client.Controllers
local Shell = require(Controllers.DailyController.Shell)
local RewardsScreen = require(Controllers.DailyRewardsController.Screen)
local SpinsScreen = require(Controllers.SpinsController.Screen)
local SpinsShape = require(Controllers.SpinsController.Shape)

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
	[Icons.Pictures.DailyPack2.Image] = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/ui/rendered/Pictures76.png",
	[Icons.IMAGE] = ROOT .. "Icons.png",
	[Icons.PANEL_TEXTURE] = ROOT .. "PanelTexture.png",
	[Icons.SHOWCASE] = ROOT .. "Showcase.png",
	[Icons.SHOWCASE_FLOOR] = ROOT .. "ShowcaseFloor.png",
}
local MOMENT_AT = 0.4
-- DailyController's: the page picked comes in this long after the other starts to leave.
local SWITCH_DELAY = 0.15
local CLOCK = 13 * 3600 + 24 * 60 + 58
local PILL = Vector2.new(960 - 154 + 55, 44)
local BAR = Vector2.new(38 + 233, 47 + 48 + 6)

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
local SPINS_ACTIONS = { Spin = noop, SetMenu = noop, PickCount = noop }

return {
	vide = vide,
	controls = {
		Moment = { "Daily", "Spin", "ToSpin", "ToDaily", "Enter", "Close", "Refused", "Claim", "Tomorrow" },
	},
	story = function(props)
		local moment = props.controls.Moment()
		local isLesson = moment == "Claim" or moment == "Tomorrow"
		local at = os.clock() + MOMENT_AT
		local now = os.clock()
		local startTab = if moment == "Spin" or moment == "ToDaily" or moment == "Refused" then 2 else 1
		local enteredAt = if moment == "Enter" then now + 0.2 else -math.huge

		local shell = {
			Scale = source(1),
			Now = source(now),
			IsOpen = source(true),
			ToggledAt = source(enteredAt),
			Tab = source(startTab),
			TabAt = source(-math.huge),
			Refused = source(0),
			RefusedAt = source(-math.huge),
		}
		local rewards = {
			Scale = source(1),
			Now = source(now),
			CallAt = source(-math.huge),
			IsOpen = source(startTab == 1),
			ToggledAt = source(if startTab == 1 then enteredAt else -math.huge),
			-- GOOBER's lesson is a new player's: day 1.
			Day = source(if isLesson then 1 else 2),
			IsClaimable = source(true),
			OwnedPrizes = source({}),
			NextDayAt = source(now + CLOCK),
			SecondsLeft = source(CLOCK),
			Week = source(1),
			WeekFrom = source(1),
			WeekAt = source(-math.huge),
			IsPending = source(false),
			PressedAt = source(-math.huge),
			ClaimedDay = source(0),
			ClaimedAt = source(-math.huge),
			ClaimedGems = source(0),
			ClaimedTop = source(0),
			IsTopOut = source(false),
			ReadyAt = source(enteredAt),
			FocusDay = source(0),
			Refused = source(0),
			RefusedAt = source(-math.huge),
		}
		local spins = {
			Scale = source(1),
			Now = source(now),
			IsOpen = source(startTab == 2),
			ToggledAt = source(if startTab == 2 then enteredAt else -math.huge),
			FreeLeft = source(2),
			FreePerDay = source(2),
			Bought = source(0),
			SecondsLeft = source(CLOCK),
			CanBuy = source(true),
			Luck = source(1),
			Mode = source(if moment == "Refused" then "Busy" else "Spin"),
			Count = source(1),
			IsMenuOpen = source(false),
			MenuAt = source(-math.huge),
			Reels = source(1),
			ReelsAt = source(-math.huge),
			Batch = source(1),
			Price = source(0),
			Rests = source({ 4, 2, 6, 3, 5 }),
			Spins = source(if moment == "Refused" then { { StartAt = now, From = 4 } } else {}),
			PillAt = source(PILL),
			BarAt = source(BAR),
			BarLength = source(226),
			RefusedAt = source(-math.huge),
			BeckonAt = source(-math.huge),
		}

		local morph = Shell.Morph(shell)
		local spinShape = SpinsShape.Build(spins)
		local spinPanel = vide.derive(function(): Vector2
			local shape = spinShape()
			return Vector2.new(shape.Top, shape.Height)
		end)
		local top = Shell.Top(morph, spinPanel)
		local rewardsPage = RewardsScreen.Build(
			rewards,
			{ Claim = noop, PickWeek = noop, Refuse = noop },
			Shell.Lift(top, 1, rewards.IsOpen)
		)
		local spinsPage, spinsFlights, shake =
			SpinsScreen.Build(spins, SPINS_ACTIONS, Shell.Lift(top, 2, spins.IsOpen), spinShape)
		local payout = GemPayout.Build(rewards.Scale, function()
			return PILL
		end)
		local page = function(name: string, children: { any }): Frame
			return create("Frame")({
				Name = name,
				Size = UDim2.fromOffset(1920, 1080),
				BackgroundTransparency = 1,
				children,
			})
		end
		local back, middle, front = Shell.Build(shell, { Close = noop, PickTab = noop }, {
			Day = rewards.Day,
			FreePerDay = function(): number
				return 2
			end,
			IsWaiting = function(tab: number): boolean
				if tab == 1 then return rewards.IsClaimable() end
				return spins.FreeLeft() > 0
			end,
			IsSpinning = function(): boolean
				return spins.Mode() == "Busy"
			end,
			Shake = shake,
			SpinShape = spinPanel,
		}, morph, top, { page("Rewards", rewardsPage), page("Spins", spinsPage) })

		-- What DailyController does on the moment.
		local isDone = false
		RunService.Heartbeat:Connect(function()
			local clock = os.clock()
			shell.Now(clock)
			rewards.Now(clock)
			spins.Now(clock)
			if isDone or clock < at then return end
			isDone = true
			if moment == "ToSpin" or moment == "ToDaily" then
				local tab = if moment == "ToSpin" then 2 else 1
				shell.Tab(tab)
				shell.TabAt(clock)
				local leaving = if tab == 2 then rewards else spins
				local coming = if tab == 2 then spins else rewards
				leaving.IsOpen(false)
				leaving.ToggledAt(clock)
				coming.IsOpen(true)
				coming.ToggledAt(clock + SWITCH_DELAY)
				if tab == 1 then rewards.ReadyAt(clock + SWITCH_DELAY) end
			elseif moment == "Close" then
				shell.IsOpen(false)
				shell.ToggledAt(clock)
				rewards.IsOpen(false)
				rewards.ToggledAt(clock)
			elseif moment == "Refused" then
				shell.Refused(1)
				shell.RefusedAt(clock)
			end
		end)

		-- Stacked as DailyController stacks them.
		local function layer(name: string, zIndex: number, children: { any }): Frame
			return create("Frame")({
				Name = name,
				Size = UDim2.fromScale(1, 1),
				BackgroundTransparency = 1,
				ZIndex = zIndex,
				children,
			})
		end
		local root = create("Frame")({
			Name = "Root",
			BackgroundTransparency = 1,
			Size = UDim2.fromOffset(1920, 1080),
			layer("Back", 1, back),
			layer("Pages", 2, middle),
			layer("Front", 3, front),
			layer("Flights", 4, { spinsFlights, payout.Layer }),
		})
		swapImages(root)
		if isLesson then
			local isNote = moment == "Tomorrow"
			local spotlight = Spotlight.New(52)
			local gui = Players.LocalPlayer:WaitForChild("PlayerGui"):WaitForChild("Spotlight")
			local overlay = create("Frame")({
				Size = UDim2.fromScale(1, 1),
				BackgroundTransparency = 1,
				ZIndex = 50,
				Parent = root,
			})
			for _, child in gui:GetChildren() do
				child.Parent = overlay
			end
			gui.ChildAdded:Connect(function(child)
				child.Parent = overlay
			end)
			task.delay(0.4, function()
				local card = root:FindFirstChild(if isNote then "Day2" else "Day1", true) :: GuiObject
				spotlight.Focus(
					card:FindFirstChild("Card", true) :: GuiObject,
					if isNote then Theme.Palette.Gold else Theme.Palette.Green,
					{
						Word = if isNote then "DON'T MISS TOMORROW" else "CLAIM TODAY'S REWARD",
						IsAbove = true,
						IsNote = isNote,
					},
					nil,
					0.25
				)
			end)
		end
		return root
	end,
}

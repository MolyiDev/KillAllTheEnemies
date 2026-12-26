-- The admin panel (AdminUI) with a scripted state, for rur to render:
--   rur-native render --headless --offline --rojo <game.project.json without its comments> \
--     --story tools/uimatt/Admin.story.luau --viewport 1920x1080 --scale 1 --background 40,40,60 --time 2 \
--     --controls '{"Moment": "Rest"}' --dir <out>
-- Moment: Rest (a match's panel, Gold for two of four), Loot, Monsters, Match (each tab at rest), Lobby and
-- LobbyGear (the lobby's panel), Profile (one player picked: what they have), Taking (the switch on TAKE), Order, Potion
-- Ban and Unban (an order, the rarities, a reason, a username), Owned and Store, Abuse and Announce, TakeFly (Gold taken), Search (RIFLE searched), Alone (nobody picked: the button says why), Crowd (twenty in
-- the server), Long (the longest names and words), Open, Give (a press answered: the flights), Refuse (one turned down),
-- Danger (one press on a dangerous one), Everything (the card that gives all there is to own), Tab (another tab picked), Shut, Passives (the LOOT tab's passives, two set),
-- Achievements and AchievementTake (the PLAYER tab's achievements, a few done; the switch on TAKE),
-- Missions and MissionTake (the lobby's PLAYER tab, some open; the switch on TAKE), Index, TryOut, Titles, RunMission, Shops
-- and Scenes (the match's), Daps and LobbyDaps (the lucky daps in each place), Tricks, BossMoves, Shards (the lobby's),
-- Joining (built before the client's screen has a
-- size, as it is on a join: it must only not throw), for `rur-native sequence`. It writes the
-- sources as AdminController does. Top: the panels' top in design px (190 on a phone).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterPlayer = game:GetService("StarterPlayer")
local vide = require(ReplicatedStorage.Packages.vide)
local AdminCore = require(ReplicatedStorage.GlobalShared.Core.AdminCore)
local AdminUI = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.AdminUI)
local BakedLooks = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.BakedLooks)
local Icons = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Icons)
local UiClock = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.UiClock)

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
	[Icons.Pictures.Megaphone.Image] = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/ui/rendered/Pictures28.png",
	[Icons.Pictures.Horseshoe.Image] = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/ui/rendered/Pictures30.png",
	[Icons.Pictures.CritDamage.Image] = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/ui/rendered/Pictures29.png",
	[Icons.Pictures.Admin.Image] = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/ui/rendered/Pictures27.png",
	[Icons.Pictures.WeaponBoomboxEven.Image] = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/ui/rendered/Pictures20.png",
	[Icons.Pictures.WeaponFireballEven.Image] = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/ui/rendered/Pictures21.png",
	[Icons.Pictures.WeaponLaserCannonEven.Image] = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/ui/rendered/Pictures22.png",
	[Icons.Pictures.WeaponRocketLauncherEven.Image] = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/ui/rendered/Pictures23.png",
	[Icons.Pictures.WeaponEyeBookEvenWhite.Image] = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/ui/rendered/Pictures26.png",
	[Icons.Pictures.LookBravoVest.Image] = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/ui/rendered/Pictures50.png",
	[Icons.Pictures.CrystalTRex.Image] = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/ui/rendered/Pictures57.png",
	[Icons.Pictures.DropPod.Image] = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/ui/rendered/Pictures44.png",
	[Icons.Pictures.BravoHead.Image] = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/ui/rendered/Pictures49.png",
	[Icons.Pictures.WeaponAk47GoldEven.Image] = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/ui/rendered/Pictures51.png",
	[Icons.Pictures.KindAbilityHot.Image] = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/ui/rendered/Pictures31.png",
	[Icons.Pictures.GemHeapUnder35.Image] = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/ui/rendered/Pictures32.png",
	[Icons.Pictures.GemPouchUnder35.Image] = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/ui/rendered/Pictures34.png",
	[Icons.Pictures.DonateStackUnder75.Image] = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/ui/rendered/Pictures39.png",
	[Icons.Pictures.GearUnder135.Image] = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/ui/rendered/Pictures40.png",
	[Icons.Pictures.ArrowUnder130.Image] = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/ui/rendered/Pictures42.png",
	[Icons.Pictures.ReviveUnder100.Image] = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/ui/rendered/Pictures43.png",
	[Icons.Pictures.StyleHatUnder90.Image] = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/ui/rendered/Pictures45.png",
	[Icons.Pictures.GemChestUnder80.Image] = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/ui/rendered/Pictures46.png",
	[Icons.Pictures.WeaponDoubleAxeGoldEven.Image] = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/ui/rendered/Pictures52.png",
	[Icons.Pictures.WeaponGlock19GoldEven.Image] = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/ui/rendered/Pictures53.png",
	[Icons.Pictures.WeaponSpas12GoldEven.Image] = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/ui/rendered/Pictures55.png",
	[Icons.Pictures.RankUnder85.Image] = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/ui/rendered/Pictures41.png",
	[Icons.Pictures.PotionRackUnder80.Image] = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/ui/rendered/Pictures33.png",
	[Icons.Pictures.SpinPlusUnder45.Image] = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/ui/rendered/Pictures35.png",
	[Icons.Pictures.PotionRackUnder25.Image] = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/ui/rendered/Pictures36.png",
	[Icons.Pictures.PotionGoldRush.Image] = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/ui/rendered/Pictures37.png",
	[Icons.Pictures.ShardMagic.Image] = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/ui/rendered/Pictures38.png",
	[Icons.Pictures.MeteorShowerUnder80.Image] = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/ui/rendered/Pictures47.png",
	[Icons.Pictures.ShoppingBagUnder80.Image] = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/ui/rendered/Pictures48.png",
	[Icons.Pictures.WeaponM249GoldEven.Image] = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/ui/rendered/Pictures54.png",
	[Icons.Pictures.EnemySkullCrawler.Image] = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/ui/rendered/Pictures56.png",
	[Icons.Pictures.EmotesUnder80.Image] = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/ui/rendered/Pictures58.png",
	[Icons.Pictures.EmoteSixSevenUnder100.Image] = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/ui/rendered/Pictures59.png",
	[Icons.SHOWCASE] = ROOT .. "Showcase.png",
	[Icons.SHOWCASE_FLOOR] = ROOT .. "ShowcaseFloor.png",
	[Icons.IMAGE] = ROOT .. "Icons.png",
	[Icons.PANEL_TEXTURE] = ROOT .. "PanelTexture.png",
}
-- The gloss faces' atlas pages are group-owned and 403 offline: without their files every baked face drew only its glow.
for page, image in BakedLooks.Pages do
	SWAPS[image] = `file:///home/molyi/Projects/KillAllTheMonsters/Assets/ui/baked/BakedPage{page}.png`
end
local function swapImages(root: Instance)
	local function swap(instance: Instance)
		if instance:IsA("ImageLabel") or instance:IsA("ImageButton") then
			local function take()
				local path = SWAPS[instance.Image]
				if path then instance.Image = path end
			end
			take()
			-- The picked card's picture and the pieces in the air change theirs.
			instance:GetPropertyChangedSignal("Image"):Connect(take)
		end
	end

	for _, instance in root:GetDescendants() do
		swap(instance)
	end
	root.DescendantAdded:Connect(swap)
end

local function noop() end

local NAMES =
	{ "Molyi", "Ballistic_Ben", "Nova", "TheRealDragonSlayer99", "Kit", "Ash", "Pixel", "Juniper", "Rook", "Sable" }

local TABS = {
	Monsters = 3,
	Match = 4,
	LobbyGear = 3,
	Store = 5,
	Owned = 5,
	Abuse = 6,
	Announce = 6,
	Passives = 2,
}
-- The section the cards open on, where it is not the first.
local JUMPS = {
	Passives = "DAMAGE PASSIVES",
	Achievements = "ACHIEVEMENTS",
	AchievementTake = "ACHIEVEMENTS",
	Missions = "MISSIONS",
	MissionTake = "MISSIONS",
	Index = "INDEX",
	TryOut = "TRY ON YOURSELF",
	Titles = "EMOTES",
	RunMission = "MISSION",
	Shops = "CHESTS AND SHOPS",
	Scenes = "STORY SCENES",
	Daps = "LUCKY DAPS",
	LobbyDaps = "LUCKY DAPS",
	Tricks = "EQUIPMENT TRICKS",
	BossMoves = "SPIDER QUEEN MOVES",
	Shards = "SHARDS",
}
local LOBBY = {
	Lobby = true,
	LobbyGear = true,
	Store = true,
	Potion = true,
	Missions = true,
	MissionTake = true,
	Index = true,
	TryOut = true,
	Titles = true,
	LobbyDaps = true,
	Shards = true,
}
-- The card picked, by its Id, where it is not the tab's first.
local PICKED = {
	Match = "Event:siege",
	Danger = "Down",
	Everything = "Everything",
	Taking = "Gems",
	Order = "Order:Daily:1",
	Potion = "Potion:secondwind",
	Ban = "Ban",
	Unban = "Unban",
	Announce = "Announce",
	Abuse = "Abuse:Disco",
	Passives = "Passive:critdamage",
	Achievements = "Achievement:partycrasher",
	AchievementTake = "Achievement:babysteps",
	Missions = "Mission:trex",
	MissionTake = "Mission:drill",
	Index = "Index:all",
	TryOut = "Crown",
	Titles = "Title:exterminator",
	RunMission = "RunMission:bravo",
	Shops = "PlaceChest",
	Scenes = "Scene:red",
	Daps = "DapNow",
	LobbyDaps = "DapNow",
	Tricks = "Trick:roar",
	BossMoves = "Move:impale",
	Shards = "Shards:boss",
}
-- The Moments with one player picked, whose things the cards show.
local LOOKED = {
	Profile = true,
	Taking = true,
	Order = true,
	Potion = true,
	Owned = true,
	Store = true,
	TakeFly = true,
	Passives = true,
	Achievements = true,
	AchievementTake = true,
	Missions = true,
	MissionTake = true,
	Index = true,
	Titles = true,
}

-- What a player some way in has, by AdminCore.Holdings' keys.
local HELD = {
	Gems = 19240,
	Gold = 3475,
	Level = 7,
	Xp = 40,
	Trophies = 4,
	Guns = 12,
	Classes = 3,
	Gears = 4,
	Cosmetics = 8,
	Potions = 5,
	Orders = 3,
	["Shards:basic"] = 340,
	["Gun:glock19"] = 6,
	["Gun:uzi"] = 3,
	["Class:human"] = 1,
	["Class:lich"] = 1,
	["Offer:lichbundle"] = 1,
	["Offer:vip"] = 1,
	["Passive:walkspeed"] = 0.5,
	["Passive:critdamage"] = 1,
	["Passive:maxhealth"] = 100,
	Achievements = 3,
	["Achievement:pestcontrol"] = 1,
	["Achievement:babysteps"] = 1,
	["Achievement:finderskeepers"] = 1,
	Missions = 2,
	["Mission:crystals"] = 4,
	["Mission:drill"] = 3,
	["Index:all"] = 41,
	["Index:enemies"] = 18,
	["Index:relics"] = 23,
	["Emote:wave"] = 1,
	EmoteSlots = 4,
	Titles = 12,
	["Title:exterminator"] = 1,
	GoldSkins = 1,
}
for slot, id in { 1, 3, 7, 10, 12 } do
	HELD[`OrderId:Daily:{slot}`] = id
	HELD[`OrderId:Weekly:{slot}`] = ({ 101, 103, 107, 110, 112 })[slot]
	HELD[`OrderProgress:Daily:{slot}`] = ({ 150, 12, 10, 0, 4 })[slot]
	HELD[`OrderProgress:Weekly:{slot}`] = ({ 1204, 88, 3, 1, 31 })[slot]
end

return {
	vide = vide,
	controls = {
		Moment = {
			"Rest",
			"Loot",
			"Monsters",
			"Match",
			"Lobby",
			"LobbyGear",
			"Profile",
			"Taking",
			"Order",
			"Potion",
			"Ban",
			"Unban",
			"Owned",
			"Store",
			"Abuse",
			"Announce",
			"TakeFly",
			"Search",
			"Alone",
			"Crowd",
			"Long",
			"Open",
			"Give",
			"Refuse",
			"Danger",
			"Everything",
			"Tab",
			"Shut",
			"Passives",
			"Achievements",
			"AchievementTake",
			"Missions",
			"MissionTake",
			"Index",
			"TryOut",
			"Titles",
			"RunMission",
			"Shops",
			"Scenes",
			"Daps",
			"LobbyDaps",
			"Tricks",
			"BossMoves",
			"Shards",
			"Joining",
		},
		Top = 118,
	},
	story = function(props)
		local moment = props.controls.Moment()
		local now = UiClock.Now()
		local isLobby = LOBBY[moment] == true
		local tabs = AdminCore.TabsOf(not isLobby)
		local held = if LOOKED[moment] then HELD else nil

		local players = {}
		for index = 1, if moment == "Crowd" then 20 else 4 do
			players[index] = {
				UserId = index,
				Name = NAMES[(index - 1) % #NAMES + 1] .. (if index > #NAMES then tostring(index) else ""),
				DisplayName = NAMES[(index - 1) % #NAMES + 1],
				IsSelf = index == 1,
				GotAt = source(-math.huge),
				GotText = source(if moment == "Ban" then "Cheating in the leaderboards" else ""),
				IsLoss = source(false),
			}
		end
		local flights = {}
		for index = 1, 40 do
			flights[index] = {
				Icon = source(nil),
				At = source(-math.huge),
				Index = source(index),
				To = source(1),
				IsBack = source(false),
			}
		end
		local tab = TABS[moment] or 1
		local first = tabs[tab].Sections[1].Actions[1]
		for index, each in tabs do
			for _, section in each.Sections do
				for _, action in section.Actions do
					if action.Id ~= PICKED[moment] then continue end
					first = action
					tab = index
				end
			end
		end
		if moment == "Long" then first = tabs[3].Sections[2].Actions[4] end
		local state = {
			Scale = source(1),
			Top = source(if moment == "Joining" then AdminUI.TopFor(58, 0, 0.01) else props.controls.Top()),
			Now = source(now),
			IsOpen = source(true),
			ToggledAt = source(if moment == "Open" then now + 0.2 else -math.huge),
			Tabs = source(tabs),
			Tab = source(tab),
			TabAt = source(-math.huge),
			Query = source(if moment == "Search" then "rifle" else ""),
			Picked = source(first),
			PickedAt = source(-math.huge),
			Players = source(players),
			Chosen = source(
				if moment == "Alone" then {} elseif held then { [2] = true } else { [2] = true, [3] = true }
			),
			Amount = source(if first.Amount then first.Amount.Start else 0),
			AmountAt = source(-math.huge),
			Choice = source(if moment == "Potion" then 6 elseif first.Choice then first.Choice.Start else 1),
			Text = source(""),
			IsTaking = source(
				moment == "Taking" or moment == "TakeFly" or moment == "AchievementTake" or moment == "MissionTake"
			),
			Held = source(held),
			JumpTo = source(JUMPS[moment] or ""),
			Caught = source(0),
			ArmedAt = source(-math.huge),
			IsAsking = source(false),
			Answer = source(""),
			IsAnswerGood = source(true),
			AnsweredAt = source(-math.huge),
			RefusedAt = source(-math.huge),
			Flights = flights,
			PictureY = source(0),
			ListScroll = source(0),
		}
		-- Every Moment runs its clock: the cards deal in from their own birth.
		RunService.Heartbeat:Connect(function()
			state.Now(UiClock.Now())
		end)

		local function at(seconds: number, callback: () -> ())
			task.delay(seconds, callback)
		end
		if moment == "TakeFly" then
			at(1, function()
				local from = UiClock.Now()
				state.Answer("TOOK 1,000 GOLD FROM BALLISTIC_BEN.")
				state.AnsweredAt(from)
				players[2].IsLoss(true)
				players[2].GotText("-1,000")
				players[2].GotAt(from)
				for index = 1, 5 do
					local flight = flights[index]
					flight.Icon(first.Icon)
					flight.Index(index)
					flight.To(2)
					flight.IsBack(true)
					flight.At(from + 0.05 * (index - 1))
					at(0.55 + 0.05 * (index - 1), function()
						state.Caught(index)
					end)
				end
			end)
		elseif moment == "Give" then
			at(0.9, function()
				state.IsAsking(true)
			end)
			at(1, function()
				local from = UiClock.Now()
				state.IsAsking(false)
				state.Answer("GAVE 1000 GOLD TO BALLISTIC_BEN AND NOVA.")
				state.AnsweredAt(from)
				for index = 1, 10 do
					local flight = flights[index]
					flight.Icon(first.Icon)
					flight.Index(index)
					flight.To(if index <= 5 then 2 else 3)
					flight.At(from + 0.05 * (index - 1))
				end
			end)
			-- Stamped as its first piece lands, as AdminController does.
			for index, landsAt in { [2] = 1.55, [3] = 1.8 } do
				at(landsAt, function()
					players[index].GotText("+1,000")
					players[index].GotAt(UiClock.Now())
				end)
			end
		elseif moment == "Refuse" then
			at(1, function()
				state.Answer("NOBODY STANDING TO HEAL. USE REVIVE FOR WHO IS DOWN.")
				state.IsAnswerGood(false)
				state.AnsweredAt(UiClock.Now())
				state.RefusedAt(UiClock.Now())
			end)
		elseif moment == "Danger" then
			at(1, function()
				state.ArmedAt(UiClock.Now())
			end)
		elseif moment == "Tab" then
			at(1, function()
				state.TabAt(UiClock.Now())
				state.Tab(2)
				state.Picked(tabs[2].Sections[1].Actions[1])
				state.PickedAt(UiClock.Now())
			end)
		elseif moment == "Shut" then
			at(1, function()
				state.IsOpen(false)
				state.ToggledAt(UiClock.Now())
			end)
		end

		local root = create("Frame")({
			Name = "Root",
			BackgroundTransparency = 1,
			Size = UDim2.fromScale(1, 1),
			AdminUI.Build(state, {
				Close = noop,
				PickTab = noop,
				Search = noop,
				Pick = noop,
				TogglePlayer = noop,
				ToggleAll = noop,
				SetAmount = noop,
				StepAmount = noop,
				SetChoice = noop,
				SetText = noop,
				SetTaking = noop,
				Jump = noop,
				Run = noop,
				Stir = noop,
			}),
		})
		swapImages(root)
		return root
	end,
}

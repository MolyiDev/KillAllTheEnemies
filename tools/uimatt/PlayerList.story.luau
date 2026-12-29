-- The lobby's player list (PlayerListController/Board) with a fixed state, for rur:
--   rur-native render --headless --offline --rojo <lobby.project.json without its comments> \
--     --story tools/uimatt/PlayerList.story.luau --viewport 1920x1080 --scale 1 --background 40,40,60 --time 2 \
--     --controls '{"Moment": "Rest", "Players": 8, "Card": "None"}' --dir <out>
-- Moment: Rest, Enter (the lobby opening 0.2 s in), Join (a player coming in at 0.2 s), Leave (one going), Climb (a
-- player passing two others on a level up), Gems (this player's Gems rising), Pick (a row's drawer opening), Fold
-- (the rows folding away), Card (the surprise gift's toast coming in on the right: the window makes room), Covered (a
-- screen opening over the lobby: the board steps aside). For `rur-native sequence`.
-- Players: how many are in the server. Card: None, Gift (the toast up, drawn beside it), Invite (a party's invite
-- up: not drawn, its room kept). Phone: the phone's taller top bar (render at --viewport 2411x1080). Margin: page px
-- off the right edge where the board and the toast end (in the game, level with the top bar's Settings button).
-- RowBottom: how far down the Gems counter's row reaches, in screen px (85 on a 1366x1024 tablet).
-- PickIndex: whose row Pick opens, by PEOPLE's order (3 a friend: FRIENDS; 4 a stranger: ADD FRIEND).
-- The top bar strip is drawn as Studio's (58 px), and the rendered pictures swap to their local PNGs.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterPlayer = game:GetService("StarterPlayer")
local Workspace = game:GetService("Workspace")
local vide = require(ReplicatedStorage.Packages.vide)
local BakedLooks = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.BakedLooks)
local Icons = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Icons)
local Board = require(StarterPlayer.StarterPlayerScripts.Client.Controllers.PlayerListController.Board)
local Invitation = require(StarterPlayer.StarterPlayerScripts.Client.Controllers.LobbyController.Party.Invitation)
local Toast = require(StarterPlayer.StarterPlayerScripts.Client.Controllers.InviteGiftController.Toast)
local Motion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Motion)
local NameMarksCore = require(ReplicatedStorage.GlobalShared.Core.NameMarksCore)

local source = vide.source
local create = vide.create

local ROOT = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/ui/"
local SWAPS = {
	[Icons.Pictures.Gem.Image] = ROOT .. "rendered/Pictures1.png",
	[Icons.Pictures.Potion.Image] = ROOT .. "rendered/Pictures2.png",
	[Icons.Pictures.Pointer.Image] = ROOT .. "rendered/Pictures3.png",
	[Icons.Pictures.UpArrow.Image] = ROOT .. "rendered/Pictures4.png",
	[Icons.Pictures.SurvivorVest.Image] = ROOT .. "rendered/Pictures5.png",
	[Icons.Pictures.BossSigil.Image] = ROOT .. "rendered/Pictures6.png",
	[Icons.Pictures.PassiveDoom.Image] = ROOT .. "rendered/Pictures7.png",
	[Icons.Pictures.AuraLichWhite.Image] = ROOT .. "rendered/Pictures8.png",
	[Icons.Pictures.WaveTally.Image] = ROOT .. "rendered/Pictures9.png",
	[Icons.Pictures.MeteorCrystal.Image] = ROOT .. "rendered/Pictures10.png",
	[Icons.Pictures.RelicGolemPebble.Image] = ROOT .. "rendered/Pictures11.png",
	[Icons.Pictures.RelicHuntersTally.Image] = ROOT .. "rendered/Pictures12.png",
	[Icons.Pictures.WeaponBoombox.Image] = ROOT .. "rendered/Pictures13.png",
	[Icons.Pictures.WeaponLaserCannon.Image] = ROOT .. "rendered/Pictures14.png",
	[Icons.Pictures.WeaponUmp45.Image] = ROOT .. "rendered/Pictures15.png",
	[Icons.Pictures.PassiveSceneStoneHeart.Image] = ROOT .. "rendered/Pictures16.png",
	[Icons.Pictures.EnemySlammerSilhouette.Image] = ROOT .. "rendered/Pictures17.png",
	[Icons.Pictures.LookWitchHat.Image] = ROOT .. "rendered/Pictures18.png",
	[Icons.Pictures.Shard.Image] = ROOT .. "rendered/Pictures19.png",
	[Icons.Pictures.ShoppingBagWhite.Image] = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/ui/rendered/Pictures24.png",
	[Icons.Pictures.GearWhite.Image] = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/ui/rendered/Pictures25.png",
	[Icons.IMAGE] = ROOT .. "hud/Icons.png",
	[Icons.PANEL_TEXTURE] = ROOT .. "hud/PanelTexture.png",
}
-- Every rendered picture page by its number.
for index, image in Icons.PICTURE_PAGES do
	SWAPS[image] = `file:///home/molyi/Projects/KillAllTheMonsters/Assets/ui/rendered/Pictures{index}.png`
end
for page, image in BakedLooks.Pages do
	SWAPS[image] = `file:///home/molyi/Projects/KillAllTheMonsters/Assets/ui/baked/BakedPage{page}.png`
end
-- Offline there are no avatar thumbnails: a head is drawn as the rendered player bust instead.
local HEAD = Icons.Pictures.Player
local MOMENT_AT = 0.2
local TOP_INSET = 58
-- A phone's top bar at the 1080 design (UI.md, "Phones, round 2"): render with --viewport 2411x1080.
local PHONE_TOP_INSET = 159
-- Made-up players: name, level, Gems, VIP, friend. The first is this player.
local PEOPLE = {
	{ "Molyi", 41, 6825, false, false, 1, 3 },
	{ "Gag", 107, 4200000, true, false, nil, 6 },
	{ "Donn_Rizzo", 105, 1700000, false, true, 2, 4 },
	{ "paidfaminto", 83, 387795, false, false },
	{ "Ronaldinho2012", 40, 487441, false, false, nil, 2 },
	{ "TaylerGab19", 31, 208159, false, false },
	{ "Antonio1617", 27, 26584, false, true, nil, 1 },
	{ "freddythescary", 22, 29176, false, false },
	{ "problemamas7", 18, 19910, false, false },
	{ "MEPERE796", 13, 4779, false, false },
	{ "PETISTA13", 5, 1468, false, false },
	{ "TheJetry_Off", 4, 2324, false, false },
	{ "do_block", 3, 840, false, false },
	{ "zap_zap", 2, 120, false, false },
}
local NEWCOMER = { "NightOwl_77", 36, 91250, false, false }

local function swapImages(root: Instance)
	local function swap(instance: Instance)
		if not (instance:IsA("ImageLabel") or instance:IsA("ImageButton")) then return end
		local image = instance :: ImageLabel
		local function apply()
			if string.find(image.Image, "rbxthumb://", 1, true) then
				image.Image = SWAPS[HEAD.Image] or HEAD.Image
				image.ImageRectOffset = HEAD.Offset
				image.ImageRectSize = Icons.PICTURE_CELL_SIZE
				return
			end
			local path = SWAPS[image.Image]
			if path then image.Image = path end
		end
		apply()
		image:GetPropertyChangedSignal("Image"):Connect(apply)
	end

	for _, instance in root:GetDescendants() do
		swap(instance)
	end
	root.DescendantAdded:Connect(swap)
end

local function entryOf(person, index: number, joinedAt: number)
	local name, level, gems, isVip, isFriend, mark, donorTier = table.unpack(person)
	local vip = isVip
	return {
		UserId = 100 + index,
		Name = name,
		IsSelf = index == 1,
		HasFigures = source(true),
		Level = source(level),
		Gems = source(gems),
		GemsFrom = source(gems),
		GemsAt = source(-math.huge),
		LevelAt = source(-math.huge),
		ClimbedAt = source(-math.huge),
		JoinedAt = source(joinedAt),
		LeftAt = source(math.huge),
		Place = source(index),
		Slot = source(index),
		IsVip = function()
			return vip
		end,
		-- An owner's mark on this player's own row, a YouTuber's on a friend's.
		Mark = function()
			return if mark then ({ NameMarksCore.OWNER, NameMarksCore.YOUTUBER })[mark] else nil
		end,
		DonorTier = function()
			return donorTier or 0
		end,
		IsFriend = source(isFriend),
		RequestedAt = source(-math.huge),
	}
end

-- Sorts as the controller does, places and slots written.
local function ordered(entries)
	local list = table.clone(entries)
	table.sort(list, function(a, b)
		if a.Level() ~= b.Level() then return a.Level() > b.Level() end
		return a.Gems() > b.Gems()
	end)
	for index, entry in list do
		entry.Place(index)
		entry.Slot(index)
	end
	return list
end

return {
	vide = vide,
	controls = {
		Moment = { "Rest", "Enter", "Join", "Leave", "Climb", "Gems", "Pick", "Fold", "Card", "Covered" },
		Players = 8,
		Card = { "None", "Gift", "Invite" },
		Phone = false,
		Margin = 24,
		RowBottom = 0,
		PickIndex = 3,
	},
	story = function(props)
		local moment = props.controls.Moment()
		local card = props.controls.Card()
		local count = math.clamp(props.controls.Players(), 1, #PEOPLE)
		local topInset =
			math.max(if props.controls.Phone() then PHONE_TOP_INSET else TOP_INSET, props.controls.RowBottom())
		local margin = props.controls.Margin()
		local viewport = Workspace.CurrentCamera.ViewportSize
		local pageScale = math.min(viewport.Y / 1080, viewport.X / 1920)
		local pageTop = (viewport.Y - 1080 * pageScale) / 2
		local start = os.clock()
		local at = start + MOMENT_AT

		local people = {}
		for index = 1, count do
			table.insert(people, entryOf(PEOPLE[index], index, -math.huge))
		end
		local isCardUp = source(card ~= "None" and moment ~= "Card")
		local isCovered = source(false)
		local coveredAt = source(-math.huge)
		local clock = source(start)
		local enteredAt = if moment == "Enter" then at else start - 5
		local state = {
			Now = clock,
			Entries = source(ordered(people)),
			-- The lobby's page: 1920 x 1080 fitted inside the viewport, held to its middle.
			PageScale = function()
				return pageScale
			end,
			PageTop = function()
				return pageTop
			end,
			TopReach = function()
				return topInset
			end,
			IsCovered = isCovered,
			EnteredAt = function()
				return enteredAt
			end,
			-- The lobby HUD's slide (Hud's awayOf and landing, with its Arrive numbers).
			Away = function(delay)
				return function()
					local now = clock()
					local away = 1 - Motion.Decelerate(Motion.Progress(now, enteredAt, 0.5, delay))
					if isCovered() then
						away = math.max(away, Motion.Accelerate(Motion.Progress(now, coveredAt(), 0.24, delay * 0.3)))
					end
					return away
				end
			end,
			Landing = function(delay)
				return function()
					return Motion.Progress(clock(), enteredAt, 0.6, delay + 0.5 - 0.12)
				end
			end,
			RightMargin = function()
				return margin
			end,
			RightCardTop = function()
				if not isCardUp() then return nil end
				return if card == "Invite" then Invitation.TOP else Toast.TOP
			end,
			IsFolded = source(false),
			FoldedAt = source(-math.huge),
			Picked = source(0),
			PickedAt = source(-math.huge),
			Unpicked = source(0),
		}
		local actions = {
			Fold = function()
				state.IsFolded(not state.IsFolded())
				state.FoldedAt(os.clock())
			end,
			Pick = function(userId)
				state.Unpicked(state.Picked())
				state.Picked(if state.Picked() == userId then 0 else userId)
				state.PickedAt(os.clock())
			end,
			AddFriend = function() end,
			Inspect = function() end,
		}

		local function step()
			local now = os.clock()
			if moment == "Join" then
				local entry = entryOf(NEWCOMER, #people + 1, now)
				table.insert(people, entry)
				state.Entries(ordered(people))
			elseif moment == "Leave" then
				local entry = people[math.min(3, #people)]
				entry.LeftAt(now)
			elseif moment == "Climb" then
				local entry = people[math.min(6, #people)]
				entry.Level(entry.Level() + 60)
				entry.LevelAt(now)
				entry.ClimbedAt(now)
				state.Entries(ordered(people))
			elseif moment == "Gems" then
				local entry = people[1]
				entry.GemsFrom(entry.Gems())
				entry.Gems(entry.Gems() + 5000)
				entry.GemsAt(now)
			elseif moment == "Pick" then
				actions.Pick(people[math.clamp(props.controls.PickIndex(), 1, #people)].UserId)
			elseif moment == "Fold" then
				actions.Fold()
			elseif moment == "Card" then
				isCardUp(card ~= "None")
			elseif moment == "Covered" then
				isCovered(true)
				coveredAt(now)
			end
		end

		local isStepped = moment == "Rest"
		RunService.Heartbeat:Connect(function()
			local now = os.clock()
			state.Now(now)
			if not isStepped and now >= at then
				isStepped = true
				step()
			end
		end)

		local root = create("Frame")({
			Name = "Stage",
			BackgroundTransparency = 1,
			Size = UDim2.fromScale(1, 1),
			create("Frame")({
				Name = "TopBar",
				Size = UDim2.new(1, 0, 0, topInset),
				BackgroundColor3 = Color3.fromRGB(30, 30, 44),
				BorderSizePixel = 0,
			}),
		})
		local board = Board.Build(state :: any, actions):FindFirstChild("Root") :: Frame
		board.Parent = root

		if card == "Gift" then
			local toastState = {
				Scale = source(pageScale),
				Now = source(start),
				Friend = source({ UserId = 104, Username = "ChapexEZ", IsOnline = true }),
				Gems = source(5000),
				ShownAt = source(if moment == "Card" then at else start - 5),
				GoneAt = source(-math.huge),
				Answer = source(""),
				CallAt = source(-math.huge),
				RightMargin = source(margin),
			}
			RunService.Heartbeat:Connect(function()
				toastState.Now(os.clock())
			end)
			local toast = Toast.Build(toastState :: any, { Invite = function() end, Close = function() end })
			local toastRoot = toast:FindFirstChild("Root") :: Frame
			toastRoot.Parent = root
		end

		swapImages(root)
		return root
	end,
}

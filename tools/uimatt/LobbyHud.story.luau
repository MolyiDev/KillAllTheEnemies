-- The lobby's HUD with a fixed state, for rur to render beside the designer's Lobby HUD render
-- (Assets/ui/UIMatt/renders/01_Lobby_HUD.png, the same renderer and background):
--   rur-native render --headless --offline --rojo <lobby.project.json without its comments> \
--     --story tools/uimatt/LobbyHud.story.luau --viewport 1920x1080 --scale 1 --background 40,40,60 --time 1.5 \
--     --controls '{"Moment": "Rest"}' --dir <out>
-- Moment: Rest (everything landed, his numbers: LV 9 at 62%, 48,250), Enter (the lobby opening 0.2 s in: the pieces
-- slide in, then the bar and the Gems roll up), LevelUp (the bar rolling from 90% over into the next level), XpFed (a
-- spin's XP landing a slice at a time from 80%, over into the next level, as the plate's roll restarts on each), Gems (a
-- gain rolling in and landing), Fed (Gems flown in landing a slice at a time, then the last), Spend (Gems paid out, the
-- count rolling down), Dock (the classes or weapons page opening: the Gems counter glides into his coin slot), PlayCall
-- (the light crossing PLAY), Play (PLAY pressed: the launch), PlayRefused (no pad free: PLAY shakes), Waiting (every
-- button's Notice up: 2 orders, 6 discoveries, a gun and an ability to pay for; the call every 1.2 s from 0.3 s),
-- NoticesArrive (all four popping in at 0.2 s), CountUp (the index's count 5 to 6 at 0.2 s: its "!" holds), NoticesClear (all four
-- going at 0.2 s), Notice (the notice at the top, TopNotice, up under the row at rest; the user's PC is
-- --viewport 2400x1350 --scale 0.8 with "Desk"; without it, a TV or a 4K screen; "Tablet" with "Touch" at 1441x1080 a big
-- iPad; "Bare" the counter away; "Afk" under the AFK world's panel, not drawn), for `rur-native sequence`.
-- The HUD's root starts under Roblox's top bar strip, as in the game: the strip is drawn (Studio's 58 px, the taller one,
-- and the unibar's 208 x 58 corner, UI.md "The top-left corner is the PLATFORM'S"), since the top row stands in it.
-- rur reads the project file as plain JSON, so strip its comments into a copy first. The group-owned images 403
-- offline, so they are swapped for the local PNGs they were made from.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterPlayer = game:GetService("StarterPlayer")
local vide = require(ReplicatedStorage.Packages.vide)
local BakedLooks = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.BakedLooks)
local Icons = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Icons)
local Pad = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Pad)
local Hud = require(StarterPlayer.StarterPlayerScripts.Client.Controllers.LobbyController.Hud)
local TopNotice = require(StarterPlayer.StarterPlayerScripts.Client.Controllers.LobbyController.TopNotice)

local source = vide.source
local create = vide.create

local ROOT = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/ui/hud/"
-- The pad's button pictures (Assets/ui/keys, group 34796361's uploads), by their uploaded ids.
local KEYS = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/ui/keys/art/"
local SWAPS = {
	["rbxassetid://90015482380423"] = KEYS .. "ButtonA.png",
	["rbxassetid://106744846886913"] = KEYS .. "ButtonB.png",
	["rbxassetid://80313351558222"] = KEYS .. "ButtonX.png",
	["rbxassetid://99811615871906"] = KEYS .. "ButtonY.png",
	["rbxassetid://137970908162028"] = KEYS .. "ButtonLB.png",
	["rbxassetid://93021731971151"] = KEYS .. "ButtonRB.png",
	["rbxassetid://84122627218208"] = KEYS .. "ButtonLT.png",
	["rbxassetid://103381807695476"] = KEYS .. "ButtonRT.png",
	["rbxassetid://80834679761487"] = KEYS .. "ButtonLS.png",
	["rbxassetid://113625697350152"] = KEYS .. "ButtonRS.png",
	["rbxassetid://96567454766972"] = KEYS .. "ButtonSelect.png",
	["rbxassetid://126122841194983"] = KEYS .. "ButtonStart.png",
	["rbxassetid://92548096094261"] = KEYS .. "DPadUp.png",
	["rbxassetid://76924894671434"] = KEYS .. "DPadDown.png",
	["rbxassetid://82952929095993"] = KEYS .. "DPadLeft.png",
	["rbxassetid://73750871404961"] = KEYS .. "DPadRight.png",
	["rbxassetid://91305394184169"] = KEYS .. "Thumbstick1.png",
	["rbxassetid://128620607303390"] = KEYS .. "Thumbstick2.png",
	["rbxassetid://103737209834475"] = KEYS .. "ButtonCross.png",
	["rbxassetid://72443751453515"] = KEYS .. "ButtonCircle.png",
	["rbxassetid://119547523349641"] = KEYS .. "ButtonSquare.png",
	["rbxassetid://104553181396066"] = KEYS .. "ButtonTriangle.png",
	["rbxassetid://110223197582944"] = KEYS .. "ButtonL1.png",
	["rbxassetid://130586282656214"] = KEYS .. "ButtonR1.png",
	["rbxassetid://135824539894385"] = KEYS .. "ButtonL2.png",
	["rbxassetid://134380972568516"] = KEYS .. "ButtonR2.png",
	["rbxassetid://113888634932588"] = KEYS .. "ButtonL3.png",
	["rbxassetid://89275527103459"] = KEYS .. "ButtonR3.png",
	["rbxassetid://126015392216037"] = KEYS .. "ButtonOptions.png",
	["rbxassetid://84525569492476"] = KEYS .. "ButtonShare.png",
	["rbxassetid://96341440561047"] = KEYS .. "PlayStationDPadUp.png",
	["rbxassetid://103646112721585"] = KEYS .. "PlayStationDPadDown.png",
	["rbxassetid://81905493222455"] = KEYS .. "PlayStationDPadLeft.png",
	["rbxassetid://96350538243396"] = KEYS .. "PlayStationDPadRight.png",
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
-- Every rendered picture page by its number (the lettered pictures' baked under-layers are on the late ones).
for index, image in Icons.PICTURE_PAGES do
	SWAPS[image] = `file:///home/molyi/Projects/KillAllTheMonsters/Assets/ui/rendered/Pictures{index}.png`
end
local MOMENT_AT = 0.2
local TOP_BAR = 58
local UNIBAR = 208
-- The strip keeps its 58 px whatever the HUD's scale: in design px on a desk's 1080 (0.8) and on a 1366 x 1024 tablet
-- (0.948), with Roblox's buttons and our icons there.
local DESK_TOP_BAR = 72.5
local TABLET_TOP_BAR = 61
local TABLET_UNIBAR = 249
local TABLET_ICONS = 193
-- How far down the AFK world's panel reaches (AfkController/Panel: 90 + 26 + 140).
local AFK_BOTTOM = 256
-- Phone: the user's Android (880 x 394 points, the HUD at 394 / 1080) in the HUD's design px: Roblox's bar is 58
-- points tall and its buttons end 236 in, and our three icons (Daily, Codes, Settings) start 183 points from the right.
local PHONE_TOP_BAR = 159
local PHONE_UNIBAR = 647
local PHONE_ICONS = 500
local LEVEL = 9
local XP = 62
local GEMS = 48250
-- Fed: this many Gems land in SLICES slices, one every SLICE_SECONDS.
local FED = 600
local SLICES = 12
local SLICE_SECONDS = 0.07
-- XpFed: this many percents land in XP_SLICES slices from XP_FROM percent, one every XP_SLICE_SECONDS.
local XP_FED = 35
local XP_FROM = 80
local XP_SLICES = 10
local XP_SLICE_SECONDS = 0.08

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
		-- Drawn as on a touch screen (Pad.IsTouch): the rail from the top. Pad: as on a gamepad, each button's key on it.
		Touch = false,
		Pad = false,
		-- Phone: Roblox's top bar and our icons at the phone's size (render at 2411x1080, its shape at 1080 tall).
		-- Covered: a screen up, so the rail and the row have stepped aside.
		Phone = false,
		Covered = false,
		Desk = false,
		Tablet = false,
		Bare = false,
		Afk = false,
		Moment = {
			"Rest",
			"Enter",
			"LevelUp",
			-- An emote won and not seen: CHARACTER wears "!".
			"NewEmote",
			"XpFed",
			"Gems",
			"Fed",
			"Spend",
			"Dock",
			"PlayCall",
			"Play",
			"PlayRefused",
			"Waiting",
			"NoticesArrive",
			"CountUp",
			"NoticesClear",
			"Notice",
		},
	},
	story = function(props)
		Pad.IsTouch(props.controls.Touch())
		Pad.IsActive(props.controls.Pad())
		local moment = props.controls.Moment()
		local isPhone = props.controls.Phone()
		local isTablet = props.controls.Tablet()
		local isBare = props.controls.Bare()
		local isAfk = props.controls.Afk()
		local isCovered = props.controls.Covered()
		local topBar = if isPhone
			then PHONE_TOP_BAR
			elseif props.controls.Desk() then DESK_TOP_BAR
			elseif isTablet then TABLET_TOP_BAR
			else TOP_BAR
		local unibar = if isPhone then PHONE_UNIBAR elseif isTablet then TABLET_UNIBAR else UNIBAR
		-- The classes and weapons pages hide our icons (LobbyController's isTopbarShown); Dock is their counter.
		local icons = if moment == "Dock" then 0 elseif isPhone then PHONE_ICONS elseif isTablet then TABLET_ICONS else 0
		local at = os.clock() + MOMENT_AT
		local shown = LEVEL + XP / 100
		local isMoving = moment ~= "Rest"
		-- Each Notice moment's counts before and after its moment: orders, discoveries, weapons, classes.
		local notices = ({
			Waiting = { { 2, 6, 1, 1 }, { 2, 6, 1, 1 } },
			NoticesArrive = { { 0, 0, 0, 0 }, { 2, 6, 1, 1 } },
			CountUp = { { 2, 5, 1, 1 }, { 2, 6, 1, 1 } },
			NoticesClear = { { 2, 6, 1, 1 }, { 0, 0, 0, 0 } },
		})[moment] or { { 0, 0, 0, 0 }, { 0, 0, 0, 0 } }
		local before, after = notices[1], notices[2]

		local state = {
			Now = source(os.clock()),
			EnteredAt = source(if moment == "Enter" then at else -math.huge),
			XpFrom = source(
				if moment == "Enter"
					then LEVEL
					elseif moment == "LevelUp" then LEVEL + 0.9
					elseif moment == "XpFed" then LEVEL + XP_FROM / 100
					else shown
			),
			XpTo = source(
				if moment == "LevelUp" then LEVEL + 1.3 elseif moment == "XpFed" then LEVEL + XP_FROM / 100 else shown
			),
			XpAt = source(if moment == "Enter" then at + 0.55 elseif moment == "LevelUp" then at else -math.huge),
			GemsFrom = source(
				if moment == "Enter"
					then 0
					elseif moment == "Gems" then GEMS - 750
					elseif moment == "Fed" then GEMS - FED
					elseif moment == "Spend" then GEMS + 1200
					else GEMS
			),
			GemsTo = source(if moment == "Fed" then GEMS - FED else GEMS),
			GemsAt = source(
				if moment == "Enter" then at + 0.55 elseif moment == "Gems" or moment == "Spend" then at else -math.huge
			),
			XpHeld = source(if moment == "XpFed" then XP_FED else 0),
			GemsHeld = source(0),
			IsGemsFed = source(false),
			GemGlintAt = source(-math.huge),
			IsGemsDocked = source(false),
			-- The weapons page's spot (WeaponsController.GEMS_DOCK: its info panel's middle, its tabs' middle).
			GemsDockAt = source(Vector2.new(1640, 85)),
			IsDailyReady = source(false),
			IsDailyWaiting = source(false),
			OrdersReady = source(before[1]),
			IndexCount = source(before[2]),
			CanUpgradeWeapons = source(before[3] > 0),
			CanUpgradeClasses = source(before[4] > 0),
			HasNewCosmetic = source(moment == "NewEmote"),
			HasNewPiece = source(false),
			CanBrew = source(before[1] > 0),
			-- The level plate's "!": rewards wait whenever orders do.
			LevelsReady = source(if before[1] > 0 then 3 else 0),
			CallAt = source(-math.huge),
			PlayAt = source(if moment == "Play" then at else -math.huge),
			PlayRefusedAt = source(if moment == "PlayRefused" then at else -math.huge),
			PlayCallAt = source(if moment == "PlayCall" then at else -math.huge),
			IsCovered = source(isCovered),
			CoveredAt = source(if isCovered then -100 else -math.huge),
			IsPlateCovered = source(isCovered),
			PlateCoveredAt = source(if isCovered then -100 else -math.huge),
			IsBare = source(isBare),
			BareAt = source(if isBare then -100 else -math.huge),
			TopInset = source(topBar),
			TopbarRoom = source(0),
			TopbarRoomRight = source(0),
			PageTop = source(0),
			-- The pages' panels' top: 190 under a phone's top bar, 122 on a PC (panelTop).
			PanelTop = source(if isPhone then 190 else 122),
			-- A phone's 2.2:1 leaves (2411 - 1920) / 2 design px each side of the pages (pageSpread).
			PageSpread = source(if isPhone then 245 else 0),
			Scale = source(1),
			PageScale = source(1),
			Notice = source({ Kind = "Note", Text = "Someone is setting up this party." }),
			NoticeAt = source(if moment == "Notice" then at else -math.huge),
			NoticeAskedAt = source(-math.huge),
			NoticeGoneAt = source(if moment == "Notice" then -math.huge else 0),
		}

		local landed = 0
		local xpLanded = 0
		local nextCall = if moment == "Waiting" then at + 0.1 else math.huge
		if isMoving then
			RunService.Heartbeat:Connect(function()
				local now = os.clock()
				state.Now(now)
				if now >= at and state.IndexCount() ~= after[2] then
					state.OrdersReady(after[1])
					state.IndexCount(after[2])
					state.CanUpgradeWeapons(after[3] > 0)
					state.CanUpgradeClasses(after[4] > 0)
					state.CanBrew(after[1] > 0)
					state.LevelsReady(if after[1] > 0 then 3 else 0)
				end
				if now >= nextCall then
					nextCall = now + 1.2
					state.CallAt(now)
				end
				if moment == "Dock" and now >= at and not state.IsGemsDocked() then state.IsGemsDocked(true) end
				if moment == "XpFed" then
					-- As init's showProfile: each slice aims the roll on at what has landed, a new roll once it is over.
					local due = math.clamp(math.floor((now - at) / XP_SLICE_SECONDS) + 1, 0, XP_SLICES)
					if due == xpLanded then return end
					xpLanded = due
					local fed = math.round(XP_FED * due / XP_SLICES)
					if now >= state.XpAt() + Hud.ROLL_SECONDS then
						state.XpFrom(Hud.Rolled(state.XpFrom(), state.XpTo(), state.XpAt(), now))
						state.XpAt(now)
					end
					state.XpTo(LEVEL + (XP_FROM + fed) / 100)
					state.XpHeld(XP_FED - fed)
					return
				end
				if moment ~= "Fed" then return end
				-- As init's holdGems: each landing snaps the count to what has landed.
				local due = math.clamp(math.floor((now - at) / SLICE_SECONDS) + 1, 0, SLICES)
				if due > 0 and not state.IsGemsFed() and landed == 0 then state.IsGemsFed(true) end
				if due == landed then return end
				landed = due
				local shown = GEMS - FED + math.round(FED * due / SLICES)
				state.GemsFrom(shown)
				state.GemsTo(shown)
				if due == SLICES then state.IsGemsFed(false) end
			end)
		end

		local root = create("Frame")({
			Name = "Screen",
			BackgroundTransparency = 1,
			Size = UDim2.fromScale(1, 1),
			create("Frame")({
				Name = "TopBar",
				Size = UDim2.new(1, 0, 0, topBar),
				BackgroundColor3 = Color3.new(0, 0, 0),
				BackgroundTransparency = 0.75,
				BorderSizePixel = 0,
				create("Frame")({
					Name = "Unibar",
					Size = UDim2.fromOffset(unibar, topBar),
					BackgroundColor3 = Color3.fromRGB(150, 30, 30),
					BackgroundTransparency = 0.4,
					BorderSizePixel = 0,
				}),
				create("Frame")({
					Name = "Icons",
					AnchorPoint = Vector2.new(1, 0),
					Position = UDim2.fromScale(1, 0),
					Size = UDim2.fromOffset(icons, topBar),
					BackgroundColor3 = Color3.fromRGB(150, 30, 30),
					BackgroundTransparency = 0.4,
					BorderSizePixel = 0,
				}),
			}),
			create("Frame")({
				Name = "Root",
				BackgroundTransparency = 1,
				Position = UDim2.fromOffset(0, topBar),
				Size = UDim2.new(1, 0, 1, -topBar),
				Hud.Build(state, { InviteFriends = noop, MarkGemsGlyph = noop, Play = noop }),
				TopNotice.Build(state, function(): number
					return if isAfk then AFK_BOTTOM else 0
				end),
			}),
			Hud.BuildTop(state, { InviteFriends = noop, MarkGemsGlyph = noop, MarkXpBar = noop, OpenLevels = noop }),
		})
		local function room()
			state.TopbarRoom(root.AbsoluteSize.X / 2 - unibar)
			state.TopbarRoomRight(root.AbsoluteSize.X / 2 - icons)
		end
		room()
		root:GetPropertyChangedSignal("AbsoluteSize"):Connect(room)
		swapImages(root)
		return root
	end,
}

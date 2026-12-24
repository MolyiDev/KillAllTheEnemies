-- The lobby's mission map with fixed picks, for rur to render beside the other lobby screens' previews
-- (Assets/ui/party/preview):
--   rur-native render --headless --offline --rojo <lobby.project.json without its comments> \
--     --story tools/uimatt/Party.story.luau --viewport 1920x1080 --scale 1 --background 6,8,20 --time 2.6 \
--     --controls '{"Moment": "Rest"}' --dir <out>
-- The planet is the game's (MissionMapController/Globe, filmed by Assets/ui/missionmap/game/film.sh); a plain disc stands
-- in for it here, turned by the same maths (Turn), so the badges stand where they do in the game.
-- Moment: Rest (the host alone, Break the Crystals on Normal, a party of 4, Hard open, Nightmare next), Locked (Hard
-- next, the first boss not killed yet), Unlock (Hard's padlock gives and Nightmare says what it asks), UnlockTwo (Hard,
-- then Nightmare), UnlockEnter (the screen coming in with an unlock to play), Sealed (every rung past Hard untold: `--actions` presses Hell), Turn
-- (to the drill, whose ladder is untouched), Story (Bravo's page with the drill not finished), StoryBoss (only its boss left), Buy (the drill's page a
-- level short of it, for sale), Bought (the same, paid for: it unlocks and CREATE comes of the price), OpenEnter (the
-- screen coming in with a mission reached to unlock), Enter (the screen coming in), Pick (a mission not open yet put on the
-- page), Difficulty (Hell picked, every one open), Size (a party of 2), Access (friends), Join (a friend sits down), Votes (two friends vote, one changes their mind, both agree), Guest
-- (a friend's own screen: the host picks Hard meanwhile), Create (CREATE: the corners close on the mission's badge and the view
-- goes back up), Hurry (the last seconds to pick), Fling (the globe thrown by hand), for `rur-native sequence`.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterPlayer = game:GetService("StarterPlayer")
local vide = require(ReplicatedStorage.Packages.vide)
local BakedLooks = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.BakedLooks)
local Icons = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Icons)
local MapsCore = require(ReplicatedStorage.GlobalShared.Core.MapsCore)
local MissionsCore = require(ReplicatedStorage.GlobalShared.Core.MissionsCore)
local PadsCore = require(ReplicatedStorage.Shared.Core.PadsCore)
local EEquipmentIds = require(ReplicatedStorage.Types.Enums.Data.EEquipmentIds)
local Party = require(StarterPlayer.StarterPlayerScripts.Client.Controllers.LobbyController.Party)
local PartyParts = require(StarterPlayer.StarterPlayerScripts.Client.Controllers.LobbyController.Party.Parts)
local PadExit = require(StarterPlayer.StarterPlayerScripts.Client.Controllers.LobbyController.Party.Exit)
local Turn = require(StarterPlayer.StarterPlayerScripts.Client.Controllers.MissionMapController.Turn)

local source = vide.source
local create = vide.create

local ROOT = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/ui/"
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
	[Icons.IMAGE] = ROOT .. "hud/Icons.png",
	[Icons.PANEL_TEXTURE] = ROOT .. "hud/PanelTexture.png",
	["rbxassetid://131076345923453"] = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/effects/pistol/soft.png",
}
for _, mission in MissionsCore.LIST do
	SWAPS[mission.Picture] = `{ROOT}missionmap/game/Mission_{mission.Name}.png`
end
-- Every other rendered picture page by its number.
for page, image in Icons.PICTURE_PAGES do
	SWAPS[image] = `{ROOT}rendered/Pictures{page}.png`
end
for page, image in BakedLooks.Pages do
	SWAPS[image] = `{ROOT}baked/BakedPage{page}.png`
end
local HEADS = { "Molyi", "BananaLord", "Luna", "Fartshot" }
local MOMENT_AT = 0.2
-- The mission on the page as a moment starts, where it is not the first.
local FIRST = { Story = 4, StoryBoss = 4, Buy = 2, Bought = 2, OpenEnter = 2 }

local function swapImages(root: Instance)
	-- On every change of Image too: a picture that follows a pick changes its id rather than being made again.
	local function swap(instance: Instance)
		if not (instance:IsA("ImageLabel") or instance:IsA("ImageButton")) then return end
		local image = instance :: ImageLabel
		local function apply()
			local userId = tonumber(string.match(image.Image, "rbxthumb://.-id=(%d+)") or "")
			local path = if userId
				then `{ROOT}missionmap/art/head_{HEADS[(userId - 1) % #HEADS + 1]}.png`
				else SWAPS[image.Image]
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

return {
	vide = vide,
	controls = {
		-- The screen's UIScale: 1 at 1080, 0.667 at 720.
		Scale = { "1", "0.833", "0.667" },
		-- The stand-in for the planet: left out to lay the screen over a film of the real one.
		Disc = true,
		Moment = {
			"Rest",
			"Locked",
			"Unlock",
			"UnlockTwo",
			"UnlockEnter",
			"Sealed",
			"Turn",
			"Story",
			"StoryBoss",
			"Buy",
			"Bought",
			"OpenEnter",
			"Enter",
			"Pick",
			"Difficulty",
			"Size",
			"Access",
			"Join",
			"Votes",
			"Guest",
			"Create",
			"Hurry",
			"Fling",
		},
	},
	story = function(props)
		local moment = props.controls.Moment()
		-- As if every mission were in the game and had its product.
		local lockOf = MissionsCore.LockOf
		MissionsCore.LockOf = function(mission, standing)
			local gate = MissionsCore.GateOf(mission)
			local isStory = moment == "Story" or moment == "StoryBoss"
			if isStory and gate and MissionsCore.LeftOf(gate, standing) then return "Story" end
			return lockOf(mission, standing)
		end
		MissionsCore.PriceFor = function(mission, standing)
			return if MissionsCore.LockOf(mission, standing) == "Level" then MissionsCore.ROBUX[mission.Name] else nil
		end
		local start = os.clock()
		local at = start + MOMENT_AT
		local isGuest = moment == "Guest"
		local isWithFriends = moment == "Votes" or isGuest
		local function member(userId: number, vote: number)
			return { UserId = userId, Vote = vote, VoteFrom = 0, JoinedAt = -math.huge, VotedAt = -math.huge }
		end

		local pad = {
			Index = 1,
			Phase = source(PadsCore.EPhase.Choosing),
			Count = source(1),
			MaxPlayers = source(4),
			Mission = source(1),
			Difficulty = source(1),
			IsFriendsOnly = source(false),
			HostId = source(1),
			Seconds = source(if moment == "Hurry" then 8 else 24),
			Total = source(30),
			IsTimeAdded = source(false),
		}
		local state = {
			Scale = source(tonumber(props.controls.Scale()) or 1),
			PageScale = source(tonumber(props.controls.Scale()) or 1),
			CurrentPad = source(1),
			Pads = { pad },
			IsChoosing = source(true),
			IsHost = source(not isGuest),
			Members = source(if isWithFriends then { member(1, 0), member(2, 0), member(3, 0) } else { member(1, 0) }),
			MapPins = source({}),
			ChoosingAt = source(
				if moment == "Enter" or moment == "UnlockEnter" or moment == "OpenEnter" then at else -math.huge
			),
			BossKills = source({}),
			-- Normal's first boss killed, so Hard is open and Nightmare and Hell locked; every one open to pick Hell.
			DifficultyBests = source({
				Crystals = if moment == "Difficulty"
					then { 40, 40, 40, 0 }
					elseif moment == "Locked" or moment == "Sealed" then { 0, 0, 0, 0 }
					elseif moment == "UnlockTwo" then { 40, 40, 0, 0 }
					else { 20, 0, 0, 0 },
				Drill = { 0, 0, 0, 0 },
			}),
			DifficultyShown = source({}),
			MissionsDone = source({ Crystals = true, Drill = moment == "StoryBoss" }),
			MissionsBought = source({}),
			MissionsShown = source({}),
			MissionOpenAt = source(
				if moment == "OpenEnter" then at + PartyParts.MissionUnlock.AFTER_OPEN else -math.huge
			),
			MissionPoppedAt = source(-math.huge),
			BuyAskedAt = source(-math.huge),
			UnlockFrom = source(1),
			UnlockAt = source(
				if moment == "Unlock" or moment == "UnlockTwo"
					then at
					elseif moment == "UnlockEnter" then at + PartyParts.Unlock.AFTER_OPEN
					else -math.huge
			),
			Level = source(if moment == "OpenEnter" then 5 else 4),
			PickPlayers = source(4),
			PickDifficulty = source(MapsCore.DIFFICULTIES[1]),
			PickMission = source(if FIRST[moment] then FIRST[moment] else 1),
			PickFriendsOnly = source(false),
			MissionAt = source(-math.huge),
			MissionFrom = source(1),
			DifficultyAt = source(-math.huge),
			DifficultyFrom = source(MapsCore.DIFFICULTIES[1]),
			CreatedAt = source(-math.huge),
			PartyRefusedAt = source(-math.huge),
			PartyCallAt = source(-math.huge),
			-- The Bravo Vest won already.
			OwnsPiece = function(pieceId: number): boolean
				return pieceId == EEquipmentIds.BravoVest
			end,
			Now = source(start),
		}

		local function vote(slot: number, mission: number)
			local members = table.clone(state.Members())
			local old = members[slot]
			members[slot] = {
				UserId = old.UserId,
				Vote = mission,
				VoteFrom = old.Vote,
				JoinedAt = old.JoinedAt,
				VotedAt = os.clock(),
			}
			state.Members(members)
		end
		local actions = {
			Stir = function() end,
			Leave = function() end,
			GrabMap = function() end,
			OpenInvite = function() end,
			StartParty = function()
				state.CreatedAt(os.clock())
				state.ChoosingAt(os.clock())
				pad.Phase(PadsCore.EPhase.Open)
				state.IsChoosing(false)
			end,
			PickDifficulty = function(difficulty: string)
				local index = table.find(MapsCore.DIFFICULTIES, difficulty) or 1
				if not PartyParts.IsDifficultyOpen(state, PartyParts.PickedMission(state), index) then return end
				state.DifficultyFrom(state.PickDifficulty())
				state.PickDifficulty(difficulty)
				state.DifficultyAt(os.clock())
			end,
			DifficultyShown = function() end,
			BuyMission = function()
				state.BuyAskedAt(os.clock())
			end,
			MissionShown = function()
				state.MissionPoppedAt(os.clock())
				local all = table.clone(state.MissionsShown())
				all[PartyParts.PickedMission(state).Name] = true
				state.MissionsShown(all)
			end,
			PickMission = function(id: number)
				state.MissionFrom(state.PickMission())
				state.PickMission(id)
				state.MissionAt(os.clock())
				if isGuest then vote(2, id) end
			end,
			PickPlayers = function(count: number)
				state.PickPlayers(count)
			end,
			PickFriendsOnly = function(isFriendsOnly: boolean)
				state.PickFriendsOnly(isFriendsOnly)
			end,
		}
		-- Each moment's steps, seconds after the first.
		local steps: { { At: number, Do: () -> () } } = {}
		local function step(after: number, run: () -> ())
			table.insert(steps, { At = after, Do = run })
		end
		if moment == "Pick" then step(0, function()
			actions.PickMission(3)
		end) end
		if moment == "Turn" then step(0, function()
			actions.PickMission(2)
		end) end
		if moment == "Bought" then
			step(0, function()
				state.BuyAskedAt(-math.huge)
				state.MissionOpenAt(os.clock())
				state.MissionsBought({ Drill = true })
			end)
		end
		if moment == "Difficulty" then step(0, function()
			actions.PickDifficulty("Hell")
		end) end
		if moment == "Size" then step(0, function()
			actions.PickPlayers(2)
		end) end
		if moment == "Access" then step(0, function()
			actions.PickFriendsOnly(true)
		end) end
		if moment == "Create" then step(0, actions.StartParty) end
		if moment == "Join" then
			step(0, function()
				local friend = member(2, 0)
				friend.JoinedAt = os.clock()
				state.Members({ member(1, 0), friend })
			end)
		end
		if moment == "Votes" then
			step(0, function()
				vote(2, 2)
			end)
			step(0.8, function()
				vote(3, 1)
			end)
			step(1.8, function()
				vote(2, 1)
			end)
		end
		if isGuest then
			step(0, function()
				actions.PickMission(4)
			end)
			step(0.9, function()
				actions.PickDifficulty("Hard")
			end)
		end

		-- The globe, as MissionMapController steps it.
		local places, indexOf = {}, {}
		for index, mission in MissionsCore.LIST do
			places[index] = Turn.Place(mission.At.Yaw, mission.At.Pitch)
			indexOf[mission.Id] = index
		end
		local turn = Turn.New(places, indexOf[state.PickMission()])
		local disc = source(Vector3.new(Turn.Tune.MIDDLE.X, Turn.Tune.MIDDLE.Y, Turn.Tune.DISC))
		local last = os.clock()
		local done = 0
		local madeAt: number? = nil
		RunService.Heartbeat:Connect(function()
			local now = os.clock()
			local dt = now - last
			last = now
			local left = math.ceil(math.max(start + (if moment == "Hurry" then 7.5 else 23.5) - now, 0))
			vide.batch(function()
				state.Now(now)
				if left ~= pad.Seconds() then pad.Seconds(left) end
				while steps[done + 1] and now >= at + steps[done + 1].At do
					done += 1
					steps[done].Do()
				end
				local goal = indexOf[state.PickMission()]
				if moment == "Fling" and now > at and now < at + 0.35 then
					if not turn.IsHeld then Turn.Grab(turn) end
					Turn.Drag(turn, 900 * dt, 0, dt)
				elseif turn.IsHeld then
					Turn.Release(turn)
					local nearest = Turn.Nearest(turn, places)
					turn.Goal = nearest
					actions.PickMission(MissionsCore.LIST[nearest].Id)
				elseif goal ~= turn.Goal then
					Turn.Pick(turn, goal)
				end
				Turn.Step(turn, places, dt)
				-- From stepping on the pad: 1.35 s to the screen (Party.MAP_SECONDS), the first 1 of it on the pods.
				local out, spin = 1, 0
				if moment == "Enter" or moment == "UnlockEnter" or moment == "OpenEnter" then
					out = math.clamp((now - at + 0.35) / 1.15, 0, 1)
					spin = 1.5 * (1 - out) ^ 3
				end
				if not state.IsChoosing() then
					local since = madeAt or now
					madeAt = since
					out = 1 - math.clamp((now - since - 0.5) / 0.7, 0, 1)
				end
				local view = Turn.View(turn, places, out, spin, 1080, dt)
				state.MapPins(view.Pins)
				local perPx = math.tan(math.rad(Turn.Tune.FOV / 2)) / 540
				local depth = -view.Offset.Z
				disc(
					Vector3.new(
						960 + view.Offset.X / depth / perPx,
						540 - view.Offset.Y / depth / perPx,
						math.tan(math.asin(Turn.Tune.RADIUS / depth)) / perPx
					)
				)
			end)
		end)

		local guis = Party.Build(state, actions)
		local root = create("Frame")({
			Name = "Stage",
			BackgroundTransparency = 1,
			Size = UDim2.fromOffset(1920, 1080),
			if props.controls.Disc()
				then create("Frame")({
					Name = "Planet",
					AnchorPoint = Vector2.new(0.5, 0.5),
					Position = function()
						return UDim2.fromOffset(disc().X, disc().Y)
					end,
					Size = function()
						return UDim2.fromOffset(2 * disc().Z, 2 * disc().Z)
					end,
					BackgroundColor3 = Color3.fromRGB(28, 74, 150),
					create("UICorner")({ CornerRadius = UDim.new(0.5, 0) }),
				})
				else nil,
		})
		for index, gui in guis do
			local screen = gui:FindFirstChild("Root") :: Frame
			screen.ZIndex = index + 1
			screen.Parent = root
		end
		local exit = PadExit.Build(state, actions):FindFirstChild("Root") :: Frame
		exit.ZIndex = 5
		exit.Parent = root
		swapImages(root)
		return root
	end,
}

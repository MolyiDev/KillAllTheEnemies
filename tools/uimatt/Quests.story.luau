-- The lobby's missions screen (QuestsController's Screen) over the lobby, with the HUD's top row (the Gems counter and
-- the level plate) so a mission's Gems and XP land where they do in the game. For rur:
--   rur-native render --headless --offline --rojo <lobby.project.json without its comments> \
--     --story tools/uimatt/Quests.story.luau --viewport 1920x1080 --scale 1 --time 3 \
--     --controls '{"Moment": "Return"}' --dir <out>
-- Moment: Rest (the daily board looked at before: two missions done, three going), Return (the first look after a
-- match, opening 0.2 s in: three bars fill from where they were seen, two finished missions are stamped one after
-- the other and pay their Gems into the counter and their XP into the level plate), Deal (a new day's board, never
-- looked at, dealt in), Weekly (the weekly board at rest), Tab (WEEKLY picked 0.2 s in, its finished mission replayed),
-- Close (shutting 0.6 s in). The group-owned images 403 offline, so they are swapped for the local PNGs they were made
-- from.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterPlayer = game:GetService("StarterPlayer")
local vide = require(ReplicatedStorage.Packages.vide)
local Icons = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Icons)
local GemPayout = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.GemPayout)
local PrizesCore = require(ReplicatedStorage.GlobalShared.Core.PrizesCore)
local QuestsCore = require(ReplicatedStorage.GlobalShared.Core.QuestsCore)
local Hud = require(StarterPlayer.StarterPlayerScripts.Client.Controllers.LobbyController.Hud)
local Parts = require(StarterPlayer.StarterPlayerScripts.Client.Controllers.QuestsController.Parts)
local Screen = require(StarterPlayer.StarterPlayerScripts.Client.Controllers.QuestsController.Screen)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)

local source = vide.source
local create = vide.create

local REPO = "file:///home/molyi/Projects/KillAllTheMonsters/"
local RENDERED = REPO .. "Assets/ui/rendered/"
local SWAPS = {
	["rbxassetid://121967489305929"] = RENDERED .. "Pictures1.png",
	["rbxassetid://103977304531430"] = RENDERED .. "Pictures2.png",
	["rbxassetid://120452785674769"] = RENDERED .. "Pictures3.png",
	["rbxassetid://97937910191948"] = RENDERED .. "Pictures4.png",
	["rbxassetid://91545896495335"] = RENDERED .. "Pictures5.png",
	["rbxassetid://84093583395783"] = RENDERED .. "Pictures6.png",
	["rbxassetid://87745576291229"] = RENDERED .. "Pictures7.png",
	[Icons.Pictures.AuraLichWhite.Image] = RENDERED .. "Pictures8.png",
	[Icons.Pictures.WaveTally.Image] = RENDERED .. "Pictures9.png",
	[Icons.Pictures.MeteorCrystal.Image] = RENDERED .. "Pictures10.png",
	[Icons.Pictures.RelicGolemPebble.Image] = RENDERED .. "Pictures11.png",
	[Icons.Pictures.RelicHuntersTally.Image] = RENDERED .. "Pictures12.png",
	[Icons.Pictures.WeaponBoombox.Image] = RENDERED .. "Pictures13.png",
	[Icons.Pictures.WeaponLaserCannon.Image] = RENDERED .. "Pictures14.png",
	[Icons.Pictures.WeaponUmp45.Image] = RENDERED .. "Pictures15.png",
	[Icons.Pictures.PassiveSceneStoneHeart.Image] = RENDERED .. "Pictures16.png",
	[Icons.Pictures.EnemySlammerSilhouette.Image] = RENDERED .. "Pictures17.png",
	[Icons.Pictures.LookWitchHat.Image] = RENDERED .. "Pictures18.png",
	[Icons.Pictures.Shard.Image] = RENDERED .. "Pictures19.png",
	[Icons.IMAGE] = REPO .. "Assets/ui/hud/Icons.png",
	[Icons.PANEL_TEXTURE] = REPO .. "Assets/ui/hud/PanelTexture.png",
}
local BACKGROUND = REPO .. "Assets/ui/missions/mockup/lobby_blur.png"
local MOMENT_AT = 0.2
local CLOSE_AT = 0.6
local TOP_BAR = 58
local GEMS = 25473
local LEVEL = 9
local XP = 62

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

local function idsOf(names: { string }): { number }
	local ids = {}
	for index, name in names do
		ids[index] = QuestsCore.ByName[name].Id
	end
	return ids
end

local function noop() end

-- The boards each moment shows: progress, paid, and what was seen at the last look (nil: never looked at).
local function boardsOf(moment: string, now: number)
	local daily = {
		Ids = idsOf({ "ZombieSlayer", "SpeedBump", "Survivor", "ChampionsFall", "AbilityAce" }),
		Progress = { 150, 40, 6, 0, 12 },
		Claimed = { true, true, false, false, false },
		Seen = { 150, 40, 6, 0, 12 } :: { number }?,
		EndsAt = now + 13 * 3600 + 24 * 60 + 58,
	}
	local weekly = {
		Ids = idsOf({ "Exterminator", "TitanTamer", "Marathon", "BossHunter", "PowerUser" }),
		Progress = { 1830, 200, 14, 1, 150 },
		Claimed = { false, true, false, false, true },
		Seen = { 1830, 200, 14, 1, 150 } :: { number }?,
		EndsAt = now + 4 * 86400 + 13 * 3600 + 120,
	}
	if moment == "Return" then
		daily.Progress = { 150, 40, 10, 0, 12 }
		daily.Claimed = { true, true, true, false, false }
		daily.Seen = { 120, 24, 6, 0, 5 }
	elseif moment == "Deal" then
		daily.Progress = { 0, 0, 0, 0, 0 }
		daily.Claimed = { false, false, false, false, false }
		daily.Seen = nil
	elseif moment == "Tab" then
		weekly.Progress = { 2410, 200, 15, 1, 150 }
		weekly.Claimed = { false, true, true, false, true }
		weekly.Seen = { 1830, 200, 14, 1, 150 }
	end

	return { daily, weekly }
end

-- The HUD's top row (the Gems counter and the level plate) as the lobby draws it over a screen, fed `gems()` and
-- `xp()` (levels and a share) as they are shown.
local function hudTop(gems: () -> number, xp: () -> number, isFed: () -> boolean, marks)
	local state = {
		Now = source(os.clock()),
		EnteredAt = source(-math.huge),
		XpFrom = source(xp()),
		XpTo = source(xp()),
		XpAt = source(-math.huge),
		GemsFrom = source(gems()),
		GemsTo = source(gems()),
		GemsAt = source(-math.huge),
		XpHeld = source(0),
		GemsHeld = source(0),
		IsGemsFed = source(false),
		GemGlintAt = source(-math.huge),
		IsGemsDocked = source(false),
		GemsDockAt = source(Vector2.new(1640, 85)),
		IsDailyReady = source(false),
		IsDailyWaiting = source(false),
		QuestsReady = source(0),
		IndexCount = source(0),
		CanUpgradeWeapons = source(false),
		CanUpgradeClasses = source(false),
		CanBrew = source(false),
		LevelsReady = source(0),
		CallAt = source(-math.huge),
		PlayAt = source(-math.huge),
		PlayRefusedAt = source(-math.huge),
		PlayCallAt = source(-math.huge),
		IsCovered = source(true),
		CoveredAt = source(-100),
		IsPlateCovered = source(false),
		PlateCoveredAt = source(-100),
		IsBare = source(false),
		BareAt = source(-math.huge),
		TopInset = source(TOP_BAR),
		TopbarRoom = source(960 - 208),
		TopbarRoomRight = source(960),
		PageTop = source(0),
		PanelTop = source(122),
		PageSpread = source(0),
		Scale = source(1),
		PageScale = source(1),
	}
	RunService.Heartbeat:Connect(function()
		local now = os.clock()
		state.Now(now)
		local count = gems()
		if state.GemsTo() ~= count then
			state.GemsFrom(count)
			state.GemsTo(count)
		end
		local level = xp()
		if state.XpTo() ~= level then
			state.XpFrom(Hud.Rolled(state.XpFrom(), state.XpTo(), state.XpAt(), now))
			state.XpTo(level)
			state.XpAt(now)
		end
		if state.IsGemsFed() ~= isFed() then state.IsGemsFed(isFed()) end
	end)

	return {
		create("Frame")({
			Name = "TopBar",
			Size = UDim2.new(1, 0, 0, TOP_BAR),
			BackgroundColor3 = Color3.new(0, 0, 0),
			BackgroundTransparency = 0.75,
			BorderSizePixel = 0,
		}),
		Hud.BuildTop(
			state :: any,
			{
				InviteFriends = noop,
				MarkGemsGlyph = function(glyph: GuiObject)
					marks.Gems = glyph
				end,
				MarkXpBar = function(bar: GuiObject)
					marks.Xp = bar
				end,
				OpenLevels = noop,
			} :: any
		),
	}
end

return {
	vide = vide,
	controls = {
		Moment = { "Rest", "Return", "Deal", "Weekly", "Tab", "Close" },
	},
	story = function(props)
		local moment = props.controls.Moment()
		local start = os.clock()
		local at = start + MOMENT_AT
		local boards = boardsOf(moment, start)
		local isOpening = moment == "Return" or moment == "Deal"
		local board = if moment == "Weekly" then 2 else 1

		local state = {
			Scale = source(1),
			Now = source(start),
			IsOpen = source(true),
			ToggledAt = source(if isOpening then at else -math.huge),
			OpenedAt = source(if isOpening then at else -math.huge),
			Board = source(board),
			BoardAt = source(-math.huge),
			Boards = source(boards),
			SecondsLeft = source(0),
			Replays = source({}),
		}
		-- A board at rest was replayed long ago; an opening one replays from the open.
		state.Replays({ [board] = Parts.Replay(boards[board], if isOpening then at else start - 100) })

		-- What the HUD holds back: each paid mission's Gems and XP not shown yet.
		local owedGems, owedXp = source(0), source(0)
		local isFed = source(false)
		for index, view in boards do
			for slot in view.Ids do
				if not Parts.IsUnseenPaid(view, slot) or (index == board and not isOpening) then continue end
				local quest = QuestsCore.ById[view.Ids[slot]]
				owedGems(owedGems() + PrizesCore.AmountOf(quest.Prizes, "Gems"))
				owedXp(owedXp() + PrizesCore.AmountOf(quest.Prizes, "Xp"))
			end
		end
		local paidGems, paidXp = owedGems(), owedXp()

		local marks = {}
		local pictures = { {}, {} }
		local gemPayouts, xpPayouts, layers = {}, {}, {}
		local xpRanges = {}
		for slot = 1, QuestsCore.BOARD_SIZE do
			gemPayouts[slot] = GemPayout.Build(function()
				return 1
			end, function(): Vector2?
				local glyph = marks.Gems
				return if glyph then glyph.AbsolutePosition + glyph.AbsoluteSize / 2 else nil
			end)
			xpPayouts[slot] = GemPayout.Build(function()
				return 1
			end, function(share: number): Vector2?
				local bar = marks.Xp
				local range = xpRanges[slot] or Vector2.zero
				if not bar then return nil end
				local head = range.X + (range.Y - range.X) * share
				return bar.AbsolutePosition + Vector2.new(bar.AbsoluteSize.X * head, bar.AbsoluteSize.Y / 2)
			end, EIcons.Rank, "Reel")
			table.insert(layers, gemPayouts[slot].Layer)
			table.insert(layers, xpPayouts[slot].Layer)
		end

		-- The replay's prize beats, as the controller plays them.
		local paid: { [string]: boolean } = {}
		local isTabbed = false
		local function payDue(now: number)
			local shown = state.Board()
			local replay = state.Replays()[shown]
			if not replay then return end
			for slot, stampAt in replay.StampAt do
				local quest = QuestsCore.ById[replay.Ids[slot]]
				for order, prize in quest.Prizes do
					local key = `{shown}:{slot}:{order}`
					if paid[key] or now < Parts.PrizeAt(stampAt, order) then continue end
					paid[key] = true
					local picture = (pictures[shown][slot] or {})[order]
					if not picture then continue end
					local from = picture.AbsolutePosition + picture.AbsoluteSize / 2
					local amount = prize.Amount or 0
					if prize.Kind == "Gems" then
						isFed(true)
						local last = amount
						gemPayouts[slot].Burst(from, amount, now, function(left: number)
							owedGems(owedGems() - (last - left))
							last = left
							if left == 0 then isFed(false) end
						end)
					elseif prize.Kind == "Xp" then
						local shownXp = LEVEL + (XP - owedXp()) / 100
						local after = shownXp + amount / 100
						xpRanges[slot] =
							Vector2.new(shownXp % 1, if math.floor(after) > math.floor(shownXp) then 1 else after % 1)
						local last = amount
						xpPayouts[slot].Burst(from, amount, now, function(left: number)
							owedXp(owedXp() - (last - left))
							last = left
						end)
					end
				end
			end
		end

		RunService.Heartbeat:Connect(function()
			local now = os.clock()
			state.Now(now)
			state.SecondsLeft(math.ceil(state.Boards()[state.Board()].EndsAt - now))
			if moment == "Close" and state.IsOpen() and now >= start + CLOSE_AT then
				state.IsOpen(false)
				state.ToggledAt(now)
			end
			if moment == "Tab" and not isTabbed and now >= at then
				isTabbed = true
				state.Board(2)
				state.BoardAt(now)
				local replays = table.clone(state.Replays())
				replays[2] = Parts.Replay(boards[2], now)
				state.Replays(replays)
			end
			payDue(now)
			for slot = 1, QuestsCore.BOARD_SIZE do
				gemPayouts[slot].Step(now)
				xpPayouts[slot].Step(now)
			end
		end)

		local root = create("Frame")({
			Name = "Root",
			BackgroundTransparency = 1,
			Size = UDim2.fromOffset(1920, 1080),
			create("ImageLabel")({
				Name = "Lobby",
				Image = BACKGROUND,
				Size = UDim2.fromScale(1, 1),
				BackgroundTransparency = 1,
				ZIndex = 0,
			}),
			create("Frame")({
				Name = "Screen",
				BackgroundTransparency = 1,
				Size = UDim2.fromScale(1, 1),
				ZIndex = 1,
				Screen.Build(state, {
					Close = noop,
					PickBoard = noop,
					MarkPrize = function(index: number, slot: number, order: number, picture: GuiObject)
						pictures[index][slot] = pictures[index][slot] or {}
						pictures[index][slot][order] = picture
					end,
					Stir = noop,
				}),
			}),
			create("Frame")({
				Name = "Hud",
				BackgroundTransparency = 1,
				Size = UDim2.fromScale(1, 1),
				ZIndex = 5,
				hudTop(function(): number
					return GEMS + paidGems - owedGems()
				end, function(): number
					return LEVEL + (XP - owedXp()) / 100
				end, isFed, marks),
			}),
			create("Frame")({
				Name = "Payouts",
				BackgroundTransparency = 1,
				Size = UDim2.fromScale(1, 1),
				ZIndex = 10,
				layers,
			}),
		})
		swapImages(root)
		return root
	end,
}

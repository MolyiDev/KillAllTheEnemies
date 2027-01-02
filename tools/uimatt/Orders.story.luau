-- The lobby's orders screen (OrdersController's Screen) over the lobby, with the HUD's top row (the Gems counter and
-- the level plate) so an order's Gems and XP land where they do in the game. For rur:
--   rur-native render --headless --offline --rojo <lobby.project.json without its comments> \
--     --story tools/uimatt/Orders.story.luau --viewport 1920x1080 --scale 1 --time 3 \
--     --controls '{"Moment": "Return"}' --dir <out>
-- Moment: Rest (the daily board looked at before: two orders done, three going), Return (the first look after a
-- match, opening 0.2 s in: three bars fill from where they were seen, two finished orders are stamped one after
-- the other and pay their Gems into the counter and their XP into the level plate), Deal (a new day's board, never
-- looked at, dealt in), Weekly (the weekly board at rest), Tab (WEEKLY picked 0.2 s in, its finished order replayed),
-- TabHops (WEEKLY picked 0.2 s in, ACHIEVEMENTS at 1 s and DAILY 0.1 s after it: the header's words changing places),
-- Close (shutting 0.6 s in), Waiting (opening on DAILY 0.2 s in with a weekly order and an achievement finished and
-- not seen: both their tabs call).
-- The ACHIEVEMENTS tab: Wall (at rest, a player of some weeks, the nearest on the card), WallNone (a new player's),
-- WallAll (every one done), WallSecret (a secret one picked), WallTitle (one that gives a title picked), WallScroll
-- (scrolled to its end 0.6 s in), WallTab (picked 0.2 s in from DAILY), WallOpen (the screen opening on it 0.2 s in,
-- nothing new), WallHard (scrolled to its end, all done but the hardest, IMPOSSIBLE on the card), WallLong (the longest
-- name on the card, done; "WallDone:<Name>" or "WallOff:<Name>" for any other, done or not), Finish (opening on one just finished: BUG SPRAY, Rare), FinishMythic (APOCALYPSE, which gives its
-- title), FinishHardest (KING OF HELL), FinishImpossible, FinishLegendary (LONE WOLF), FinishCommon, FinishGun and FinishArmed (HEAVY HITTER and ARMED TO THE TEETH: a weapon among the prizes), FinishSkip (the same, pressed 2.6 s in), FinishMany (seven finished: four struck on the wall, the three rarest
-- staged), FinishClose (the screen shut 3 s in, on the stage), FinishOnWall (the other look of a finish: every one struck on the wall, no stage).
-- The group-owned images 403 offline, so they are swapped for the local PNGs they were made from.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterPlayer = game:GetService("StarterPlayer")
local vide = require(ReplicatedStorage.Packages.vide)
local BakedLooks = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.BakedLooks)
local Icons = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Icons)
local GemPayout = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.GemPayout)
local Scrollbar = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Scrollbar)
local UiClock = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.UiClock)
local AchievementsCore = require(ReplicatedStorage.GlobalShared.Core.AchievementsCore)
local PrizesCore = require(ReplicatedStorage.GlobalShared.Core.PrizesCore)
local OrdersCore = require(ReplicatedStorage.GlobalShared.Core.OrdersCore)
local achievements = StarterPlayer.StarterPlayerScripts.Client.Controllers.AchievementsController
local AchievementsPage = require(achievements.Page)
local AchievementsParts = require(achievements.Parts)
local AchievementsPlay = require(achievements.Play)
local AchievementsStage = require(achievements.Stage)
local AchievementsWall = require(achievements.Wall)
local Hud = require(StarterPlayer.StarterPlayerScripts.Client.Controllers.LobbyController.Hud)
local Parts = require(StarterPlayer.StarterPlayerScripts.Client.Controllers.OrdersController.Parts)
local Screen = require(StarterPlayer.StarterPlayerScripts.Client.Controllers.OrdersController.Screen)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)

local source = vide.source
local create = vide.create

local REPO = "file:///home/molyi/Projects/KillAllTheMonsters/"
local RENDERED = REPO .. "Assets/ui/rendered/"
local SWAPS = {
	[Icons.SHOWCASE] = REPO .. "Assets/ui/hud/Showcase.png",
	[Icons.MEDAL] = REPO .. "Assets/ui/hud/Medal.png",
	[Icons.IMAGE] = REPO .. "Assets/ui/hud/Icons.png",
	[Icons.PANEL_TEXTURE] = REPO .. "Assets/ui/hud/PanelTexture.png",
}
for page, image in Icons.PICTURE_PAGES do
	SWAPS[image] = `{RENDERED}Pictures{page}.png`
end
for page, image in BakedLooks.Pages do
	SWAPS[image] = `{REPO}Assets/ui/baked/BakedPage{page}.png`
end
local BACKGROUND = REPO .. "Assets/ui/missions/mockup/lobby_blur.png"
local MOMENT_AT = 0.2
local CLOSE_AT = 0.6
local TOP_BAR = 58
local GEMS = 25473
local LEVEL = 31
local XP = 62

local function swapImages(root: Instance)
	local function swap(instance: Instance)
		if not instance:IsA("ImageLabel") and not instance:IsA("ImageButton") then return end
		local image = instance :: ImageLabel
		local function point()
			local path = SWAPS[image.Image]
			if path then image.Image = path end
		end
		point()
		-- A picture whose name changes (the achievement on the card) writes its atlas again.
		image:GetPropertyChangedSignal("Image"):Connect(point)
	end

	for _, instance in root:GetDescendants() do
		swap(instance)
	end
	root.DescendantAdded:Connect(swap)
end

local function idsOf(names: { string }): { number }
	local ids = {}
	for index, name in names do
		ids[index] = OrdersCore.ByName[name].Id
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
		Earlier = {},
		EndsAt = now + 13 * 3600 + 24 * 60 + 58,
	}
	local weekly = {
		Ids = idsOf({ "Exterminator", "TitanTamer", "Marathon", "BossHunter", "PowerUser" }),
		Progress = { 1830, 200, 14, 1, 150 },
		Claimed = { false, true, false, false, true },
		Seen = { 1830, 200, 14, 1, 150 } :: { number }?,
		Earlier = {},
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
	elseif moment == "Tab" or moment == "Waiting" then
		weekly.Progress = { 2410, 200, 15, 1, 150 }
		weekly.Claimed = { false, true, true, false, true }
		weekly.Seen = { 1830, 200, 14, 1, 150 }
	end

	return { daily, weekly }
end

-- The achievements each moment of the tab shows: which are done, how far each has got, how far each had when last seen,
-- the one on the card (nil: the nearest), and how many may take the stage (nil: the game's).
local function achievementsOf(moment: string)
	local list = AchievementsCore.LIST
	local done, progress, seen = {}, table.create(#list, 0), {}
	local picked: number? = nil
	local mostStaged: number? = nil
	local function indexOf(name: string): number
		return AchievementsCore.IndexOf[AchievementsCore.ByName[name].Id]
	end
	local function finish(name: string)
		local index = indexOf(name)
		done[list[index].Id] = true
		progress[index] = AchievementsCore.TargetOf(list[index])
	end

	local shownState, shownName = string.match(moment, "^Wall(%a+):(%w+)$")
	if moment == "WallLong" then
		shownState, shownName = "Done", "NobodyLeftBehind"
	end
	if moment == "WallAll" then
		for _, entry in list do
			finish(entry.Name)
		end
	elseif moment == "WallHard" then
		for index, entry in list do
			if index <= #list - 8 then finish(entry.Name) end
		end
		for name, count in
			{ LoneWolf = 31, Flawless = 12, HellAndBack = 9, KingOfHell = 9, Impossible = 4, Apocalypse = 431200 }
		do
			progress[indexOf(name)] = count
		end
		progress[indexOf("HundredPercent")] = #list - 8
		picked = indexOf("Impossible")
	elseif moment ~= "WallNone" then
		for _, name in
			{
				"PestControl",
				"BabySteps",
				"FindersKeepers",
				"PartyCrasher",
				"SpidersGuest",
				"Extinct",
				"NewMe",
				"SnackTime",
				"SquadGoals",
			}
		do
			finish(name)
		end
		for name, count in
			{
				GunShow = 4,
				Diehard = 22,
				HordeBreaker = 7340,
				FullyLoaded = 3,
				RelicHunter = 14,
				SeenItAll = 6,
				Untouchable = 88,
				DressedToKill = 1,
				MasterClass = 7,
				Curator = 11,
				Unbreakable = 22,
				Shapeshifter = 2,
				Apocalypse = 7340,
			}
		do
			progress[indexOf(name)] = count
		end
	end
	if shownName then
		picked = indexOf(shownName)
		if shownState == "Done" then finish(shownName) end
	end
	seen = table.clone(progress)

	local function finishNow(name: string, from: number)
		finish(name)
		seen[indexOf(name)] = from
	end
	if moment == "Finish" or moment == "FinishSkip" or moment == "FinishClose" or moment == "Waiting" then
		finishNow("BugSpray", 0)
		seen[indexOf("HordeBreaker")] = 4100
	elseif moment == "FinishCommon" then
		finishNow("PestControl", 64)
	elseif moment == "FinishGun" then
		finishNow("HeavyHitter", 0)
	elseif moment == "FinishArmed" then
		finishNow("ArmedToTheTeeth", 17)
	elseif moment == "FinishMythic" then
		finishNow("Apocalypse", 731200)
	elseif moment == "FinishHardest" then
		finishNow("KingOfHell", 41)
	elseif moment == "FinishImpossible" then
		finishNow("Impossible", 12)
	elseif moment == "FinishLegendary" then
		finishNow("LoneWolf", 38)
	elseif moment == "FinishEmote" then
		finishNow("WhileTheyPartied", 3)
	elseif moment == "FinishCurator" then
		finishNow("Curator", 84)
	elseif moment == "FinishMany" or moment == "FinishOnWall" then
		for name, from in
			{
				GunShow = 4,
				HotHands = 0,
				Diehard = 22,
				HordeBreaker = 7340,
				BugSpray = 0,
				SeenItAll = 6,
				NightTerror = 0,
			}
		do
			finishNow(name, from)
		end
		if moment == "FinishOnWall" then mostStaged = 0 end
	elseif moment == "WallSecret" then
		picked = indexOf("HotHands")
	elseif moment == "WallTitle" then
		picked = indexOf("HordeBreaker")
	end

	-- Every badge made and given for a while, but for a new player's wall and FinishCommon: before any is.
	local doneAt, shares = {}, {}
	if moment ~= "WallNone" and moment ~= "FinishCommon" then
		for index, entry in list do
			if done[entry.Id] then doneAt[entry.Id] = 1797379200 - index * 86400 end
			shares[index] = math.ceil(1000 * 0.8 ^ (index - 1) * (1 - 0.03 * index))
		end
	end

	return {
		Done = done,
		DoneAt = doneAt,
		Progress = progress,
		Seen = seen,
		Shares = shares,
		Picked = picked,
		MostStaged = mostStaged,
	}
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
		OrdersReady = source(0),
		IndexCount = source(0),
		CanUpgradeWeapons = source(false),
		CanUpgradeClasses = source(false),
		HasNewCosmetic = source(false),
		HasNewPiece = source(false),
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
		Moment = {
			"Rest",
			"Return",
			"Earlier",
			"Deal",
			"Weekly",
			"Tab",
			"TabHops",
			"Close",
			"Waiting",
			"Wall",
			"WallNone",
			"WallAll",
			"WallSecret",
			"WallTitle",
			"WallScroll",
			"WallTab",
			"WallOpen",
			"WallHard",
			"WallLong",
			"Finish",
			"FinishCommon",
			"FinishGun",
			"FinishArmed",
			"WallOff:CrowdControl",
			"WallOff:ArmedToTheTeeth",
			"FinishMythic",
			"FinishHardest",
			"FinishImpossible",
			"FinishLegendary",
			"FinishCurator",
			"WallOff:Curator",
			"WallOff:WhileTheyPartied",
			"WallDone:InfiniteAura",
			"WallOff:MonkeySee",
			"FinishEmote",
			"FinishSkip",
			"FinishMany",
			"FinishOnWall",
			"FinishClose",
		},
	},
	story = function(props)
		local moment = props.controls.Moment()
		local start = os.clock()
		local at = start + MOMENT_AT
		local boards = boardsOf(moment, start)
		local isFinish = string.sub(moment, 1, 6) == "Finish"
		local isWall = isFinish or string.sub(moment, 1, 4) == "Wall"
		local isOpening = moment == "Return"
			or moment == "Deal"
			or moment == "WallOpen"
			or moment == "Waiting"
			or isFinish
		local board = if moment == "Weekly" then 2 elseif isWall and moment ~= "WallTab" then Parts.ACHIEVEMENTS else 1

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
			EarlierGot = source(if moment == "Earlier" then { 2 } else {}),
		}
		-- A board at rest was replayed long ago; an opening one replays from the open.
		if boards[board] then
			state.Replays({ [board] = Parts.Replay(boards[board], if isOpening then at else start - 100) })
		end

		-- What the HUD holds back: each paid order's Gems and XP not shown yet.
		local owedGems, owedXp = source(0), source(0)
		local isFed = source(false)
		for index, view in boards do
			for slot in view.Ids do
				if isWall or not Parts.IsWaiting(view, slot) or (index == board and not isOpening) then continue end
				local order = OrdersCore.ById[view.Ids[slot]]
				owedGems(owedGems() + PrizesCore.AmountOf(order.Prizes, "Gems"))
				owedXp(owedXp() + PrizesCore.AmountOf(order.Prizes, "Xp"))
			end
		end
		local paidGems, paidXp = owedGems(), owedXp()

		local marks = {}
		local pictures = { {}, {} }
		local gemPayouts, xpPayouts, layers = {}, {}, {}
		local xpRanges = {}
		for slot = 1, OrdersCore.BOARD_SIZE do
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
		local hops = {
			{ At = MOMENT_AT, Board = 2 },
			{ At = 1, Board = Parts.ACHIEVEMENTS },
			{ At = 1.1, Board = 1 },
		}
		local nextHop = 1
		local function payDue(now: number)
			local shown = state.Board()
			local replay = state.Replays()[shown]
			if not replay then return end
			for slot, stampAt in replay.StampAt do
				local order = OrdersCore.ById[replay.Ids[slot]]
				for nth, prize in order.Prizes do
					local key = `{shown}:{slot}:{nth}`
					if paid[key] or now < Parts.PrizeAt(stampAt, nth) then continue end
					paid[key] = true
					local picture = (pictures[shown][slot] or {})[nth]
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

		-- The achievements' tab, its beats played by its own Play, its prizes thrown as its controller throws them.
		local shown = achievementsOf(moment)
		local root: Frame? = nil
		local wallWindow: ScrollingFrame? = nil
		local medals, stagePrizes = {}, {}
		local nextPayout = 1
		-- The window's glide (Scrollbar.Follow) is on the UI's clock, the story's on os.clock: they tick alike here.
		local tab = {
			Now = state.Now,
			IsOpen = state.IsOpen,
			OpenedAt = state.OpenedAt,
			ShownAt = source(-math.huge),
			LeftAt = source(-math.huge),
			Done = source(shown.Done),
			DoneAt = source(shown.DoneAt),
			Shares = source(shown.Shares),
			Progress = source(shown.Progress),
			-- Seven of FINAL BOSS's sixteen, all of them once it is done.
			Finals = source(
				if shown.Done[AchievementsCore.ByName.FinalBoss.Id]
					then table.create(16, 1)
					else { 1, 1, 1, 1, 1, 1, 0, 0, 1, 0, 0, 0, 0, 0, 0, 0 }
			),
			Picked = source(shown.Picked or AchievementsParts.Nearest(shown.Done, shown.Progress)),
			PickedAt = source(-math.huge),
			Replay = source(nil),
			Place = source({ At = AchievementsParts.Stage.MEDAL, Size = AchievementsParts.Wall.MEDAL }),
		}
		local unseenAchievements = 0
		for index, entry in AchievementsCore.LIST do
			if not AchievementsParts.IsUnseen(shown.Done, shown.Seen, index) then continue end
			unseenAchievements += 1
			owedGems(owedGems() + PrizesCore.AmountOf(entry.Prizes, "Gems"))
			owedXp(owedXp() + PrizesCore.AmountOf(entry.Prizes, "Xp"))
		end
		if isWall then
			paidGems, paidXp = owedGems(), owedXp()
		end
		local function throw(kind: string, amount: number, from: GuiObject?)
			if amount <= 0 or not from then return end
			local middle = from.AbsolutePosition + from.AbsoluteSize / 2
			local last = amount
			local owed = if kind == "Gems" then owedGems else owedXp
			if kind == "Gems" then
				isFed(true)
			else
				local shownXp = LEVEL + (XP - owedXp()) / 100
				local after = shownXp + amount / 100
				xpRanges[nextPayout] =
					Vector2.new(shownXp % 1, if math.floor(after) > math.floor(shownXp) then 1 else after % 1)
			end
			local payout = (if kind == "Gems" then gemPayouts else xpPayouts)[nextPayout]
			payout.Burst(middle, amount, os.clock(), function(left: number)
				owed(owed() - (last - left))
				last = left
				if kind == "Gems" and left == 0 then isFed(false) end
			end)
		end
		local play = AchievementsPlay.New(tab :: any, {
			Sound = noop,
			Follow = function(index: number)
				if wallWindow then Scrollbar.Follow(wallWindow, AchievementsWall.SpanOf(index, 0)) end
			end,
			Locate = function(index: number)
				local medal = medals[index]
				if not medal or not root then return nil end
				local middle = medal.AbsolutePosition + medal.AbsoluteSize / 2 - root.AbsolutePosition
				return { At = middle, Size = medal.AbsoluteSize.X }
			end,
			Pay = function(index: number, nth: number)
				local prize = AchievementsCore.LIST[index].Prizes[nth]
				-- A thing with a name (an aura) flies nowhere, as in the game.
				if prize.Amount then throw(prize.Kind, prize.Amount, stagePrizes[nth]) end
				if nth == 2 then nextPayout = nextPayout % 3 + 1 end
			end,
			PayTogether = function(indexes: { number })
				local sums = { Gems = 0, Xp = 0 }
				for _, index in indexes do
					for _, prize in AchievementsCore.LIST[index].Prizes do
						if prize.Amount then
							sums[prize.Kind] += prize.Amount
						end
					end
				end
				for kind, amount in sums do
					throw(kind, amount, medals[indexes[#indexes]])
				end
				nextPayout = nextPayout % 3 + 1
			end,
			Over = noop,
		})
		local function startLook(now: number)
			tab.ShownAt(now)
			tab.Replay(AchievementsParts.Replay(shown.Done, shown.Progress, shown.Seen, now, shown.MostStaged) :: any)
			play.Start()
		end
		if isFinish or moment == "WallOpen" then startLook(at) end
		local tabActions = {
			Pick = noop,
			Skip = noop,
			MarkMedal = function(index: number, medal: GuiObject)
				medals[index] = medal
			end,
			MarkPrize = function(place: string, nth: number, picture: GuiObject)
				if place == "Stage" then stagePrizes[nth] = picture end
			end,
			MarkWindow = function(window: ScrollingFrame)
				wallWindow = window
			end,
			Stir = noop,
		}
		local achievementsTab = {
			BuildPage = function(place: any, present: () -> boolean)
				return AchievementsPage.Build(tab :: any, tabActions, place, present)
			end,
			BuildStage = function()
				return AchievementsStage.Build(tab :: any, tabActions)
			end,
			DoneCount = function(): number
				local count = 0
				for _ in tab.Done() do
					count += 1
				end
				return count
			end,
			UnseenCount = function(): number
				return unseenAchievements
			end,
		}
		local hasSkipped, hasScrolled = false, false

		RunService.Heartbeat:Connect(function()
			local now = os.clock()
			state.Now(now)
			local view = state.Boards()[state.Board()]
			if view then state.SecondsLeft(math.ceil(view.EndsAt - now)) end
			play.Step(now)
			if moment == "FinishSkip" and not hasSkipped and now >= at + 2.6 then
				hasSkipped = true
				play.Skip(now)
			end
			local isScrolling = moment == "WallScroll" or moment == "WallHard"
			if isScrolling and not hasScrolled and now >= start + CLOSE_AT and wallWindow then
				hasScrolled = true
				Scrollbar.Follow(wallWindow, AchievementsWall.SpanOf(#AchievementsCore.LIST, 0))
			end
			if moment == "WallTab" and not isTabbed and now >= at then
				isTabbed = true
				state.Board(Parts.ACHIEVEMENTS)
				state.BoardAt(now)
				startLook(now)
			end
			local isClosing = moment == "Close" and now >= start + CLOSE_AT
				or moment == "FinishClose" and now >= start + 3
			if isClosing and state.IsOpen() then
				state.IsOpen(false)
				state.ToggledAt(now)
				tab.LeftAt(now)
				play.Settle()
			end
			local hop = if moment == "TabHops" then hops[nextHop] else nil
			if hop and now >= start + hop.At then
				nextHop += 1
				vide.batch(function()
					state.Board(hop.Board)
					state.BoardAt(now)
				end)
				if hop.Board == Parts.ACHIEVEMENTS then startLook(now) end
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
			for slot = 1, OrdersCore.BOARD_SIZE do
				gemPayouts[slot].Step(now)
				xpPayouts[slot].Step(now)
			end
		end)

		local built = create("Frame")({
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
					MarkPrize = function(index: number, slot: number, nth: number, picture: GuiObject)
						pictures[index][slot] = pictures[index][slot] or {}
						pictures[index][slot][nth] = picture
					end,
					Stir = noop,
				}, achievementsTab),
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
		root = built
		swapImages(built)
		return built
	end,
}

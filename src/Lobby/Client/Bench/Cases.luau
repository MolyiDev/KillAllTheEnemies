-- The lobby's cases (GlobalClient/Bench): its places stood in and looked round, every screen, the offer cards, what comes
-- up by itself (WELCOME BACK, the toasts, a donation), the visit to the black market, the party made on a pad, the last
-- run's results, the tutorial's lobby part, and the range with every gun, ability, look and trick. The AFK world runs
-- the same ones, less what it has not got.
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local GlobalBench = Players.LocalPlayer.PlayerScripts.GlobalClient.Bench
local Common = require(GlobalBench.Common)
local Kit = require(GlobalBench.Kit)
local Types = require(GlobalBench.Types)
local EmotesController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.EmotesController)
local BlackMarketController = require(script.Parent.Parent.Controllers.BlackMarketController)
local BoxesController = require(script.Parent.Parent.Controllers.BoxesController)
local ComebackController = require(script.Parent.Parent.Controllers.ComebackController)
local DailyController = require(script.Parent.Parent.Controllers.DailyController)
local DailyRewardsController = require(script.Parent.Parent.Controllers.DailyRewardsController)
local EmoteToastController = require(script.Parent.Parent.Controllers.EmoteToastController)
local EquipmentController = require(script.Parent.Parent.Controllers.EquipmentController)
local IndexController = require(script.Parent.Parent.Controllers.IndexController)
local InviteGiftController = require(script.Parent.Parent.Controllers.InviteGiftController)
local LevelRewardsController = require(script.Parent.Parent.Controllers.LevelRewardsController)
local LobbyController = require(script.Parent.Parent.Controllers.LobbyController)
local PartyParts = require(script.Parent.Parent.Controllers.LobbyController.Party.Parts)
local LobbyEnteringController = require(script.Parent.Parent.Controllers.LobbyEnteringController)
local LobbyTutorialController = require(script.Parent.Parent.Controllers.LobbyTutorialController)
local lobbyGuide = require(script.Parent.Parent.Utils.lobbyGuide)
local MutationController = require(script.Parent.Parent.Controllers.MutationController)
local OrdersController = require(script.Parent.Parent.Controllers.OrdersController)
local RangeController = require(script.Parent.Parent.Controllers.RangeController)
local ShopController = require(script.Parent.Parent.Controllers.ShopController)
local SpinsController = require(script.Parent.Parent.Controllers.SpinsController)
local TitleToastController = require(script.Parent.Parent.Controllers.TitleToastController)
local TitlesController = require(script.Parent.Parent.Controllers.TitlesController)
local BlackMarketCore = require(ReplicatedStorage.GlobalShared.Core.BlackMarketCore)
local BoxesCore = require(ReplicatedStorage.GlobalShared.Core.BoxesCore)
local DataCore = require(ReplicatedStorage.GlobalShared.Core.DataCore)
local MapsCore = require(ReplicatedStorage.GlobalShared.Core.MapsCore)
local MissionsCore = require(ReplicatedStorage.GlobalShared.Core.MissionsCore)
local ShopCore = require(ReplicatedStorage.GlobalShared.Core.ShopCore)
local TitlesCore = require(ReplicatedStorage.GlobalShared.Core.TitlesCore)
local AfkCore = require(ReplicatedStorage.Shared.Core.AfkCore)
local LairCore = require(ReplicatedStorage.Shared.Core.LairCore)
local PadsCore = require(ReplicatedStorage.Shared.Core.PadsCore)
local RangeCore = require(ReplicatedStorage.Shared.Core.RangeCore)
local cosmeticBox = require(script.Parent.Parent.Utils.cosmeticBox)

local Cases = {}

local LOOK_SECONDS = 5
-- The theatre's show from its curtain to well into its loop.
local SHOW_SECONDS = 14
-- Between two presses in the tutorial's lobby part: each works only once its button is lit, so it is tried again.
local PRESS_EVERY = 1.2

-- Past the usual moment a body takes to be let into the range, on a slow phone.
local RANGE_WAIT = 6

local isAfkWorld = AfkCore.IsAfkWorld()

local function spawnFrame(): CFrame
	local at = Workspace:FindFirstChildWhichIsA("SpawnLocation", true)
	return if at then at.CFrame * CFrame.new(0, 4, 0) else CFrame.new(0, 5, 0)
end

-- Where a visitor stands before the SHOP's theatre, looking at its glass; nil in a place without one.
local function theatreFrame(): CFrame?
	local lobby = Workspace:FindFirstChild("Lobby")
	local theatre = if lobby then lobby:FindFirstChild("Theatre", true) else nil
	local stage = if theatre then theatre:FindFirstChild("Stage", true) else nil
	if not stage or not stage:IsA("BasePart") then return nil end
	-- The stage's scene looks out of its -Z (TheatreController's TURN).
	local out = stage.CFrame.LookVector * Vector3.new(1, 0, 1)
	local at = stage.Position + out.Unit * (stage.Size.Z / 2 + 14) + Vector3.new(0, 4, 0)
	return CFrame.lookAt(at, Vector3.new(stage.Position.X, at.Y, stage.Position.Z))
end

-- The places worth standing in, by the prompts that stand in the lobby (each room a player walks up to has one), the
-- spawn, the range, the pads and the black market's door: a new room with a prompt is a new case.
local function spots(): { { Name: string, At: CFrame } }
	local list = { { Name = "spawn", At = spawnFrame() }, { Name = "range", At = RangeCore.BOOTHS[1] } }
	local pads = PadsCore.GetPads()
	if pads[1] then table.insert(list, { Name = "pads", At = pads[1].CFrame * CFrame.new(0, 4, 22) }) end
	-- Outside the mist: walking into it is a visit (market/visit).
	if LairCore.IS_BUILT then
		local door = LairCore.DOOR
		local at = door.Position + door.LookVector * Vector3.new(1, 0, 1) * 22
		table.insert(list, { Name = "black market door", At = CFrame.lookAt(at, door.Position) })
	end
	local taken: { [string]: true } = {}
	for _, item in Workspace:GetDescendants() do
		if not item:IsA("ProximityPrompt") or taken[item.Name] then continue end
		local holder = item.Parent
		local at = if holder and holder:IsA("Attachment")
			then holder.WorldPosition
			elseif holder and holder:IsA("BasePart") then holder.Position
			else nil
		if not at or at.Magnitude > 2000 then continue end
		taken[item.Name] = true
		table.insert(list, { Name = item.Name, At = CFrame.new(at + Vector3.new(0, 3, 6)) })
	end

	return list
end

-- GOOBER's lessons take every press but the one he asks for, and a save that owes one owes it again at each join. Over for
-- the bench alone: TakeGifts has the server put the save back after.
local function endLesson()
	if not lobbyGuide.IsHeld() then return end
	Kit.TakeGifts()
	Kit.Command("tutorial off")
	for _ = 1, 20 do
		task.wait(0.25)
		if not lobbyGuide.IsHeld() then return end
	end
	warn("[bench] the lobby is still held for a lesson: the screens' own presses do nothing")
end

local function tidy(): string?
	endLesson()
	if LobbyEnteringController.IsOpen() then LobbyEnteringController.Close() end
	Kit.ShutScreens()
	return nil
end

-- Whether the body has ever got into the range: until then it is waited for once, and a place without one skips its
-- hundred cases at once. Inside once, a slow moment later costs only its own case.
local hasRange: boolean? = nil

local function inRange(): string?
	tidy()
	if hasRange == false then return "no range here" end
	if not RangeController.IsInside() then
		Kit.Stand(RangeCore.BOOTHS[1])
		task.wait(2.5)
		local from = os.clock()
		while not RangeController.IsInside() and os.clock() - from < RANGE_WAIT do
			task.wait(0.25)
		end
	end
	local root = Kit.Root()
	if root and (root.Position - RangeCore.BOOTHS[1].Position).Magnitude > 3 then Kit.Stand(RangeCore.BOOTHS[1]) end
	local isInside = RangeController.IsInside()
	hasRange = hasRange or isInside
	return if isInside then nil else "not in the range"
end

local function addParty(cases: { Types.TCase })
	local function onPad(): string?
		local pad = PadsCore.GetPads()[1]
		if not pad then return "no pad" end
		Kit.Stand(pad.CFrame * CFrame.new(0, 4, 0))
		return nil
	end
	local phases: { Types.TPhase } = {
		{
			Name = "step on",
			Seconds = 4,
			Run = function()
				onPad()
			end,
		},
		{
			Name = "next mission",
			Seconds = 2.5,
			Run = function()
				LobbyController.StepMission(1)
			end,
		},
		{
			Name = "create",
			Seconds = 4,
			Run = function()
				-- The step may have come to a mission not open yet.
				LobbyController.PickMission(MissionsCore.FirstFor(PartyParts.Standing(LobbyController.State)).Id)
				LobbyController.StartParty()
			end,
		},
		{ Name = "invite list", Seconds = 3, Run = LobbyController.OpenInvite },
		{ Name = "invite list shut", Seconds = 1, Run = LobbyController.CloseInvite },
	}
	-- A live server would send the player into a match.
	if RunService:IsStudio() then
		table.insert(phases, { Name = "launch", Seconds = 12, Run = LobbyController.StartNow })
	end
	table.insert(cases, {
		Name = "party/create",
		Times = 2,
		Before = function()
			tidy()
			Kit.Stand(spawnFrame())
			task.wait(2)
			return nil
		end,
		Phases = phases,
		After = function()
			LobbyController.Leave()
			task.wait(1)
			Kit.Stand(spawnFrame())
			task.wait(2)
		end,
	})
end

-- The mission map with the story's second mission short of its level (its price and the level's pips on the slab), then
-- turned to as it opens: its padlock, its stamp and, one after another, each difficulty's. Told to this client alone: what
-- it says it has seen, the server keeps only of a mission that is open to its save, so one that really is and was never
-- shown is left out of it.
local function addUnlocks(cases: { Types.TCase })
	local state = LobbyController.State
	local second = MissionsCore.STORY[2]
	local before: { [string]: any } = {}
	local function told(name: string, value: any)
		if before[name] == nil then before[name] = (state :: any)[name]() end
		(state :: any)[name](value)
	end
	local function with(name: string, value: any)
		local all = table.clone((state :: any)[name]())
		all[second.Name] = value
		told(name, all)
	end
	table.insert(cases, {
		Name = "party/unlock",
		Before = function()
			tidy()
			if PartyParts.IsMissionNews(state, second.Id) then
				return "its real unlock was never seen: not to be spent"
			end
			local pad = PadsCore.GetPads()[1]
			if not pad then return "no pad" end
			local first = MissionsCore.STORY[1]
			local done, bests = table.clone(state.MissionsDone()), table.clone(state.DifficultyBests())
			done[first.Name] = true
			bests[first.Name] = { MapsCore.BossBest(1) }
			bests[second.Name] = {}
			told("MissionsDone", done)
			told("DifficultyBests", bests)
			with("MissionsBought", nil)
			with("MissionsShown", nil)
			told("Level", 1)
			Kit.Stand(spawnFrame())
			task.wait(2)
			Kit.Stand(pad.CFrame * CFrame.new(0, 4, 0))
			task.wait(4)
			return if state.IsChoosing() then nil else "the map did not open"
		end,
		Phases = {
			{
				Name = "for sale",
				Seconds = 4,
				Run = function()
					LobbyController.PickMission(second.Id)
				end,
			},
			{
				Name = "back",
				Seconds = 2,
				Run = function()
					LobbyController.PickMission(MissionsCore.STORY[1].Id)
				end,
			},
			{
				Name = "unlocks",
				Seconds = PartyParts.MissionUnlock.AFTER_TURN
					+ PartyParts.MissionUnlock.LAST
					+ PartyParts.UnlockSeconds(#MapsCore.DIFFICULTIES - 1)
					+ 1,
				Run = function()
					local bests = table.create(#MapsCore.DIFFICULTIES, MapsCore.BossBest(1))
					with("DifficultyBests", bests)
					with("DifficultyShown", 1)
					with("MissionsBought", true)
					LobbyController.PickMission(second.Id)
				end,
			},
		},
		Note = function()
			return { Unlocked = state.MissionsShown()[second.Name] == true }
		end,
		After = function()
			LobbyController.Leave()
			for name, value in before do
				(state :: any)[name](value)
			end
			table.clear(before)
			task.wait(1)
			Kit.Stand(spawnFrame())
			task.wait(2)
		end,
	})
end

-- In the open at the spawn, nothing over the lobby.
local function inTheClear(): string?
	tidy()
	Kit.Stand(spawnFrame())
	task.wait(1.5)
	return nil
end

-- What nobody opens: each comes up by itself in the lobby (BenchService sends it, giving nothing), or plays again.
local function addShows(cases: { Types.TCase })
	table.insert(cases, {
		Name = "show/welcome back",
		Before = inTheClear,
		Phases = {
			{ Name = "come", Seconds = 9, Run = Kit.Show("Comeback") },
			{ Name = "goodbye", Seconds = 6, Run = Kit.Show("ComebackGoodbye") },
		},
		IsUp = ComebackController.IsOpen,
	})
	table.insert(cases, {
		Name = "show/gift toast",
		Before = inTheClear,
		Phases = {
			{ Name = "come", Seconds = 5, Run = Kit.Show("GiftToast") },
			{ Name = "go", Seconds = 1.5, Run = Kit.Show("GiftToastGone") },
		},
		IsUp = InviteGiftController.IsShowing,
	})
	table.insert(cases, {
		Name = "show/party invite",
		Before = inTheClear,
		-- It lapses by itself (BenchService's INVITE_SECONDS).
		Phases = { { Name = "come and lapse", Seconds = 11, Run = Kit.Show("PartyInvite") } },
		IsUp = function(): boolean
			return LobbyController.State.Invitation() ~= nil
		end,
		After = Kit.Show("PartyInviteGone"),
	})
	for name, show in { ["trial begun"] = "Trial", ["friend joined"] = "FriendJoined" } do
		table.insert(cases, {
			Name = `show/{name}`,
			Before = inTheClear,
			Phases = { { Name = "receipt", Seconds = 7, Run = Kit.Show(show) } },
			IsUp = Kit.IsUp("Receipt"),
			After = Kit.ShutScreens,
		})
	end
	-- A title not owned: the server marks only owned ones as toasted, so the save does not change.
	table.insert(cases, {
		Name = "show/title toast",
		Before = function()
			inTheClear()
			for _, title in TitlesCore.TITLES do
				if TitlesController.State.Owned()[title.Id] or TitlesController.State.Seen()[title.Id] then continue end
				TitlesController.PutBack({ title.Id })
				return nil
			end
			return "every title is owned"
		end,
		Phases = { { Name = "come", Seconds = 6 } },
		IsUp = TitleToastController.IsShowing,
	})
	-- An emote won, told of; then every emote's card played on the locker's stage, and a slot of the wheel broken open.
	local wasToasted = false
	table.insert(cases, {
		Name = "show/emote toast",
		Before = function()
			wasToasted = false
			inTheClear()
			Kit.Command("emote clear")
			task.wait(1)
			for id in EmotesController.Untold() do
				EmotesController.MarkTold(id)
			end
			return nil
		end,
		Phases = {
			{
				Name = "come",
				Seconds = 7,
				Run = function()
					Kit.Command("emote give gangnam")
				end,
				Each = function()
					if EmoteToastController.IsShowing() then wasToasted = true end
				end,
			},
		},
		IsUp = function(): boolean
			return wasToasted
		end,
	})
	local locker: { Types.TPhase } = {}
	for index, emote in DataCore.Emotes.All do
		table.insert(locker, {
			Name = emote.Name,
			Seconds = 4,
			Run = function()
				if index == 1 then
					LobbyController.ShowEmote(emote.Id)
				else
					EquipmentController.ShowEmote(emote.Id)
				end
			end,
		})
	end
	table.insert(locker, {
		Name = "slot opened",
		Seconds = 5,
		Run = function()
			Kit.Command("emote slot")
		end,
	})
	table.insert(cases, {
		Name = "show/equipment guide",
		Before = tidy,
		Phases = {
			{ Name = "comes in", Seconds = 4, Run = LobbyController.BenchEquipmentGuide },
			{ Name = "EQUIP lit", Seconds = 3 },
		},
		After = LobbyController.CloseClasses,
	})
	table.insert(cases, {
		Name = "show/locker emotes",
		Before = function()
			tidy()
			Common.GiveEmotes()
			return nil
		end,
		Phases = locker,
		After = LobbyController.CloseClasses,
	})
	table.insert(cases, {
		Name = "show/donation",
		-- The money falls only for who is in the room.
		Before = function()
			tidy()
			local lobby = Workspace:FindFirstChild("Lobby")
			local room = if lobby then lobby:FindFirstChild("LEADERBOARDS", true) else nil
			local boards = if room then room:FindFirstChild("Boards") else nil
			local board = if boards then boards:FindFirstChildWhichIsA("BasePart", true) else nil
			if not board then return "no leaderboards here" end
			local middle = (room :: any):GetPivot().Position
			Kit.Stand(CFrame.lookAt(Vector3.new(middle.X, board.Position.Y, middle.Z), board.Position))
			task.wait(2)
			return nil
		end,
		Phases = { { Name = "rain", Seconds = 8, Run = Kit.Show("Donation") } },
	})
	if isAfkWorld then
		table.insert(cases, {
			Name = "show/afk payout",
			Before = inTheClear,
			Phases = { { Name = "fly", Seconds = 5, Run = Kit.Show("AfkPaid") } },
		})
	end
	table.insert(cases, {
		Name = "show/spin",
		Times = 2,
		Before = function()
			tidy()
			DailyController.Open(2)
			task.wait(1.5)
			return if SpinsController.IsShown() then nil else "the spins are not on show"
		end,
		Phases = { { Name = "spin", Seconds = 7, Run = SpinsController.BenchSpin } },
		After = DailyController.Close,
	})
	table.insert(cases, {
		Name = "show/daily gun",
		Before = function()
			tidy()
			DailyController.Open(1)
			task.wait(1.5)
			return nil
		end,
		Phases = { { Name = "reveal", Seconds = 9, Run = Kit.Show("DailyGun") } },
		After = DailyController.Close,
	})
	-- The answers a press on each screen is shown, nothing taken or given.
	table.insert(cases, {
		Name = "show/brew",
		Before = function()
			tidy()
			MutationController.Open()
			task.wait(2)
			return nil
		end,
		Phases = {
			{
				Name = "brew and reveal",
				Seconds = 12,
				Run = function()
					MutationController.BenchBrew(3)
					Kit.Show("Brewed")()
				end,
			},
		},
		IsUp = MutationController.IsOpen,
		After = MutationController.Close,
	})
	-- A cosmetic box's screen and its openings: one prize, ten fed with snacks and the Mythic, with nothing given or spent.
	-- Where no box is out (a live place until one is on) they are skipped.
	table.insert(cases, {
		Name = "show/box",
		Before = function()
			tidy()
			for _, box in DataCore.Boxes.Every do
				if BoxesCore.IsOut(box) then return nil end
			end
			return "no box is out here"
		end,
		Phases = {
			{
				Name = "screen",
				Seconds = 4,
				Run = function()
					LobbyController.SwapTo(BoxesController.Open, BoxesController.IsOpen)
				end,
			},
			{
				Name = "one opened",
				Seconds = 7,
				Run = function()
					BoxesController.BenchOpen({ 10 }, 0, 1000)
				end,
			},
			-- Places in the box's Prizes, a duplicate below 0.
			{
				Name = "ten opened",
				Seconds = 16,
				Run = function()
					BoxesController.BenchOpen({ 2, -10, -11, 12, -13, 10, -6, 7, -5, 11 }, 10, 0)
				end,
			},
			{
				Name = "the mythic",
				Seconds = 18,
				Run = function()
					BoxesController.BenchOpen({ 1 }, 0, 1000)
				end,
			},
		},
		IsUp = BoxesController.IsOpen,
		After = BoxesController.Close,
	})
	-- Somebody's opening out in the plaza as the rest see it, the player standing by the box: ten with a Legendary, then
	-- the Mythic. Nothing is opened.
	table.insert(cases, {
		Name = "show/box crowd",
		Before = function()
			tidy()
			for _, box in DataCore.Boxes.Every do
				if not BoxesCore.IsOut(box) then continue end
				Kit.Stand(cosmeticBox.CORNER * CFrame.new(2, 3, -17))
				return nil
			end
			return "no box is out here"
		end,
		Phases = {
			{ Name = "by the box", Seconds = 3 },
			{
				Name = "ten and a legendary",
				Seconds = 16,
				Run = function()
					BoxesController.BenchCrowd({ 2, -10, -11, 12, -13, 10, -6, 7, -5, 11 }, 10)
				end,
			},
			{
				Name = "the mythic",
				Seconds = 18,
				Run = function()
					BoxesController.BenchCrowd({ 1 }, 0)
				end,
			},
		},
		After = function()
			Kit.Stand(spawnFrame())
		end,
	})
	-- The lab for somebody who never brewed: GOOBER in with his shards, up to the card he lights and waits at. Nothing is
	-- given nor saved.
	table.insert(cases, {
		Name = "show/brew guide",
		Before = function()
			tidy()
			return nil
		end,
		Phases = {
			{ Name = "comes in", Seconds = 5, Run = MutationController.BenchGuide },
			{ Name = "shards given", Seconds = 4 },
		},
		IsUp = MutationController.IsOpen,
		After = MutationController.Close,
	})
	table.insert(cases, {
		Name = "show/how to brew",
		Before = function()
			tidy()
			MutationController.Open()
			task.wait(2)
			return nil
		end,
		Phases = {
			{
				Name = "open",
				Seconds = 3,
				Run = function()
					MutationController.BenchHowTo(true)
				end,
			},
			{
				Name = "shut",
				Seconds = 1.5,
				Run = function()
					MutationController.BenchHowTo(false)
				end,
			},
		},
		IsUp = MutationController.IsOpen,
		After = MutationController.Close,
	})
	table.insert(cases, {
		Name = "show/level rewards",
		Before = function()
			tidy()
			LevelRewardsController.Open()
			task.wait(2)
			return nil
		end,
		Phases = { { Name = "claimed", Seconds = 6, Run = Kit.Show("LevelsClaimed") } },
		IsUp = LevelRewardsController.IsOpen,
		After = LevelRewardsController.Close,
	})
	table.insert(cases, {
		Name = "show/index reveals",
		Before = function()
			tidy()
			Kit.Command("index replay")
			task.wait(1)
			return nil
		end,
		Phases = {
			{ Name = "first page", Seconds = 7, Run = IndexController.Open },
			{
				Name = "next page",
				Seconds = 5,
				Run = function()
					IndexController.TurnTab(1)
				end,
			},
		},
		After = IndexController.Close,
	})
	table.insert(cases, {
		Name = "show/achievements",
		Before = function()
			tidy()
			Kit.Command("achievements unsee")
			OrdersController.Open()
			task.wait(1.5)
			return nil
		end,
		Phases = {
			{
				Name = "play again",
				Seconds = 9,
				Run = function()
					-- From the first tab round to the third.
					OrdersController.TurnTab(-1)
				end,
			},
		},
		After = OrdersController.Close,
	})
end

-- Each offer's card over the lobby, its scene playing (a pass's is a card without one: the first stands for them all).
local function addOffers(cases: { Types.TCase })
	local hasPass = false
	for _, offer in ShopCore.OFFERS do
		local isPass = offer.Section == "Passes"
		-- Gems and snacks have no card of their own: they are bought off the shop's.
		if (isPass and hasPass) or offer.Section == "Gems" or offer.Section == "Snacks" then continue end
		hasPass = hasPass or isPass
		table.insert(cases, {
			Name = `offer/{offer.Name}`,
			Before = tidy,
			Phases = {
				{
					Name = "open",
					Seconds = 6,
					Run = function()
						ShopController.ShowOffer(offer.Name)
					end,
				},
				{ Name = "shut", Seconds = 1, Run = ShopController.ClosePopup },
			},
			IsUp = ShopController.IsPopupUp,
			After = ShopController.ClosePopup,
		})
	end
end

-- Called in from a weapon's slab: the mist, held in her legs with the screen up, a restock spun, and out.
local function addMarket(cases: { Types.TCase })
	if not LairCore.IS_BUILT then return end
	local function leave()
		Kit.PressExit("BlackMarket")
	end
	table.insert(cases, {
		Name = "market/visit",
		Before = inTheClear,
		Phases = {
			{
				Name = "taken in",
				Seconds = 9,
				Run = function()
					-- One that hangs there now: the screen opens on its cocoon.
					local window = BlackMarketCore.WindowAt(Workspace:GetServerTimeNow())
					BlackMarketController.Summon(BlackMarketCore.Stock(window)[1].Id)
				end,
			},
			{ Name = "held", Seconds = 4 },
			-- She hauls the cocoon up and cuts it open over them.
			{ Name = "bought", Seconds = 7, Run = Kit.Show("MarketBought") },
			{
				Name = "restock",
				Seconds = 6,
				Run = function()
					task.spawn(Kit.Command, "market restock")
				end,
			},
			{ Name = "let out", Seconds = 7, Run = leave },
		},
		IsUp = BlackMarketController.IsOpen,
		After = function()
			BlackMarketController.Close()
			Kit.Command("market clear")
			task.wait(1)
		end,
		Note = function()
			return { IsStillInside = BlackMarketController.IsVisiting() }
		end,
	})
end

-- The tutorial's results, up past the arrow by LOBBY and then put away, and GOOBER's two gifts, played through: each lit
-- button pressed for the runner. What it takes back of the save first is
-- held, and put back after (BenchService).
local LOBBY_SCENES =
	table.freeze({ "Weapons", "Gun", "Armed", "Character", "Ability", "Raised", "Daily", "Tomorrow", "Free" })
local function addTutorial(cases: { Types.TCase })
	if isAfkWorld then return end
	local reached = 0
	local hasBegun = false
	local pressAt = 0
	local function at(): number
		local phase = LobbyTutorialController.PhaseOn()
		if phase then
			hasBegun = true
			reached = math.max(reached, table.find(LOBBY_SCENES, phase) or 0)
		elseif hasBegun then
			reached = #LOBBY_SCENES + 1
		end
		return reached
	end
	local presses: { [string]: () -> () } = {
		Weapons = LobbyController.OpenWeapons,
		Gun = function()
			Kit.PressKey("Weapons", Enum.KeyCode.ButtonA)
		end,
		Character = LobbyController.OpenClasses,
		Ability = function()
			Kit.PressKey("Classes", Enum.KeyCode.ButtonX)
		end,
		Daily = DailyRewardsController.Claim,
	}
	local stages: { Types.TPhase } = {}
	for index, name in LOBBY_SCENES do
		stages[index] = {
			Name = name,
			Seconds = 20,
			Run = function()
				pressAt = PRESS_EVERY
			end,
			Each = function(elapsed: number)
				local press = presses[name]
				if not press or elapsed < pressAt or LobbyTutorialController.PhaseOn() ~= name then return end
				pressAt = elapsed + PRESS_EVERY
				press()
			end,
		}
	end
	local phases = Kit.Through(stages, at)
	-- Left alone: they go by themselves, to the gift over their button.
	table.insert(phases, 1, { Name = "Results", Seconds = 12 })
	table.insert(phases, 2, { Name = "ResultsClose", Seconds = 1, Run = LobbyEnteringController.Close })
	table.insert(cases, {
		Name = "tutorial/lobby",
		Before = function()
			inTheClear()
			reached, hasBegun = 0, false
			Kit.TakeGifts()
			Kit.Command("tutorial on")
			return nil
		end,
		Phases = phases,
		Note = function()
			return { Reached = LOBBY_SCENES[reached] or (if reached == 0 then "nothing" else "the end") }
		end,
		After = function()
			Kit.Command("tutorial off")
			task.wait(1)
			tidy()
			Kit.PutGiftsBack()
			task.wait(2)
		end,
	})
end

-- The tutorial's results with the squad's photo on them, which waits for the avatar and its pictures: up long enough to
-- press SHARE by hand. Pressed here it would put Roblox's own menu over the cases that follow.
local function addSquadPhoto(cases: { Types.TCase })
	local hasCome = false
	table.insert(cases, {
		Name = "tutorial/photo",
		Before = function()
			tidy()
			hasCome = false
			return nil
		end,
		Phases = {
			{
				Name = "come",
				Seconds = 12,
				Run = function()
					task.spawn(Kit.Command, "tutorial results")
				end,
				Each = function()
					if hasCome then return end
					local results = Players.LocalPlayer.PlayerGui:FindFirstChild("LobbyEntering")
					local share = if results then results:FindFirstChild("Share", true) else nil
					hasCome = share ~= nil and share:IsA("GuiObject") and share.AbsoluteSize.X > 20
				end,
			},
			{ Name = "stand", Seconds = 14 },
			{ Name = "close", Seconds = 3, Run = LobbyEnteringController.Close },
		},
		IsUp = function(): boolean
			return hasCome
		end,
		Note = function()
			return { HasPhoto = hasCome }
		end,
	})
end

-- Which lights of the plaza a `turns/lit` case turns off: the big ones, else by whose they are.
local LIT = table.freeze({
	{ Name = "PLAY", Range = 80 },
	{ Name = "blue", Range = 40 },
	{ Name = "market", Under = "BlackMarket" },
	{ Name = "plants", Under = "plantbed" },
	{ Name = "lamps", Under = "lamp" },
	{ Name = "walls", Under = "Lighting" },
})

local function litOf(light: Light): string?
	for _, group in LIT :: { any } do
		if group.Range and (light :: any).Range >= group.Range then return group.Name end
		if group.Under and light:FindFirstAncestor(group.Under) then return group.Name end
	end
	return nil
end

-- Every `class` under `root` (that `isOne`, if given) with its `property` at `value`, until what it returns is called.
local function held(
	root: Instance,
	class: string,
	property: string,
	value: any,
	isOne: ((one: any) -> boolean)?
): () -> ()
	local was: { [any]: any } = {}
	for _, one in root:QueryDescendants(class) :: { any } do
		if one[property] == value or (isOne and not isOne(one)) then continue end
		was[one] = one[property]
		one[property] = value
	end
	return function()
		for one, before in was do
			one[property] = before
		end
	end
end

-- The parts of the plaza's picture, and how each is taken out of it.
local function pictureParts(): { Common.TPart }
	local parts: { Common.TPart } = {
		{
			Name = "shadows",
			Off = function()
				Lighting.GlobalShadows = false
				return function()
					Lighting.GlobalShadows = true
				end
			end,
		},
		{
			Name = "light shadows",
			Off = function()
				return held(Workspace, "Light", "Shadows", false)
			end,
		},
		{
			Name = "lights",
			Off = function()
				return held(Workspace, "Light", "Enabled", false)
			end,
		},
		{
			Name = "post effects",
			Off = function()
				return held(Lighting, "PostEffect", "Enabled", false)
			end,
		},
	}
	-- What a big screen's every pixel pays for: what is laid over the walls, what is seen through, the signs, the HUD, and last
	-- the whole map gone, which leaves the sky and what the engine asks of an empty frame.
	local over: { Common.TPart } = {
		{
			Name = "decals",
			Off = function()
				return held(Workspace, "Decal", "Transparency", 1)
			end,
		},
		{
			-- The studs as pictures over their wall against one map in the wall's own material: only in a place with both
			-- (the pieces tagged, the material there).
			Name = "stud pictures",
			Off = function()
				local pictures = held(Workspace, "Texture", "Transparency", 1, function(one: Texture)
					return one.Parent ~= nil and one.Parent:HasTag("StudSwap")
				end)
				local walls = held(Workspace, "BasePart", "MaterialVariant", "LobbyStud", function(one: BasePart)
					return one:HasTag("StudSwap")
				end)
				return function()
					pictures()
					walls()
				end
			end,
		},
		{
			Name = "see-through",
			Off = function()
				return held(Workspace, "BasePart", "Transparency", 1, function(part: BasePart)
					return part.Transparency > 0
				end)
			end,
		},
		{
			Name = "signs",
			Off = function()
				return held(Workspace, "LayerCollector", "Enabled", false)
			end,
		},
		{
			Name = "HUD",
			Off = function()
				return held(Players.LocalPlayer.PlayerGui, "ScreenGui", "Enabled", false)
			end,
		},
		{
			Name = "boards",
			Off = function()
				return held(Players.LocalPlayer.PlayerGui, "SurfaceGui", "Enabled", false)
			end,
		},
		{
			Name = "tags",
			Off = function()
				local own = held(Players.LocalPlayer.PlayerGui, "BillboardGui", "Enabled", false)
				local world = held(Workspace, "BillboardGui", "Enabled", false)
				return function()
					own()
					world()
				end
			end,
		},
		{
			Name = "particles",
			Off = function()
				return held(Workspace, "ParticleEmitter", "LocalTransparencyModifier", 1)
			end,
		},
		{
			Name = "map",
			Off = function()
				local lobby = Workspace:FindFirstChild("Lobby")
				if not lobby then
					return function() end
				end
				local bricks = held(lobby, "BasePart", "LocalTransparencyModifier", 1)
				local decals = held(lobby, "Decal", "LocalTransparencyModifier", 1)
				return function()
					bricks()
					decals()
				end
			end,
		},
	}
	for _, part in over do
		table.insert(parts, part)
	end
	for _, group in LIT do
		table.insert(parts, {
			Name = `lit {group.Name}`,
			Off = function()
				return held(Workspace, "Light", "Enabled", false, function(light: Light)
					return litOf(light) == group.Name
				end)
			end,
		})
	end
	return parts
end

-- What each of them costs: off and on by turns while the view goes once round from the spawn, so both halves see the same
-- (read by tools/bench/turns.py, as the Game's turns/ are).
local function addTurns(cases: { Types.TCase })
	for _, part in pictureParts() do
		-- The lowest graphics have none to take away.
		if part.Name == "shadows" and not Lighting.GlobalShadows then continue end
		local undo: (() -> ())? = nil
		local phases: { Types.TPhase } = {}
		for index, isWith in { true, false, false, true, true, false, false, true } do
			table.insert(phases, {
				Name = `turn {index}`,
				Seconds = 0.8,
				Run = function()
					if isWith == (undo == nil) then return end
					if undo then
						undo()
						undo = nil
					else
						undo = part.Off()
					end
				end,
			})
			table.insert(phases, {
				Name = `{if isWith then "with" else "without"} {index}`,
				Seconds = 3,
				Each = Kit.Spin(1 / 3),
			})
		end
		table.insert(cases, {
			Name = `turns/{part.Name}`,
			Before = function()
				tidy()
				Kit.Stand(spawnFrame())
				task.wait(2)
				return nil
			end,
			Phases = phases,
			After = function()
				if undo then undo() end
				undo = nil
			end,
		})
	end
end

-- The same view with each of the lights that cost the most taken away, to be photographed (a phase a picture): what a cheaper
-- one would change. Three places: the plaza towards PLAY, PLAY's mouth and inside its hall.
local function addLightLooks(cases: { Types.TCase })
	local ahead = CFrame.Angles(0, math.pi / 2, 0)
	for name, at in
		{ plaza = Vector3.new(-50, 6, -12), mouth = Vector3.new(-125, 8, -12), hall = Vector3.new(-215, 14, -12) }
	do
		local undo: (() -> ())? = nil
		local function only(change: (() -> () -> ())?): () -> ()
			return function()
				if undo then undo() end
				undo = if change then change() else nil
			end
		end
		local function without(group: string): () -> () -> ()
			return function()
				return held(Workspace, "Light", "Enabled", false, function(light: Light)
					return litOf(light) == group
				end)
			end
		end
		table.insert(cases, {
			Name = `lights/{name}`,
			Before = function()
				tidy()
				Kit.Stand(CFrame.new(at) * ahead)
				task.wait(3)
				return nil
			end,
			Phases = {
				{ Name = "now", Seconds = 4, Run = only(nil) },
				{
					Name = "no light shadows",
					Seconds = 4,
					Run = only(function()
						return held(Workspace, "Light", "Shadows", false)
					end),
				},
				{ Name = "no PLAY light", Seconds = 4, Run = only(without("PLAY")) },
				{ Name = "no blue lights", Seconds = 4, Run = only(without("blue")) },
				{ Name = "now again", Seconds = 4, Run = only(nil) },
			},
			After = only(nil),
		})
	end
end

-- Stands the body at the spawn with its own view up the plaza, the leaderboards straight ahead. The view did not always
-- take the turn (two runs were measured looking at the theatre, 2026-12-30), and what is drawn is what is measured: turned
-- again until it has, else why the case cannot run.
local function standAtSpawn(): string?
	tidy()
	local at = spawnFrame()
	for _ = 1, 5 do
		Kit.Stand(at)
		task.wait(0.5)
		local look = Workspace.CurrentCamera.CFrame.LookVector * Vector3.new(1, 0, 1)
		if look.Magnitude > 0 and look.Unit:Dot(at.LookVector * Vector3.new(1, 0, 1)) > 0.95 then return nil end
	end
	return "the view would not turn up the plaza"
end

-- The lobby once its shut screens are built behind the player (UI/Breath, the first minutes after a join, which place/ is
-- walked in): its spots again, and what each of our hooks costs a body standing at the spawn.
local SETTLED_HOOKS = table.freeze({
	{ "UiClock" },
	{ "TheatreController" },
	{ "LeaderboardController" },
	{ "RangeController" },
	{ "SkyController" },
	{ "AbilityController" },
	{ "BoxesController" },
	{ "BodyPoseController1", "BodyPoseController2" },
	{ "WarmAssetsHear", "WarmAssetsStage", "WarmAssetsTurns" },
})
local function addSettled(cases: { Types.TCase })
	local places = table.clone(cases)
	table.insert(cases, {
		Name = "settled/wait",
		Before = tidy,
		Phases = { { Name = "first minutes", Seconds = 90 } },
	})
	for _, case in places do
		local again = table.clone(case)
		again.Name = `settled/{case.Name}`
		again.IsBase = nil
		table.insert(cases, again)
	end
	local parts: { Common.TPart } = {}
	for _, part in pictureParts() do
		-- Too much to take out and put back twice a second.
		if part.Name ~= "map" then table.insert(parts, part) end
	end
	for _, labels in SETTLED_HOOKS do
		table.insert(parts, Common.Held(labels))
	end
	for _, part in parts do
		table.insert(
			cases,
			Common.Quick(`quick/settled {part.Name}`, part, standAtSpawn, { { Name = "stand", Seconds = 3 } })
		)
	end
end

function Cases.Build(): { Types.TCase }
	hasRange = nil
	EquipmentController.LetGoLesson()
	local cases: { Types.TCase } = {}
	for _, spot in spots() do
		table.insert(cases, {
			Name = `place/{spot.Name}`,
			IsBase = spot.Name == "spawn",
			Before = function()
				tidy()
				Kit.Stand(spot.At)
				task.wait(2)
				return nil
			end,
			Phases = {
				{ Name = "look round", Seconds = LOOK_SECONDS, Each = Kit.Spin(1 / LOOK_SECONDS) },
				{
					Name = "walk",
					Seconds = 3,
					Run = function()
						Kit.Walk(true)
					end,
				},
			},
			After = function()
				Kit.Walk(false)
			end,
		})
	end
	local theatre = theatreFrame()
	if theatre then
		table.insert(cases, {
			Name = "place/theatre",
			Before = function()
				tidy()
				Kit.Stand(theatre)
				return nil
			end,
			Phases = { { Name = "show", Seconds = SHOW_SECONDS } },
		})
	end
	addSettled(cases)
	addTurns(cases)
	if not isAfkWorld then addLightLooks(cases) end
	local screensFrom = #cases + 1
	Common.Screens(cases, {
		Party = true,
		PadExit = true,
		-- Plates and confirms over a screen, the invites (no window of their own).
		unnamed = true,
		-- Owed, never opened by hand: show/welcome back.
		Comeback = true,
	})
	for index = screensFrom, #cases do
		local before = cases[index].Before
		cases[index].Before = function()
			tidy()
			if RangeController.IsInside() then
				Kit.Stand(spawnFrame())
				task.wait(1.5)
			end
			return if before then before() else nil
		end
	end
	addOffers(cases)
	addShows(cases)
	addMarket(cases)
	-- No pad to play from in the AFK world, nor a run to come back from.
	if not isAfkWorld then
		addParty(cases)
		addUnlocks(cases)
		-- On foot, then each in a movement of their own.
		for _, squad in { { Name = "stage", Words = "results 4" }, { Name = "movements", Words = "results 4 mix" } } do
			table.insert(cases, {
				Name = `results/{squad.Name}`,
				Before = tidy,
				Phases = {
					{
						Name = "open",
						Seconds = 6,
						Run = function()
							task.spawn(Kit.Command, squad.Words)
						end,
					},
					{ Name = "stand", Seconds = 6 },
					{ Name = "close", Seconds = 3, Run = LobbyEnteringController.Close },
				},
			})
		end
	end
	addTutorial(cases)
	if not isAfkWorld then addSquadPhoto(cases) end
	Common.Guns(cases, inRange, function(_: string, id: number)
		RangeController.Try(id)
		task.wait(1.5)
	end)
	Common.Abilities(cases, inRange, function()
		task.wait(RangeCore.ABILITY_QUICK_SECONDS)
	end)
	Common.Looks(cases, inRange)
	Common.Emotes(cases, inTheClear, 11)
	Common.Paint(cases)

	return cases
end

return Cases

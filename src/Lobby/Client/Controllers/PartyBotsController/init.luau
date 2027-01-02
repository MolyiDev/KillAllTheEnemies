-- The bots a party's host fills its free places with (LobbyService's pads, BotsCore), on this client: every pad's bots sat in
-- their pods as members are, in the pose of their place and through the launch, and, over the places of the party this
-- player is in, the plates (Plates): ADD BOT over each black body and REMOVE over each bot, the host's alone, and what a bot
-- is for everybody. The server decides who comes; a press names a place.
--
-- LobbyController and DropBayController draw a bot's place as taken because its body is given to them (AddBody).
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterPlayer = game:GetService("StarterPlayer")
local Workspace = game:GetService("Workspace")
local Ignis = require(ReplicatedStorage.Packages.Ignis)
local NetworkMeta = require(StarterPlayer.StarterPlayerScripts.GlobalClient.NetworkMeta)
local DropBayController = require(script.Parent.DropBayController)
local LobbyController = require(script.Parent.LobbyController)
local MissionMapController = require(script.Parent.MissionMapController)
local Plates = require(script.Plates)
local GamepadController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.GamepadController)
local botBody = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.botBody)
local bravoFace = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.bravoFace)
local frameLabel = require(StarterPlayer.StarterPlayerScripts.GlobalClient.Utils.frameLabel)
local isPosed = require(StarterPlayer.StarterPlayerScripts.GlobalClient.Utils.isPosed)
local BotsCore = require(ReplicatedStorage.GlobalShared.Core.BotsCore)
local DataCore = require(ReplicatedStorage.GlobalShared.Core.DataCore)
local SwitchesCore = require(ReplicatedStorage.GlobalShared.Core.SwitchesCore)
local PadsCore = require(ReplicatedStorage.Shared.Core.PadsCore)
local podClips = require(ReplicatedStorage.GlobalShared.Utils.podClips)
local ESystems = require(ReplicatedStorage.Types.Enums.ESystems)

local ServerNetworkLobby = NetworkMeta.Server.Lobby
local ClientNetworkLobby = NetworkMeta.Client.Lobby

local LocalPlayer = Players.LocalPlayer
local EPhase = PadsCore.EPhase
local UP = Vector3.yAxis

local Tune = table.freeze({
	-- A pose fades in over this long; the launch's clips change over this fast, and when (LobbyService's playLaunch).
	POSE_FADE = 0.3,
	LAUNCH_FADE = 0.15,
	DROP_AT = 1,
	-- A body waits this far under its seat until its pose is on it.
	UNDER = 60,
	-- Its pose has not come in this long: it sits as it is.
	POSE_WAIT = 4,
	-- Where a plate's foot stands in its pod's frame (studs): in the doorway, straight under the pod's name and clear of a
	-- sitter's head. Off the seat, deep in the pod, it stood up to 77 px aside of the name on the outer pods.
	PLATE = Vector3.new(0, 6.96, -3.96),
	-- And REMOVE's, by place: under the feet of who sits there, the outer two, a pair, past the legs the last one stretches
	-- out; and how far down the page (its px at 1080) it may go: clear of START NOW, or of FRIEND BOOST, which a phone's
	-- shape draws higher up the pods.
	REMOVE = table.freeze({
		Vector3.new(0, 0.06, -4.2),
		Vector3.new(0, 0.06, -4.2),
		Vector3.new(0, -1.18, -4.2),
		Vector3.new(0, -1.18, -4.2),
	}),
	REMOVE_LOWEST = table.freeze({ 810, 810, 949, 949 }),
	-- Not until the view is this near its place: it comes back from the mission map, or glides in.
	PLATE_NEAR = 48,
	-- A recruit's face as they wait.
	MOOD = "Determined",
})

type TBot = {
	Pad: number,
	Spot: number,
	UserId: number,
	Recruit: number,
	Name: string,
	Class: number,
	Model: Model?,
	Root: BasePart?,
	Tracks: { [string]: AnimationTrack },
	Clip: string?,
	-- os.clock its body was made at.
	LoadedAt: number,
	-- Sat down: given to the lobby as a body.
	IsIn: boolean,
	-- os.clock its party's launch began at.
	LaunchedAt: number?,
}

local PartyBotsController = {}

-- By pad, then by place.
local bots: { { [number]: TBot } } = {}
local pads: { BasePart } = {}
local plates: { Plates.TPlate } = {}
local folder: Folder? = nil
-- A plate may be on the screen.
local arePlatesUp = false

local function folderOf(): Folder
	local found = folder
	if found then return found end
	local made = Instance.new("Folder")
	made.Name = "PartyBots"
	made.Parent = Workspace
	folder = made
	return made
end

local function drop(bot: TBot)
	local model = bot.Model
	if not model then return end
	LobbyController.DropBody(model)
	DropBayController.DropBody(model)
	model:Destroy()
end

local function isHere(bot: TBot): boolean
	local held = bots[bot.Pad]
	return held ~= nil and held[bot.Spot] == bot
end

local function load(bot: TBot)
	local model = botBody.LoadAsync(bot.UserId, bot.Recruit)
	if not model then return end
	if not isHere(bot) then
		model:Destroy()
		return
	end
	local root = model.PrimaryPart :: BasePart
	root.CFrame = PadsCore.SeatAt(pads[bot.Pad], bot.Spot) - UP * Tune.UNDER
	model.Parent = folderOf()
	botBody.Dress(model, bot.Recruit, bot.Class)
	bot.Model, bot.Root, bot.LoadedAt = model, root, os.clock()
	local own = BotsCore.OURS[bot.Recruit]
	if own then bravoFace.SetMood(own.Face, Tune.MOOD) end
end

-- The clip its body is on: its place's pose, or the launch's `t` seconds in.
local function stepClip(bot: TBot, model: Model)
	local pose = PadsCore.POSES[bot.Spot]
	local since = bot.LaunchedAt
	if not since then
		botBody.Play(bot, model, pose, Tune.POSE_FADE)
		return
	end
	local t = os.clock() - since
	local out = podClips.OUTS[pose]
	if out and t < podClips.CLIPS[out].Seconds - 0.05 then
		botBody.Play(bot, model, out, Tune.LAUNCH_FADE)
	elseif t < Tune.DROP_AT then
		botBody.Play(bot, model, "Seat", if out then Tune.LAUNCH_FADE else Tune.POSE_FADE)
	elseif t < Tune.DROP_AT + podClips.CLIPS.Launch.Seconds - 0.05 then
		botBody.Play(bot, model, "Launch", Tune.LAUNCH_FADE)
	else
		botBody.Play(bot, model, "Ride", Tune.LAUNCH_FADE)
	end
end

local function stepBot(bot: TBot): boolean
	local model, root = bot.Model, bot.Root
	if not model or not root then return false end
	local view = LobbyController.PadView(bot.Pad)
	local isLeaving = view ~= nil and view.Phase() == EPhase.Teleporting
	if isLeaving ~= (bot.LaunchedAt ~= nil) then bot.LaunchedAt = if isLeaving then os.clock() else nil end
	stepClip(bot, model)
	if not bot.IsIn and (isPosed(model) or os.clock() - bot.LoadedAt > Tune.POSE_WAIT) then
		bot.IsIn = true
		root.CFrame = PadsCore.SeatAt(pads[bot.Pad], bot.Spot)
		LobbyController.AddBody(model, root)
		DropBayController.AddBody(model, root, bot.Name)
	end
	return bot.Recruit > 0
end

-- The button a pad's selection was on has gone (pressed, or a player took the place). A bot sat down: onto the next open
-- place's ADD BOT, so A fills the party, or its REMOVE with none left. Else the place's own, the next open one's or EXIT.
local function refocus(spot: number)
	local own = `Place{spot}>`
	GamepadController.SetFocus(function(): GuiObject?
		local kind = plates[spot].Kind()
		local found = GamepadController.FirstIn("PartyBots", if kind == "Remove" then { "AddBot", own } else { own })()
		-- Its next button is still growing in: waited for, or the selection jumped to another place's.
		if found or kind == "Add" or kind == "Remove" then return found end
		return GamepadController.FirstIn("PartyBots", { "AddBot" })()
			or GamepadController.FirstIn("PadExit", { "Exit" })()
	end)
end

-- What stands over a place: a bot's own plate, or ADD BOT over a free one while the host may (`canAdd`).
local function kindOver(bot: TBot?, isHost: boolean, canAdd: boolean, isTaken: boolean): Plates.TKind
	if bot then return if isHost then "Remove" else "Tag" end
	return if canAdd and not isTaken then "Add" else "None"
end

-- Where a plate over place `spot` of `pad` stands on the screen, and how far down it REMOVE is; nil while the view is not
-- at the bay.
local function plateAt(camera: Camera, pad: BasePart, spot: number): (Vector2?, number)
	local pod = PadsCore.PodAt(pad, spot)
	local point = camera:WorldToViewportPoint(pod * Tune.PLATE)
	if point.Z <= 0 or point.Z >= Tune.PLATE_NEAR then return nil, 0 end
	local lowest = LobbyController.PageTop() + Tune.REMOVE_LOWEST[spot] * LobbyController.PageScale()
	local foot = camera:WorldToViewportPoint(pod * Tune.REMOVE[spot]).Y
	return Vector2.new(point.X, point.Y), math.min(foot, lowest)
end

-- The plates over this player's party, by what the pad says now. Out of a party this is one look a frame.
local function stepPlates()
	local state = LobbyController.State
	local index = state.CurrentPad()
	local pad, view = pads[index], LobbyController.PadView(index)
	if
		not pad
		or not view
		or view.Phase() ~= EPhase.Open
		or state.IsChoosing()
		or state.IsInviteOpen()
		or MissionMapController.IsOpen()
	then
		if not arePlatesUp then return end
		local selectedSpot = Plates.SpotOf(GuiService.SelectedObject)
		arePlatesUp = false
		-- Only as the party launches: leaving it, or a window over it, moves the selection itself.
		if selectedSpot and view and view.Phase() ~= EPhase.Open then refocus(selectedSpot) end
		for _, plate in plates do
			Plates.Show(plate, "None", nil, 0, "")
		end
		return
	end

	arePlatesUp = true
	local isHost = view.HostId() == LocalPlayer.UserId
	local held, count = bots[index] or {}, view.Bots()
	local most = view.MaxPlayers()
	local canAdd = isHost
		and count < BotsCore.MOST
		and view.Count() + count < most
		and SwitchesCore.IsSystemOn(ESystems.Bots)
	local camera = Workspace.CurrentCamera
	local taken = LobbyController.TakenSpots()
	local selectedSpot = Plates.SpotOf(GuiService.SelectedObject)
	for spot, plate in plates do
		local bot = held[spot]
		local isTaken = bit32.btest(taken, bit32.lshift(1, spot - 1))
		local kind = if spot <= most then kindOver(bot, isHost, canAdd, isTaken) else "None"
		local at: Vector2?, foot = nil, 0
		if kind ~= "None" then
			at, foot = plateAt(camera, pad, spot)
		end
		if not at then kind = "None" end
		local class = if bot then DataCore.Classes.ById[bot.Class] else nil
		local isChanged = plate.Kind() ~= kind
		Plates.Show(plate, kind, at, foot, if class then class.Name else "")
		if isChanged and spot == selectedSpot then refocus(spot) end
	end
end

local function step()
	if #pads == 0 then return end
	local hasFace = false
	for _, held in bots do
		for _, bot in held do
			if stepBot(bot) then hasFace = true end
		end
	end
	if hasFace then bravoFace.Step() end
	stepPlates()
end

ServerNetworkLobby.PadBots.On(function(index: number, list)
	-- The pads are looked for once the place has loaded (OnStart); the server's word can come first.
	local held = bots[index] or {}
	bots[index] = held
	local seen: { [number]: boolean } = {}
	for _, told in list do
		seen[told.Spot] = true
		local bot = held[told.Spot]
		if bot and bot.UserId == told.UserId and bot.Recruit == told.Recruit then continue end
		if bot then drop(bot) end
		local made: TBot = {
			Pad = index,
			Spot = told.Spot,
			UserId = told.UserId,
			Recruit = told.Recruit,
			Name = told.Name,
			Class = told.Class,
			Model = nil,
			Root = nil,
			Tracks = {},
			Clip = nil,
			LoadedAt = 0,
			IsIn = false,
			LaunchedAt = nil,
		}
		held[told.Spot] = made
		if #pads > 0 then task.spawn(load, made) end
	end
	for spot, bot in held do
		if seen[spot] then continue end
		held[spot] = nil
		drop(bot)
	end
	local view = LobbyController.PadView(index)
	if view then view.Bots(#list) end
end)

PartyBotsController.OnStart = function()
	pads = PadsCore.GetPads()
	for index, held in bots do
		local count = 0
		for _, bot in held do
			count += 1
			task.spawn(load, bot)
		end
		local view = LobbyController.PadView(index)
		if view then view.Bots(count) end
	end
	plates = Plates.Build(LobbyController.State.PageScale, #PadsCore.PODS, function(spot: number, isAdding: boolean)
		ClientNetworkLobby.ChangeBot.Fire(spot, isAdding)
	end)
	-- After the camera: a plate is over its place on the frame that is drawn.
	RunService:BindToRenderStep("PartyBots", Enum.RenderPriority.Camera.Value + 2, frameLabel("PartyBots", step))
end

return Ignis.Register(PartyBotsController)

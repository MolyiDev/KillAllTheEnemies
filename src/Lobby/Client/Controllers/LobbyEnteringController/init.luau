-- The results of the last run, back in the lobby (UIMatt.md, Lobby Entering): the server sends the run the profile
-- holds as it loads (Results.Show), whether the player came back from it or walked out of it and came in again, and
-- LOBBY drops it (Results.Dismiss). The camera goes to the station's recovery bay (Stage), where the squad's pods come
-- home and they step out under their tags (Squad); Header and Stats are over it, and after the tutorial the squad's old
-- photo, to share (Photo, UI/PhotoPicker). This owns the state, loads the squad's avatars, cuts to black and back
-- across each jump of the camera, and drives the stage and the clock.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterPlayer = game:GetService("StarterPlayer")
local Workspace = game:GetService("Workspace")
local Ignis = require(ReplicatedStorage.Packages.Ignis)
local vide = require(ReplicatedStorage.Packages.vide)
local NetworkMeta = require(StarterPlayer.StarterPlayerScripts.GlobalClient.NetworkMeta)
-- Through PlayerScripts, the copy that runs: requiring the StarterPlayer one would load a second controller.
local ProfileController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.ProfileController)
local GamepadController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.GamepadController)
local photoShare = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.photoShare)
local printShot = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.printShot)
local squadFigure = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.squadFigure)
local HeldPictures = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.HeldPictures)
local LoadingGate = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.LoadingGate)
local Motion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Motion)
local PhotoPicker = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.PhotoPicker)
local ScreenMotion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.ScreenMotion)
local SquadPrint = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.SquadPrint)
local Theme = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Theme)
local Header = require(script.Header)
local OffBoards = require(script.OffBoards)
local Gift = require(script.Gift)
local Photo = require(script.Photo)
local Squad = require(script.Squad)
local Stage = require(script.Stage)
local Stats = require(script.Stats)
local Types = require(script.Types)
local DataCore = require(ReplicatedStorage.GlobalShared.Core.DataCore)
local EquipmentCore = require(ReplicatedStorage.GlobalShared.Core.EquipmentCore)
local classAvatar = require(script.Parent.Parent.Utils.classAvatar)
local fitBody = require(ReplicatedStorage.GlobalShared.Utils.Functions.fitBody)
local TData = require(ReplicatedStorage.Types.TData)
local TProfile = require(ReplicatedStorage.Types.TProfile)
local frameLabel = require(StarterPlayer.StarterPlayerScripts.GlobalClient.Utils.frameLabel)
local uiSounds = require(StarterPlayer.StarterPlayerScripts.GlobalClient.Utils.uiSounds)

local ServerNetworkResults = NetworkMeta.Server.Results
local ClientNetworkResults = NetworkMeta.Client.Results

local LocalPlayer = Players.LocalPlayer
local create = vide.create
local source = vide.source
local Progress = Motion.Progress

-- It opens and shuts as every screen does (ScreenMotion), under a cut of its own across the camera's jumps.
local Timing = table.freeze({
	CLOSE = ScreenMotion.Timing.OUT,
	-- A light dim over the stage, so the panels lift off it.
	DIM = 0.15,
	-- The cut across a jump of the camera: in from black as the screen opens; as it closes, to black by the end of
	-- CLOSE (the camera goes back to the player there), then out of it.
	CUT_OPEN = 0.5,
	CUT_CLOSE = 0.35,
	-- The cut starts lifting.
	LIFTS = 0.05,
	-- With a gift waiting: the results go by themselves this long after they came, the gift and the photo each seen for
	-- STAYS at least (a photo not in by PHOTO_LATEST is not waited for), the button filling over the last CHARGE; and TAKEN
	-- after the press (the card is struck again, and seen to be). A frame counts for FRAME at most: a phone's lobby freezes
	-- as it settles, and the time to read them never goes with it.
	LEADS = 8,
	STAYS = 4.5,
	PHOTO_LATEST = 12,
	CHARGE = 3,
	TAKEN = 0.22,
	FRAME = 0.1,
})
-- Whether the tutorial's results offer the squad's photo: false, and they are as they were without it.
local HAS_PHOTO = true
-- What a friend who joins through a shared photo carries (JoinData).
local PHOTO_LAUNCH = "SquadPhoto"
-- Seconds between two tries at the player's figure for it.
local FIGURE_EVERY = 0.1
local RENDER_STEP = "LobbyEnteringStage"

local LobbyEnteringController = {}

local state: Types.TState = {
	Scale = source(1),
	Width = source(Theme.DESIGN_HEIGHT * 16 / 9),
	Now = source(os.clock()),
	IsOpen = source(false),
	ToggledAt = source(-math.huge),
	Record = source(nil :: TProfile.TMatchRecord?),
	Members = source({} :: { Types.TMember }),
	TotalGems = source(0),
	Figure = source(nil :: Model?),
	PhotoAt = source(math.huge),
	MayShare = source(false),
	IsPicking = source(false),
	PickedAt = source(-math.huge),
	Gift = source(nil :: TData.TGun?),
	GiftAt = source(math.huge),
	TakenAt = source(math.huge),
	Charge = source(0),
}

-- Whether the results are up, for the lobby's screen to step aside (LobbyController's cover).
LobbyEnteringController.IsOpen = state.IsOpen

-- `images` held ready, each drawn `width` px wide of the screen's design. By the screen's shorter side: they are asked for
-- under the loading screen, where a phone still stands upright.
local function hold(images: { string }, width: number): { ImageLabel }
	local viewport = Workspace.CurrentCamera.ViewportSize
	return HeldPictures.Hold(images, math.ceil(width * math.min(viewport.X, viewport.Y) / Theme.DESIGN_HEIGHT))
end

-- The gift's pictures, held from the lobby's word on it until it is had or the results have gone.
local giftHeld: { ImageLabel } = {}

-- The gun the lobby gives next, nil for none: the tutorial's results lead to it (LobbyTutorialController's word).
LobbyEnteringController.LeadTo = function(gun: TData.TGun?)
	if gun and gun == state.Gift() and #giftHeld > 0 then return end
	HeldPictures.LetGo(giftHeld)
	if gun then giftHeld = hold(Gift.PicturesOf(gun), Gift.PAGE) end
	state.Gift(gun)
end

LobbyEnteringController.IsLed = function(): boolean
	return Gift.IsLed(state)
end

-- Whether the gift has struck its card, was gone for, and has the photo's choice over it.
LobbyEnteringController.IsGiftDown = function(): boolean
	return state.Now() - state.ToggledAt() >= state.GiftAt() + Gift.FALL
end

LobbyEnteringController.IsGiftTaken = function(): boolean
	return state.TakenAt() < math.huge
end

LobbyEnteringController.IsPicking = state.IsPicking

-- Counts the records shown: an avatar that loads for one already gone is thrown away.
local generation = 0
local isStaged = false
-- What the photo draws next held ready, while a tutorial's results are up; the captures asked for so far, one for each
-- look; and whether one is being taken.
local held: { ImageLabel } = {}
local shots: { [SquadPrint.TKind]: photoShare.TShot } = {}
local isTaking = false
-- Seconds the results have been up with a gift waiting, and at how many they go by themselves: math.huge until it has come
-- down, and once the photo was gone for (`hasPicked`). And whether the photo's own time on show is counted in.
local ledFor = 0
local leadsAt = math.huge
local hasPicked = false
local isPhotoLaid = false

-- The screen's sounds: each piece adds its own beats (the bay's own are its pods', Stage's).
local score = uiSounds.NewScore()

local function elapsed(): number
	return state.Now() - state.ToggledAt()
end

local clock: Types.TClock = {
	Elapsed = elapsed,
	Shown = function(): number
		return ScreenMotion.Shown(state.IsOpen(), elapsed())
	end,
	Since = function(delay: number, seconds: number): number
		if not state.IsOpen() then return 1 end
		return Progress(elapsed(), delay, seconds)
	end,
}

-- How see-through the black of the cut is now.
local function cut(): number
	local since = elapsed()
	if state.IsOpen() then return Motion.Out(Progress(since, 0.05, Timing.CUT_OPEN)) end
	if since < Timing.CLOSE then return 1 - since / Timing.CLOSE end
	return Motion.Out(Progress(since, Timing.CLOSE, Timing.CUT_CLOSE))
end

local function arriveAt(member: Types.TMember): number
	return Squad.ArriveAt(state, member)
end

-- One frame of the stage, after the camera's own controllers. Once the close has gone to black, the camera goes back
-- and the stage stops.
local function stepStage(dt: number)
	vide.batch(function()
		state.Now(os.clock())
		if not state.IsOpen() and elapsed() >= Timing.CLOSE then
			isStaged = false
			RunService:UnbindFromRenderStep(RENDER_STEP)
			Stage.End()
			return
		end
		Stage.Step(state, clock, dt, arriveAt)
	end)
end

local function startSounds()
	score.Clear()
	score.Add(Timing.LIFTS, function()
		uiSounds.Play("OpenLastRun")
	end)
	Header.Score(state, score)
	Squad.Score(state, score)
	Stats.Score(state, score)
	Photo.Score(state, score)
end

local function stepSounds()
	if state.IsOpen() then score.Step(elapsed()) end
end

-- Into the bay.
local function stage()
	if isStaged then RunService:UnbindFromRenderStep(RENDER_STEP) end
	isStaged = Stage.Begin()
	if isStaged then RunService:BindToRenderStep(RENDER_STEP, Enum.RenderPriority.Camera.Value + 2, stepStage) end
end

local function clearAvatars()
	for _, member in state.Members() do
		local avatar = member.Avatar()
		if avatar then avatar:Destroy() end
	end
end

-- Builds `member`'s avatar as it spawns (GlobalServer.Utils.loadCharacter), or the default avatar for an account that
-- has none (Studio's test players), at their class's size and in the looks they wore in the run, as the classes
-- screen's stage dresses one (classAvatar). Yields on the web, so spawned.
local function loadAvatar(member: Types.TMember, shownGeneration: number)
	local fetched, description = false, nil
	if member.UserId > 0 then
		fetched, description = pcall(Players.GetHumanoidDescriptionFromUserIdAsync, Players, member.UserId)
	end
	if not fetched then description = Instance.new("HumanoidDescription") end
	fitBody(description)

	-- R6, as the lobby loads its players.
	local built, model =
		pcall(Players.CreateHumanoidModelFromDescriptionAsync, Players, description, Enum.HumanoidRigType.R6)
	if shownGeneration ~= generation then
		if built and model then model:Destroy() end
		return
	end

	if not built or not model then
		warn(`[LobbyEnteringController] no avatar for {member.Name}: {model}`)
		member.LoadedAt(os.clock())
		return
	end

	for _, child in model:GetDescendants() do
		if child:IsA("LuaSourceContainer") then child:Destroy() end
	end

	local humanoid = model:FindFirstChildOfClass("Humanoid")
	if humanoid then
		humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
		humanoid.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
	end

	local class = DataCore.Classes.ById[member.ClassId]
	if class then
		local bare = model
		model = classAvatar.Dress(bare, class)
		bare:Destroy()
		if member.Dress then classAvatar.PutOn(model, member.Dress) end
	end

	vide.batch(function()
		member.Avatar(model)
		member.LoadedAt(os.clock())
	end)
end

local function clearPhoto()
	local figure = state.Figure()
	vide.batch(function()
		state.Figure(nil)
		state.PhotoAt(math.huge)
		state.IsPicking(false)
		state.PickedAt(-math.huge)
	end)
	if figure then figure:Destroy() end
	HeldPictures.LetGo(held)
	table.clear(shots)
end

local function setPicking(isPicking: boolean)
	vide.batch(function()
		state.IsPicking(isPicking)
		state.PickedAt(state.Now())
	end)
end

-- The player as they stand in the photo, nil until there is a body to take them from: their own in the lobby, in long
-- before `member`'s avatar for the results (on a phone 9 s in the making, 2026-12-29), or that one if it is here first.
local function figureOf(member: Types.TMember): Model?
	local avatar = member.Avatar() or (if LocalPlayer:HasAppearanceLoaded() then LocalPlayer.Character else nil)
	return if avatar then squadFigure.Of(avatar) else nil
end

-- Lays the squad's old photo down once it is whole: its picture in (`prepare` asked for it), and `member`, the player, in
-- it. However late, as long as the results are up. Yields.
local function layPhoto(member: Types.TMember, shownGeneration: number)
	local figure: Model? = nil
	while not figure do
		if shownGeneration ~= generation or not state.IsOpen() then return end
		figure = if HeldPictures.IsReady(held) then figureOf(member) else nil
		if not figure then task.wait(FIGURE_EVERY) end
	end

	vide.batch(function()
		state.PhotoAt(math.max(elapsed(), Photo.LANDS_AT))
		state.Figure(figure)
	end)
	-- Laid down it draws its own picture: now the two to pick from, while the results are read.
	HeldPictures.LetGo(held)
	held = hold(SquadPrint.SCENE, PhotoPicker.PIECE_WIDTH)
end

-- Asks Roblox to share the photo as `kind`, or to save it where it does not let them share. Captured the first time,
-- and kept for the next while the results are up. Yields.
local function sharePhotoAsync(kind: SquadPrint.TKind, shownGeneration: number)
	local shot = shots[kind]
	if not shot then
		local figure = state.Figure()
		shot = if figure then printShot.TakeAsync(kind, figure, Stage.Look) else nil
		if not shot or shownGeneration ~= generation or not state.IsOpen() then return end
		shots[kind] = shot
	end

	if state.MayShare() then
		local isAsked, err = photoShare.Share(shot, PHOTO_LAUNCH)
		if isAsked then return end
		warn(`[LobbyEnteringController] the photo cannot be shared: {err}`)
		state.MayShare(false)
	end
	local isAsked, err = photoShare.Save(shot)
	if not isAsked then warn(`[LobbyEnteringController] the photo cannot be saved: {err}`) end
end

-- The squad of `record`'s results, each one's avatar on its way, and with the tutorial's what its photo waits for.
local function prepare(record: TProfile.TMatchRecord): { Types.TMember }
	generation += 1
	clearAvatars()
	clearPhoto()

	local slots, turns, mvp = Squad.Arrange(record.Squad)
	local members = table.create(#record.Squad)
	for index, entry in record.Squad do
		members[index] = {
			UserId = entry.UserId,
			Name = entry.Name,
			ClassId = entry.ClassId,
			Kills = entry.Kills,
			Dress = if entry.Dress then (EquipmentCore.UnpackDress(entry.Dress, 1)) else nil,
			IsMvp = index == mvp,
			Slot = slots[index],
			Order = turns[index],
			Avatar = source(nil :: Model?),
			LoadedAt = source(math.huge),
			HeadAt = source(Vector3.new(0, 0, -1)),
			InfoWidth = source(0),
		}
	end

	for _, member in members do
		task.spawn(loadAvatar, member, generation)
	end
	if HAS_PHOTO and record.TutorialGold then
		held = hold({ SquadPrint.PICTURE }, Photo.WIDTH)
		task.spawn(function()
			state.MayShare(photoShare.MayShareAsync())
		end)
	end

	return members
end

local function show(record: TProfile.TMatchRecord, members: { Types.TMember })
	local now = os.clock()
	ledFor, leadsAt, hasPicked, isPhotoLaid = 0, math.huge, false, not HAS_PHOTO
	vide.batch(function()
		state.GiftAt(math.huge)
		state.TakenAt(math.huge)
		state.Charge(0)
		state.Record(record)
		state.Members(members)
		state.TotalGems(ProfileController.Gems)
		state.IsOpen(true)
		state.ToggledAt(now)
		state.Now(now)
	end)
	startSounds()

	stage()
	-- The tutorial is played alone: its one member is them.
	if HAS_PHOTO and record.TutorialGold and members[1] then task.spawn(layPhoto, members[1], generation) end
end

local function close()
	if not state.IsOpen() then return end
	ClientNetworkResults.Dismiss.Fire()
	local now = os.clock()
	vide.batch(function()
		state.IsOpen(false)
		state.ToggledAt(now)
	end)
	score.Clear()

	-- Once it has gone, the avatars go with it.
	local closedGeneration = generation
	task.delay(Timing.CLOSE + Timing.CUT_CLOSE + 0.05, function()
		if closedGeneration ~= generation or state.IsOpen() then return end
		clearAvatars()
		clearPhoto()
		HeldPictures.LetGo(giftHeld)
		state.Members({})
	end)
end

local actions: Types.TActions = {
	Close = close,
	-- By the hand or by itself (lead).
	Take = function()
		if not state.IsOpen() or state.TakenAt() < math.huge then return end
		state.TakenAt(os.clock())
		uiSounds.Play("GunReady")
		local takenGeneration = generation
		task.delay(Timing.TAKEN, function()
			if takenGeneration == generation then close() end
		end)
	end,
	OpenPicker = function()
		if isTaking or not state.IsOpen() or state.TakenAt() < math.huge then return end
		leadsAt, hasPicked = math.huge, true
		state.Charge(0)
		setPicking(true)
		uiSounds.Play("Open")
	end,
}

-- With a gift waiting: it comes down once its pictures are in. Left alone once it and the photo have been seen, the button
-- fills with light, and is pressed.
local function lead(dt: number)
	if not Gift.IsLed(state) or state.TakenAt() < math.huge then return end
	ledFor += math.min(dt, Timing.FRAME)
	local up = elapsed()
	if state.GiftAt() == math.huge then
		if up < Gift.COMES or (up < Gift.LATEST and not HeldPictures.IsReady(giftHeld)) then return end
		state.GiftAt(up)
		if not hasPicked then leadsAt = math.max(Timing.LEADS, ledFor + Timing.STAYS) end
	end
	if leadsAt == math.huge then return end
	if not isPhotoLaid then
		if up < state.PhotoAt() and ledFor < Timing.PHOTO_LATEST then return end
		isPhotoLaid = true
		leadsAt = math.max(leadsAt, ledFor + Timing.STAYS)
	end
	state.Charge(math.clamp((ledFor - leadsAt + Timing.CHARGE) / Timing.CHARGE, 0, 1))
	if ledFor >= leadsAt then actions.Take() end
end

local function closePicker()
	if not state.IsPicking() then return end
	setPicking(false)
	uiSounds.Play("Back")
end

local function pick(kind: SquadPrint.TKind)
	if isTaking then return end
	isTaking = true
	setPicking(false)
	task.spawn(function()
		sharePhotoAsync(kind, generation)
		isTaking = false
	end)
end

LobbyEnteringController.Close = actions.Close

local function update(dt: number)
	local viewport = Workspace.CurrentCamera.ViewportSize
	-- LOBBY is placed from the top, down to the design's end: so not held up at MIN_SCALE in a small window.
	local scale = math.min(viewport.Y / Theme.DESIGN_HEIGHT, Theme.MAX_SCALE)
	state.Scale(scale)
	state.Width(viewport.X / scale)

	-- Until what it has drawn is past the end of the close, not the clock: a freeze over that end (a phone's, as the camera
	-- goes back to the lobby) left the cut half way, a black lobby whose dim took every press.
	if state.IsOpen() or state.Now() < state.ToggledAt() + Timing.CLOSE + Timing.CUT_CLOSE then
		state.Now(os.clock())
		stepSounds()
	end
	if state.IsOpen() then lead(dt) end
end

-- Sent as the profile loads, while the loading screen still covers the lobby: held until it lifts, so the cut in
-- and the squad's arrival are seen. The tutorial's is made ready meanwhile: asked for only once it was up, the photo to
-- share came after they had left (a phone, 2026-12-29).
ServerNetworkResults.Show.On(function(record: TProfile.TMatchRecord)
	local members = if record.TutorialGold then prepare(record) else nil
	local ahead = generation
	LoadingGate.OnLifted(function()
		if members and ahead ~= generation then return end
		show(record, members or prepare(record))
	end)
end)

LobbyEnteringController.OnStart = function()
	-- On a pad: the selection on LOBBY, and B does what it does.
	GamepadController.Screen({
		Name = "LastRun",
		IsOpen = state.IsOpen,
		Close = actions.Close,
		First = GamepadController.FirstIn("LobbyEntering", { "Lobby" }),
		Root = GamepadController.RootOf("LobbyEntering"),
	})
	GamepadController.Screen({
		Name = "SharePhoto",
		Gui = "PhotoPicker",
		IsOpen = state.IsPicking,
		Close = closePicker,
		First = GamepadController.FirstIn("PhotoPicker", { "FullPicture" }),
		Root = GamepadController.RootOf("PhotoPicker"),
	})
	ProfileController.OnChanged:Connect(function()
		state.TotalGems(ProfileController.Gems)
	end)

	update(0)
	vide.mount(function()
		return create("ScreenGui")({
			Name = "LobbyEntering",
			ResetOnSpawn = false,
			IgnoreGuiInset = true,
			ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets,
			ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
			-- Over the lobby's HUD and its screens.
			DisplayOrder = 5,
			Enabled = function()
				return clock.Shown() > 0.001 or cut() < 0.999
			end,
			-- A button, so a press on the dim stops here instead of reaching the lobby under it.
			create("TextButton")({
				Name = "Dim",
				Size = UDim2.fromScale(1, 1),
				BackgroundColor3 = Color3.new(),
				BorderSizePixel = 0,
				AutoButtonColor = false,
				Text = "",
				BackgroundTransparency = function()
					return 1 - Timing.DIM * clock.Shown()
				end,
			}),
			-- Scaled from a 1080-tall design, as the HUD is.
			create("Frame")({
				Name = "Root",
				BackgroundTransparency = 1,
				-- Shutting, everything on it lifts away as one.
				Position = function()
					if state.IsOpen() then return UDim2.new() end
					return UDim2.fromOffset(0, math.round(ScreenMotion.Drop(false, elapsed()) * state.Scale()))
				end,
				Size = function()
					local scale = state.Scale()
					return UDim2.fromScale(1 / scale, 1 / scale)
				end,
				ZIndex = 2,
				create("UIScale")({ Scale = state.Scale }),
				Squad.Build(state, clock),
				Header.Build(state, clock),
				Stats.Build(state, clock, actions),
				OffBoards.Build(state, clock),
				Photo.Build(state, clock, actions),
			}),
			create("Frame")({
				Name = "Cut",
				Size = UDim2.fromScale(1, 1),
				BackgroundColor3 = Color3.new(),
				BorderSizePixel = 0,
				ZIndex = 10,
				Interactable = false,
				BackgroundTransparency = cut,
				Visible = function()
					return cut() < 0.999
				end,
			}),
		})
	end, LocalPlayer:WaitForChild("PlayerGui"))

	-- Over the tutorial's arrow by LOBBY and GOOBER's line (LobbyTutorialController), and the notch too.
	local function sincePicked(): number
		return state.Now() - state.PickedAt()
	end
	vide.mount(function()
		return create("ScreenGui")({
			Name = "PhotoPicker",
			ResetOnSpawn = false,
			ScreenInsets = Enum.ScreenInsets.None,
			ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
			DisplayOrder = 60,
			Enabled = function()
				return state.IsPicking() or sincePicked() < ScreenMotion.LEAVE_SECONDS
			end,
			create("Frame")({
				Name = "Root",
				BackgroundTransparency = 1,
				Size = function()
					local scale = state.Scale()
					return UDim2.fromScale(1 / scale, 1 / scale)
				end,
				create("UIScale")({ Scale = state.Scale }),
				PhotoPicker.Build({
					IsOpen = state.IsPicking,
					Elapsed = sincePicked,
					Width = state.Width,
					MayShare = state.MayShare,
					Figure = state.Figure,
					Pick = pick,
					Close = closePicker,
				}),
			}),
		})
	end, LocalPlayer:WaitForChild("PlayerGui"))

	RunService.Heartbeat:Connect(frameLabel("LobbyEnteringController", function(dt: number)
		vide.batch(function()
			update(dt)
		end)
	end))
end

return Ignis.Register(LobbyEnteringController)

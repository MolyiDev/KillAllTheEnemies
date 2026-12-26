-- The loading screen on joining either place (GlobalClient.UI.LoadingScreen draws it). It covers Roblox's default
-- screen at once, fills the bar with the UI's images alone (LOADING), then creeps while the place gets ready
-- (LoadingGate: the lobby's profile, a run's start), pays off and lifts off the world. A teleport in carries the still
-- copy of the cover the last place drew (TeleportCoverController): it goes up first and the screen opens under it as
-- an arrival, so the place change shows one unbroken screen.
-- A pre-roll ad may cover all of it (playerPresence): the screen loads behind the ad and lifts only once it is over,
-- with the game's sound held until then.
local Players = game:GetService("Players")
local ReplicatedFirst = game:GetService("ReplicatedFirst")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")
local StarterPlayer = game:GetService("StarterPlayer")
local TeleportService = game:GetService("TeleportService")
local TweenService = game:GetService("TweenService")

local LocalPlayer = Players.LocalPlayer
local PlayerGui = LocalPlayer:WaitForChild("PlayerGui")

-- Each step's time since this script began, printed once the screen lifts: what the join is measured by.
local startedAt = os.clock()
local steps: { string } = {}
local function step(name: string)
	table.insert(steps, string.format("%s %.1fs", name, os.clock() - startedAt))
end

-- LoadingScreen's Backdrop.BASE and SNAPSHOT_NAME, and its bar's words (Bar's Layout, Theme): the first cover goes up
-- before any module can be required.
local BASE = Color3.fromRGB(22, 16, 44)
local SNAPSHOT_NAME = "LoadingSnapshot"
local WORD_FONT = Font.new("rbxasset://fonts/families/Montserrat.json", Enum.FontWeight.Heavy)
local WORD_COLOR = Color3.fromRGB(185, 169, 217)
local WORD_HEIGHT = 34 / 1080
local WORD_Y = 0.5 + 126 / 1080
-- A cached join has its real screen by then, and never shows the word.
local WORD_AFTER_SECONDS = 0.8
local WORD_BREATH_SECONDS = 1.1
-- The real screen not drawn this long after the place is in, its cover goes: a module that failed or never came kept it
-- up for good. Well past the longest a phone has stood frozen there (21 s, UI.md).
local DRAW_CAP_SECONDS = 45
local SKIP_AFTER_SECONDS = 2
-- The assets fill the bar this far, within this budget; the place's readiness fills the rest.
local ASSETS_SHARE = 0.65
-- The most the screen waits for the UI's images, from the place being in. They go on coming in behind it, for as long
-- as IMAGES_SECONDS; what nothing on the first screen shows has REST_SECONDS, after them.
local ASSETS_SECONDS = 6
local IMAGES_SECONDS = 60
local REST_SECONDS = 60
-- The UI's sounds woken a frame, once the images are in.
local WAKES_PER_FRAME = 6
-- Past this, the screen pays off and lifts whatever the place says. Counted from the end of this player's own ad, and
-- over playerPresence's cap and MatchService's waits together: a run starts once a squadmate's ad is over too.
local READY_CAP_SECONDS = 75
-- The sound held under an ad: an equalizer's floor, and how fast it comes back.
local SILENT_GAIN = -80
local SOUND_BACK_SECONDS = 0.4

-- The first cover, made by hand: vide and the UI's modules have not replicated yet. Up before the default screen goes,
-- so the join shows no gap; the real screen draws over it in the same colour and then it goes.
local gui = Instance.new("ScreenGui")
gui.Name = "Loading"
-- Over every screen the places draw; only the console's goes over it.
gui.DisplayOrder = 50_000
gui.IgnoreGuiInset = true
gui.ScreenInsets = Enum.ScreenInsets.None
gui.ResetOnSpawn = false
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
local firstCover = Instance.new("Frame")
firstCover.Name = "FirstCover"
firstCover.Size = UDim2.fromScale(1, 1)
firstCover.BackgroundColor3 = BASE
firstCover.BorderSizePixel = 0
firstCover.Parent = gui
-- A slow join waits here for the whole place: with nothing on it, it read as a game that had crashed.
local word = Instance.new("TextLabel")
word.Name = "Word"
word.AnchorPoint = Vector2.new(0.5, 0.5)
word.Position = UDim2.fromScale(0.5, WORD_Y)
word.Size = UDim2.fromScale(0.5, WORD_HEIGHT)
word.BackgroundTransparency = 1
word.FontFace = WORD_FONT
word.TextColor3 = WORD_COLOR
word.TextScaled = true
word.TextTransparency = 1
word.Text = "LOADING..."
word.Parent = firstCover
task.delay(WORD_AFTER_SECONDS, function()
	if not word.Parent then return end
	local info = TweenInfo.new(WORD_BREATH_SECONDS, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true)
	local breath = TweenService:Create(word, info, { TextTransparency = 0 })
	word.Destroying:Once(function()
		breath:Cancel()
	end)
	breath:Play()
end)
gui.Parent = PlayerGui
-- Only a cover's copy is an arrival; the plain base a teleport carries when it left first is the first cover's colour,
-- and would hide its word.
local arriving = TeleportService:GetArrivingTeleportGui()
if arriving and arriving.Name ~= SNAPSHOT_NAME then
	arriving:Destroy()
	arriving = nil
end
if arriving then arriving.Parent = PlayerGui end
ReplicatedFirst:RemoveDefaultLoadingScreen()

-- Labels for the images named in `value` (an id, or a table of them, nested), each id once.
local seen: { [string]: boolean } = {}
local function addImages(value: any, into: { Instance })
	if type(value) == "table" then
		for _, inner in value do
			addImages(inner, into)
		end
		return
	end
	if type(value) ~= "string" or string.sub(value, 1, 13) ~= "rbxassetid://" or seen[value] then return end
	seen[value] = true
	-- On a label, never the bare id (preloadAssets says why).
	local label = Instance.new("ImageLabel")
	label.Image = value
	table.insert(into, label)
end

-- What the first screen is drawn from (firstImages): all the loading screen waits for, asked for at once, while the rest
-- of the place still replicates: a request made once its scripts have loaded stands behind the whole map's (a phone's
-- first image came 7.8 s in). The UI's other images (the rest of Icons' atlases, the showcase art) come behind them.
local images: { Instance } = {}
local areImagesIn = false
local imagesShare = 0
local onImagesShare: ((share: number) -> ())? = nil

local function fetchImagesAsync()
	local function never()
		return false
	end
	addImages(require(script.Parent:WaitForChild("firstImages")), images)
	local fetch = require(script.Parent:WaitForChild("preloadAssets"))
	local _, failedCount = fetch(images, IMAGES_SECONDS, never, function(share: number)
		imagesShare = share
		if onImagesShare then onImagesShare(share) end
	end)
	areImagesIn = true
	-- Behind a screen that gave up on them: how late they really were.
	if steps[2] then print(string.format("[LoadingScreen] the images came in at %.1fs", os.clock() - startedAt)) end

	local others: { Instance } = {}
	local client = StarterPlayer:WaitForChild("StarterPlayerScripts"):WaitForChild("GlobalClient")
	addImages(require(client:WaitForChild("UI"):WaitForChild("Icons")), others)
	local _, othersFailed = fetch(others, IMAGES_SECONDS, never, function() end)
	failedCount += othersFailed
	print(string.format("[LoadingScreen] the UI's other %d images in at %.1fs", #others, os.clock() - startedAt))
	if failedCount > 0 then warn(`[LoadingScreen] {failedCount} image requests failed`) end
end

task.spawn(fetchImagesAsync)

if not game:IsLoaded() then game.Loaded:Wait() end
step("place loaded")
local placeLoadedAt = os.clock()

local hasGivenUp = false
local function giveUp(why: string)
	hasGivenUp = true
	warn(`[LoadingScreen] {why}`)
	gui:Destroy()
	if arriving then arriving:Destroy() end
end

local drawCap = task.delay(DRAW_CAP_SECONDS, giveUp, `not drawn {DRAW_CAP_SECONDS} s after the place came in`)

local UI = StarterPlayer:WaitForChild("StarterPlayerScripts"):WaitForChild("GlobalClient"):WaitForChild("UI")
local LoadingGate = require(UI:WaitForChild("LoadingGate"))
local LoadingScreen = require(UI:WaitForChild("LoadingScreen"))
local preloadAssets = require(script.Parent:WaitForChild("preloadAssets"))
local SoundsCore =
	require(ReplicatedStorage:WaitForChild("GlobalShared"):WaitForChild("Core"):WaitForChild("SoundsCore"))
local playerPresence = require(ReplicatedStorage.GlobalShared:WaitForChild("Utils"):WaitForChild("playerPresence"))
local EPlaceIds = require(ReplicatedStorage:WaitForChild("Types"):WaitForChild("Enums"):WaitForChild("EPlaceIds"))
local ESoundGroups = require(ReplicatedStorage.Types.Enums:WaitForChild("Sounds"):WaitForChild("ESoundGroups"))

-- A bus held silent by an equalizer, as the volume settings write the buses' Volume.
local function silence(bus: Instance, name: string): EqualizerSoundEffect
	local equalizer = Instance.new("EqualizerSoundEffect")
	equalizer.Name = name
	equalizer.HighGain = SILENT_GAIN
	equalizer.MidGain = SILENT_GAIN
	equalizer.LowGain = SILENT_GAIN
	equalizer.Parent = bus
	return equalizer
end

-- Lets `held` go: the sound comes back over SOUND_BACK_SECONDS. Yields.
local function bringBack(held: { EqualizerSoundEffect })
	local info = TweenInfo.new(SOUND_BACK_SECONDS, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	for _, equalizer in held do
		TweenService:Create(equalizer, info, { HighGain = 0, MidGain = 0, LowGain = 0 }):Play()
	end
	task.wait(SOUND_BACK_SECONDS)
	for _, equalizer in held do
		equalizer:Destroy()
	end
end

-- The lobby's music and the world's cues play from here on, over an ad with a sound of its own: every bus is held.
local function holdSoundAsync()
	local held: { EqualizerSoundEffect } = {}
	for _, bus in SoundService:GetChildren() do
		if bus:IsA("SoundGroup") then table.insert(held, silence(bus, "AdHold")) end
	end

	playerPresence.WaitAsync(LocalPlayer)
	bringBack(held)
end

if not playerPresence.IsHere(LocalPlayer) then task.spawn(holdSoundAsync) end

-- Nothing of the world is heard under the cover: the bodies under it idle, ride and beat their wings before anybody sees
-- them. The world's bus (Effects, and all inside it) and the voices' are held until the screen lifts; the UI and the
-- music play on.
local function holdWorldAsync()
	local held: { EqualizerSoundEffect } = {}
	for _, name in { ESoundGroups.Effects, ESoundGroups.Voice } do
		local bus = SoundService:WaitForChild(name, 10)
		if LoadingGate.IsLifted then break end
		if bus then table.insert(held, silence(bus, "LoadingHold")) end
	end
	if #held == 0 then return end
	LoadingGate.OnLifted(function()
		bringBack(held)
	end)
end

task.spawn(holdWorldAsync)

if hasGivenUp then
	LoadingGate.MarkLifted()
	return
end
task.cancel(drawCap)
local ok, screen = pcall(LoadingScreen.new, gui, {
	Mode = if arriving then "Arrive" else "Join",
	Arriving = arriving,
})
if not ok then
	-- A screen that cannot be drawn must not hold the world under its cover.
	giveUp(tostring(screen))
	LoadingGate.MarkLifted()
	return
end
firstCover:Destroy()
LoadingGate.Screen = screen
screen.SetPhase("LOADING", 0, ASSETS_SHARE)
-- With none in yet it is left to creep.
if imagesShare > 0 then screen.SetProgress(imagesShare) end
onImagesShare = screen.SetProgress

-- What the first screen neither draws nor plays, fetched behind it: a wait on it held a cached PC's join 4 s (2026-12-21).
-- The UI's sounds come first, woken a few a frame (their Sounds come with no id: SoundsCore), and one asked for before
-- its turn wakes by itself. Never the music, which each place wakes as it first plays it: the engine loads a whole track
-- it is given and lets go of it again, and a phone's sound step stood 500 ms behind that (2026-12-26). Then the dome's and the upgrade pod's meshes and textures, with the boss
-- dome's effects and cues they share, so the dome's pixelated tiles appear at once on its first rise and a pod falls
-- drawn: a wave or more away. An event's own models come with it (warmAssets.Events).
local function fetchRestAsync()
	-- Behind what the screen waits for, which it would slow down. A run waits for its squad, with time to spare.
	while game.PlaceId ~= EPlaceIds.Game and not LoadingGate.IsReady and not LoadingGate.IsLifted do
		task.wait()
	end
	LoadingGate.WaitHeld()
	local sounds = ReplicatedStorage:WaitForChild("Sounds")
	local woken = 0
	for _, sound in sounds:WaitForChild("UI"):GetDescendants() do
		if not sound:IsA("Sound") then continue end
		SoundsCore.Wake(sound)
		woken += 1
		if woken % WAKES_PER_FRAME == 0 then task.wait() end
	end

	local rest: { Instance } = {}
	local models = ReplicatedStorage:FindFirstChild("Models")
	local events = if models then models:FindFirstChild("Events") else nil
	if events then
		for _, name in { "Dome", "UpgradePod" } do
			local entry = events:FindFirstChild(name)
			if not entry then continue end
			table.insert(rest, entry)
			for _, child in entry:GetDescendants() do
				if child:IsA("Texture") then addImages(child.Texture, rest) end
			end
		end
	end
	local effects = ReplicatedStorage:FindFirstChild("Effects")
	local trexFxFolder = if effects then effects:FindFirstChild("TRexFx") else nil
	if trexFxFolder then table.insert(rest, trexFxFolder) end
	local bossesSounds = sounds:FindFirstChild("Bosses")
	local trexSounds = if bossesSounds then bossesSounds:FindFirstChild("TRex") else nil
	if trexSounds then
		for _, name in { "ShieldUp", "ShieldHit", "ShieldBreak" } do
			local cue = trexSounds:FindFirstChild(name)
			if not cue then continue end
			-- A clip, or a bag of takes (ShieldHit).
			SoundsCore.Wake(cue)
			for _, take in cue:GetChildren() do
				SoundsCore.Wake(take)
			end
		end
	end
	preloadAssets(rest, REST_SECONDS, function()
		return false
	end, function() end)
end

local function leave()
	LoadingGate.Screen = nil
	screen.Leave(LoadingGate.MarkLifted, function()
		gui:Destroy()
	end)
end

-- Never in a run, whose start waits for every screen to lift and whose arrival plays as they do, but for the tutorial's
-- hold (below).
if game.PlaceId ~= EPlaceIds.Game then
	task.delay(SKIP_AFTER_SECONDS, function()
		-- The skip hears every tap, those on an ad's own buttons too.
		playerPresence.WaitAsync(LocalPlayer)
		-- All of it came in behind the ad: the screen is on its way out, with nothing left to skip.
		if screen.IsLeaving() or LoadingGate.IsHeld or (LoadingGate.IsLoaded and LoadingGate.IsReady) then return end
		screen.ShowSkip(function()
			-- Held since it was shown: the player is on their way somewhere else, with nothing here to skip to.
			if not LoadingGate.IsHeld then leave() end
		end)
	end)
end

while
	not areImagesIn
	and LoadingGate.NeedsImages
	and not screen.IsLeaving()
	and os.clock() - placeLoadedAt < ASSETS_SECONDS
do
	task.wait()
end
onImagesShare = nil
task.spawn(fetchRestAsync)
if screen.IsLeaving() then return end
step(if areImagesIn then `{#images} images in` else `gave up on {#images} images at {math.floor(imagesShare * 100)}%`)
LoadingGate.MarkLoaded()

LoadingGate.OnWaiting(function(text: string)
	if not LoadingGate.IsReady then screen.SetPhase(text, ASSETS_SHARE, 1) end
end)
playerPresence.WaitAsync(LocalPlayer)
step("past ads")

-- A run's late joiner is given a body only once their ad is over (CharacterService): the screen waits for it.
local function isPlaceReady(): boolean
	-- A place that has come to need the UI's images since they were passed over (a run that began without this player).
	local areImagesDue = LoadingGate.NeedsImages and not areImagesIn and os.clock() - placeLoadedAt < ASSETS_SECONDS
	return LoadingGate.IsReady
		and not LoadingGate.IsHeld
		and not areImagesDue
		and (game.PlaceId ~= EPlaceIds.Game or LocalPlayer.Character ~= nil)
end

local waited = 0
while not isPlaceReady() and not screen.IsLeaving() and waited < READY_CAP_SECONDS do
	-- Ready but for what it is held for: straight in, if they would rather (only the first call shows it).
	if LoadingGate.IsReady and LoadingGate.IsHeld and LoadingGate.CanSkipHold then screen.ShowSkip(leave) end
	waited += task.wait()
end
if screen.IsLeaving() then return end
if not isPlaceReady() then warn("[LoadingScreen] The place never said it was ready; lifting anyway") end

step("ready")
print("[LoadingScreen] " .. table.concat(steps, " | "))
screen.Complete()
leave()

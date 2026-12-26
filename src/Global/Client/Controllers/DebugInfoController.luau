-- The debug readout's numbers (UI/DebugInfoUI), in both places, up while the settings' DEBUG INFO or MEGA DEBUG is on:
-- FPS, ping, the body's speed, shots in flight and particles here, and whatever a place counts of its own (Track).
-- Sampled a few times a second while it is up and not at all while it is down; a value that shows the same is not
-- written again. DEBUG INFO is anybody's, so it must cost nothing; MEGA DEBUG (staff only) adds the `[perf]` line,
-- which walks the whole place and costs frames.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterPlayer = game:GetService("StarterPlayer")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")
local Ignis = require(ReplicatedStorage.Packages.Ignis)
local vide = require(ReplicatedStorage.Packages.vide)
local boltFx = require(script.Parent.Parent.Utils.boltFx)
local fireballFx = require(script.Parent.Parent.Utils.fireballFx)
local flareFx = require(script.Parent.Parent.Utils.flareFx)
local fxBudget = require(script.Parent.Parent.Utils.fxBudget)
local gunFx = require(script.Parent.Parent.Utils.gunFx)
local tracers = require(script.Parent.Parent.Utils.tracers)
local DebugInfoUI = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.DebugInfoUI)
local Theme = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Theme)
local UiClock = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.UiClock)
local UiFade = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.UiFade)
local TCharacterEvents = require(ReplicatedStorage.Types.Events.TCharacterEvents)
local frameLabel = require(StarterPlayer.StarterPlayerScripts.GlobalClient.Utils.frameLabel)

local LocalPlayer = Players.LocalPlayer
local source = vide.source
local create = vide.create
local Palette = Theme.Palette

local Tune = table.freeze({
	SAMPLE_SECONDS = 0.25,
	-- FPS is the frames counted over this long: a quarter second at 60 is 15 frames, too few to read steadily.
	FPS_SECONDS = 0.5,
	GOOD_FPS = 55,
	OKAY_FPS = 30,
	GOOD_PING_MS = 120,
	OKAY_PING_MS = 250,
	-- Under every other gui, the floating numbers (-3) included: anything else drawn there covers it.
	DISPLAY_ORDER = -4,
	-- Design px the column keeps left of a phone's jump button.
	JUMP_GAP = 16,
	-- While MEGA DEBUG is on, a line of counts the readout does not draw goes to the output this often (logCounts).
	LOG_SECONDS = 5,
})
local BAD = Color3.fromRGB(230, 60, 72)

type TSpec = {
	Name: string,
	-- One decimal; nil for a whole number.
	IsTenths: boolean?,
	-- The colour a value earns; nil for plain white.
	Grade: ((number) -> Color3)?,
}

local function fpsGrade(fps: number): Color3
	if fps >= Tune.GOOD_FPS then return Palette.Green end
	if fps >= Tune.OKAY_FPS then return Palette.Gold end
	return BAD
end

local function pingGrade(ms: number): Color3
	if ms <= Tune.GOOD_PING_MS then return Palette.Green end
	if ms <= Tune.OKAY_PING_MS then return Palette.Gold end
	return BAD
end

-- Top to bottom, FPS last, nearest the corner.
local SPECS: { TSpec } = {
	{ Name = "ENEMIES" },
	{ Name = "PROJECTILES" },
	{ Name = "COINS" },
	{ Name = "PARTICLES" },
	{ Name = "SPEED", IsTenths = true },
	{ Name = "PING", Grade = pingGrade },
	{ Name = "FPS", Grade = fpsGrade },
}

type TCounted = { Line: DebugInfoUI.TLine, Spec: TSpec, Readers: { () -> number } }

local lines: { DebugInfoUI.TLine } = table.create(#SPECS)
-- Each line with its spec and what it adds up, in SPECS' order and by name.
local counted: { TCounted } = table.create(#SPECS)
local countedByName: { [string]: TCounted } = {}
for index, spec in SPECS do
	local data = {
		Name = spec.Name,
		Value = source("0"),
		Color = source(if spec.Grade then spec.Grade(0) else Palette.White),
		IsUsed = source(false),
	}
	lines[index] = data
	counted[index] = { Line = data, Spec = spec, Readers = {} }
	countedByName[spec.Name] = counted[index]
end

local state: DebugInfoUI.TDebugInfoState = {
	Scale = source(1),
	Now = source(UiClock.Now()),
	IsShown = source(false),
	ToggledAt = source(-math.huge),
	Beside = source(0),
	Clear = source(0),
	Lines = lines,
}

local isShown = false
-- What each switch asks for: the readout is up for either, the `[perf]` line only for MEGA DEBUG.
local isReadoutOn = false
local isMega = false
local stir = UiClock.Motion(state.Now)
local nextSampleAt = -math.huge
local nextLogAt = -math.huge
-- Frames counted since fpsFrom, and the last whole count's rate. Counted while the column is down too (one add a
-- frame), so it shows a real number the moment it is up.
local frames = 0
local fpsFrom = os.clock()
local fps = 0
-- Frames drawn since the client started.
local allFrames = 0
local selfRoot: BasePart? = nil
-- The readout's ScreenGui, inside the device's safe insets: the column's right edge is measured from its own.
local gui: ScreenGui? = nil
-- A place's own screen over the world that every UI gives way to (the match's upgrade cards).
local isCovered = source(false)

local DebugInfoController = {}

local function show(shown: boolean)
	if isShown == shown then return end
	isShown = shown
	local now = UiClock.Now()
	vide.batch(function()
		state.IsShown(shown)
		state.ToggledAt(now)
	end)
	stir(now + DebugInfoUI.SettleSeconds(#lines))
	nextSampleAt = -math.huge
end

-- The settings' DEBUG INFO: the readout alone.
function DebugInfoController.SetShown(shown: boolean)
	isReadoutOn = shown
	show(isReadoutOn or isMega)
end

-- The settings' MEGA DEBUG: the readout and the `[perf]` line every LOG_SECONDS.
function DebugInfoController.SetMega(isOn: boolean)
	isMega = isOn
	nextLogAt = -math.huge
	show(isReadoutOn or isMega)
end

-- Adds `read` to the line `name` (one of SPECS'): a line counts the sum of what it is given, and is drawn only once
-- something gives it a count.
function DebugInfoController.Track(name: string, read: () -> number)
	local entry = countedByName[name]
	assert(entry, `DebugInfoController.Track: no line {name}`)
	table.insert(entry.Readers, read)
	entry.Line.IsUsed(true)
end

-- Frames drawn since the client started: what a longer rate than the readout's is counted from (VisitController).
function DebugInfoController.Frames(): number
	return allFrames
end

-- Keeps `px` (design px off the screen's right edge) for the place's own corner: the column stands left of it.
function DebugInfoController.SetClear(px: number)
	state.Clear(px)
end

-- Hides the column while `covered`, as the HUD is.
function DebugInfoController.SetCovered(covered: boolean)
	isCovered(covered)
end

-- Design px off the gui's right edge for the column to stand beside the jump button, at the bottom where the fire
-- button leaves room (TouchFireController puts it up and to the left): 0 with none.
local function jumpBeside(): number
	if not UserInputService.TouchEnabled then return 0 end
	local touchGui = LocalPlayer.PlayerGui:FindFirstChild("TouchGui") :: ScreenGui?
	if not touchGui or not touchGui.Enabled then return 0 end
	local jump = touchGui:FindFirstChild("JumpButton", true) :: GuiObject?
	if not jump or not jump.Visible or not gui then return 0 end

	local guiRight = gui.AbsolutePosition.X + gui.AbsoluteSize.X
	return math.round((guiRight - jump.AbsolutePosition.X) / state.Scale() + Tune.JUMP_GAP)
end

local function sample()
	vide.batch(function()
		for _, entry in counted do
			local readers = entry.Readers
			if #readers == 0 then continue end
			local value = 0
			for _, read in readers do
				value += read()
			end
			local spec, data = entry.Spec, entry.Line
			data.Value(if spec.IsTenths then string.format("%.1f", value) else tostring(math.round(value)))
			if spec.Grade then data.Color(spec.Grade(value)) end
		end
		state.Beside(jumpBeside())
	end)
end

-- The sounds playing and loaded and the GUI drawn, which a MicroProfiler dump times but cannot count. On a phone the
-- output reaches Android's log (adb logcat, FLog::Output), where tools/phone reads it (performance/phone). Walks the
-- places sounds live in and the PlayerGui each time: only under MEGA DEBUG, as it hitches the frame it runs in.
-- Sounds made in the world since the last line, by name: a fresh Sound played loads its audio again, and the engine's
-- sound step followed them on the phone (performance/phone, rounds 7 and 11). Counted only under MEGA DEBUG.
local madeNames: { [string]: number } = {}
local madeConnections: { RBXScriptConnection } = {}

local function countMade(item: Instance)
	if item:IsA("Sound") then madeNames[item.Name] = (madeNames[item.Name] or 0) + 1 end
end

local function logCounts()
	if #madeConnections == 0 then
		madeConnections[1] = Workspace.DescendantAdded:Connect(countMade)
		madeConnections[2] = game:GetService("SoundService").DescendantAdded:Connect(countMade)
	end
	local total, withId, loaded, playing, looped = 0, 0, 0, 0, 0
	local playingNames: { [string]: number } = {}
	for _, service in { Workspace, game:GetService("SoundService"), ReplicatedStorage, LocalPlayer.PlayerGui } do
		for _, item in service:GetDescendants() do
			if not item:IsA("Sound") then continue end
			total += 1
			if item.SoundId ~= "" then
				withId += 1
			end
			if item.IsLoaded then
				loaded += 1
			end
			if not item.IsPlaying then continue end
			playing += 1
			if item.Looped then
				looped += 1
			end
			playingNames[item.Name] = (playingNames[item.Name] or 0) + 1
		end
	end
	local layers, guiObjects = 0, 0
	for _, layer in LocalPlayer.PlayerGui:GetChildren() do
		if not layer:IsA("LayerCollector") or not layer.Enabled then continue end
		layers += 1
		for _, item in layer:GetDescendants() do
			if item:IsA("GuiObject") then
				guiObjects += 1
			end
		end
	end
	local most = {}
	for name, count in playingNames do
		table.insert(most, `{name}x{count}`)
	end
	table.sort(most)
	local made, madeTotal = {}, 0
	for name, count in madeNames do
		madeTotal += count
		table.insert(made, `{name}x{count}`)
	end
	table.sort(made)
	table.clear(madeNames)
	print(
		`[perf] fps {math.round(fps)} sounds {total} ids {withId} loaded {loaded} playing {playing} looped {looped}`
			.. ` guis {layers} objects {guiObjects} | {table.concat(most, " ")}`
			.. ` | made {madeTotal}: {table.concat(made, " ")}`
	)
end

local function update()
	local now = os.clock()

	frames += 1
	allFrames += 1
	local elapsed = now - fpsFrom
	if elapsed >= Tune.FPS_SECONDS then
		fps = frames / elapsed
		frames = 0
		fpsFrom = now
	end

	if isMega and now >= nextLogAt then
		nextLogAt = now + Tune.LOG_SECONDS
		logCounts()
	elseif not isMega and #madeConnections > 0 then
		for _, connection in madeConnections do
			connection:Disconnect()
		end
		table.clear(madeConnections)
		table.clear(madeNames)
	end
	if not isShown or isCovered() or now < nextSampleAt then return end
	nextSampleAt = now + Tune.SAMPLE_SECONDS
	sample()
end

local function updateScale()
	local viewport = Workspace.CurrentCamera.ViewportSize
	state.Scale(Theme.HudScale(viewport.Y))
end

-- The body's speed over the ground, studs a second.
local function readSpeed(): number
	local root = selfRoot
	if not root then return 0 end
	local velocity = root.AssemblyLinearVelocity
	return Vector3.new(velocity.X, 0, velocity.Z).Magnitude
end

DebugInfoController.OnStart = function()
	-- What every place counts; the rest is the place's own (Track).
	DebugInfoController.Track("FPS", function(): number
		return fps
	end)
	DebugInfoController.Track("PING", function(): number
		return LocalPlayer:GetNetworkPing() * 1000
	end)
	DebugInfoController.Track("SPEED", readSpeed)
	-- Each shot is flown by one of these, so each adds its own (tracers only for a gun whose kit is not in the place).
	DebugInfoController.Track("PROJECTILES", gunFx.Flying)
	DebugInfoController.Track("PROJECTILES", tracers.Flying)
	DebugInfoController.Track("PROJECTILES", boltFx.Flying)
	DebugInfoController.Track("PROJECTILES", flareFx.Flying)
	DebugInfoController.Track("PROJECTILES", fireballFx.Flying)
	DebugInfoController.Track("PARTICLES", fxBudget.Alive)

	vide.mount(function()
		-- Drawn only while it is up or still folding away, and not given way to a cutscene or a place's cover: down, it
		-- costs nothing.
		local isDrawn = vide.derive(function(): boolean
			if not UiFade.IsUp() or isCovered() then return false end
			return state.IsShown() or state.Now() < state.ToggledAt() + DebugInfoUI.LeaveSeconds(#lines)
		end)

		gui = create("ScreenGui")({
			Name = "DebugInfo",
			-- Staff only: never translated, so none of its words go to the cloud table (off here is off under it).
			AutoLocalize = false,
			ResetOnSpawn = false,
			IgnoreGuiInset = true,
			ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets,
			ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
			DisplayOrder = Tune.DISPLAY_ORDER,
			Enabled = isDrawn,
			UiFade.Group({
				create("Frame")({
					Name = "Root",
					BackgroundTransparency = 1,
					Size = function()
						local scale = state.Scale()
						return UDim2.fromScale(1 / scale, 1 / scale)
					end,
					create("UIScale")({ Scale = state.Scale }),
					DebugInfoUI.Build(state),
				}),
			}),
		})
		return gui
	end, LocalPlayer:WaitForChild("PlayerGui"))

	RunService.Heartbeat:Connect(frameLabel("DebugInfoController", update))

	Theme.OnScreenChanged(updateScale)
	updateScale()
end

DebugInfoController.OnSelfCharacterAdded = function(character)
	selfRoot = character.HumanoidRootPart
end :: TCharacterEvents.OnCharacterAdded

DebugInfoController.OnSelfCharacterRemoving = function()
	selfRoot = nil
end :: TCharacterEvents.OnCharacterRemoving

return Ignis.Register(DebugInfoController)

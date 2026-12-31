-- How much this client draws, from the player's Roblox graphics level: a tier (Low, Medium, High) for the effects
-- budget (fxBudget) and a scale for the distances and counts (EnemiesController's animation limits and render
-- distance, DamageNumbersController's reach). There is no setting of its own: the norm is High on a PC and Medium on a
-- phone, and the graphics slider moves it down or up.
--
-- Automatic (SavedQualityLevel 0) cannot be read back as a level from a game script, so it is a guess by device; a
-- client on Automatic drops a step for a CHECK_SECONDS window under MIN_FPS as the place opens, and for any later one
-- under FIGHT_FPS (a phone smooth on wave 1 stood at 10 on wave 16). Never back up.
--
-- It also sets how the UI's motion is stepped: UiClock's rate by tier, and vide's springs.
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterPlayer = game:GetService("StarterPlayer")
local UserInputService = game:GetService("UserInputService")
local Ignis = require(ReplicatedStorage.Packages.Ignis)
local Signal = require(ReplicatedStorage.Packages.Signal)
local vide = require(ReplicatedStorage.Packages.vide)
local SoundsCore = require(ReplicatedStorage.GlobalShared.Core.SoundsCore)
-- By the path every UI module requires it by: each path is a copy of its own at run time, and the rate set on this
-- one stepped nothing else (the HUD and every screen ran their gestures every frame on a phone, performance/phone
-- round 13).
local UiClock = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.UiClock)
local frameLabel = require(script.Parent.Parent.Utils.frameLabel)

local UserGameSettings = UserSettings():GetService("UserGameSettings")

local GraphicsQualityController = {}

GraphicsQualityController.LOW = 1
GraphicsQualityController.MEDIUM = 2
GraphicsQualityController.HIGH = 3
GraphicsQualityController.IS_PHONE = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
-- Fired with nothing when the tier or the scale moves.
GraphicsQualityController.OnChanged = Signal.new()

local Tune = table.freeze({
	-- The slider's level 1 to 10 scales the distances and counts from MIN_SCALE to MAX_SCALE, 1 in the middle.
	MIN_SCALE = 0.4,
	MAX_SCALE = 1.6,
	-- What an Automatic client scales them by after dropping no tier, one, two.
	DROPPED_SCALES = table.freeze({ 1, 0.7, 0.4 }),
	MIN_FPS = 45,
	-- After the first window. Under 30, which a phone saving its battery is held to with nothing wrong.
	FIGHT_FPS = 25,
	CHECK_SECONDS = 20,
	-- A frame this long is the app put away or one freeze, not a rate: its window starts again.
	AWAY_SECONDS = 2,
	-- Not judged in the first seconds of a place: loading and streaming in are not the game's frame rate.
	WARMUP_SECONDS = 10,
	-- How often the UI's gestures are stepped on each tier (UiClock.SetRate): a phone (Medium by default) 24 times a
	-- second, High 60, not a 240 Hz monitor's every frame. Below High they also slow with the frame rate, to half of
	-- it, never under UI_FLOOR: under it a press or a count stops reading as motion.
	UI_RATES = table.freeze({ 24, 24, 60 }),
	UI_FLOOR = 8,
	-- The Crowd sounds (coins, casings, debris, hits) playing at once on each tier (SoundsCore.SetCrowdVoices): a phone's
	-- FMOD mixer went 6.4 -> 4.3 ms a frame held to 10 (performance/phone).
	CROWD_VOICES = table.freeze({ 6, 10, math.huge }),
	-- Studs the engine still draws at its lowest level (DrawnStuds).
	LEAST_DRAWN = 500,
})

-- What each tier switches off in Lighting, as long as it holds; a higher tier puts back the place's own values. Phones
-- are GPU-bound in a fight (41.7 ms of GPU on a Samsung A13, performance/ingame-2026-11-08).
local LIGHTING_OFF = table.freeze({
	[GraphicsQualityController.LOW] = table.freeze({
		BloomEffect = true,
		SunRaysEffect = true,
		DepthOfFieldEffect = true,
		-- Lighting.GlobalShadows, not an effect.
		Shadows = true,
	}),
	[GraphicsQualityController.MEDIUM] = table.freeze({ SunRaysEffect = true, DepthOfFieldEffect = true }),
	[GraphicsQualityController.HIGH] = table.freeze({}),
})

local tier = GraphicsQualityController.HIGH
local scale = 1
-- The place's own post effects of the classes a tier switches, as the place has them (read once at start), and its
-- GlobalShadows. Effects made later (a cutscene's focus, the screens' blur) are their owners' alone.
local placeEnabled: { [PostEffect]: boolean } = {}
local placeShadows = Lighting.GlobalShadows
-- Steps an Automatic client dropped for its frame rate (DROPPED_SCALES), a tier each while there is one below.
local droppedTiers = 0
-- The steps a bench holds it at, whatever the level and the frame rate; nil outside one.
local heldSteps: number? = nil

-- LOW, MEDIUM or HIGH.
function GraphicsQualityController.Tier(): number
	return tier
end

-- What distances and counts are multiplied by: 1 is the norm.
function GraphicsQualityController.Scale(): number
	return scale
end

-- How far out the engine is sure to draw, studs. Below High it may be at its lowest level, which draws nothing past 500
-- (Roblox's rendering team, DevForum 2026-11-05: "not designing around exact numbers" above that): scenery hung farther
-- (a sky's worlds, a far backdrop) comes nearer and smaller, so it looks the same and is drawn.
function GraphicsQualityController.DrawnStuds(): number
	return if tier < GraphicsQualityController.HIGH then Tune.LEAST_DRAWN else math.huge
end

-- The level the player set (1-10), or what the engine reports for Automatic where a script may read it; 0 for neither.
local function graphicsLevel(): number
	local saved = UserGameSettings.SavedQualityLevel.Value
	if saved > 0 then return saved end
	local isRead, level = pcall(function()
		return (UserGameSettings :: any).GraphicsQualityLevel
	end)
	return if isRead and type(level) == "number" then level else 0
end

-- As graphicsLevel: what the visits are told (VisitController).
function GraphicsQualityController.Level(): number
	return graphicsLevel()
end

local function refresh()
	local level = if heldSteps then 0 else graphicsLevel()
	local dropped = heldSteps or droppedTiers
	local newTier, newScale
	if level > 0 then
		newTier = if level <= 3
			then GraphicsQualityController.LOW
			elseif level <= 6 then GraphicsQualityController.MEDIUM
			else GraphicsQualityController.HIGH
		newScale = Tune.MIN_SCALE + (Tune.MAX_SCALE - Tune.MIN_SCALE) * (math.clamp(level, 1, 10) - 1) / 9
	else
		local norm = if GraphicsQualityController.IS_PHONE
			then GraphicsQualityController.MEDIUM
			else GraphicsQualityController.HIGH
		newTier = math.max(norm - dropped, GraphicsQualityController.LOW)
		newScale = Tune.DROPPED_SCALES[math.min(dropped + 1, #Tune.DROPPED_SCALES)]
	end
	if newTier == tier and newScale == scale then return end
	tier = newTier
	UiClock.SetRate(Tune.UI_RATES[tier], if tier < GraphicsQualityController.HIGH then Tune.UI_FLOOR else nil)
	SoundsCore.SetCrowdVoices(Tune.CROWD_VOICES[tier])
	scale = newScale
	GraphicsQualityController.OnChanged:Fire()
end

-- Held as an Automatic client `steps` down draws, until called with nil (the bench's `turns/quality`).
function GraphicsQualityController.Hold(steps: number?)
	heldSteps = steps
	refresh()
end

-- The tier's Lighting: the place's own Bloom, SunRays and DepthOfField, and its shadows.
local function applyLighting()
	local off = LIGHTING_OFF[tier]
	for effect, own in placeEnabled do
		local isEnabled = own and not off[effect.ClassName]
		if effect.Enabled ~= isEnabled then effect.Enabled = isEnabled end
	end
	local hasShadows = placeShadows and not off.Shadows
	if Lighting.GlobalShadows ~= hasShadows then Lighting.GlobalShadows = hasShadows end
end

-- At load, so every controller reads the tier and scale from its own start.
refresh()

-- vide's springs, stepped as one of UiClock's gestures: a spring writes its ScreenGui, so they keep the tier's rate and
-- the frame the others write in, by UiClock time (a long frame counts as MAX_STEP). Left to itself vide makes up all the
-- time that went by in one frame, 120 steps a second for every spring: seconds of freeze after minutes asleep or in
-- the background (the error reports have clients over 15 s in it). The first call takes vide off its own Heartbeat;
-- each step is deferred, as vide's own is, so an error in a binding stays out of UiClock's loop.
local function driveSprings()
	vide.step(0)
	local lastAt = UiClock.Now()
	UiClock.Wake(function(at: number): boolean
		task.defer(vide.step, at - lastAt)
		lastAt = at
		return true
	end)
end

-- Counted for as long as the place lasts, so it is a sum and two comparisons a frame.
local function watchFrameRate()
	local elapsed, frames, windowSeconds = 0, 0, 0
	local least = Tune.MIN_FPS
	-- A PC draws few frames of a window that is not in front.
	local isInFront = true
	UserInputService.WindowFocusReleased:Connect(function()
		isInFront = false
	end)
	UserInputService.WindowFocused:Connect(function()
		isInFront = true
	end)

	local connection: RBXScriptConnection
	connection = RunService.PreRender:Connect(frameLabel("GraphicsQualityController", function(dt: number)
		if elapsed < Tune.WARMUP_SECONDS then
			elapsed += dt
			return
		end
		if not isInFront or dt > Tune.AWAY_SECONDS then
			frames, windowSeconds = 0, 0
			return
		end
		frames += 1
		windowSeconds += dt
		if windowSeconds < Tune.CHECK_SECONDS then return end

		local isSlow = frames / windowSeconds < least
		frames, windowSeconds = 0, 0
		least = Tune.FIGHT_FPS
		if not isSlow or graphicsLevel() > 0 then return end
		droppedTiers += 1
		refresh()
		if droppedTiers >= #Tune.DROPPED_SCALES - 1 then connection:Disconnect() end
	end))
end

GraphicsQualityController.OnStart = function()
	driveSprings()

	for _, effect in Lighting:GetChildren() do
		if effect:IsA("BloomEffect") or effect:IsA("SunRaysEffect") or effect:IsA("DepthOfFieldEffect") then
			placeEnabled[effect] = effect.Enabled
		end
	end
	applyLighting()
	GraphicsQualityController.OnChanged:Connect(applyLighting)
	UserGameSettings:GetPropertyChangedSignal("SavedQualityLevel"):Connect(refresh)

	watchFrameRate()
end

return Ignis.Register(GraphicsQualityController)

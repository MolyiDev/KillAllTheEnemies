-- Every burst of particles goes through Emit, so the screen's particles cost what this client can draw rather than what
-- four players and a crowd ask for: the count is scaled by the graphics tier, thinned with distance from the camera's
-- focus (none behind the camera or past the cull), and spent from one estimate of the burst particles alive, past
-- which a burst is thinned, never dropped. Emitters with a Rate do not pass through here. Ground warnings
-- go through Throw, whole: a warning is the hitbox, and a thinned one would lie about where it hits.
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")
local GraphicsQualityController = require(script.Parent.Parent.Controllers.GraphicsQualityController)
local frameLabel = require(script.Parent.frameLabel)
local hiddenBodies = require(script.Parent.hiddenBodies)

local fxBudget = {}

-- By tier (GraphicsQualityController.LOW / MEDIUM / HIGH). Share: of each burst. Budget: burst particles alive at once,
-- a starting point not yet measured on a phone (unofficial mobile guides put a phone's comfortable ceiling at ~150-300
-- live). The follow camera sits ~40-60 studs off the player: past FarStuds from its focus a burst is at a screen's edge
-- or off it and throws FarShare of its particles; past CullStuds nothing.
local BY_TIER = table.freeze({
	table.freeze({ Share = 0.35, Budget = 180, FarStuds = 50, FarShare = 0.35, CullStuds = 120 }),
	table.freeze({ Share = 0.6, Budget = 300, FarStuds = 70, FarShare = 0.5, CullStuds = 170 }),
	table.freeze({ Share = 1, Budget = 700, FarStuds = 90, FarShare = 0.5, CullStuds = 220 }),
})
-- How many of the nearest other players are drawn with their aura, by tier: each aura is some ten draws of its own,
-- however thin, and a full lobby's were 10 ms of a phone's frame. High graphics draw them all (the user, 2026-12-30).
local OTHERS_AURAS = table.freeze({ 2, 4, math.huge })
-- A point behind the camera's plane and this far from the focus is not on screen.
local BEHIND_STUDS = 40
-- About a burst particle's life: what was emitted is taken to die away over this.
local LIFETIME_SECONDS = 0.6
-- No burst is thrown in a frame that comes this long after the last (a phone back from another app): what is fed by the time that went by
-- would throw all of it at once.
local GAP_SECONDS = 1
-- Past this many emitters noted while away (or twice those still there, the last time), those gone since are let go of.
local AWAY_MOST = 1024

local hidden = hiddenBodies.Bodies
local alive = 0
local aliveAt = 0
local random = Random.new()
local frameAt = os.clock()

-- A window that is not on show is not drawn, but its frames go on, and what is thrown meanwhile waits, whole, for the window to come back:
-- minutes of an aura were one solid block (measured, 2026-12-31; an emitter's own Rate does not pile up). So what throws while the window
-- is not in front is noted, and emptied as it is again. (Away until told otherwise: a game that starts behind another window is told nothing.)
local isAway = true
local away: { [ParticleEmitter]: true } = {}
local awayCount = 0
local awayMost = AWAY_MOST

local function forgetGone()
	for emitter in away do
		if emitter:IsDescendantOf(game) then continue end
		away[emitter] = nil
		awayCount -= 1
	end
	awayMost = math.max(AWAY_MOST, 2 * awayCount)
end

local function noteAway(emitter: ParticleEmitter)
	if away[emitter] then return end
	if awayCount >= awayMost then forgetGone() end
	away[emitter] = true
	awayCount += 1
end

UserInputService.WindowFocusReleased:Connect(function()
	isAway = true
end)
UserInputService.WindowFocused:Connect(function()
	isAway = false
	for emitter in away do
		emitter:Clear()
	end
	table.clear(away)
	awayCount, awayMost = 0, AWAY_MOST
	alive = 0
end)
RunService.Heartbeat:Connect(frameLabel("fxBudget", function()
	frameAt = os.clock()
end))

-- 1 draw it all, below 1 thin it, 0 skip it: where `at` is from the camera.
local function distanceShare(tune: typeof(BY_TIER[1]), at: Vector3): number
	local camera = Workspace.CurrentCamera
	if not camera then return 1 end
	local distance = (camera.Focus.Position - at).Magnitude
	if distance > tune.CullStuds then return 0 end
	local view = camera.CFrame
	if distance > BEHIND_STUDS and (at - view.Position):Dot(view.LookVector) < 0 then return 0 end
	if distance > tune.FarStuds then return tune.FarShare end
	return 1
end

-- Whether anything emitted at `at` now would be drawn at all, for what is moved by hand after it.
function fxBudget.IsDrawn(at: Vector3): boolean
	return distanceShare(BY_TIER[GraphicsQualityController.Tier()], at) > 0
end

-- The graphics setting's scale (GraphicsQualityController.Scale), for what thins an emitter's Rate itself.
function fxBudget.Scale(): number
	return GraphicsQualityController.Scale()
end

-- The tier's share of a burst, for what throws solid pieces in place of particles and counts them itself.
function fxBudget.Share(): number
	return BY_TIER[GraphicsQualityController.Tier()].Share
end

-- How many of the nearest other players are drawn with their aura.
function fxBudget.OthersAuras(): number
	return OTHERS_AURAS[GraphicsQualityController.Tier()]
end

-- The estimate of burst particles alive now, the one the budget is spent from (the debug readout's).
function fxBudget.Alive(): number
	return alive * math.exp((aliveAt - os.clock()) / LIFETIME_SECONDS)
end

-- Whether a burst of `count` would be thrown whole, at this tier.
function fxBudget.HasRoom(count: number): boolean
	local tune = BY_TIER[GraphicsQualityController.Tier()]
	return fxBudget.Alive() + count * tune.Share <= tune.Budget
end

-- emitter:Emit(count), whole: for what must not be thinned (a warning, a cinematic's own star). Everything thrown by hand goes through here or
-- Emit, never emitter:Emit.
function fxBudget.Throw(emitter: ParticleEmitter, count: number)
	if isAway then noteAway(emitter) end
	emitter:Emit(count)
end

-- emitter:Emit(count) as much as this client can afford. `at`, where it is drawn, defaults to the emitter's parent. A
-- burst of one or two (a flash, a core: the moment itself) still draws one while it is on screen, whatever the tier
-- and the budget; only its distance can take it away.
function fxBudget.Emit(emitter: ParticleEmitter, count: number, at: Vector3?)
	local now = os.clock()
	if now - frameAt > GAP_SECONDS then return end
	-- Nothing is thrown off a body a scene hides (the aircraft's squad waiting where its copy will stop).
	if next(hidden) ~= nil and hiddenBodies.Covers(emitter) then return end
	local tune = BY_TIER[GraphicsQualityController.Tier()]
	local where = at
	if not where then
		local parent = emitter.Parent
		where = if parent and parent:IsA("Attachment")
			then parent.WorldPosition
			elseif parent and parent:IsA("BasePart") then parent.Position
			else nil
	end
	local share = if where then distanceShare(tune, where) else 1
	if share <= 0 then return end
	local scaled = count * tune.Share * share

	alive *= math.exp((aliveAt - now) / LIFETIME_SECONDS)
	aliveAt = now
	-- What fits is drawn whole; the rest is thinned harder the further over the budget it would go (squared, so a
	-- steady stream settles near twice the budget rather than running away).
	local budget = tune.Budget
	local room = math.max(budget - alive, 0)
	if scaled > room then scaled = room + (scaled - room) * (budget / (alive + scaled)) ^ 2 end

	-- Rounded up by chance, so a single-particle burst still fires in proportion instead of snapping to nothing.
	local whole = math.floor(scaled)
	if random:NextNumber() < scaled - whole then
		whole += 1
	end
	if count <= 2 then whole = math.max(whole, 1) end
	if whole < 1 then return end
	alive += whole
	fxBudget.Throw(emitter, whole)
end

return fxBudget

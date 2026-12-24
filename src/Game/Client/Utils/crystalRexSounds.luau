-- The Crystal T-Rex as he is heard in the fight, one line a moment: Sounds.Bosses.CrystalTRex by the moment's own name
-- (Assets/sounds/Review/TRexFight), and until that cue is in the bank its stand-in, one of the T-Rex's or of his
-- scenes'. BossController/Crystal says when and where; a moment with neither is silent. What his death or a broken move
-- cuts short is let go with the T-Rex's own (trexSounds.FadeOut).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local trexSounds = require(script.Parent.trexSounds)
local SoundsCore = require(ReplicatedStorage.GlobalShared.Core.SoundsCore)

local crystalRexSounds = {}

local GROUP = "Bosses.CrystalTRex"
local TREX = "Bosses.TRex"
local STORY = "Bosses.TRexStory"

-- A moment: its stand-in (Group, Name), its Volume against that cue's own, how long after the moment the stand-in's
-- beat comes (Lead: it is started that much sooner), and the least time between two of it (Gap). Windup: it ENDS on the
-- moment it is asked for, so it is started its whole length before, or part way in with less time than that: how long the
-- stand-in is, and OwnWindup how long its own cue is (written here, as a Sound not fetched yet has no length).
type TMoment = {
	Group: string?,
	Name: string?,
	Volume: number?,
	Lead: number?,
	Gap: number?,
	Windup: number?,
	OwnWindup: number?,
}

local MOMENTS: { [string]: TMoment } = table.freeze({
	-- Walking and turning.
	Step = { Group = STORY, Name = "Step" },
	Drag = { Group = TREX, Name = "TailSettle", Volume = 0.6 },
	LightStep = { Group = TREX, Name = "Step" },
	Turn45 = { Group = TREX, Name = "ChargeTurn", Volume = 0.6 },
	Turn90 = { Group = TREX, Name = "ChargeTurn", Volume = 0.7 },
	Turn180 = { Group = TREX, Name = "ChargeTurn", Volume = 0.8 },
	Breath = { Group = STORY, Name = "Breathes" },
	BareBreath = { Group = STORY, Name = "Pants" },
	RoarShort = { Group = TREX, Name = "RoarShort", Lead = 0.15 },
	-- The swing.
	SwingWind = { Group = TREX, Name = "TailWind", Windup = 0.8 },
	SwingWhip = { Group = TREX, Name = "TailSweep", Lead = 0.16 },
	SwingThud = { Group = TREX, Name = "Stomp", Volume = 0.7 },
	-- The rain.
	RainLift = { Group = STORY, Name = "DrawsUp", Windup = 1.55 },
	RainSlam = { Group = STORY, Name = "ClubSlam" },
	RainThrow = { Group = TREX, Name = "SpineLaunch" },
	CrystalLand = { Group = TREX, Name = "SpineLand", Gap = 0.07 },
	-- The breath.
	BreathDraw = { Group = TREX, Name = "Inhale", Windup = 0.5 },
	BreathPour = { Group = STORY, Name = "CrystalRain" },
	RowRise = { Group = TREX, Name = "Crack", Gap = 0.35 },
	-- An ambush.
	AmbushTell = { Group = STORY, Name = "Stirs", Windup = 1 },
	AmbushBurst = { Group = STORY, Name = "TearsOut", Lead = 0.12 },
	AmbushClub = { Group = STORY, Name = "ClubSlam" },
	GoUnder = { Group = STORY, Name = "Dives", Lead = -0.2 },
	-- His armor.
	ArmorCrack = { Group = TREX, Name = "ShieldHit" },
	ArmorBreakTail = { Group = TREX, Name = "ShieldBreak" },
	ArmorBreakBack = { Group = TREX, Name = "ShieldBreak" },
	ArmorBreakHead = { Group = TREX, Name = "ShieldBreak" },
	StaggerFall = { Group = TREX, Name = "Fall", Lead = -0.76, Volume = 0.8 },
	StaggerSlip = { Group = TREX, Name = "TailSettle" },
	StaggerUp = { Group = STORY, Name = "GetsUp" },
	-- His heart.
	HeartOpen = { Group = STORY, Name = "HeartStarts" },
	Beat = { Group = TREX, Name = "RebuildPulse", Volume = 0.45, Gap = 0.2 },
	BeatRing = { Group = TREX, Name = "RebuildPulse", Gap = 0.2 },
	-- The pull.
	PullLoosen = { Group = TREX, Name = "RebuildClack", Volume = 0.5, Gap = 0.12 },
	PullHaul = { Group = STORY, Name = "DrawsUp", Windup = 1.55 },
	ShardTear = { Group = TREX, Name = "RebuildDrag", Gap = 0.08 },
	PullTaken = { Group = STORY, Name = "CrystalsLock", Volume = 0.6 },
	-- The charge's spikes, the dive's, and all of them going back into the floor.
	ChargeSpikes = { Group = TREX, Name = "RebuildShake" },
	DiveBurst = { Group = TREX, Name = "Rise", Lead = 0.02 },
	RowSink = { Group = TREX, Name = "RebuildClack", Volume = 0.35, Gap = 0.2 },
}) :: any

-- When (os.clock) each moment with a Gap was last played.
local playedAt: { [string]: number } = {}
-- Whether each moment's own cue is in the bank, once it has been seen there: a bank that comes late is still found.
local hasOwn: { [string]: boolean } = {}

local function ownsCue(name: string): boolean
	if hasOwn[name] then return true end
	local isThere = SoundsCore.FindNamed(GROUP, name) ~= nil or SoundsCore.FindTakes(GROUP, name) ~= nil
	if isThere then hasOwn[name] = true end
	return isThere
end

-- How long before its moment `name` has to be played: a wind-up's whole length, a stand-in's build.
function crystalRexSounds.Lead(name: string): number
	local moment = MOMENTS[name]
	if not moment then return 0 end
	if ownsCue(name) then return moment.OwnWindup or 0 end
	return moment.Windup or moment.Lead or 0
end

-- `name` at `at`, `skipped` seconds into it (a wind-up with less time than it is long). `owner` (his instance id) when
-- it is one of his moves, so what cuts the move cuts it. The Sound, for a caller that fades it by itself.
function crystalRexSounds.Play(name: string, at: Vector3, owner: number?, skipped: number?): Sound?
	local moment = MOMENTS[name]
	if not moment then return nil end
	local gap = moment.Gap
	if gap then
		local now = os.clock()
		if now - (playedAt[name] or -math.huge) < gap then return nil end
		playedAt[name] = now
	end

	local sound: Sound? = nil
	if ownsCue(name) then
		local _, own = SoundsCore.PlayWorldNamed(GROUP, name, at)
		sound = own
	elseif moment.Group and moment.Name then
		local _, standIn = SoundsCore.PlayWorldNamed(moment.Group, moment.Name, at, moment.Volume)
		sound = standIn
	end
	if not sound then return nil end
	if skipped and skipped > 0 then sound.TimePosition = skipped end
	if owner then trexSounds.Ring(owner, sound) end
	return sound
end

return crystalRexSounds

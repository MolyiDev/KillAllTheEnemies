-- The Red Queen as she is heard in her own fight, one line a moment: Sounds.Bosses.RedQueen by the moment's own name
-- (Assets/sounds/Review/RedQueenFight). BossController/RedQueen, redQueenEggs and redQueenHaul say when and where. A
-- moment with no line in the bank is silent; what she shares with the bone Queen is spiderSounds'. What her death or a
-- cut move leaves ringing is let go with every boss's (trexSounds.FadeOut).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local trexSounds = require(script.Parent.trexSounds)
local SoundsCore = require(ReplicatedStorage.GlobalShared.Core.SoundsCore)

local redQueenSounds = {}

local GROUP = "Bosses.RedQueen"

-- Seconds a cue plays before its beat, as baked: a wind-up ENDS on it, a pass-by or a tearing is loudest on it. Started
-- its whole build before, or part way in with less time than that. One not here starts on its beat.
local BUILD: { [string]: number } = table.freeze({
	EggSwell = 0.7,
	Snatched = 0.165,
	SwingWind = 0.5,
	Miss = 0.16,
	Falls = 0.6,
	HaulReach = 0.35,
	HaulStrain = 0.38,
})
-- The least time between two of one.
local GAP: { [string]: number } = table.freeze({
	EggStir = 0.25,
	ShellLands = 0.09,
	BladesBite = 0.3,
	Digs = 0.09,
	HaulCaught = 0.1,
})

export type TOptions = {
	-- How far into it to start.
	Skipped: number?,
	-- Of its own Volume.
	Volume: number?,
	-- Where it is each frame, for what flies: at one spot it slides off to one ear behind her.
	Follow: (() -> Vector3?)?,
}

type TFollowed = { Sound: Sound, Where: () -> Vector3? }

-- When (os.clock) each cue with a gap was last played.
local playedAt: { [string]: number } = {}
local followed: { TFollowed } = {}

-- How long before its beat `name` is started.
function redQueenSounds.Build(name: string): number
	return BUILD[name] or 0
end

-- `name` at `at`. `owner` (her instance id) when it is one of her moves, so what cuts the move cuts it. The Sound, for a
-- caller that fades it by itself; nil when it is not in the bank.
function redQueenSounds.Play(name: string, at: Vector3, owner: number?, options: TOptions?): Sound?
	local gap = GAP[name]
	if gap then
		local now = os.clock()
		if now - (playedAt[name] or -math.huge) < gap then return nil end
		playedAt[name] = now
	end

	local _, sound = SoundsCore.PlayWorldNamed(GROUP, name, at, if options then options.Volume else nil)
	if not sound then return nil end
	if owner then trexSounds.Ring(owner, sound) end
	if not options then return sound end
	local skipped, follow = options.Skipped, options.Follow
	if skipped and skipped > 0 then sound.TimePosition = skipped end
	if follow then followed[#followed + 1] = { Sound = sound, Where = follow } end
	return sound
end

-- `sound` (Play's) eased out over `seconds`.
function redQueenSounds.Fade(sound: Sound?, seconds: number)
	if sound and sound.Parent then trexSounds.Fade(sound, seconds) end
end

-- Once a frame: what flies is heard from where it is.
function redQueenSounds.Step()
	for i = #followed, 1, -1 do
		local entry = followed[i]
		local holder = entry.Sound.Parent
		local at = if holder then entry.Where() else nil
		if holder and at then
			(holder :: Attachment).WorldPosition = at
			continue
		end
		-- Ended, or what it was on is gone: it stays where it was last.
		followed[i] = followed[#followed]
		followed[#followed] = nil
	end
end

return redQueenSounds

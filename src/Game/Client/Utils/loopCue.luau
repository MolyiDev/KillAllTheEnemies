-- A world cue that plays for as long as something goes on (a motor, a hum, a fire): a Looped take of the bank, its Volume
-- and PlaybackSpeed following what it voices, each in steps of a fiftieth and written only when it changes.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundsCore = require(ReplicatedStorage.GlobalShared.Core.SoundsCore)

local loopCue = {}

-- Its Sound while it plays, that Sound's Volume in the bank, the share of it eased to (Ease), and what was last written.
export type TLoop = { Sound: Sound?, Volume: number, Loud: number, Written: number, Speed: number }

local STEPS = 50
-- Under this share of its Volume one easing out is gone.
local GONE = 0.02

local random = Random.new()

function loopCue.New(): TLoop
	return { Sound = nil, Volume = 0, Loud = 0, Written = -1, Speed = -1 }
end

-- A looped Sound never fires Ended: dropping it destroys the Attachment PlayWorldNamed put it on.
function loopCue.Drop(loop: TLoop)
	local sound = loop.Sound
	if not sound then return end
	loop.Sound = nil
	loop.Loud = 0
	local host: Instance = sound.Parent or sound
	host:Destroy()
end

-- `name` of the bank's `group` started at `at`, silent until stepped, from a random point of it so two never play in step.
function loopCue.Start(loop: TLoop, group: string, name: string, at: Vector3)
	loopCue.Drop(loop)
	local _, sound = SoundsCore.PlayWorldNamed(group, name, at)
	if not sound then return end
	loop.Sound = sound
	loop.Volume = sound.Volume
	loop.Written = -1
	loop.Speed = -1
	sound.Volume = 0
	if sound.TimeLength > 0 then sound.TimePosition = random:NextNumber(0, sound.TimeLength) end
end

-- At `share` of its Volume and at `speed`.
function loopCue.Step(loop: TLoop, share: number, speed: number)
	local sound = loop.Sound
	if not sound then return end
	local volume = loop.Volume * math.round(share * STEPS) / STEPS
	local rounded = math.round(speed * STEPS) / STEPS
	if volume ~= loop.Written then
		loop.Written = volume
		sound.Volume = volume
	end
	if rounded ~= loop.Speed then
		loop.Speed = rounded
		sound.PlaybackSpeed = rounded
	end
end

-- One that comes and goes with a state: started at `at` the first frame `goal` (the share of its Volume wanted) is over 0,
-- eased to it at `rate` a second, and dropped once it has eased out.
function loopCue.Ease(
	loop: TLoop,
	group: string,
	name: string,
	at: Vector3,
	goal: number,
	speed: number,
	rate: number,
	dt: number
)
	if goal > 0 and not loop.Sound then loopCue.Start(loop, group, name, at) end
	if not loop.Sound then return end
	loop.Loud += (goal - loop.Loud) * (1 - math.exp(-rate * dt))
	if goal == 0 and loop.Loud < GONE then
		loopCue.Drop(loop)
		return
	end
	loopCue.Step(loop, loop.Loud, speed)
end

return loopCue

-- One sound a body, for what it is doing (a climb, a blow's wind-up, a charge): the next takes the last one's place, it
-- waits while the match is held, and it dies away with its body. Each user keeps a set of its own and steps it.
local bodyCues = {}

local Tune = table.freeze({
	-- A sound cut short dies away over this.
	FADE = 0.12,
	-- How long one whose audio is not here yet is taken to last.
	UNLOADED_SECONDS = 2.5,
})

type TCue = { Sound: Sound, Left: number }
type TFade = { Sound: Sound, Volume: number, Left: number }
export type TCues = {
	-- By body, and how many.
	Live: { [number]: TCue },
	Count: number,
	Fades: { TFade },
	IsHeld: boolean,
}

function bodyCues.New(): TCues
	return { Live = {}, Count = 0, Fades = {}, IsHeld = false }
end

-- What is left of body `instanceId`'s sound goes.
function bodyCues.Stop(cues: TCues, instanceId: number)
	local cue = cues.Live[instanceId]
	if not cue then return end
	cues.Live[instanceId] = nil
	cues.Count -= 1
	table.insert(cues.Fades, { Sound = cue.Sound, Volume = cue.Sound.Volume, Left = Tune.FADE })
end

-- `sound`, just started, is body `instanceId`'s from here on.
function bodyCues.Start(cues: TCues, instanceId: number, sound: Sound)
	-- SoundsCore keeps a few voices a clip and starts the oldest over: one taken back is nobody else's to fade or hold.
	for otherId, cue in cues.Live do
		if cue.Sound ~= sound then continue end
		cues.Live[otherId] = nil
		cues.Count -= 1
		break
	end
	for index, fade in cues.Fades do
		if fade.Sound ~= sound then continue end
		table.remove(cues.Fades, index)
		break
	end

	bodyCues.Stop(cues, instanceId)
	cues.Live[instanceId] =
		{ Sound = sound, Left = if sound.TimeLength > 0 then sound.TimeLength else Tune.UNLOADED_SECONDS }
	cues.Count += 1
	if cues.IsHeld then sound:Pause() end
end

-- Once a frame: `dt` real seconds, `enemyDt` the enemies' (0 while the match is held: the sounds wait with the bodies).
function bodyCues.Step(cues: TCues, dt: number, enemyDt: number)
	local fades = cues.Fades
	for index = #fades, 1, -1 do
		local fade = fades[index]
		fade.Left -= dt
		fade.Sound.Volume = fade.Volume * math.max(fade.Left / Tune.FADE, 0)
		if fade.Left > 0 then continue end
		fade.Sound:Stop()
		table.remove(fades, index)
	end

	-- A frame with no time in it holds nothing.
	if dt <= 0 then return end
	local wasHeld = cues.IsHeld
	local isHeld = enemyDt <= 0
	cues.IsHeld = isHeld
	if isHeld and wasHeld then return end
	for instanceId, cue in cues.Live do
		if isHeld then
			cue.Sound:Pause()
			continue
		end
		if wasHeld then cue.Sound:Resume() end
		cue.Left -= dt
		if cue.Left > 0 then continue end
		cues.Live[instanceId] = nil
		cues.Count -= 1
	end
end

return bodyCues

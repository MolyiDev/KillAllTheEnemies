-- What the Slime's abilities ask of the little slime on its player's head, kept by body and read by the hat itself as it
-- is moved (EquipmentWearController/SlimeHat). A body wearing none takes it and shows nothing. Required by the
-- PlayerScripts path only: by StarterPlayer's it is a copy nothing reads.
--   Gulp    its mouth goes round and it swallows: a cast, something eaten
--   Hop     it jumps for joy, twice, eyes shut at the top
--   Squish  it is pressed flat, eyes shut, and wobbles back: a slam, a bounce, a landing
--   Blink   only that
export type TMood = "Gulp" | "Hop" | "Squish" | "Blink"

export type TAsk = { Mood: TMood, At: number }

local slimeHat = {}

local asks: { [Model]: TAsk } = setmetatable({}, { __mode = "k" }) :: any

function slimeHat.Mood(character: Model?, mood: TMood)
	if character then asks[character] = { Mood = mood, At = os.clock() } end
end

-- The last mood asked of `character`'s hat.
function slimeHat.MoodOf(character: Model): TAsk?
	return asks[character]
end

return slimeHat

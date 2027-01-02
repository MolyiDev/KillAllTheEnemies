-- What the Dragon's abilities ask of the pieces its player wears (the wings, the tail, the chest and the fire in it), kept
-- by body and read by the pieces themselves as they are moved (EquipmentWearController's DragonWings, DragonTail,
-- DragonChest). A body wearing none of them, or another client's, takes any of it and shows nothing. Required by the
-- PlayerScripts path only: by StarterPlayer's it is a copy nothing reads.
export type TCue = "Breath" | "Tornado" | "Open"

-- How large the looks of a body that comes back out of the dragon are drawn, each about its own spot (1: its own size): the
-- Dragon's wings, tail and chest, and of the others what hangs on the back and what is on the rest of the body.
-- `IsHeld`: the wings and the tail are kept out of sight meanwhile, posed and sized ahead of when they are seen.
export type TReturn = {
	Wings: number,
	Tail: number,
	Chest: number,
	Back: number,
	Body: number,
	IsHeld: boolean,
}

-- The wings held in a pose (DragonWings' nine numbers), `Share` of the way (0 to 1): what is left is their own motion.
export type TLaid = { Pose: { number }, Share: number }

export type TAsk = { Cue: TCue, At: number, Seconds: number }

-- A body in flight on its wings (Utils/dragonFlight), for the wings to beat by: where in a beat it is (in beats, 0 the top of a
-- stroke), how big a stroke is (1 the wings' own), how far it flies, lies forward, glides and flares (0 to 1), how far it is
-- rolled (radians, + to its right), and where the wings last drew their two tips (the world's; they write it).
export type TFly = {
	Phase: number,
	Size: number,
	Share: number,
	Lie: number,
	Glide: number,
	Flare: number,
	Bank: number,
	-- How far forward it lies (radians).
	Tilt: number,
	-- How it is carried, in its root's space: a gun's hold turns the torso on that, and the wings turn back.
	Frame: CFrame,
	Tips: { Vector3 },
}

local dragonWorn = {}

-- Weak: a body that goes takes what was asked of it along.
local function byBody(): { [Model]: any }
	return setmetatable({}, { __mode = "k" }) :: any
end

local glows: { [Model]: number? } = byBody()
local asks: { [Model]: TAsk } = byBody()
local hidden: { [Model]: true } = byBody()
local flies: { [Model]: TFly? } = byBody()
local returns: { [Model]: TReturn? } = byBody()
local lays: { [Model]: TLaid? } = byBody()

-- How long each cue lasts unless the caller says: two beats of the wings for the tornado.
local SECONDS = table.freeze({ Breath = 1, Tornado = 1, Open = 0.8 }) :: { [string]: number }

-- The fire behind `character`'s ribs, `amount` drawn up: 0 its slow breath, 1 as bright and the plates as far apart as they
-- go. It stays where it is put (eased there): 0 when the breath is over.
function dragonWorn.Glow(character: Model?, amount: number)
	if not character then return end
	glows[character] = if amount > 0 then math.min(amount, 1) else nil
end

function dragonWorn.GlowOf(character: Model): number
	return glows[character] or 0
end

-- `character`'s wings answer a cast for `seconds`: "Breath" braces them half open behind the shoulders, "Tornado" beats
-- them forward twice (the second beat's push is at 0.7 of it), "Open" throws them wide. A new one takes over from the
-- last; "Breath" let go of early is StopCue.
function dragonWorn.Cue(character: Model?, cue: TCue, seconds: number?)
	if not character then return end
	asks[character] = { Cue = cue, At = os.clock(), Seconds = math.max(seconds or SECONDS[cue] or 1, 0.05) }
end

-- Whatever Cue holds is let go of now, eased as its own end is.
function dragonWorn.StopCue(character: Model?)
	local ask = if character then asks[character] else nil
	if not character or not ask then return end
	local age = os.clock() - ask.At
	if age < ask.Seconds then asks[character] = { Cue = ask.Cue, At = ask.At, Seconds = age } end
end

function dragonWorn.CueOf(character: Model): TAsk?
	return asks[character]
end

-- `character`'s looks are drawn as `to` says until it is called with nil (all of them at their own size): called ahead of Show,
-- so nothing is seen whole before it has grown. The table is the caller's and may be written again.
function dragonWorn.Return(character: Model?, to: TReturn?)
	if character then returns[character] = to end
end

function dragonWorn.ReturnOf(character: Model): TReturn?
	return returns[character]
end

-- Every body that Return holds.
function dragonWorn.Returning(): { [Model]: TReturn? }
	return returns
end

-- `character`'s wings are held as `laid` says, at once and then as it is written, until nil: from there their own motion
-- carries them on.
function dragonWorn.Lay(character: Model?, laid: TLaid?)
	if character then lays[character] = laid end
end

function dragonWorn.LaidOf(character: Model): TLaid?
	return lays[character]
end

-- `character` flies as `fly` says from now on, kept up to date by whoever hands it; nil: no longer.
function dragonWorn.Fly(character: Model?, fly: TFly?)
	if character then flies[character] = fly end
end

function dragonWorn.FlyOf(character: Model): TFly?
	return flies[character]
end

-- Takes everything `character` wears out of sight (every look and aura, whatever class's; not the body nor what is in its
-- hand), until Show. A look put on meanwhile stays out of sight too.
function dragonWorn.Hide(character: Model?)
	if character then hidden[character] = true end
end

-- Gives back what Hide took.
function dragonWorn.Show(character: Model?)
	if character then hidden[character] = nil end
end

function dragonWorn.IsHidden(character: Model): boolean
	return hidden[character] == true
end

return dragonWorn

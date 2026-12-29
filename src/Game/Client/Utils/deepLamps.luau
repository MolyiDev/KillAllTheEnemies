-- The lamps over a map with lava and a giant on it: six lit at once (VFX.md 86). A giant's own and the light of a warning's landing are
-- turned on here, and coreLava gives up its farthest for as many, in the same frame. With no giant's lamp lit nothing is given up.
local deepLamps = {}

local MOST = 6
-- A place given up is kept free this long after: his blows come every few seconds, and the lava's lamp would blink with them.
local KEPT_FOR = 2

deepLamps.MOST = MOST
-- Lit now: a giant's, and warnings' landings.
deepLamps.Giants = 0
deepLamps.Landings = 0

local held, heldUntil = 0, 0
local givers: { [any]: () -> () } = {}

-- `give` puts out what is over what may be lit, called as a giant or a landing beside one takes a place; nil once `owner` has none.
function deepLamps.SetGiver(owner: any, give: (() -> ())?)
	givers[owner] = give :: any
end

-- How many places are not the lava's now.
function deepLamps.Held(): number
	local taken = if deepLamps.Giants > 0 then deepLamps.Giants + deepLamps.Landings else 0
	local now = os.clock()
	if taken >= held then
		held, heldUntil = taken, now + KEPT_FOR
	elseif now > heldUntil then
		held = taken
	end
	return held
end

-- `light` on or off, written on a change alone. With six of these lit already it stays off.
function deepLamps.Turn(light: PointLight, isOn: boolean, isLanding: boolean?)
	if light.Enabled == isOn then return end
	if isOn and deepLamps.Giants + deepLamps.Landings >= MOST then return end
	light.Enabled = isOn
	local by = if isOn then 1 else -1
	if isLanding then
		deepLamps.Landings += by
	else
		deepLamps.Giants += by
	end
	if not isOn or deepLamps.Giants == 0 then return end
	for _, give in givers do
		give()
	end
end

return deepLamps

-- What a fall deals: the one place a body flung into the air by an ability is hurt by coming down, and hurts who it comes
-- down on. The field flies it (TField.Fling) and says when it lands; what flung it can catch it first (a Bounce Pad under
-- it, throwing it up again), and then nothing is dealt. A leaf the kinds share.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Field = require(script.Parent.Field)
local Swallowed = require(script.Parent.Swallowed)
local Types = require(script.Parent.Types)
local getCharacterEntityFromPlayer =
	require(ReplicatedStorage.GlobalShared.Utils.Functions.getCharacterEntityFromPlayer)

local Falls = {}

export type TFall = {
	-- Who flung it: its fall is their ability's blow.
	Player: Player,
	Body: Types.TBody,
	To: vector,
	Height: number,
	Seconds: number,
	-- What the landing deals the body itself, the share of it each body under it takes, and how near (studs across the
	-- floor to a body's near side) and how far over or under is under it.
	Damage: number,
	UnderShare: number,
	Radius: number,
	Reach: number,
	-- How long it lies where it came down, walking at this share of its speed.
	LieSeconds: number,
	LieWalk: number,
	-- Told as it is down at `at`: true when something there took it, and no fall is dealt.
	Catch: ((body: Types.TBody, at: Vector3) -> boolean)?,
}

local FLAT = Vector3.new(1, 0, 1)
-- The widest half of a body looked at round a landing: a boss's middle is far from its side.
local WIDEST = 12

-- What is in the air, by body: a landing told of a fall that is no longer its body's (a new run) deals nothing.
local falls: { [any]: TFall } = {}
-- Scratch, reused.
local near: { Types.TBody } = {}
local under: { Types.TBody } = {}
local one: { Types.TBody } = {}
local bowled: { Types.TBody } = {}

local function at(feet: vector): Vector3
	return Vector3.new(feet.x, feet.y, feet.z)
end

-- The living bodies `fall` came down on at `spot` into `under` (cleared): never itself, nor one in the air.
local function gatherUnder(fall: TFall, spot: Vector3)
	local field = Field.Get()
	local count = 0
	table.clear(under)
	for _, body in field.Bodies(spot, fall.Radius + WIDEST, near, true) do
		if body == fall.Body or falls[body] or not field.IsLiving(body) then continue end
		local feet = field.Feet(body)
		if not feet or math.abs(feet.y - spot.Y) > fall.Reach then continue end
		local shape = field.Shape(body)
		local gap = ((at(feet) - spot) * FLAT).Magnitude - (if shape then shape.z else 1)
		if gap > fall.Radius then continue end
		count += 1
		under[count] = body
	end
end

local function land(fall: TFall)
	local field = Field.Get()
	local body = fall.Body
	if falls[body] ~= fall then return end
	falls[body] = nil
	local feet = field.Feet(body)
	if not feet or not field.IsLiving(body) then return end
	local spot = at(feet)
	local catch = fall.Catch
	if catch and catch(body, spot) then return end

	-- Those under it first: the falling body's death may take it off the field.
	local character = getCharacterEntityFromPlayer(fall.Player)
	gatherUnder(fall, spot)
	if #under > 0 then field.Damage(character, under, fall.Damage * fall.UnderShare) end
	-- Bowled over, they lie as long as it does.
	table.clear(bowled)
	for _, struck in under do
		if field.IsLiving(struck) and not field.IsBoss(struck) then table.insert(bowled, struck) end
	end
	if #bowled > 0 then field.Slow(bowled, fall.LieWalk, fall.LieSeconds) end
	one[1] = body
	field.Damage(character, one, fall.Damage)
	if field.IsLiving(body) then
		one[1] = body
		field.Slow(one, fall.LieWalk, fall.LieSeconds)
	end
end

-- Flings `fall.Body` as `fall` says; false for one the field will not fly (too heavy, or up already) or one in a belly.
function Falls.Fling(fall: TFall): boolean
	if Swallowed.Is(fall.Body) then return false end
	local isUp = Field.Get().Fling(fall.Body, fall.To, fall.Height, fall.Seconds, function()
		land(fall)
	end)
	if isUp then falls[fall.Body] = fall end
	return isUp
end

function Falls.IsUp(body: Types.TBody): boolean
	return falls[body] ~= nil
end

-- A body is off the field.
function Falls.Forget(body: Types.TBody)
	falls[body] = nil
end

-- A new run: whatever is still up lands on nothing.
function Falls.Clear()
	table.clear(falls)
end

-- `player` left: what they flung comes down harming nobody.
function Falls.PlayerLeft(player: Player)
	for body, fall in falls do
		if fall.Player == player then falls[body] = nil end
	end
end

return Falls

-- How a thing with no drill comes down on a map with a rock roof (the Cursed Totem, the Hot Potato; what drills is
-- bore's): not along its slant out of the sky, but straight down through the rock over its place. The rock trickles,
-- warms and bulges, it smashes out of it all at once, and it falls faster and faster. It leaves a real hole up
-- there a while (boreHoles.Make), or a broken crust where none can be cut. Everything thrown is boreFx's, in the map's own rock.
local Workspace = game:GetService("Workspace")
local bore = require(script.Parent.bore)
local boreFx = require(script.Parent.boreFx)
local boreHoles = require(script.Parent.boreHoles)

local roofBreak = {}

local UP = Vector3.yAxis

local Tune = table.freeze({
	-- It leaves the rock at SPEED studs a second, thrown out by its weight, and falls at PULL.
	SPEED = 34,
	PULL = 190,
	-- The rock over its place crumbles this long before it breaks.
	CRUMBLE = 1.3,
	-- Before that it is this far up in it.
	HIDDEN = 40,
	-- The view shaken as the roof breaks: full within NEAR studs of its place, none at REACH.
	SHAKE = 1.1,
	SHAKE_SECONDS = 0.45,
	SHAKE_NEAR = 30,
	SHAKE_REACH = 150,
})

export type TFall = {
	At: Vector3,
	-- The rock's face over its place, and how high that is over the floor.
	Roof: Vector3,
	High: number,
	Color: Color3?,
	-- How tall it is, its foot its lowest.
	Tall: number,
	-- Seconds before it is down that its foot breaks through, and that its top is clear.
	BreakAt: number,
	ClearAt: number,
	Runner: boreFx.TRunner,
	IsBroken: boolean,
	IsThrough: boolean,
}

-- Seconds to fall `drop` studs out of the rock.
local function secondsOf(drop: number): number
	local speed, pull = Tune.SPEED, Tune.PULL
	return (math.sqrt(speed * speed + 2 * pull * drop) - speed) / pull
end

-- The coming of a thing `tall` studs high and `radius` across its middle down to the floor point `at`, through a hole of the
-- first of `kinds` (boreHoles.Make) that can be cut there. Nil on a map with a sky: it falls out of it.
function roofBreak.New(at: Vector3, tall: number, radius: number, kinds: { string }): TFall?
	local high, color = bore.RoofOver(at)
	if not high then return nil end
	for _, kind in kinds do
		if boreHoles.Make(kind, at, true, false) then break end
	end
	local whole = secondsOf(high)
	return {
		At = at,
		Roof = at + UP * high,
		High = high,
		Color = color,
		Tall = tall,
		BreakAt = whole,
		ClearAt = whole - secondsOf(math.min(tall, high)),
		Runner = boreFx.NewRunner(radius),
		IsBroken = false,
		IsThrough = false,
	}
end

-- How far over the floor its foot is `left` seconds before it is down.
function roofBreak.HeightAt(fall: TFall, left: number): number
	local t = fall.BreakAt - left
	if t < 0 then return fall.High + Tune.HIDDEN end
	return math.max(fall.High - Tune.SPEED * t - 0.5 * Tune.PULL * t * t, 0)
end

-- One frame of it, `left` seconds before it is down. Returns whether the roof broke in this one.
function roofBreak.Step(fall: TFall, left: number): boolean
	if not fall.IsBroken then
		if left > fall.BreakAt then
			boreFx.Crumble(fall.Runner, fall.Roof, 1 - (left - fall.BreakAt) / Tune.CRUMBLE)
			return false
		end
		fall.IsBroken = true
		boreFx.Crumble(fall.Runner, fall.Roof, 0)
		boreFx.Break(fall.Runner, fall.Roof, fall.At.Y, fall.Color)
		return true
	end
	if not fall.IsThrough then
		-- No drill in it: the rock is torn, but nothing pours sparks.
		boreFx.Grind(fall.Runner, fall.At, fall.At.Y + fall.High, fall.At.Y + fall.High + 1, fall.Roof.Y, 0, fall.Color)
		if left <= fall.ClearAt then
			fall.IsThrough = true
			boreFx.Through(fall.Runner, fall.At.Y)
		end
	end
	return false
end

-- Down, or gone before it was: what it threw lives out, and its hole a while longer.
function roofBreak.Free(fall: TFall)
	boreFx.FreeRunner(fall.Runner)
end

-- How hard the breaking roof shakes this view, 0 to SHAKE, and for how long.
function roofBreak.Feel(fall: TFall): (number, number)
	local camera = Workspace.CurrentCamera
	if not camera then return 0, 0 end
	local away = camera.CFrame.Position - fall.At
	local flat = Vector3.new(away.X, 0, away.Z).Magnitude
	local share = 1 - math.clamp((flat - Tune.SHAKE_NEAR) / (Tune.SHAKE_REACH - Tune.SHAKE_NEAR), 0, 1)
	return Tune.SHAKE * share, Tune.SHAKE_SECONDS
end

return roofBreak

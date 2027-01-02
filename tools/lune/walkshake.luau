-- How much each held weapon shakes its holder's hands while they walk (every special melee weapon, every pair, the drum sticks, the Giant Hands), in
-- both views and at every pace there is: a match's 22 studs a second, the lobby's 33, a match's most, and carried (Dragon Flight, a
-- mount: no steps at all). A cycle counted off the ground alone goes faster with every stud a second, and a wide one then shakes
-- (the Dragon Claws, 2027-01-01: 0.9 studs to and fro 3 times a second). Prints, for the hand that moves most: the room it takes (studs;
-- a view's, across the screen, in hundredths of its height at 70 degrees), how often it comes back a second, and its
-- mean speed. FAILED is over MOST. Run after changing what a weapon does on the move:
--     lune run tools/lune/walkshake.luau "$PWD" [weapon]
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local H = require("./harness")(process.args[1])
local V3, CF = roblox.Vector3, roblox.CFrame
local U = "StarterPlayer/StarterPlayerScripts/GlobalClient/Utils/"
-- Mean speed: a body's in studs a second, a view's in screen heights a second.
local MOST = { Third = 0.9, First = 0.22 }
local DT, SETTLES, LASTS = 1 / 60, 2, 8
local SCREEN = 1 / (2 * math.tan(math.rad(35)))
local PACES = { { "match 22", 22 }, { "lobby 33", 33 }, { "most 31", 30.8 }, { "flown 33", 33, true }, { "stands", 0 } }
local failed = 0

-- The frame a hand is drawn in: on the ground the body stands on (third), in the view (first).
local function bodyOf(now: any): any
	return CF.new(now.Sway or 0, -(now.Drop or 0), -(now.Lunge or 0))
		* CF.Angles(0, now.Twist or 0, 0)
		* CF.Angles(now.Chest or 0, 0, 0)
		* CF.Angles(0, 0, now.Tilt or 0)
end

local function measure(
	name: string,
	isClose: boolean,
	pace: any,
	make: () -> any,
	step: (any, any, number) -> (),
	handsOf: (any) -> { any }
)
	H.Seed = 11
	local state = make()
	local feet = CF.new()
	local seen = {}
	for frame = 1, (SETTLES + LASTS) * 60 do
		feet = feet * CF.new(0, 0, -pace[2] * DT)
		step(state, feet, DT)
		if frame < SETTLES * 60 then continue end
		for index, at in handsOf(state) do
			if at.X ~= at.X then error(name .. ": not a number") end
			seen[index] = seen[index] or {}
			table.insert(seen[index], if isClose then V3.new(at.X, at.Y, 0) * (SCREEN / -at.Z) else at)
		end
	end
	local low, high, far, turns = {}, {}, {}, {}
	for index, path in seen do
		low[index], high[index], far[index], turns[index] = path[1], path[1], 0, 0
		for frame, at in path do
			low[index], high[index] = low[index]:Min(at), high[index]:Max(at)
			if frame > 1 then
				far[index] += (at - path[frame - 1]).Magnitude
			end
		end
		-- Come back: along the way it goes furthest, over a fiftieth of its room so a tremble is not counted.
		local room = high[index] - low[index]
		local axis = if room.X >= room.Y and room.X >= room.Z then "X" elseif room.Y >= room.Z then "Y" else "Z"
		local edge, goes = path[1][axis], 0
		for _, at in path do
			local by = at[axis] - edge
			if goes ~= 0 and by * goes > 0 or goes == 0 and math.abs(by) > room[axis] / 50 then
				edge, goes = at[axis], if by > 0 then 1 else -1
			elseif goes ~= 0 and math.abs(by) > room[axis] / 50 then
				edge, goes = at[axis], -goes
				turns[index] += 1
			end
		end
	end
	local most = 1
	for index in far do
		if far[index] > far[most] then most = index end
	end
	local speed = far[most] / LASTS
	-- Only what it does on the move is asked of it: a stance of its own may be lively.
	local isBad = pace[2] > 0 and speed > MOST[if isClose then "First" else "Third"]
	if isBad then
		failed += 1
	end
	local room = (high[most] - low[most]).Magnitude * (if isClose then 100 else 1)
	return string.format(
		"%s %5.2f x%4.1f %5.2f%s",
		pace[1],
		room,
		turns[most] / 2 / LASTS,
		speed,
		if isBad then " FAILED" else "       "
	)
end

local AHEAD = CF.new(0, 0, -1)
local function report(name: string, make: () -> any, step: any, hands: any)
	if process.args[2] and process.args[2] ~= name then return end
	for _, isClose in { false, true } do
		local line = {}
		for _, pace in PACES do
			line[#line + 1] = measure(name, isClose, pace, make, function(state, feet, dt)
				step(state, feet, dt, isClose, pace)
			end, function(state)
				return hands(state, isClose)
			end)
		end
		print(string.format("%-13s %s  %s", name, if isClose then "first" else "third", table.concat(line, "| ")))
	end
end

print(
	"room, times a second it comes back, mean speed (third: studs; first: 1/100 of the screen's height, heights a second)"
)
for _, name in
	{
		"DragonClaw",
		"BoxingGloves",
		"FryingPan",
		"Jackhammer",
		"Katana",
		"KnightSword",
		"LawnMower",
		"Mace",
		"Scythe",
		"Spear",
		"Vacuum",
		"YoYo",
	}
do
	local spec = H.require(U .. "meleeKinds/" .. name)
	local motion = spec.Motion or H.require(U .. "meleeMotion")
	report(name, function()
		return motion.New(spec)
	end, function(state, feet, dt, isClose, pace)
		state.Root, state.IsCarried = feet, pace[3] == true
		motion.Step(state, dt, isClose, pace[2], 0, 0)
	end, function(state, isClose)
		local body = if isClose then CF.new() else bodyOf(state.Now)
		local held = if isClose then motion.HeldFirstPerson(state) else motion.Held(state)
		local made = { (body * held * AHEAD).Position }
		if motion.HeldLeft then made[2] = (body * motion.HeldLeft(state, isClose) * AHEAD).Position end
		return made
	end)
end
for _, name in { "TwinPistols", "TwinSmgs", "TwinMiniguns", "DrumSticks" } do
	local spec = H.require(U .. "pairKinds/" .. name)
	local motion = spec.Motion or H.require(U .. "pairMotion")
	report(name, function()
		return motion.New(spec)
	end, function(state, _feet, dt, isClose, pace)
		state.Speed, state.IsCarried = pace[2], pace[3] == true
		motion.Step(state, dt, isClose)
	end, function(state, isClose)
		local body = if isClose then CF.new() else bodyOf(state.Now)
		return { (body * state.Right.Palm * AHEAD).Position, (body * state.Left.Palm * AHEAD).Position }
	end)
end
do
	local motion = H.require(U .. "giantHandsMotion")
	report("GiantHands", motion.New, function(state, _feet, dt, _isClose, pace)
		motion.Step(state, dt, V3.new(0, 0, -pace[2]), 0, pace[3] == true, 1)
	end, function(state, isClose)
		if isClose then return { motion.ViewRight(state), motion.ViewLeft(state) } end
		local body = bodyOf(state.Body)
		local right, left = motion.Arms(state)
		local hand = CF.new(0, -1, 0)
		return { (body * right * hand).Position, (body * left * hand).Position }
	end)
end
print(if failed == 0 then "every hand is calm" else `{failed} FAILED`)

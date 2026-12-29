-- Rescue Bravo's group hug as it is acted (Hug plays it): who stands where, when each comes in and on what, the ring
-- lifted and set down, the row of the photo, GOOBER, and the lens. A cutscene for one to four players: who is watching
-- is the commander at Reyes's shoulder (TCast.You), under a lens that is always the same one. LINE is who stands beside
-- whom, from the picture's left to its right, and every place (the ring, the photo's row, who drops to a knee before
-- it) is worked out from how many are there. Told in the ring's own frame, turned by SET: its middle at 0, the lens and
-- the ring's open side toward +Z.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local Acts = require(script.Parent.Acts)
local HugPoses = require(script.Parent.HugPoses)
local Kit = require(script.Parent.Kit)
local Near = require(script.Parent.Near)
local GooberFace = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.GooberFace)
local cameraPath = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.cameraPath)
local fingerHands = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.fingerHands)
local bravoHug = require(ReplicatedStorage.Shared.Utils.bravoHug)

local Curve, Commander = Acts.Curve, Acts.Commander
local ease = Curve.Ease
-- Mira's fingerless glove (Photo's).
local GLOVE = Color3.fromRGB(28, 33, 56)

-- GOOBER as the hug needs him (Robot's; a film's from its local model): placed by his Heart, his clips on the scene's
-- clock.
export type TRobot = {
	Screen: SurfaceGui,
	Place: (frame: CFrame) -> (),
	Play: (clip: string, clock: number, blend: number?) -> (),
	Step: (clock: number) -> (),
	Thrust: (power: number, dt: number) -> (),
	-- The face's sheets when they are not the uploaded ones (a film's local files).
	Sheet: string?,
	Glow: string?,
	-- His face in the scene's space, for the eyes on it.
	At: Vector3?,
}

-- The players in it by name: who is watching, the others with the tallest headgear first, and how high each one's
-- shoulders are in their torso's frame, pads and straps with them (1 for a bare one).
export type TCast = { You: string, Others: { string }, Shoulders: { [string]: number } }

-- A curve swings past two keys alike when they are far apart (its slope at a key is its neighbours'): each rest is held
-- by a key just inside it.
local function rested(list: { any }): { any }
	local out: { any } = {}
	for i, key in list do
		local before, after = list[i - 1], list[i + 1]
		if before and before[2] == key[2] and key[1] - before[1] > 0.3 then
			table.insert(out, { key[1] - 0.1, key[2] })
		end
		table.insert(out, key)
		if after and after[2] == key[2] and after[1] - key[1] > 0.3 then table.insert(out, { key[1] + 0.1, key[2] }) end
	end
	return out
end

-- The scene `cast` plays (Stage.New's `make`), and its lens' keys.
return function(cast: TCast): any
	-- ------------------------------ who is there
	local You, others, shoulders = cast.You, cast.Others, cast.Shoulders
	local LINE: { string } = {}
	for _, name in { others[3] or "", others[1] or "", "Reyes", You, "Doc", "Kane", "Mira", others[2] or "" } do
		if name ~= "" then table.insert(LINE, name) end
	end
	local COUNT = #LINE
	local at: { [string]: number } = {}
	for i, name in LINE do
		at[name] = i
	end
	-- Whoever has the tallest thing on their head stands at the row's end (others[1]); the other two kneel, under
	-- everybody's chin.
	local kneels: { [string]: boolean } = {}
	for i = 2, 3 do
		if others[i] then kneels[others[i]] = true end
	end

	-- ------------------------------ the beats (seconds)
	local OPENS, GRAB, HIT, HEAVE, UP, DROP, SNAP, FLASH = 1.3, 2.3, 4.08, 4.78, 5.06, 5.92, 6.28, 7.45
	-- The lens rests there; past it everybody goes on looking up.
	local LENGTH = 9.4

	-- ------------------------------ the places
	local SET = CFrame.Angles(0, bravoHug.YAW, 0)
	local CHORD = if COUNT > 6 then 3.7 else 3.85 -- bowed over into it they are half a stud nearer each other
	local RADIUS = CHORD / (2 * math.sin(math.pi / COUNT))
	-- The ring closes turned a little (SPUN), so whoever dives in comes from the far side; Kane whirls it round to
	-- where it opens on the lens.
	local function squareAngle(name: string): number
		return -math.pi + 2 * math.pi * (at[name] - 0.5) / COUNT
	end
	local SPUN = if squareAngle("Doc") > 0.1 then -0.4 else 0.22
	local function ringAngle(name: string): number
		return squareAngle(name) + SPUN
	end
	local function out(angle: number, far: number): Vector3
		return Vector3.new(math.sin(angle) * far, 0, -math.cos(angle) * far)
	end
	local function ring(name: string): Vector3
		return out(ringAngle(name), RADIUS)
	end
	-- The photo, the old one's twin: the commander in the middle of the front with Reyes at their shoulder, Doc in the
	-- air behind the gap, Kane with Mira held up beside him; one more stands at Reyes's other side, two more drop to a
	-- knee before the gaps at the ends.
	local PHOTO: { [string]: Vector3 } = {
		Reyes = Vector3.new(-4.5, 0, -0.1),
		Doc = Vector3.new(0.6, 0, -1.9),
		Kane = Vector3.new(2.75, 0, 0),
		Mira = Vector3.new(5.9, 0, -0.4),
	}
	PHOTO[You] = Vector3.new(-1.4, 0, 0.4)
	for i, name in others do
		PHOTO[name] = ({ Vector3.new(-7.9, 0, -0.9), Vector3.new(3.9, 0, 2.8), Vector3.new(-5.3, 0, 2.8) })[i]
	end
	local MIDDLE = if others[1] then -0.8 else 0.4

	-- Where Kane takes Mira by the shoulder.
	local GRABS = { Kane = Vector3.new(3.6, 0, -9.5), Mira = Vector3.new(6.8, 0, -9.1) }
	-- Where each is as the scene opens: a radius along their own way in and a step aside, so everybody comes straight
	-- to their place.
	local function start(name: string): Vector3
		if name == You then return Vector3.new(-7.4, 0, -2.6) end
		if name == "Reyes" then return Vector3.new(-6.3, 0, 1.8) end
		if name == "Kane" then return Vector3.new(3.8, 0, -14) end
		if name == "Mira" then return GRABS.Mira end
		if name == "Doc" then return out(ringAngle(name), 21) end
		-- Past the opening shot's edge, a phone's too.
		if name == others[1] then return Vector3.new(-3.6, 0, 11) end
		return out(ringAngle(name), RADIUS + (if name == others[2] then 5.4 else 4.6))
	end
	-- When each sets off and gets there.
	local GOES: { [string]: { number } } = {
		Reyes = { 1.6, 2.15 },
		Doc = { 2.68, HIT },
		Kane = { 1.5, 3.2 },
		Mira = { GRAB, if COUNT > 6 then 3.4 else 3.65 },
	}
	GOES[You] = { 1.5, 2.15 }
	for i, name in others do
		GOES[name] = ({ { 1.65, 2.95 }, { 1.95, 3.1 }, { 2.1, 3.3 } })[i]
	end
	local arrives: { [string]: number } = {}
	for name, go in GOES do
		arrives[name] = go[2]
	end

	-- ------------------------------ what moves the whole ring
	-- Doc's dive goes through it: each is shoved the way he came, those next to him first and most, and comes back past
	-- where they stood.
	local function far(a: string, b: string): number -- how many places apart round the ring
		local d = math.abs(at[a] - at[b])
		return math.min(d, COUNT - d)
	end
	local half = COUNT / 2
	local function shoved(name: string, t: number): Vector3
		local gone = t - HIT - 0.05 * far(name, "Doc")
		if gone <= 0 then return Vector3.zero end
		local most = 1.5 - 0.85 * far(name, "Doc") / half
		if name == "Doc" then most = 0.9 end
		return Vector3.new(0.12, 0, 1) * (most * math.exp(-3.4 * gone) * math.sin(6.6 * gone))
	end
	-- And Kane whirls them round while they hang.
	local function whirled(t: number): number
		return -SPUN * ease((t - UP - 0.05) / (DROP - UP + 0.1))
	end
	-- Kane's lift: a tug, the strain, up; whoever is next to him goes the highest and the first. Then he lets go:
	-- gravity's.
	local HIGH, FAR_HIGH, GRAVITY = 1.55, 1.0, 58
	local function lifted(name: string, t: number): number
		if name == "Kane" then return 0 end
		local d = far(name, "Kane")
		local late = 0.045 * d
		local top = HIGH + (FAR_HIGH - HIGH) * (d - 1) / math.max(half - 1, 1)
		local drop = DROP + 0.035 * d
		local function up(at0: number): number
			local tug = 0.18 * top * math.sin(math.pi * math.clamp((at0 - HEAVE - late) / 0.26, 0, 1))
			local u = math.clamp((at0 - UP - late) / 0.34, 0, 1)
			local held = at0 - UP - late - 0.34
			return tug
				+ top * ease(u)
				+ (if held > 0 then 0.07 * math.sin(13 * held + d) * math.min(held / 0.1, 1) else 0)
		end
		if t < drop then return math.max(up(t), 0) end
		return math.max(up(drop) - 0.5 * GRAVITY * (t - drop) ^ 2, 0)
	end
	local function lands(name: string): number
		local d = far(name, "Kane")
		local top = HIGH + (FAR_HIGH - HIGH) * (d - 1) / math.max(half - 1, 1)
		return DROP + 0.035 * d + math.sqrt(2 * top / GRAVITY)
	end

	local P = HugPoses(COUNT > 6)

	-- ------------------------------ holding on: the left arm over a neighbour's shoulder (the right one goes behind the
	-- other's back: HugPoses' BACK)

	-- On top of `name`'s near (right) shoulder, over where their own arm leaves it.
	local function over(name: string)
		local high = (shoulders[name] or 1) + 0.58
		return function(stage: any): Vector3
			return Commander.PartNow(stage.Actors[name].Body, 1) * Vector3.new(1.2, high, 0.1)
		end
	end

	local function hold(name: string): { any }
		local other = LINE[at[name] % COUNT + 1]
		local function keys(): { any }
			-- Not before both are nearly there: a shoulder still on its way goes by behind one's own.
			local from = math.max(arrives[name], arrives[other])
				+ (if name == "Reyes" and other == You then -0.16 else 0.07)
			if name == "Doc" or other == "Doc" then from = HIT - 0.04 end
			-- The ring opens for the photo between the last of the row and the first, and whoever kneels lets go.
			local opens = kneels[name]
				or kneels[other]
				or at[name] == COUNT
				or name == You
				or name == others[1]
				or other == others[1]
			local list: { any } = { { 0, 0 }, { from, 0 }, { from + 0.24, 1 } }
			if opens then
				-- Whoever goes to the row's end lets go before anybody turns: their arm would sweep through a helmet.
				local early = if name == others[1] then -0.1 else 0
				table.insert(list, { SNAP - 0.12 + early, 1 })
				table.insert(list, { SNAP + 0.2 + early, 0 })
			end
			-- Doc's arm goes over his own head.
			if name == "Doc" then
				table.insert(list, { FLASH + 0.5, 1 })
				table.insert(list, { FLASH + 0.75, 0 })
				opens = true
			end
			table.insert(list, { 30, if opens then 0 else 1 })
			return rested(list)
		end
		local list: { any } = { { Arm = "L", On = over(other), Keys = keys() } }
		if name == "Mira" or name == "Kane" then
			-- Held up beside him for the photo: his arm round her waist, hers over his shoulders.
			local isKane = name == "Kane"
			if isKane then
				list[1].Keys = rested({
					{ 0, 0 },
					{ GRAB - 0.2, 0 },
					{ GRAB + 0.04, 1 },
					{ SNAP + 0.25, 1 },
					{ SNAP + 0.6, 0 },
					{ 30, 0 },
				})
			end
			table.insert(list, {
				Arm = if isKane then "L" else "R",
				On = function(stage)
					local partner = stage.Actors[if isKane then "Mira" else "Kane"]
					return Commander.PartNow(partner.Body, 1)
						* (if isKane then Vector3.new(1.3, -0.7, 0.3) else Vector3.new(-1.45, 0.85, 0.5))
				end,
				Keys = rested({
					{ 0, 0 },
					{ SNAP + (if isKane then 0.3 else 0.62), 0 },
					{ SNAP + (if isKane then 0.65 else 0.95), 1 },
					{ 30, 1 },
				}),
			})
		end
		return list
	end

	-- ------------------------------ where each is, and which way they face
	local FLYS = 0.3 -- Doc's dive, off the floor
	local ups = { Doc = 0.85, Mira = 0.95 } -- off the floor for the flash
	local function place(name: string): (t: number) -> CFrame
		local from, goes, comes = start(name), GOES[name][1], GOES[name][2]
		local to, last = ring(name), PHOTO[name]
		local turns = SNAP + 0.12 + 0.03 * at[name]
		local inYaw, outYaw = Near.Yaw(-to), Near.Yaw(Vector3.new(-last.X * 0.28, 0, 14 - last.Z))
		local walk = Near.Yaw(to - from)
		-- The whirl is carried to the end, so what comes after it is written before it.
		last, outYaw = CFrame.Angles(0, -SPUN, 0) * last, outYaw - SPUN
		local way: { any } =
			{ { 0, from }, { goes, from }, { comes, to }, { turns, to }, { turns + 0.8, last }, { 30, last } }
		-- A place on the way out to the row, `after` seconds past its first step.
		local function by(after: number, spot: Vector3)
			table.insert(way, 5, { turns + after, CFrame.Angles(0, -SPUN, 0) * spot })
		end
		if name == others[1] then
			-- Round Reyes, not through him.
			by(0.4, Vector3.new(-7.5, 0, 1.4))
		elseif name == others[2] then
			-- Mira's rifle lies between where they stood and where they will: past the end of Kane's gun.
			by(0.45, Vector3.new(3.3, 0, 5.0))
			way[6][1] += 0.15
		elseif (at[name] == 1 or at[name] == COUNT) and not kneels[name] then
			-- The two at the ring's open ends swing out round their neighbours to the row's ends.
			by(0.4, PHOTO[name] + Vector3.new(if at[name] == 1 then -0.5 else -0.2, 0, 2.1))
		end
		-- And round the two ends of the rifle.
		local ends = {
			[You] = Vector3.new(-2.95, 0, -0.1),
			Kane = Vector3.new(if COUNT > 5 then 3.95 else 3.5, 0, 0.1),
			Mira = if at.Mira < COUNT then Vector3.new(7.0, 0, 1.3) else nil,
			Reyes = if at.Reyes > 1 then Vector3.new(-5.4, 0, -0.7) else nil,
		}
		if ends[name] then by(0.42, ends[name]) end
		-- Which way they face until they go, and as they go.
		local first = walk
		if name == "Reyes" then
			first, walk = Near.Yaw(Vector3.new(0.95, 0, -0.2)), Near.Yaw(Vector3.new(0.9, 0, -0.35))
		elseif name == You then
			first = Near.Yaw(Vector3.new(0.85, 0, 0.55))
		elseif name == "Doc" then
			first = walk + math.pi * 0.85
		elseif name == "Kane" then
			-- Side by side with Mira to the ring, she on his left all the way.
			first, walk = math.pi, math.pi + 0.05
			table.insert(way, 3, { GRAB, GRABS.Kane })
			-- Alone with the four the ring is small: he swings wide of the rifle that has just come down in it.
			if COUNT == 5 then table.insert(way, 4, { 2.88, Vector3.new(4.0, 0, -3.6) }) end
		elseif name == "Mira" then
			first, walk = math.pi + 0.35, math.pi + 0.05
			local beside = Vector3.new(if COUNT == 5 then 3.9 else 3.2, 0, 0.7)
			table.insert(way, 3, { 2.88, GRABS.Kane:Lerp(ring("Kane"), 0.62) + beside })
			-- A small ring's place is on Kane's far side: round him.
			if COUNT <= 6 then
				table.insert(way, 4, { 3.3, out((ringAngle("Kane") + ringAngle("Mira")) / 2, RADIUS + 1.7) })
			end
		end
		local turn: { any } = {
			{ 0, first },
			{ goes - (if name == "Doc" then 0.35 else 0.15), first },
			{ goes + 0.12, walk },
			{ comes - 0.25, walk },
			{ comes + 0.05, inYaw },
			{ turns, inYaw },
			{ turns + 0.55, outYaw },
			{ 30, outYaw },
		}
		for k = 2, #turn do
			turn[k][2] = turn[k - 1][2] + (turn[k][2] - turn[k - 1][2] + math.pi) % (2 * math.pi) - math.pi
		end
		way, turn = rested(way), rested(turn)
		local up = ups[name]
		return function(t)
			local round0 = whirled(math.min(t, turns))
			local feet = CFrame.Angles(0, -round0, 0) * Curve.At(way, t) + shoved(name, t)
			local high = lifted(name, t)
			if name == "Doc" then
				local u = (t - (HIT - FLYS)) / (FLYS + 0.1)
				if u > 0 and u < 1 then high = math.max(high, 4.8 * u * (1 - u) * ease(u / 0.18)) end
			end
			if up and t > SNAP + 0.5 then
				high += up * ease((t - (FLASH - 0.5)) / 0.36) * (1 - math.clamp(
					(t - FLASH - (if name == "Doc" then 0.55 else 0.75)) / 0.2,
					0,
					1
				) ^ 2)
			end
			return SET
				* CFrame.new(feet + Vector3.new(0, 3 + high, 0))
				* CFrame.Angles(0, Curve.At(turn, t) - round0, 0)
		end
	end
	local function mode(name: string): { any }
		local go = GOES[name]
		local list: { any } = { { 0, "Stand" }, { go[1], "Jog" }, { go[2] - 0.04, "Stand", 0.26 } }
		-- His chest to them all the way: he steps, he does not run.
		if name == "Reyes" then list = { { 0, "Stand" } } end
		if name == "Doc" then
			list = { { 0, "Stand" }, { go[1], "Run" }, { HIT - FLYS, "Air", 0.24 }, { HIT + 0.1, "Stand" } }
		end
		if name ~= "Kane" then
			table.insert(list, { UP + 0.045 * far(name, "Kane") + 0.03, "Air" })
			table.insert(list, { lands(name), "Stand", 0.1 })
		end
		if ups[name] then
			table.insert(list, { FLASH - 0.48, "Air", 0.26 })
			table.insert(list, { FLASH + (if name == "Doc" then 0.75 else 0.95), "Stand", 0.1 })
		end
		return list
	end
	-- Boots kicking while they hang: each on their own beat.
	local function kick(name: string)
		local own = at[name] * 1.7
		return function(target: { number }, t: number)
			local d = 0.045 * far(name, "Kane")
			local share = math.clamp((t - UP - d) / 0.2, 0, 1) * math.clamp((lands(name) - t) / 0.1, 0, 1)
			-- His rifle straight behind him in the ring: whoever comes in on that side puts an arm over his shoulder.
			if (name == "Reyes" or name == "Kane") and t > (if name == "Kane" then 3.2 else 2.2) and t < SNAP then
				target[12] = math.min(target[12], 0.06)
			end
			-- The commander's own right arm hangs close as Reyes comes round to that side.
			if name == You and t > SNAP - 0.2 then target[12] = math.min(target[12], 0.03) end
			if share <= 0 or name == "Kane" then return end
			target[16] += 0.5 * share * math.sin(15 * t + own)
			target[19] += 0.5 * share * math.sin(15 * t + own + 2.4)
			target[6] += 0.05 * share * math.sin(8 * t + own)
		end
	end

	-- What everybody does from the ring on; `mine` are the keys up to it.
	local function keys(name: string, mine: { any }, last: { any }): { any }
		local own = at[name]
		local comes = GOES[name][2]
		local list: { any } = table.clone(mine)
		local a, b = if own % 2 == 0 then P.HuddleB else P.HuddleC, P.Huddle
		if name == You and COUNT <= 6 then
			a, b = P.HuddleYou, P.HuddleYou
		end
		table.insert(list, { comes + 0.12, a })
		if comes < HIT - 0.5 then table.insert(list, { HIT - 0.1, b }) end
		table.insert(list, { HIT + 0.34, if a == b then a elseif own % 2 == 0 then P.HuddleC else P.HuddleB })
		if name == "Kane" then
			table.insert(list, { HEAVE - 0.05, P.KaneBrace })
			table.insert(list, { UP - 0.02, P.KaneBrace })
			table.insert(list, { UP + 0.34, P.KaneUp })
			table.insert(list, { DROP, P.KaneUp })
			table.insert(list, { DROP + 0.3, P.HuddleB })
		else
			table.insert(list, { HEAVE + 0.1, b })
			table.insert(list, { UP + 0.25, P.Hung })
			local isGate = own == 1 or own == COUNT
			table.insert(list, { DROP - 0.08, if isGate then P.Apart else P.HungB })
			table.insert(list, { lands(name) + 0.1, if isGate then P.Apart else P.Down })
			table.insert(list, { lands(name) + 0.42, a })
		end
		-- What comes next takes over from whatever of the ring it overtakes (who lands last depends on how many they
		-- are): a curve read through keys out of order flies off.
		while list[#list][1] > last[1][1] - 0.08 do
			table.remove(list)
		end
		for _, key in last do
			table.insert(list, key)
		end
		return list
	end
	local SKY = SET * Vector3.new(-1, 62, 38)
	-- Those kneeling in front: a hat tipped further back would hide who is behind it.
	local LOW = SET * Vector3.new(-1, 34, 42)
	local HEART = SET * Vector3.new(0, 3.1, 0)
	local actors: { [string]: any } = {}
	local function add(name: string, spec: any)
		local go = place(name)
		spec.On = function(t: number): CFrame
			return go(t)
		end
		spec.Way = { { 0, Vector3.zero } }
		spec.Hands = spec.Hands or hold(name)
		spec.Mode = mode(name)
		spec.Layer = kick(name)
		spec.Carry, spec.IsSmooth = true, true
		spec.Spring = spec.Spring or { 15, 0.72 }
		spec.Lag = spec.Lag or { Head = 0.05 + 0.01 * at[name], ArmL = 0.06, ArmR = 0.03 }
		spec.Breath = spec.Breath or { 0.42 + 0.03 * at[name], 1.5, at[name] * 1.3 }
		actors[name] = spec
	end
	local function laughs(name: string): { any }
		return { { HIT + 0.15, 0.7, 0.05 }, { UP + 0.3, 0.7, 0.06 }, { lands(name) + 0.08, 1.1, 0.09 } }
	end
	add("Reyes", {
		Keys = keys("Reyes", {
			{ 0, P.Aiming },
			{ 0.25, P.CountA },
			{ 0.7, P.CountB },
			{ 1.05, P.Four },
			{ OPENS - 0.1, P.Four },
			{ OPENS + 0.2, P.Open },
			{ 1.75, P.Open },
			{ 2.0, P.OpenIn },
		}, {
			{ SNAP - 0.3, P.Down },
			{ SNAP + 0.02, P.Port },
			{ FLASH - 0.3, P.Cheer },
			{ FLASH + 0.5, P.Cheer },
			{ FLASH + 1.0, P.ReyesUp },
		}),
		Looks = {
			{ 0, "Kane" },
			{ 0.3, "Mira" },
			{ 0.6, "Doc" },
			{ 0.92, You, 0.35 },
			{ 2.7, "Kane" },
			{ 3.5, "Doc" },
			{ HIT + 0.12, "Lens" },
			{ UP + 0.35, HEART },
			{ SNAP + 0.1, "Goober" },
			{ SNAP + 0.55, "Lens" },
			{ FLASH + 0.5, SKY, 0.5 },
		},
		Moods = {
			{ 0, "Determined" },
			{ 0.35, "Neutral" },
			{ 0.95, "Relieved" },
			{ OPENS, "Glad" },
			{ HIT, "Grin" },
			{ UP, "Surprised" },
			{ UP + 0.35, "Laugh" },
			{ SNAP + 0.4, "Glad" },
			{ FLASH - 0.3, "Laugh" },
			{ FLASH + 0.6, "Grin" },
		},
		Laughs = laughs("Reyes"),
		Keep = { { 0, 1, 1 } },
	})
	add(You, {
		Keys = keys(
			You,
			{ { 0, P.Spent }, { 0.4, P.Spent }, { 0.95, P.Rises }, { 1.35, P.Rises }, { 1.8, P.Reach } },
			{ { SNAP + 0.6, P.Row }, { FLASH - 0.1, P.You }, { FLASH + 0.5, P.You }, { FLASH + 1.05, P.YouUp } }
		),
		Looks = {
			{ 0, Vector3.new(0, 1, 0) },
			{ 0.55, "Reyes", 0.4 },
			{ 2.9, "Kane" },
			{ 3.5, "Doc" },
			{ HIT + 0.12, "Lens" },
			{ UP + 0.35, HEART },
			{ SNAP + 0.1, "Goober" },
			{ SNAP + 0.5, "Lens" },
			{ FLASH + 0.6, SKY, 0.5 },
		},
		Laughs = laughs(You),
		Breath = { 0.6, 2.2, 0 },
		Keep = { { 0, 0.8, 0.8 } },
	})
	add("Kane", {
		Keys = keys("Kane", {
			{ 0, P.KaneStand },
			{ 0.6, P.KaneRoll },
			{ 1.2, P.KaneStand },
			{ 1.85, P.KaneOut },
			{ GRAB - 0.05, P.KaneOut },
			{ GRAB + 0.22, P.KaneHaul },
			{ 3.0, P.KaneHaul },
		}, {
			{ SNAP + 0.02, P.Down },
			{ SNAP + 0.3, P.KaneRow },
			{ SNAP + 0.7, P.KaneRow },
			{ FLASH - 0.15, P.KaneShow },
			{ FLASH + 0.6, P.KaneShow },
			{ FLASH + 1.1, P.KaneUpAt },
		}),
		Looks = {
			{ 0, "Goober" },
			{ 0.7, "Mira", 0.4 },
			{ 2.5, "Doc" },
			{ HIT + 0.2, "Lens" },
			{ DROP - 0.1, "Doc" },
			{ DROP + 0.2, "Mira" },
			{ SNAP + 0.5, "Lens" },
			{ FLASH + 0.65, SKY, 0.5 },
		},
		Moods = {
			{ 0, "Neutral" },
			{ 0.8, "Smirk" },
			{ 1.9, "Grin" },
			{ 2.6, "Shout" },
			{ 3.3, "Grin" },
			{ HIT, "Laugh" },
			{ HEAVE - 0.1, "Effort" },
			{ UP + 0.3, "Laugh" },
			{ SNAP + 0.4, "Grin" },
			{ FLASH - 0.4, "Laugh" },
			{ FLASH + 0.6, "Grin" },
		},
		Laughs = { { 2.35, 0.7, 0.06 }, { HIT + 0.1, 0.6, 0.06 }, { UP + 0.2, 0.7, 0.05 }, { DROP + 0.25, 1.2, 0.1 } },
		-- Between the commander and whoever kneels, down and ahead: hung straight it stood in the sand, and behind him
		-- it went through Doc.
		Gun = { { 0, CFrame.identity }, { SNAP + 0.12, CFrame.Angles(1.15, 0, 0), 0.3 } },
		Keep = { { 0, 1, 1 } },
		Spring = { 13, 0.72 },
	})
	add("Mira", {
		Keys = keys("Mira", {
			{ 0, P.Inspect },
			{ 0.8, P.InspectTilt },
			{ 1.6, P.Inspect },
			{ GRAB - 0.08, P.Inspect },
			{ GRAB + 0.1, P.Jolt },
			{ GRAB + 0.42, P.Chase },
			{ GRAB + 0.7, P.Chase },
			{ GRAB + 1.0, P.Lets },
		}, {
			{ SNAP + 0.55, P.MiraOver },
			{ FLASH - 0.12, P.MiraUp },
			{ FLASH + 0.7, P.MiraUp },
			{ FLASH + 1.25, P.Up },
		}),
		Looks = {
			{ 0, "Gun" },
			{ 2.1, "Gun", 0.1 },
			{ 3.15, "Kane", 0.35 },
			{ HIT, "Doc" },
			{ HIT + 0.12, "Lens" },
			{ UP + 0.35, HEART },
			{ DROP + 0.1, "Kane" },
			{ SNAP + 0.5, "Lens" },
			{ FLASH + 0.95, SKY, 0.4 },
		},
		Moods = {
			{ 0, "Neutral" },
			{ 2.08, "Surprised" },
			{ 2.5, "Alarmed" },
			{ 3.1, "Surprised" },
			{ 3.35, "Glad" },
			{ HIT, "Laugh" },
			{ UP, "Surprised" },
			{ UP + 0.4, "Laugh" },
			{ SNAP + 0.5, "Beam" },
			{ FLASH + 0.8, "Surprised" },
			{ FLASH + 1.3, "Beam" },
		},
		Laughs = laughs("Mira"),
		Keep = { { 0, 1, 1 } },
	})
	add("Doc", {
		Keys = keys("Doc", {
			{ 0, P.Watch },
			{ 2.2, P.Watch },
			{ 2.55, P.Hears },
			{ 2.9, P.Runs },
			{ HIT - FLYS - 0.05, P.Runs },
			{ HIT - 0.08, P.Dive },
		}, {
			{ SNAP + 0.5, P.Row },
			{ FLASH - 0.15, P.DocUp },
			{ FLASH + 0.5, P.DocUp },
			{ FLASH + 0.85, P.DocUp },
			{ FLASH + 1.2, P.Ducks },
		}),
		Looks = {
			{ 0, Vector3.new(0, 6, -60) },
			{ 2.4, "Kane", 0.3 },
			{ 2.9, "Lens" },
			{ HIT, "Kane" },
			{ HIT + 0.12, "Lens" },
			{ UP + 0.35, HEART },
			{ SNAP + 0.2, "Goober" },
			{ SNAP + 0.6, "Lens" },
			{ FLASH + 0.4, SKY, 0.4 },
		},
		Moods = {
			{ 0, "Worried" },
			{ 2.3, "Surprised" },
			{ 2.6, "Relieved" },
			{ 3.0, "Laugh" },
			{ HEAVE, "Glad" },
			{ UP, "Surprised" },
			{ UP + 0.35, "Laugh" },
			{ FLASH + 0.45, "Surprised" },
			{ FLASH + 1.25, "Grin" },
		},
		Laughs = laughs("Doc"),
		Keep = { { 0, 0.85, 0.85 } },
		Springs = { { HIT - FLYS, 22, 0.8 }, { HIT + 0.3, 15, 0.72 } },
	})
	for i, name in others do
		local own = kneels[name]
		add(name, {
			Keep = { { 0, 0.85, 0.85 } },
			-- Down on the outer knee, the inner leg up under them.
			Feet = if own
				then { { 0, false }, { SNAP + 0.5, if at[name] == 1 then Acts.KNEEL_R else Acts.KNEEL_L } }
				else nil,
			Keys = keys(
				name,
				{
					{ 0, if i % 2 == 0 then P.Spent else P.Loose },
					{ 0.8, if i % 2 == 0 then P.Rises else P.LooseB },
					{ 1.6, P.Rises },
					{ GOES[name][2] - 0.5, if i == 1 then P.ReachOver else P.Reach },
				},
				if own
					then {
						{ SNAP + 0.75, if at[name] == 1 then P.KneelR else P.KneelL },
						{ FLASH + 0.6, if at[name] == 1 then P.KneelR else P.KneelL },
						{ FLASH + 1.2, if at[name] == 1 then P.KneelUpR else P.KneelUpL },
					}
					else {
						{ SNAP + 0.02, P.Loose },
						{ SNAP + 0.6, P.LooseB },
						{ FLASH - 0.1, P.Wave },
						{ FLASH + 0.55, P.Wave },
						{ FLASH + 1.1, P.Up },
					}
			),
			Looks = {
				{ 0, if i == 1 then "Goober" else "Doc" },
				{ 0.8 + 0.15 * i, "Reyes", 0.4 },
				{ 3.0, "Kane" },
				{ 3.55, "Doc" },
				{ HIT + 0.12, "Lens" },
				{ UP + 0.35, HEART },
				{ SNAP + 0.1, "Goober" },
				{ SNAP + 0.55, "Lens" },
				{ FLASH + 0.6 + 0.08 * i, if own then LOW else SKY, 0.5 },
			},
			Laughs = laughs(name),
		})
	end

	-- ------------------------------ GOOBER: far off as they come together, over them for the lift, behind them with both
	-- arms flung up for the flash

	-- He leans right over the ring to look down into it (LEANS: how far he is tipped), stands up out of it to set the
	-- timer, and backs off to where both his hands and both his elbows are in the picture over everybody's heads: his
	-- arms are the square of the photo, and from the flash he does not move again.
	local STANDS = Vector3.new(MIDDLE, 0.4, if others[1] then -15.4 else -17.6)
	local ROBOT = {
		{ 0, Vector3.new(10, 0.6, -19) },
		{ 2.2, Vector3.new(9.5, 0.9, -17) },
		{ 3.6, Vector3.new(4, 3.5, -14.5) },
		{ 4.5, Vector3.new(0.4, 6.6, -12) },
		{ 5.4, Vector3.new(0, 7.2, -12) },
		{ 6.3, Vector3.new(-0.3, 1.4, -13) },
		{ FLASH - 0.45, STANDS },
		{ 30, STANDS },
	}
	local LEANS = { { 0, 0 }, { 3.5, 0 }, { 4.5, -0.95 }, { 5.4, -1.02 }, { 6.25, -0.05 }, { 6.6, 0 }, { 30, 0 } }
	-- "Cheese": both arms square from its first second; it runs down to a stop there and stays.
	local SQUARE = FLASH - 0.95
	local function clipClock(t: number): number
		local into = t - SQUARE
		return if into < 1 then t else SQUARE + 1 + 0.2 * (1 - math.exp(-(into - 1) / 0.2))
	end
	local EYE = Vector3.new(MIDDLE, 5.8, if others[1] then 15.4 else 13.6)

	local function world(v: Vector3): Vector3
		return SET * v
	end
	local function clapOn(stage: any, name: string, spot: Vector3, size: number)
		Kit.Clap(stage, Commander.PartNow(stage.Actors[name].Body, 1) * spot, size)
	end

	-- Sand off the boots only where it does not cover the lens in the middle of them.
	local function setBoots(stage: any)
		stage.OnBoot = function(sole: Vector3, actor: any)
			if (sole - stage.Eye).Magnitude <= 7 then return end
			Kit.Skid(stage, Vector3.new(sole.X, 0, sole.Z), actor.Body.Frame.LookVector, 0.25)
		end
		stage.OnFloor = function(where: Vector3)
			Kit.Skid(stage, Vector3.new(where.X, 0, where.Z), SET.LookVector, 0.35)
		end
	end

	local function newLamp(stage: any, spot: Vector3, color: Color3, reach: number): PointLight
		local lamp = Instance.new("Part")
		lamp.Anchored, lamp.CanCollide, lamp.CanQuery, lamp.CanTouch = true, false, false, false
		lamp.Transparency = 1
		lamp.Size = Vector3.one
		lamp.CFrame = stage.Origin * CFrame.new(world(spot))
		lamp.Parent = stage.Folder
		local light = Instance.new("PointLight")
		light.Color, light.Range, light.Brightness, light.Shadows = color, reach, 0, false
		light.Parent = lamp
		return light
	end
	local function setLight(light: PointLight, brightness: number)
		local rounded = math.round(20 * brightness) / 20
		if math.abs(light.Brightness - rounded) > 1e-3 then light.Brightness = rounded end
	end
	local function setLamps(stage: any)
		-- The camera's own light on their faces: the picture is taken by it (the sun is behind them), and it dies as
		-- the paper falls.
		local shine = newLamp(stage, EYE + Vector3.new(0, 1.5, -1), Color3.fromRGB(255, 244, 226), 34)
		-- The fire of what is coming down for them, on their faces.
		local fire = newLamp(stage, Vector3.new(MIDDLE, 17, 4), Color3.fromRGB(255, 160, 90), 24)
		table.insert(stage.Steps, function(t: number)
			local taken = 0.35 * ease((t - SNAP - 0.3) / 0.6) + (if t >= FLASH then 0.2 else 0)
			setLight(shine, taken * (1 - ease((t - FLASH - 0.35) / 0.8) * 0.75))
			local share = math.clamp((t - FLASH - 0.45) / 1.2, 0, 1)
			setLight(fire, share * share * (1.0 + 0.12 * math.sin(23 * t) + 0.08 * math.sin(37 * t)))
		end)
	end

	local function setRobot(stage: any)
		local robot: TRobot? = stage.Robot
		if not robot then return end
		local face = GooberFace.New(robot.Screen, {
			Clock = function(): number
				return stage.Clock
			end,
			Sheet = robot.Sheet,
			Glow = robot.Glow,
		})
		face.PowerOn()
		local clips: { { any } } = { { 0, "Idle" }, { SNAP - 0.38, "SnapLeft" }, { SQUARE, "Cheese" } }
		local moods: { { any } } = {
			{ 0, "Content" },
			{ 2.0, "Glad" },
			{ 4.3, "Wow" },
			{ SNAP - 0.3, "Wink" },
			{ SNAP + 0.4, "Glad" },
			{ FLASH - 0.45, "Wow" },
			{ FLASH - 0.15, "Wink" },
			{ FLASH + 0.7, "Surprised" },
			{ FLASH + 1.3, "Glad" },
		}
		local played, mooded = 0, 0
		local was: Vector3? = nil
		table.insert(stage.Steps, function(t: number, dt: number)
			while clips[played + 1] and clips[played + 1][1] <= t do
				played += 1
				robot.Play(clips[played][2], t, if played == 1 then 0 else nil)
			end
			while moods[mooded + 1] and moods[mooded + 1][1] <= t do
				mooded += 1
				face.SetMood(moods[mooded][2])
			end
			local bob = 0.12 * math.sin(2.1 * t) * (1 - ease((t - FLASH + 0.9) / 0.8))
			local spot = world(Curve.At(ROBOT, t) + Vector3.new(0, bob, 0))
			local look = world(Vector3.zAxis):Lerp(world(EYE * Vector3.new(1, 0, 1)), ease((t - 5.4) / 1))
			local frame = CFrame.lookAt(spot, Vector3.new(look.X, spot.Y, look.Z))
				* CFrame.Angles(Curve.At(LEANS, t), 0, 0)
			robot.Place(stage.Origin * frame)
			robot.At = frame * Vector3.new(0, 12.4, -1.7)
			robot.Step(clipClock(t))
			local speed = if was and dt > 0 then (spot - was).Magnitude / dt else 0
			robot.Thrust(0.3 + math.min(speed * 0.05, 0.5), dt)
			was = spot
			face.Step(t)
		end)
	end

	-- Mira's rifle: out of her hands and over, ahead of the two of them all the way, down flat in the middle of where
	-- everybody is about to stand and clear of every boot, in the ring and in the photo. One arc, one spin about one
	-- line from the hand to the sand, one hop, and it lies.
	local LIES = Vector3.new(if COUNT > 5 then 2.1 else 1.65, 0.3, -0.75)
	local FLIGHT, HOP, PULL, TURNS = 0.62, 0.26, 80, 1
	local function fling(stage: any)
		local mira = stage.Actors.Mira
		local gun = mira.Gun
		if not gun then return end
		local began = stage.Clock
		local function held(): CFrame
			return Commander.PartNow(mira.Body, 3) * gun.Grip.C0 * gun.C1:Inverse()
		end
		local from = held()
		local tip = if gun.Muzzle then gun.Muzzle.Position.Unit else -Vector3.zAxis
		local lying = CFrame.lookAt(Vector3.zero, SET:VectorToWorldSpace(-Vector3.xAxis))
			* CFrame.Angles(0, 0, math.pi / 2)
			* CFrame.lookAt(Vector3.zero, tip):Inverse()
		local rest = world(LIES)
		local on = (rest - from.Position) * Vector3.new(1, 0, 1)
		local first = rest - on.Unit * 0.8
		local axis, angle = (lying:Inverse() * from.Rotation):ToAxisAngle()
		local whole = angle + 2 * math.pi * TURNS
		local speed = (first - from.Position) / FLIGHT + Vector3.new(0, 0.5 * PULL * FLIGHT, 0)
		gun.Grip.Enabled, gun.Handle.Anchored = false, true
		gun.Free = { Frame = from }
		local isDown = false
		table.insert(stage.Steps, function(t: number)
			local gone = t - began
			if gone > FLIGHT + HOP + 0.1 then return end
			local spot, turned
			if gone < FLIGHT then
				spot = from.Position + speed * gone - Vector3.new(0, 0.5 * PULL * gone * gone, 0)
				turned = whole + (0.4 - whole) * gone / FLIGHT
			else
				local u = math.min((gone - FLIGHT) / HOP, 1)
				spot, turned = first:Lerp(rest, u) + Vector3.new(0, 1.6 * u * (1 - u), 0), 0.4 * (1 - u)
				if not isDown then
					isDown = true
					stage.OnFloor(first)
				end
			end
			local frame = CFrame.new(spot) * lying * CFrame.fromAxisAngle(axis, turned)
			if gone < 0.1 then frame = held():Lerp(frame, ease(gone / 0.1)) end
			gun.Free.Frame = frame
			gun.Handle.CFrame = stage.Origin * frame
		end)
	end

	-- Mira's V, the one hand that needs its fingers: wound, thrown open, snipped at the lens and wide on the flash;
	-- snipped once more as they are let go of, and open at the sky.
	local HAND: { fingerHands.TBeat } = {
		{ FLASH - 0.72, "Loose", 22, 0.35, 0, 0.8 },
		{ FLASH - 0.52, "Vee", 30, -1.55, -0.3, 0.5 },
		{ FLASH - 0.28, "Snip", 44, -1.55, -0.3, 0.7 },
		{ FLASH - 0.18, "Vee", 34, -1.55, -0.3, 0.55 },
		{ FLASH + 0.36, "Snip", 44, -1.55, -0.3, 0.7 },
		{ FLASH + 0.46, "Vee", 34, -1.55, -0.3, 0.55 },
		{ FLASH + 0.72, "Open", 22, -1.2, 0, 0.6 },
		{ FLASH + 1.05, "Relaxed", 12, 0, 0, 0.9 },
	}
	local function setHand(stage: any)
		local shown = 0
		table.insert(stage.Steps, function(t: number, dt: number)
			local hand = stage.Hand
			if not hand and t > SNAP + 0.1 then
				local model = stage.Actors.Mira.Model
				hand = fingerHands.Wear(model, "Left", { Skin = model.Head.Color, Glove = GLOVE })
				fingerHands.Set(hand, "Rock")
				stage.Hand = hand
				-- The hand has no wrist: its twist is the arm rolled about its own length.
				local worn, body = hand, stage.Actors.Mira.Body
				local held = body.Over
				Commander.Over(body, function(parts: { CFrame })
					if held then held(parts) end
					parts[4] *= CFrame.Angles(0, fingerHands.RollOf(worn), 0)
				end)
			end
			if not hand then return end
			local beat = HAND[shown + 1]
			if beat and t >= beat[1] then
				shown += 1
				fingerHands.Act(hand, beat)
			end
			fingerHands.Step(hand, dt)
		end)
	end

	local function setCues(stage: any)
		local cue = stage.Cue
		Kit.WarmRing(stage)
		cue(arrives[You] + 0.02, function()
			clapOn(stage, You, Vector3.new(0.9, 0.9, 0), 0.8)
			stage.Shake(0.25, 0.2)
		end)
		cue(2.2, function()
			Kit.Warm(stage, Vector3.zero, RADIUS, 5.4)
		end)
		cue(GRAB, function()
			clapOn(stage, "Mira", Vector3.new(0.9, 1, 0), 0.8)
		end)
		cue(GRAB + 0.07, fling)
		cue(HIT, function()
			clapOn(stage, "Doc", Vector3.new(0, 0.6, -0.5), 1.4)
			stage.Shake(1.1, 0.35)
			stage.Punch(-3, 0.35)
		end)
		cue(UP, function()
			Kit.Squeeze(stage, Vector3.zero, RADIUS, "Up")
		end)
		cue(DROP + 0.2, function()
			Kit.Squeeze(stage, Vector3.zero, RADIUS + 0.4, "Down")
			stage.Shake(1.4, 0.4)
		end)
		cue(FLASH, function()
			Kit.Flash(stage, stage.Eye)
			stage.Snapshot.Take()
		end)
		cue(FLASH + 0.5, function()
			stage.Shake(0.5, 1.6)
		end)
	end

	local function lensKeys(): { cameraPath.TKey }
		-- The two of them; then down among everybody's boots in the middle of the ring; out under the boots as they
		-- leave the floor; the photo.
		local pair = (start("Reyes") + start(You)) / 2
		local two = pair + Vector3.new(0.86, 0, 0.51) * 10.8 + Vector3.new(0, 4.3, 0)
		local wide = if COUNT <= 6 then 86 else 106 -- the whole ring of faces from the floor in the middle of it
		local mid = Vector3.new(MIDDLE, 0, 0)
		local way = {
			{ Time = 0, Eye = two + Vector3.new(0.5, 0.2, 0.3), Look = pair + Vector3.new(0, 4, 0), Fov = 42 },
			{ Time = 1.3, Eye = two + Vector3.new(-0.4, -0.1, -0.2), Look = pair + Vector3.new(0.1, 4, 0), Fov = 40 },
			{
				Time = 2.1,
				Eye = if COUNT <= 6 then Vector3.new(3.4, 4.0, 2.6) else Vector3.new(1.9, 3.8, 4.7),
				Look = Vector3.new(-4.6, 4, -2.2),
				Fov = 48,
			},
			{ Time = 2.62, Eye = Vector3.new(0.9, 2.6, 2.9), Look = Vector3.new(0.6, 3.8, -5), Fov = 62 },
			{ Time = 3.1, Eye = Vector3.new(0.2, 1.3, 1.4), Look = Vector3.new(1.0, 3.8, -5), Fov = 74 },
			{ Time = 3.7, Eye = Vector3.new(0, 0.7, 1.0), Look = Vector3.new(0, 3.6, -4), Fov = 82 },
			{ Time = HIT + 0.1, Eye = Vector3.new(0, 0.45, 0.8), Look = Vector3.new(0, 4.3, -2.4), Fov = 88 },
			{ Time = HIT + 0.5, Eye = Vector3.new(0, 0.3, 0.3), Look = Vector3.new(0, 5, -0.5), Fov = wide },
			{ Time = UP + 0.05, Eye = Vector3.new(0, 0.3, 0.25), Look = Vector3.new(0, 5, -0.42), Fov = wide },
			{ Time = 5.6, Eye = Vector3.new(0, 0.45, 0.35), Look = Vector3.new(0, 5.6, -0.6), Fov = wide - 4 },
			{ Time = 5.86, Eye = Vector3.new(0, 2.7, 1.4), Look = Vector3.new(0, 5.2, -2.8), Fov = 78 },
			{ Time = 6.1, Eye = Vector3.new(-0.3, 7.7, RADIUS + 0.4), Look = Vector3.new(0, 4.4, -3.5), Fov = 66 },
			{ Time = 6.45, Eye = Vector3.new(-0.3, 8.0, 9.8), Look = Vector3.new(0, 4.4, -3), Fov = 54 },
			{ Time = 6.95, Eye = EYE + Vector3.new(0, 0.3, -0.1), Look = mid + Vector3.new(0, 6.3, -5), Fov = 48 },
			{ Time = FLASH, Eye = EYE, Look = mid + Vector3.new(0, 6.4, -5), Fov = 47 },
			{ Time = FLASH + 0.4, Eye = EYE, Look = mid + Vector3.new(0, 6.4, -5), Fov = 47 },
			-- In, to their faces lifted at the sky.
			{
				Time = FLASH + 1.25,
				Eye = EYE + Vector3.new(0, 0.35, -0.5),
				Look = mid + Vector3.new(0, 6.7, -5),
				Fov = 47,
			},
			{ Time = LENGTH, Eye = EYE + Vector3.new(0, 0.5, -0.9), Look = mid + Vector3.new(0, 6.75, -5), Fov = 47 },
		}
		for _, key in way do
			key.Eye, key.Look = world(key.Eye), world(key.Look)
			key.Roll = 0
		end
		return way
	end

	return {
		Length = bravoHug.LENGTH,
		-- The print is held with the scene standing still: what is said and heard goes on.
		IsReal = true,
		Actors = actors,
		Order = { "Kane", "Reyes", You },
		LensKeys = lensKeys(),
		Flash = FLASH,
		-- Seconds as they are lived, the print's wait counted in.
		Lines = {
			{ 0.95, 1, "Everybody's here.", "Relieved" },
			{ 2.6, 2, "Doc! Get in here!", "Shout" },
			{ 7.78, 0, "All of them, Commander.", "Wink" },
		},
		Sounds = {
			{ 0, "HugAir" },
			{ 0.15, "GunsDown" },
			{ 2.2, "HugVoices" },
			{ 2.27, "KaneGrabs" },
			{ 2.68, "DocDives" },
			{ 2.7, "RingCloses" },
			{ 4.06, "DocIn" },
			{ 4.38, "Huddle" },
			{ 5.02, "RingUp" },
			{ 6.1, "RingDown" },
			{ 6.18, "HandsUp" },
			{ 7.44, "HugFlash" },
			{ 8.93, "PrintFalls" },
			{ 9.1, "PodsCome" },
		},
		Setup = function(stage: any)
			setBoots(stage)
			setLamps(stage)
			setRobot(stage)
			setHand(stage)
			setCues(stage)
		end,
	}
end

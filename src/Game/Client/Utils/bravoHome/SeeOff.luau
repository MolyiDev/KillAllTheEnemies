-- Somebody goes home and somebody stays, and Bravo's four stay with those: they see the first pod off from its door
-- (PodController, under the lift-off), then turn out to the squad. Told from that POD ALONE, the stage's space its
-- frame: whoever stays may be anywhere. The stage hands it `Leavers` ({ Rest, Label }, the pods going, the first at the
-- stage's middle; each one's body is the actor L1 on), and by name where each of the four stands as it begins (`From`,
-- a CFrame on the floor), the pose their live body is in then (`Was`) and that body (`Live`), which is what they are
-- given back to. 0 is the scene's own first beat: until then they run in, over PodCore.SEE_OFF_LEAD_SECONDS.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Acts = require(script.Parent.Acts)
local Handover = require(script.Parent.Handover)
local Kit = require(script.Parent.Kit)
local Pods = require(script.Parent.Pods)
local PodCore = require(ReplicatedStorage.Shared.Core.PodCore)
local bravoOut = require(ReplicatedStorage.Shared.Utils.bravoOut)

local ease = Acts.Curve.Ease
local Commander = Acts.Commander

-- One cause after another: the one who leaves waves, Reyes answers, Kane tops him, Doc cannot stop, Kane's shout
-- reaches Mira; the bells light.
local T = table.freeze({
	WAVE = 0.1,
	REYES = 0.55,
	KANE = 1.15,
	DOC = 1.45,
	MIRA = 1.95,
	BELLS = 2.65,
	LIFT = 3.15,
	GUST = 3.4,
	QUIET = 4.75,
	GATHER = 5.35,
	GO = 5.75,
})
local ACCEL, STAGGER = 12, 0.22
local LEAD = PodCore.SEE_OFF_LEAD_SECONDS
local LENGTH = PodCore.EXTRACTION_SECONDS - LEAD
local BEFORE = -LEAD - 10
-- Out of the live bodies' pose, and back into it at the end, their eyes let go of first.
local TAKE, GIVE, LOOK = 0.4, 0.32, 0.25
-- Nobody who has the time runs in faster than RUN (studs a second), and under JOG it is a jog; nearer than NEAR they
-- only step over.
local RUN, JOG, NEAR = 11.5, 9.5, 2.5
local BRAVO = bravoOut.NAMES
-- When each has come to a stand at the door (Reyes the first, Mira with her eyes on her rifle still) and goes back to
-- the squad.
local THERE = table.freeze({ Kane = 0.45, Doc = 0.25, Reyes = -0.2, Mira = 0.6 })
local LEAVES = table.freeze({ Kane = T.GO, Doc = T.GO + 0.12, Reyes = T.GO + 0.2, Mira = T.GO + 0.38 })
-- The sand its fire throws off the floor: how fast it runs out, how far, and how many puffs of it a frame.
local SAND = table.freeze({ Speed = 26, From = 5, To = 30, Puffs = 3 })

-- Their ways in, each bowed to a side of the straight one: the least bow that keeps PASS from the others on the way and
-- CLEAR of the pod's middle, among so many studs either way.
local PASS, CLEAR = 5.8, 8
local BOWS = table.freeze({ 0, 2.5, -2.5, 5, -5, 7.5, -7.5, 10, -10, 12.5, -12.5 })
-- At most this much of the straight way: a step is never made a loop.
local BOW_SHARE = 0.8
-- What a stud too near the pod, a stud too near another, and a stud further to run count for.
local COSTS = table.freeze({ Pod = 5, Other = 5, Far = 0.35 })
local LEGS, LOOKS, ROUNDS = 16, 24, 2
type TWay = {
	From: Vector3,
	To: Vector3,
	There: number,
	Sets: number,
	-- Along it, evenly by its curve; how far each is from its start; and all of it.
	Points: { Vector3 },
	Gone: { number },
	Long: number,
	-- Where they are on it at each of LOOKS moments of the run in.
	Seen: { Vector3 },
}

-- How far along it is at `t` (0 to 1): up to speed in a step, one pace, pulled up in one.
local function shareAt(way: TWay, t: number): number
	local seconds = way.There - way.Sets
	local since = math.clamp(t - way.Sets, 0, seconds)
	local up, down = 0.22, 0.16
	local pace = 1 / (seconds - (up + down) / 2)
	if since < up then return pace * since * since / (2 * up) end
	local left = seconds - since
	if left < down then return 1 - pace * left * left / (2 * down) end
	return pace * (since - up / 2)
end

-- `share` of its length along it.
local function alongAt(way: TWay, share: number): Vector3
	local gone = math.clamp(share, 0, 1) * way.Long
	local leg = 1
	while leg < LEGS and way.Gone[leg + 1] < gone do
		leg += 1
	end
	local long = way.Gone[leg + 1] - way.Gone[leg]
	return way.Points[leg]:Lerp(way.Points[leg + 1], if long > 1e-3 then (gone - way.Gone[leg]) / long else 1)
end

-- From `from` to `to`, `bow` studs off the straight way at its middle.
local function newWay(from: Vector3, to: Vector3, there: number, bow: number): TWay
	local straight = to - from
	local aside = if straight.Magnitude > 0.1 then straight.Unit:Cross(Vector3.yAxis) * bow else Vector3.zero
	local points, gone = { from }, { 0 }
	for leg = 1, LEGS do
		local u = leg / LEGS
		points[leg + 1] = from + straight * u + aside * (4 * u * (1 - u))
		gone[leg + 1] = gone[leg] + (points[leg + 1] - points[leg]).Magnitude
	end
	local long = gone[LEGS + 1]
	-- Set out as early as their own way asks.
	local sets = there - math.clamp(long / RUN, 0.5, LEAD + there - 0.05)
	local way: TWay =
		{ From = from, To = to, There = there, Sets = sets, Points = points, Gone = gone, Long = long, Seen = {} }
	for look = 0, LOOKS do
		way.Seen[look + 1] = alongAt(way, shareAt(way, -LEAD + (LEAD + THERE.Mira) * look / LOOKS))
	end
	return way
end

local function costOf(way: TWay, name: string, ways: { [string]: TWay }): number
	local cost = COSTS.Far * way.Long
	local near = math.huge
	for _, at in way.Seen do
		near = math.min(near, at.Magnitude)
	end
	cost += COSTS.Pod * math.max(CLEAR - near, 0)
	for other, its in ways do
		if other == name then continue end
		local gap = math.huge
		for look, at in way.Seen do
			gap = math.min(gap, (at - its.Seen[look]).Magnitude)
		end
		cost += COSTS.Other * math.max(PASS - gap, 0)
	end
	return cost
end

-- Each one's way from where they stand (`starts`) to their place (`places`), one after another, and again once all have
-- one.
local function waysOf(starts: { [string]: Vector3 }, places: { [string]: Vector3 }): { [string]: TWay }
	local ways: { [string]: TWay } = {}
	for _ = 1, ROUNDS do
		for _, name in BRAVO do
			local most = (places[name] - starts[name]).Magnitude * BOW_SHARE
			local least = math.huge
			for _, bow in BOWS do
				if math.abs(bow) > most then continue end
				local way = newWay(starts[name], places[name], THERE[name], bow)
				local cost = costOf(way, name, ways)
				if cost >= least then continue end
				ways[name], least = way, cost
			end
		end
	end
	return ways
end

return function(): any
	local pose = Acts.Pose
	local DOOR = -Vector3.zAxis
	local pods: Pods.TField
	local actors: { [string]: any } = {}
	local AT, ENDS = {}, {}
	local carry = pose({
		Torso = { 0, -0.04, 0, -0.06, 0, 0 },
		ArmR = { 1.4, 0, -0.3 },
		ArmL = { 1.45, 0, 0.6 },
		FootR = { 0.5, -0.15, 0.05 },
		FootL = { -0.5, 0.15, 0 },
	})
	for who, name in BRAVO do
		AT[name], ENDS[name] = PodCore.SeeOffSpots(who)
	end

	-- To the pod, opened a little to their free arm: a chest and the arm are seen, the head does the looking.
	local function toPod(name: string): number
		return Acts.YawTo(AT[name], Vector3.zero) + 0.28
	end
	local function window(): Vector3
		return pods.FrameOf("L1") * Vector3.new(0, 5.2, -2)
	end

	-- An actor's last layer: out of the pose their live body was in, and into the one it is in at the end.
	local function handing(stage: any, name: string): Acts.TLayer
		local inner = Pods.Settle(0.3)
		return {
			Before = function(body: any, t: number, dt: number)
				if t > LENGTH - GIVE - LOOK then body.LookPoint = nil end
				inner.Before(body, t, dt)
			end,
			After = function(body: any, parts: { CFrame }, t: number, dt: number)
				inner.After(body, parts, t, dt)
				local was = stage.Was[name]
				local taken = ease((t + LEAD) / TAKE)
				if was and taken < 1 then Handover.Take(body, parts, was, taken) end
				local given = ease((t - LENGTH + GIVE) / GIVE)
				local now = if given > 0 then stage.PoseOf(name) else nil
				if now then Handover.Give(parts, now, given) end
			end,
		}
	end

	-- At their place already, looking at the pod: one with no body to come from.
	local function outward(name: string): CFrame
		return CFrame.lookAt(AT[name], Vector3.zero)
	end
	local ways: { [string]: TWay } = {}

	-- `spec` with the way in to the door, there, and out to the squad again.
	local function outer(stage: any, name: string, spec: any)
		local at, go, there = AT[name], LEAVES[name], THERE[name]
		local to = ENDS[name].Position
		local look = ENDS[name].LookVector
		local away = math.atan2(-look.X, -look.Z)
		local from: CFrame = stage.From[name] or outward(name)
		local way = ways[name]
		local start, sets = way.From, way.Sets
		local facing = math.atan2(-from.LookVector.X, -from.LookVector.Z)
		local far = way.Long

		spec.Way = { { BEFORE, start }, { sets, start } }
		spec.Turn = { { BEFORE, facing }, { sets - 0.05, facing } }
		spec.Mode = { { BEFORE, "Stand" } }
		local legs = 8
		for k = 1, legs - 1 do
			local t = sets + (there - sets) * k / legs
			table.insert(spec.Way, { t, alongAt(way, shareAt(way, t)) })
		end
		if far > NEAR then
			for k = 2, legs - 1 do
				local t = sets + (there - sets) * k / legs
				local ahead = alongAt(way, math.min(shareAt(way, t) + 0.06, 1))
				table.insert(spec.Turn, { t, Acts.YawTo(alongAt(way, shareAt(way, t) - 0.06), ahead) })
			end
			table.insert(spec.Mode, { sets, if far / (there - sets) > JOG then "Run" else "Jog" })
			table.insert(spec.Mode, { there - 0.04, "Stand" })
		end
		for _, key in { { there, at }, { there + 0.1, at }, { go + 0.1, at }, { go + 0.75, to }, { LENGTH + 2, to } } do
			table.insert(spec.Way, key)
		end
		for _, turn in
			{ { there + 0.16, toPod(name) }, { go - 0.1, toPod(name) }, { go + 0.5, away }, { LENGTH + 2, away } }
		do
			table.insert(spec.Turn, turn)
		end
		-- Their guns up before their chests on the way in, clear of the stride.
		local set = there + 0.15
		while spec.Keys[2][1] <= set do
			table.remove(spec.Keys, 1)
		end
		spec.Keys[1][1] = math.max(spec.Keys[1][1], set)
		table.insert(spec.Keys, 1, { there - 0.25, carry })
		table.insert(spec.Keys, 1, { BEFORE, carry })
		local keep = if spec.Keep then spec.Keep[1] else { 0, 0, 0 }
		spec.Keep = { { BEFORE, 1, 0.8 }, { there, keep[2], keep[3] } }
		spec.Appears = BEFORE
		spec.IsSmooth = true
		-- Their muzzles up as they run: ahead of them, the guns go through whoever pulls up beside.
		spec.Gun = spec.Gun
			or {
				{ BEFORE, CFrame.identity },
				{ 0.1 - LEAD, CFrame.Angles(math.rad(60), 0, 0), 0.4 },
				{ there + 0.25, CFrame.identity, 0.35 },
			}
		spec.Settle = handing(stage, name)
		return spec
	end

	return {
		Length = LENGTH,
		Order = { "Doc", "Kane", "Reyes", "Mira" },
		Actors = function(stage: any)
			local list: { Pods.TSpec } = {}
			for i, leaver in stage.Leavers do
				local name = `L{i}`
				local rest: CFrame = leaver.Rest
				table.insert(list, {
					Name = name,
					Rest = rest,
					Label = leaver.Label,
					Shut = BEFORE - 1,
					Green = BEFORE,
					Lit = PodCore.LIGHTS,
					Lift = T.LIFT + (i - 1) * STAGGER,
					Accel = ACCEL,
					Bells = T.LIFT - T.BELLS,
					Lamp = 2.2,
					Feel = function(at: Vector3, strength: number)
						stage.Shake(strength * 2, 0.7, at)
					end,
					-- It tips its window a little to them as it goes: a last look.
					Fly = function(t: number, high: number): CFrame?
						local tip = 0.3 * ease((t - T.LIFT - 0.6) / 2.2)
						return (rest + Vector3.new(0, high, 0))
							* CFrame.new(0, 5, 0)
							* CFrame.Angles(-tip, 0, 0)
							* CFrame.new(0, -5, 0)
					end,
				})
			end
			pods = Pods.New(stage, list, stage.Made)
			local starts = {}
			for _, name in BRAVO do
				starts[name] = (stage.From[name] or outward(name)).Position
			end
			ways = waysOf(starts, AT)

			-- Reyes: the sharp salute, held through the sand; the last to let it go; then the arm that gathers them.
			local tall = pose({
				Torso = { 0, 0.02, 0, 0.07, 0, 0 },
				Head = { 0.08, 0, 0 },
				ArmR = { 0.05, 0, 0.1 },
				ArmL = { 2.35, 0, -0.7 },
				LegR = { 0, 0, 0.05 },
				LegL = { 0, 0, -0.05 },
			})
			local off = pose({
				Torso = { 0, 0, 0, 0.04, 0, 0 },
				Head = { 0.05, 0, 0 },
				ArmR = { 0.05, 0, 0.1 },
				ArmL = { 1.5, 0, -1.2 },
				LegR = { 0, 0, 0.05 },
				LegL = { 0, 0, -0.05 },
			})
			local gather = pose({
				Torso = { 0, -0.05, 0, -0.04, 0.45, 0 },
				Head = { 0.02, 0, 0.1 },
				ArmR = { 2.55, 0, 0.5 },
				ArmL = { 1.7, 0, -1.25 },
				LegR = { -0.15, 0, 0.12 },
				LegL = { 0.15, 0, -0.12 },
			})
			local scoop = pose({
				Torso = { 0, -0.1, -0.1, -0.12, -0.35, 0 },
				Head = { 0, 0, 0.1 },
				ArmR = { 2.55, 0, 0.5 },
				ArmL = { 1.25, 0, 0.35 },
				LegR = { 0.15, 0, 0.12 },
				LegL = { -0.15, 0, -0.12 },
			})
			actors.Reyes = outer(stage, "Reyes", {
				Keys = {
					{ 0, "RadioOut" },
					{ 0.5, "RadioCount" },
					{ T.REYES + 0.3, tall },
					{ 4.3, tall },
					{ 4.55, off },
					{ 4.9, "Stand" },
					{ T.GATHER, gather },
					{ T.GATHER + 0.15, gather },
					{ T.GATHER + 0.42, scoop },
					{ T.GATHER + 0.75, "RadioHold" },
					{ T.GO + 0.75, "Ready" },
					{ 7.4, "Ready" },
				},
				Spring = { 15, 0.8 },
				Keep = { { 0, 1, 0.2 } },
				Breath = { 0.35, 1, 0 },
				Looks = {
					{ 0, "Mira" },
					{ T.WAVE + 0.25, window, 0.25 },
					{ T.GATHER - 0.15, "Doc", 0.25 },
					{ T.GATHER + 0.35, "Mira", 0.25 },
					{ T.GO + 0.45, "Ahead", 0.3 },
				},
				Hands = {
					{
						Arm = "L",
						On = function(_, actor)
							return Commander.PartNow(actor.Body, 2) * Vector3.new(-0.95, 0.42, -0.6)
						end,
						Keys = { { T.REYES, 0 }, { T.REYES + 0.25, 1 }, { 4.3, 1 }, { 4.5, 0 } },
					},
				},
				Moods = { { 0, "Neutral" }, { 0.6, "Determined" }, { 4.4, "Relieved" }, { T.GATHER, "Determined" } },
			})

			-- Kane: the machine gun held up high for whoever is watching; as the sky comes down his other arm is round
			-- Doc.
			local high = pose({
				Torso = { 0, 0.03, 0.08, 0.2, 0, 0 },
				Head = { 0.3, 0, 0 },
				ArmR = { 2.85, 0, 0.3 },
				ArmL = { 0.9, 0, -0.6 },
				FootR = { 0.78, 0.25, -0.05 },
				FootL = { -0.78, -0.3, 0.1 },
			})
			local pump = pose({
				Torso = { 0, -0.12, 0, 0.02, 0, 0 },
				Head = { 0.35, 0, 0 },
				ArmR = { 2.2, 0, 0.5 },
				ArmL = { 0.7, 0, -0.6 },
				FootR = { 0.78, 0.25, -0.05 },
				FootL = { -0.78, -0.3, 0.1 },
			})
			local rest = pose({
				Torso = { 0, -0.02, 0, 0.04, 0.1, 0 },
				Head = { 0, 0, 0 },
				ArmR = { 0.35, 0, 0.3 },
				ArmL = { 0.5, 0, -0.5 },
				FootR = { 0.74, 0.2, 0 },
				FootL = { -0.74, -0.25, 0.05 },
			})
			local dip = pose({
				Torso = { 0, -0.25, -0.05, -0.2, -0.2, 0 },
				Head = { 0.2, 0, 0 },
				ArmR = { -0.35, 0, 0.45 },
				ArmL = { 0.9, 0, -0.5 },
				FootR = { 0.78, 0.25, -0.05 },
				FootL = { -0.78, -0.3, 0.1 },
			})
			local brace = pose({
				Torso = { 0, -0.25, -0.15, -0.3, 0, 0 },
				Head = { 0.3, 0, 0 },
				ArmR = { 2.6, 0, 0.35 },
				ArmL = { 1.5, 0, -0.9 },
				FootR = { 0.8, 0.4, 0.02 },
				FootL = { -0.8, -0.5, 0.22 },
			})
			actors.Kane = outer(stage, "Kane", {
				Keys = {
					{ 0, rest },
					{ T.KANE - 0.1, dip },
					{ T.KANE + 0.25, high },
					{ T.KANE + 0.6, pump },
					{ T.KANE + 0.9, high },
					{ T.KANE + 1.2, pump },
					{ T.KANE + 1.5, high },
					{ T.LIFT, high },
					{ T.GUST + 0.05, brace },
					{ 3.9, brace },
					{ 4.2, high },
					{ T.QUIET, rest },
					{ T.GO, rest },
					{ T.GO + 0.4, "KaneBig" },
					{ T.GO + 0.75, "KaneHunker" },
					{ 7.4, "KaneHunker" },
				},
				Spring = { 14, 0.68 },
				Looks = {
					{ 0, "Doc" },
					{ 0.35, window, 0.3 },
					{ 0.75, "Reyes", 0.25 },
					{ T.KANE, window, 0.25 },
					{ T.BELLS + 0.15, "Doc", 0.25 },
					{ T.GUST + 0.4, window, 0.35 },
					{ T.GATHER + 0.1, "Reyes", 0.25 },
					{ T.GO + 0.3, "Ahead", 0.3 },
				},
				Moods = {
					{ 0, "Glad" },
					{ 0.8, "Smirk" },
					{ T.KANE + 0.1, "Laugh" },
					{ T.GUST, "Effort" },
					{ 4.1, "Grin" },
					{ T.QUIET, "Glad" },
					{ T.GO + 0.3, "Determined" },
				},
				Laughs = { { T.KANE + 0.3, 1.3, 0.05 } },
			})

			-- Doc: his whole arm, up on his toes, until the fire lights and that falls on him too.
			local waveA = pose({
				Torso = { 0, 0, 0, 0.06, -0.1, 0.12 },
				Head = { 0.15, 0, 0 },
				ArmR = { 0.85, 0, -0.5 },
				ArmL = { 3.45, 0, -0.25 },
				FootR = { 0.5, 0.1, 0 },
				FootL = { -0.5, -0.1, 0 },
			})
			local waveB = pose({
				Torso = { 0, -0.02, 0, 0.02, 0.1, -0.14 },
				Head = { 0.15, 0, 0 },
				ArmR = { 0.85, 0, -0.5 },
				ArmL = { 2.1, 0, -0.45 },
				FootR = { 0.5, 0.1, 0 },
				FootL = { -0.5, -0.1, 0 },
			})
			-- Down on one knee, the other foot flat before him, his arm over his helmet.
			local cover = pose({
				Torso = { 0, -0.98, 0, -0.42, 0.12, -0.14 },
				Head = { -0.15, -0.3, -0.2 },
				ArmR = { 1.2, 0, -0.45 },
				ArmL = { 2.95, 0, 0.1 },
			})
			local peek = pose({
				Torso = { 0, -0.6, 0, -0.15, 0.1, -0.08 },
				Head = { 0.25, -0.1, 0 },
				ArmR = { 1.3, 0, -0.3 },
				ArmL = { 2.4, 0, 0.05 },
			})
			-- The stage's own two of his (Commander.POSES), his gun held a hand higher: its stock was in his thigh as
			-- he bends.
			local sky = pose({
				Torso = { 0, -0.3, 0.15, 0.02, 0.1, -0.08 },
				Head = { 0.3, 0, 0 },
				ArmR = { 1.3, 0, -0.35 },
				ArmL = { 2.6, 0, -0.3 },
				FootR = { 0.5, -0.35, 0.12 },
				FootL = { -0.5, 0.3, -0.05 },
			})
			local reach = pose({
				Torso = { 0, -0.3, -0.1, -0.26, -0.2, 0 },
				Head = { 0.12, 0.1, 0 },
				ArmR = { 1.3, 0, -0.35 },
				ArmL = { 1.75, 0, 0.05 },
				FootR = { 0.5, -0.4, 0.2 },
				FootL = { -0.5, 0.4, 0.04 },
			})
			actors.Doc = outer(stage, "Doc", {
				Keys = {
					{ 0, reach },
					{ T.DOC, waveA },
					{ T.DOC + 0.28, waveB },
					{ T.DOC + 0.56, waveA },
					{ T.DOC + 0.84, waveB },
					{ T.DOC + 1.12, waveA },
					{ T.BELLS + 0.15, sky },
					{ T.BELLS + 0.42, cover },
					{ 3.8, cover },
					{ 4.05, peek },
					{ 4.3, waveA },
					{ 4.58, waveB },
					{ 4.86, waveA },
					{ 5.1, sky },
					{ T.GATHER + 0.2, reach },
					{ T.GO + 0.3, reach },
					{ T.GO + 0.7, "Ready" },
					{ 7.4, "Ready" },
				},
				Spring = { 17, 0.72 },
				Feet = { { 0, false }, { T.BELLS + 0.2, Acts.KNEEL_R }, { 3.95, false } },
				Lift = {
					{ 0, 0 },
					{ T.DOC, 0 },
					{ T.DOC + 0.17, 0.4 },
					{ T.DOC + 0.34, 0 },
					{ T.DOC + 0.56, 0 },
					{ T.DOC + 0.73, 0.4 },
					{ T.DOC + 0.9, 0 },
					{ 7.9, 0 },
				},
				Looks = {
					{ 0, "Kane" },
					{ 0.45, window, 0.3 },
					{ T.BELLS + 0.35, "Kane", 0.2 },
					{ 3.95, window, 0.25 },
					{ T.GATHER + 0.2, "Reyes", 0.25 },
					{ T.GO + 0.45, "Ahead", 0.3 },
				},
				Hands = {
					{
						Arm = "L",
						On = "Doc.Helmet",
						Keys = { { T.BELLS + 0.1, 0 }, { T.BELLS + 0.35, 0.8 }, { 3.8, 0.8 }, { 4.05, 0 } },
					},
				},
				Moods = {
					{ 0, "Worried" },
					{ T.DOC - 0.2, "Glad" },
					{ T.DOC + 0.4, "Laugh" },
					{ T.BELLS + 0.1, "Scared" },
					{ 4.05, "Relieved" },
					{ 4.5, "Glad" },
				},
			})

			-- Mira: her rifle first. The sand gets to her before the news does; then she waves with what she has in her
			-- hands.
			local rifleUp = pose({
				Torso = { 0, 0.02, 0, 0.1, -0.15, -0.08 },
				Head = { 0.25, 0, 0 },
				ArmR = { 2.75, 0, 0.55 },
				ArmL = { 0.6, 0, -0.5 },
				FootR = { 0.5, -0.2, 0.05 },
				FootL = { -0.5, 0.25, 0 },
			})
			local rifleOver = pose({
				Torso = { 0, 0, 0, 0.06, 0.12, 0.1 },
				Head = { 0.25, 0, 0 },
				ArmR = { 2.75, 0, -0.25 },
				ArmL = { 0.8, 0, -0.6 },
				FootR = { 0.5, -0.2, 0.05 },
				FootL = { -0.5, 0.25, 0 },
			})
			local lean = pose({
				Torso = { 0, -0.2, -0.12, -0.28, 0.1, 0 },
				Head = { 0.2, 0, 0 },
				ArmR = { 1.1, 0, -0.35 },
				ArmL = { 1.7, 0, 0.1 },
				FootR = { 0.5, -0.5, 0.2 },
				FootL = { -0.5, 0.4, 0 },
			})
			actors.Mira = outer(stage, "Mira", {
				Keys = {
					{ 0, "InspectHigh" },
					{ 0.7, "InspectTilt" },
					{ 1.35, "Inspect" },
					{ T.MIRA - 0.1, "InspectHigh" },
					{ T.MIRA + 0.18, "MiraStartle" },
					{ T.MIRA + 0.45, "MiraHear" },
					{ T.MIRA + 0.75, rifleUp },
					{ T.MIRA + 1.05, rifleOver },
					{ T.GUST + 0.1, lean },
					{ 3.85, lean },
					{ 4.1, rifleUp },
					{ 4.4, rifleOver },
					{ 4.7, rifleUp },
					{ 5.1, "MiraHear" },
					{ T.GO + 0.4, "MiraHear" },
					{ T.GO + 0.85, "MiraAim" },
					{ 7.4, "MiraAim" },
				},
				Spring = { 16, 0.72 },
				Keep = { { 0, 0.8, 0.5 } },
				Gun = {
					{ BEFORE, CFrame.identity },
					{ 0.1 - LEAD, CFrame.Angles(math.rad(50), 0, 0), 0.5 },
					{ T.MIRA + 0.4, CFrame.identity, 0.35 },
					{ T.GUST - 0.1, CFrame.Angles(math.rad(60), 0, 0), 0.3 },
					{ 3.9, CFrame.identity, 0.3 },
					{ 4.8, CFrame.Angles(math.rad(75), 0, 0), 0.4 },
					{ T.GO + 0.55, CFrame.identity, 0.3 },
				},
				Looks = {
					{ 0, "Gun" },
					{ T.MIRA, "Kane", 0.15 },
					{ T.MIRA + 0.4, window, 0.2 },
					{ T.GO, "Reyes", 0.2 },
					{ T.GO + 0.55, "Ahead", 0.25 },
				},
				Moods = {
					{ 0, "Neutral" },
					{ T.MIRA, "Surprised" },
					{ T.MIRA + 0.55, "Grin" },
					{ T.GUST, "Effort" },
					{ 4, "Grin" },
					{ T.QUIET + 0.2, "Glad" },
					{ T.GO + 0.5, "Aim" },
				},
			})

			for i in stage.Leavers do
				local riding = pods.Riding(`L{i}`, BEFORE)
				actors[`L{i}`] = {
					Appears = BEFORE,
					Keys = { { 0, "Stand" } },
					Way = { { 0, Vector3.zero } },
					Mode = { { BEFORE, "Clip" } },
					Clips = { { BEFORE, "Seat", 1, i, 0 }, { T.LIFT, "Ride", 1, 0, 0.3 } },
					-- Out of the seat to the glass as they grow small.
					On = function(t: number): CFrame?
						local u = 0.7 * ease((t + LEAD) / 0.8) + 0.3 * ease((t - 2) / 1.2)
						local at = riding(t)
						return if at then at * CFrame.new(0, 0.3 * u, -0.85 * u) else nil
					end,
					Looks = {
						{ BEFORE, "Reyes" },
						{ 1.3, "Kane", 0.3 },
						{ 1.9, "Doc", 0.3 },
						{ 2.6, "Mira", 0.3 },
						{ 4, "Doc", 0.4 },
					},
					Hands = {
						{
							Arm = "L",
							On = function(_, actor)
								return actor.Body.Frame
									* Vector3.new(-1.05 + 0.5 * math.sin(pods.Last * 9), 1.75, -1.35)
							end,
							Keys = {
								{ -0.7, 0 },
								{ -0.35, 1 },
								{ 1.5, 1 },
								{ 2.1, 0.2 },
								{ 3.6, 0.2 },
								{ 3.9, 1 },
								{ 5.6, 1 },
								{ 6.4, 0 },
							},
						},
					},
					IsSmooth = true,
					Settle = Pods.Settle(0.3),
				}
			end
			return actors
		end,
		Setup = function(stage: any)
			-- Each gun turned from how its live body holds it, and back.
			table.insert(stage.Steps, function(t: number)
				for name in stage.Live do
					local actor = stage.Actors[name]
					local grip = if actor and actor.Gun then actor.Gun.Grip else nil
					if not grip then continue end
					local base = if actor.Spec.Gun then grip.C0 else actor.Gun.C0
					local was, now = stage.Grips[name], stage.GripOf(name)
					local taken, given = ease((t + LEAD) / TAKE), ease((t - LENGTH + GIVE) / GIVE)
					if was and taken < 1 then
						grip.C0 = was:Lerp(base, taken)
					elseif now and given > 0 then
						grip.C0 = base:Lerp(now, given)
					elseif not actor.Spec.Gun and grip.C0 ~= base then
						grip.C0 = base
					end
				end
			end)
			-- The sand off its fire: a front that runs out from under it and over them.
			local reach = SAND.From
			table.insert(stage.Steps, function(t: number, dt: number)
				if t < T.LIFT + 0.05 or reach > SAND.To then return end
				reach += SAND.Speed * dt
				for _ = 1, SAND.Puffs do
					local way = CFrame.Angles(0, stage.Random:NextNumber(-1, 1), 0) * DOOR
					Kit.Skid(stage, way * (reach + stage.Random:NextNumber(-1, 1)), way, 1.9 - reach * 0.03)
				end
			end)
			-- Each comes to a stand in the sand.
			for name, there in THERE do
				if not stage.From[name] or (stage.From[name].Position - AT[name]).Magnitude < NEAR then continue end
				stage.Cue(there - 0.06, function()
					Kit.Skid(stage, AT[name], AT[name] - stage.From[name].Position, 0.6)
				end)
			end
		end,
		Lines = { { T.GATHER - 0.05, 1, "Pod's away. Bravo, on the commander!", "Determined" } },
		Sounds = {
			{ 0.55, "SeeWaves", "Reyes" },
			{ 1.3, "SeeOffVoices", "Doc" },
			{ 3.2, "SeeGust", "Doc" },
			{ 5.28, "SeeTurn", "Reyes" },
		},
		-- Beside the seat of the first to go: the four through the glass, and small on the floor they left.
		Lens = function(t: number): (CFrame, number)
			local frame = pods.FrameOf("L1")
			local u = ease((t - 2.4) / 2.6)
			local eye = frame * Vector3.new(0.7, 5.9, -2.35):Lerp(Vector3.new(0.1, 6.9, -2.95), u)
			local down = ease((t - T.LIFT - 0.9) / 1.8)
			local gaze = DOOR * (13 - 2 * down) + Vector3.new(0, 3 - 3 * down, 0)
			return CFrame.lookAt(eye, gaze, frame.UpVector), 78 - 14 * u
		end,
		-- The pods are still on their way: whoever plays the scene lets them go on (Pods.Destroy, or theirs).
		Clear = function(stage: any)
			if pods and not stage.IsLeft then pods.Destroy() end
		end,
	}
end

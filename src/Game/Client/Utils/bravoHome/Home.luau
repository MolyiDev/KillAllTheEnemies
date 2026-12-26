-- The last players go home and Bravo's four go with them (PodController, in the lift-off's place): the last seconds of
-- the rest with the pods open, each of the four getting into theirs on their own tell (Bravo.md): the sky falls on Doc
-- once more and Kane has it, Mira's rifle goes ahead of her, Reyes counts them in and is the last; all of them off the
-- floor together, side by side in the air, and away. Told on one ground (PodCore.HomePods), its middle the stage's:
-- across to the lens's right, deep toward the pit. The stage hands it `Cast`, how many of the squad there are (1 to 4:
-- P1 is whoever watches), and `Labels`, the names on their pods.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local Acts = require(script.Parent.Acts)
local Kit = require(script.Parent.Kit)
local Pods = require(script.Parent.Pods)
local PodCore = require(ReplicatedStorage.Shared.Core.PodCore)
local TutorialCore = require(ReplicatedStorage.Shared.Core.TutorialCore)
local bravoOut = require(ReplicatedStorage.Shared.Utils.bravoOut)
local breakerTune = require(ReplicatedStorage.Shared.Utils.breakerTune)
local cameraPath = require(StarterPlayer.StarterPlayerScripts.GlobalClient.Utils.cameraPath)

local ease, curve = Acts.Curve.Ease, Acts.Curve.At
local Commander = Acts.Commander

-- Who does what when (seconds).
local T = table.freeze({
	DROP = 0.75,
	CAUGHT = 1.05,
	PAT = 2.0,
	DOC_IN = 2.75,
	SHOVE = 3.15,
	KANE_IN = 4.85,
	BUMP = 2.3,
	GRAB = 3.25,
	DIVE = 3.72,
	MIRA_SAT = 5.05,
	SETTLE = 4.5,
	BACK = 4.2,
	SALUTE = 6.05,
	REYES_IN = 7.4,
	SHUT = 7.45,
	LIFT = 9.2,
	CUT = 10.5,
	LET_GO = 14.6,
})
local ACCEL = 17
local BRAVO = bravoOut.NAMES
local SQUAD = table.freeze({ "P1", "P2", "P3", "P4" })

-- `across` to the lens's right, `deep` away from it.
local function S(across: number, deep: number, up: number?): Vector3
	return Vector3.new(deep, up or 0, across)
end

-- Where each stands (PodCore's, told from the stage's middle).
local STANDS: { [string]: CFrame } = {}
local squadPods, bravoPods = PodCore.HomePods(PodCore.HOME_MAP, #SQUAD)
for i, frame in squadPods or {} do
	STANDS[SQUAD[i]] = frame - PodCore.HOME_AT
end
for who, frame in bravoPods or {} do
	STANDS[BRAVO[who]] = frame - PodCore.HOME_AT
end

return function(): any
	local pose = Acts.Pose
	-- Side by side in the air, off the player's own pod: across, up, deep. And how late each comes up alongside.
	local FLIGHT = {
		P1 = { 0, 0, 0, 0 },
		Reyes = { 10.4, 0.5, 1.6, -0.2 },
		Kane = { 20.8, -0.5, 2.2, 0.1 },
		Doc = { 31.2, 0.7, 1.6, 0.7 },
		Mira = { 41.4, -0.3, -0.6, 1.3 },
		P2 = { 4.5, 6, 14, 1.2 },
		P3 = { 25.5, 7, 16, 1.6 },
		P4 = { 38, 6.4, 14, 2 },
	}
	local pods: Pods.TField
	local function climbAt(t: number): number
		-- Hard off the floor, steady while the lens rides along, and away again as it lets go.
		local climb = math.max(math.min(t, T.CUT) - T.LIFT - 0.4, 0)
		local on, away = math.max(t - T.CUT, 0), math.max(t - T.LET_GO, 0)
		return 0.5 * ACCEL * climb * climb + ACCEL * climb * on + 0.5 * 4 * on * on + 0.5 * 46 * away * away
	end
	-- The way they go once up: over and away into the evening.
	local function wayAt(t: number): Vector3
		local on = math.max(t - T.LET_GO + 0.6, 0)
		return S(0, 14 * on * on, climbAt(t))
	end

	local function visorOfDoc(t: number): number
		-- It lets go, is caught (gives under the weight, comes back up), held, then thrown up.
		if t < T.DROP then return 1 end
		if t < T.CAUGHT then return 1 - 0.53 * ((t - T.DROP) / (T.CAUGHT - T.DROP)) ^ 2 end
		if t < T.SHOVE then
			local since = t - T.CAUGHT
			return 0.505 - 0.035 * math.cos(since * 13) * math.exp(-since * 5)
		end
		local since = t - T.SHOVE
		return 1 - 0.495 * math.exp(-since * 7) * math.cos(since * 9)
	end

	local SHUTS = {
		P1 = T.SHUT + 0.2,
		P2 = T.SHUT + 0.05,
		P3 = T.SHUT + 0.5,
		P4 = T.SHUT + 0.95,
		Kane = T.SHUT + 0.4,
		Doc = T.SHUT + 0.65,
		Mira = T.SHUT + 0.9,
		Reyes = T.SHUT + 1.45,
	}
	local GREENS = {
		P1 = -1,
		P2 = -1,
		P3 = -1,
		P4 = 1,
		Doc = T.DOC_IN + 2.1,
		Kane = T.KANE_IN + 1.9,
		Mira = T.MIRA_SAT + 0.2,
		Reyes = T.REYES_IN + 1.6,
	}

	local function build(stage: any)
		local names = { "P1", "Reyes", "Kane", "Doc", "Mira" }
		for i = 2, stage.Cast do
			table.insert(names, SQUAD[i])
		end
		local list: { Pods.TSpec } = {}
		for i, name in names do
			local flight = FLIGHT[name]
			table.insert(list, {
				Name = name,
				Rest = STANDS[name],
				Label = stage.Labels[name] or string.upper(name),
				Shut = SHUTS[name],
				Green = GREENS[name],
				Lit = 4,
				Lift = T.LIFT + (i - 1) * 0.06,
				Accel = ACCEL,
				Bells = 0.75,
				Lamp = 3,
				Visor = if name == "Doc" then visorOfDoc else nil,
				Feel = function(_: Vector3, strength: number)
					stage.Shake(strength * 1.6, 0.6)
				end,
				Fly = function(t: number): CFrame?
					if t < T.CUT then return nil end
					local up = if name == "P1" then 0 else 1 - ease((t - T.CUT - flight[4]) / 1.3)
					local bob = math.sin(t * 1.7 + i * 2.1) * 0.35
					local way = wayAt(t)
					local lean = 0.62 * ease((t - T.LET_GO + 0.5) / 1.8)
					local at = way + S(flight[1], flight[3], flight[2] - 9 * up + bob)
					return CFrame.new(at)
						* CFrame.Angles(0, 0, -lean)
						* CFrame.Angles(0, math.pi / 2 + -0.3 * (flight[1] - 18) / 23, 0)
				end,
			})
		end
		pods = Pods.New(stage, list, stage.Made)
	end

	-- Sat in it: the gun upright by the right knee, its hand on it.
	local UPRIGHT = CFrame.Angles(math.rad(88), 0, 0)
	local actors: { [string]: any } = {}
	-- Up there Bravo's four lean out of their seats to the glass, Kane furthest: near it a face is seen.
	local LEANS = { Reyes = { 0.4, 0.45 }, Kane = { 0.95, 0.75, 0.45 }, Mira = { 0.45, 0.45 }, Doc = { 0.3, 0.3 } }
	local function rider(name: string, spec: any)
		local riding, lean = pods.Riding(name, spec.In), LEANS[name]
		spec.On = if lean
			then function(t)
				local at = riding(t)
				if not at or t < T.CUT - 0.5 then return at end
				local u = ease((t - T.CUT + 0.4) / 1.2) * (1 - ease((t - T.LET_GO - 0.4) / 0.8))
				return at * CFrame.new((lean[3] or 0) * u, lean[1] * u, -lean[2] * u)
			end
			else riding
		return spec
	end

	-- A joint's Transform reaches its part a frame after the root: a root put on the seat as its clip begins shows the
	-- body sat there for that frame. So it waits on the seat from the first frame (Commander.Anchor), the body carried
	-- from there, until it is let go at `untilAt`.
	local function waiting(name: string, untilAt: number)
		local spec = actors[name]
		local on, isHeld = spec.On, false
		spec.On = function(t, stage, actor)
			if t < untilAt and not isHeld then
				isHeld = true
				Commander.Anchor(actor.Body, PodCore.SeatRoot(pods.Rest(name)))
			elseif t >= untilAt and isHeld then
				isHeld = false
				actor.Body.Anchor = nil
			end
			return on(t, stage, actor)
		end
	end

	local function players(stage: any)
		for i = 1, stage.Cast do
			local name = SQUAD[i]
			actors[name] = rider(name, {
				In = -1,
				Keys = { { 0, "Stand" } },
				Way = { { 0, STANDS[name].Position } },
				Turn = { { 0, 0 } },
				Mode = { { -1, "Clip" } },
				Clips = if name == "P4"
					then { { 0, "GetIn", 1, 1.7, 0 }, { 1.55, "Seat", 1, 0, 0.12 }, { T.LIFT, "Ride", 1, 0, 0.3 } }
					else { { 0, "Seat", 1, i, 0 }, { T.LIFT, "Ride", 1, 0, 0.3 } },
				Looks = if name == "P1"
					then {
						{ 0, "Kane" },
						{ 2.4, "Mira", 0.4 },
						{ 4.6, "Reyes", 0.4 },
						{ T.CUT, "Lens", 0.1 },
						{ T.CUT + 0.2, "Reyes", 0.45 },
						{ T.CUT + 1.4, "Kane", 0.5 },
						{ T.LET_GO, "Ahead", 0.6 },
					}
					else { { 0, "Reyes" }, { T.CUT, "Kane", 0.3 } },
				Hands = {
					{
						Arm = "R",
						On = pods.OnBody(0.62, 2.0, -0.75),
						Keys = {
							{ T.SALUTE + 0.25, 0 },
							{ T.SALUTE + 0.5, 1 },
							{ T.SALUTE + 0.95, 1 },
							{ T.SALUTE + 1.25, 0 },
						},
					},
				},
			})
		end
	end

	local function key(at: number, eye: Vector3, look: Vector3, fov: number): cameraPath.TKey
		return { Time = at, Eye = eye, Look = look, Fov = fov, Roll = 0 }
	end
	local keys = {
		key(0, S(1.5, -11, 3.0), S(10.8, 2, 4.3), 50),
		key(1.5, S(1.8, -9.5, 3.1), S(11.4, 2, 4.4), 47),
		key(2.5, S(3.6, -13.5, 3.1), S(14.8, 0, 4.0), 52),
		key(3.5, S(2, -20, 3.0), S(9.4, -1, 4.0), 55),
		key(4.2, S(0, -20, 3.0), S(6.5, -1, 4.2), 53),
		key(4.8, S(-5.8, -16.4, 3.6), S(-3.2, 2, 4.4), 48),
		key(5.45, S(-6.6, -15.2, 3.7), S(-3.2, 2, 4.4), 46),
		key(6.15, S(-11.4, -9.6, 3.6), S(-1.9, -3, 4.2), 50),
		key(6.5, S(-11.8, -10.2, 3.5), S(-2.6, -2.6, 4.2), 51),
		key(7.6, S(-9.5, -24.5, 2.3), S(-4, 2, 5.4), 54),
		key(9.0, S(-7, -30, 1.5), S(0.5, 4, 7), 58),
		key(9.8, S(-6.4, -30.5, 1.4), S(1, 4, 10), 59),
		key(10.6, S(-6, -31, 1.4), S(1, 4, 19), 60),
	}
	local path, follow = cameraPath.new({ keys }), cameraPath.From(keys[1].Eye, keys[1].Look, keys[1].Fov, 0)

	-- Beside the commander's window, along Bravo's as each comes up, back until all are seen: off the pods' own climb.
	local fly = {
		{ T.CUT, S(4.2, -11.5, 6.3) },
		{ T.CUT + 0.55, S(5.6, -12, 6.3) },
		{ T.CUT + 1.3, S(11.5, -12.5, 6.2) },
		{ T.CUT + 2.1, S(20, -12.8, 6) },
		{ T.CUT + 2.7, S(27.5, -15, 6) },
		{ T.CUT + 3.15, S(27, -23, 5.7) },
		{ T.CUT + 3.75, S(20.7, -34, 5) },
		{ 17, S(20.7, -39, 5) },
	}
	local gaze = {
		{ T.CUT, S(1.9, 0, 5.6) },
		{ T.CUT + 0.55, S(4.4, 0, 5.6) },
		{ T.CUT + 1.3, S(14, 1, 5.5) },
		{ T.CUT + 2.1, S(24.5, 1, 5.5) },
		{ T.CUT + 2.7, S(33, 0, 5.4) },
		{ T.CUT + 3.15, S(28.5, 0, 5.2) },
		{ T.CUT + 3.75, S(20.7, 2, 5) },
		{ 17, S(20.7, 2, 5) },
	}

	return {
		Length = PodCore.HOME_SECONDS,
		Order = { "Kane", "Doc", "Reyes", "Mira", "P1" },
		Actors = function(stage: any)
			build(stage)
			local on, rest = pods.On, pods.Rest
			local function into(name)
				return Acts.YawTo(on(name, 0, -6.6), rest(name).Position)
			end
			local function out(name)
				return into(name) + math.pi
			end

			-- ---------------- Kane: by Doc's door as its visor lets go; it lands on his fist
			local held = on("Doc", 3.5, -6.9)
			local kaneFoot = on("Kane", 0, -6.6)
			local caught = pose({
				Torso = { 0, -0.32, 0, 0.02, 0, -0.1 },
				Head = { 0.2, 0, 0 },
				ArmR = { 0.35, 0, 0.7 },
				ArmL = { 3.0, 0, 0.05 },
				LegR = { -0.3, 0, 0.3 },
				LegL = { 0.3, 0, -0.3 },
			})
			local roof = pose({
				Torso = { 0, -0.02, 0, 0.1, 0, -0.06 },
				Head = { 0.1, 0, 0 },
				ArmR = { 0.3, 0, 0.55 },
				ArmL = { 3.05, 0, 0.05 },
				LegR = { -0.1, 0, 0.26 },
				LegL = { 0.1, 0, -0.26 },
			})
			local please = pose({
				Torso = { 0, -0.12, -0.05, -0.22, 0.12, -0.08 },
				Head = { 0.1, 0, 0.08 },
				ArmR = { 1.15, 0, 1.0 },
				ArmL = { 3.1, 0, 0.05 },
				LegR = { -0.1, 0, 0.26 },
				LegL = { 0.1, 0, -0.26 },
			})
			local shove = pose({
				Torso = { 0, 0.05, -0.1, 0.12, -0.25, -0.1 },
				Head = { 0.35, 0, 0 },
				ArmR = { 0.1, 0, 0.5 },
				ArmL = { 3.1, 0, -0.1 },
				LegR = { -0.25, 0, 0.2 },
				LegL = { 0.3, 0, -0.2 },
			})
			actors.Kane = rider("Kane", {
				In = T.KANE_IN,
				Settle = Pods.Settle(0.3),
				Keys = {
					{ 0, "Stand" },
					{ 0.45, "KaneBig" },
					{
						T.DROP + 0.1,
						pose({
							Torso = { 0, 0, 0, 0.15, 0, 0 },
							Head = { 0.4, 0, 0 },
							ArmR = { 0.4, 0, 0.6 },
							ArmL = { 2.3, 0, 0 },
						}),
					},
					{ T.CAUGHT + 0.02, caught },
					{ T.CAUGHT + 0.45, roof },
					{ 1.9, please },
					{ 2.35, please },
					{ 2.75, roof },
					{ T.SHOVE, caught },
					{ T.SHOVE + 0.18, shove },
					{ T.SHOVE + 0.6, "KaneLaugh" },
					{ 4.2, "Stand" },
				},
				Spring = { 15, 0.72 },
				Way = {
					{ 0, on("Doc", 6.5, -10.5) },
					{ 0.65, held },
					{ T.SHOVE + 0.45, held },
					{ 4.0, held:Lerp(kaneFoot, 0.35) + S(-0.6, -1.6) },
					{ T.KANE_IN, kaneFoot },
					{ T.KANE_IN + 0.5, on("Kane", 0, -4.4) },
				},
				Turn = {
					{ 0, Acts.YawTo(on("Doc", 6.5, -10.5), held) },
					{ 0.35, Acts.YawTo(on("Doc", 6.5, -10.5), held) },
					{ 0.75, out("Doc") },
					{ T.SHOVE + 0.2, out("Doc") },
					{ T.SHOVE + 0.75, Acts.YawTo(held, kaneFoot) },
					{ 4.3, Acts.YawTo(held, kaneFoot) },
					{ T.KANE_IN, into("Kane") },
				},
				Mode = { { 0, "Jog" }, { 0.6, "Stand" }, { T.SHOVE + 0.45, "Board" }, { T.KANE_IN, "Clip" } },
				Clips = {
					{ T.KANE_IN, "GetIn", 1.6, 0.3, 0.25 },
					{ T.KANE_IN + 1.85, "Seat", 1, 0.6, 0.15 },
					{ T.LIFT, "Ride", 1, 0, 0.3 },
				},
				Looks = {
					{ 0, "Doc" },
					{
						T.DROP,
						function()
							return rest("Doc") * Pods.VisorTip(visorOfDoc(pods.Last), 1.9)
						end,
						0.12,
					},
					{ T.CAUGHT + 0.35, "Doc", 0.25 },
					{ T.SHOVE + 0.5, "Mira", 0.3 },
					{ 4.4, "Ahead", 0.4 },
					{ T.KANE_IN, nil },
					{ T.KANE_IN + 1.6, "Reyes", 0.4 },
					{ T.CUT, "P1", 0.1 },
					{ T.LET_GO, "Ahead", 0.5 },
				},
				Hands = {
					{
						Arm = "L",
						On = function()
							return rest("Doc") * Pods.VisorTip(visorOfDoc(pods.Last), 1.95)
						end,
						Keys = { { T.CAUGHT - 0.12, 0 }, { T.CAUGHT, 1 }, { T.SHOVE + 0.02, 1 }, { T.SHOVE + 0.2, 0 } },
					},
					-- In the air: the whole arm, big.
					{
						Arm = "L",
						On = function(_, actor)
							-- From over his helmet right out to the side, about the shoulder.
							local angle = 0.42 + 0.36 * math.sin(pods.Last * 10.5)
							return actor.Body.Frame
								* Vector3.new(-1 - 1.95 * math.sin(angle), 0.5 + 1.95 * math.cos(angle), -0.45)
						end,
						Keys = { { T.CUT - 0.4, 0 }, { T.CUT - 0.1, 1 }, { T.LET_GO + 0.8, 1 }, { T.LET_GO + 1.3, 0 } },
					},
				},
				Gun = { { 0, CFrame.identity }, { T.KANE_IN + 0.9, UPRIGHT, 0.6 } },
				Moods = {
					{ 0, "Smirk" },
					{ T.DROP, "Effort" },
					{ T.CAUGHT + 0.5, "Grin" },
					{ T.SHOVE + 0.3, "Laugh" },
					{ 5, "Glad" },
					{ T.CUT - 0.1, "Laugh" },
				},
				Laughs = { { T.SHOVE + 0.4, 0.9, 0.07 } },
			})

			-- ---------------- Doc: the sky falls on him once more, and this time a friend has it
			local docFrom, docStop, docBy, docFoot =
				on("Doc", -5.5, -15.5), on("Doc", -1.4, -9.6), on("Doc", 0.45, -8.3), on("Doc", 0, -6.6)
			local pat = pose({
				Torso = { 0, -0.12, -0.1, -0.12, 0.1, 0 },
				Head = { 0.2, 0.2, 0 },
				ArmR = { 1.3, 0, -0.3 },
				ArmL = { 1.5, 0, -0.3 },
				FootR = { 0.48, -0.3, 0.1 },
				FootL = { -0.48, 0.3, 0 },
			})
			local cover = pose({
				Torso = { 0, -0.36, 0.05, -0.4, 0.2, -0.2 },
				Head = { -0.25, -0.4, -0.25 },
				ArmR = { 1.3, 0, -0.3 },
				ArmL = { 2.95, 0, 0.1 },
				FootR = { 0.5, -0.45, 0.2 },
				FootL = { -0.5, 0.4, 0 },
			})
			local peek = pose({
				Torso = { 0, -0.3, 0, -0.26, 0.1, -0.08 },
				Head = { 0.05, -0.1, 0 },
				ArmR = { 1.3, 0, -0.3 },
				ArmL = { 2.4, 0, 0.1 },
				FootR = { 0.5, -0.4, 0.18 },
				FootL = { -0.48, 0.35, 0 },
			})
			local under = pose({
				Torso = { 0, -0.38, -0.1, -0.52, 0.1, -0.1 },
				Head = { -0.1, 0.1, -0.1 },
				ArmR = { 1.7, 0, -0.3 },
				ArmL = { 2.95, 0, 0.1 },
				LegR = { 0.3, 0, 0.1 },
				LegL = { -0.3, 0, -0.1 },
			})
			-- His own helmet, where it was a frame ago: as his root is put on the seat, his parts are told from a root
			-- they have not been worked out on.
			local helmet = function(_, actor)
				return (actor.HeadWas or CFrame.new(docBy + Vector3.new(0, 4.5, 0))) * Vector3.new(0, 0.75, 0)
			end
			table.insert(stage.Steps, function()
				stage.Actors.Doc.HeadWas = Commander.PartNow(stage.Actors.Doc.Body, 2)
			end)
			actors.Doc = rider("Doc", {
				In = T.DOC_IN,
				Settle = Pods.Settle(0.3, { { T.DOC_IN - 0.349, 0.3 }, { T.DOC_IN + 0.501, 0.45 } }),
				Keys = {
					{ 0, "DocReach" },
					{ T.DROP + 0.1, "DocSky" },
					{ T.CAUGHT + 0.12, cover },
					{ T.CAUGHT + 0.45, peek },
					{ T.PAT - 0.1, pat },
					{ T.PAT + 0.25, pat },
					{ T.DOC_IN - 0.15, under },
					{ T.DOC_IN + 0.3, under },
				},
				Spring = { 16, 0.75 },
				Way = {
					{ 0, docFrom },
					{ 0.85, docStop },
					{ 1.55, docStop },
					{ T.PAT, docBy },
					{ T.PAT + 0.3, docBy },
					{ T.DOC_IN, docFoot },
					{ T.DOC_IN + 0.6, on("Doc", 0, -4.4) },
				},
				Turn = {
					{ 0, Acts.YawTo(docFrom, docStop) },
					{ 1.4, into("Doc") },
					{ T.PAT, into("Doc") + 0.35 },
					{ T.DOC_IN, into("Doc") },
				},
				Mode = { { 0, "Jog" }, { 0.8, "Stand" }, { T.DOC_IN, "Clip" } },
				Keep = { { 0, 1, 0.3 } },
				Clips = {
					{ T.DOC_IN, "GetIn", 1.4, 0.3, 0.3 },
					{ T.DOC_IN + 2.1, "Seat", 1, 0, 0.15 },
					{ T.LIFT, "Ride", 1, 0, 0.3 },
				},
				Looks = {
					{ 0, "Kane" },
					{
						T.DROP + 0.05,
						function()
							return rest("Doc") * Pods.VisorTip(visorOfDoc(pods.Last), 0)
						end,
						0.15,
					},
					{ T.CAUGHT + 0.5, "Kane", 0.25 },
					{ T.DOC_IN, nil },
					{ T.DOC_IN + 2, "Kane", 0.4 },
					{ 7.2, "Reyes", 0.4 },
					{
						T.LIFT - 0.4,
						function()
							return pods.FrameOf("Doc") * Vector3.new(0, 9, -3)
						end,
						0.3,
					},
					{ T.CUT + 0.8, "Kane", 0.4 },
					{ T.LET_GO, "Ahead", 0.5 },
				},
				Hands = {
					{
						Arm = "L",
						On = "Kane.Chest",
						Keys = {
							{ T.PAT - 0.35, 0 },
							{ T.PAT - 0.1, 1 },
							{ T.PAT + 0.02, 0.8 },
							{ T.PAT + 0.14, 1 },
							{ T.PAT + 0.4, 0 },
						},
					},
					{
						Arm = "L",
						On = helmet,
						Keys = {
							{ T.DOC_IN - 0.35, 0 },
							{ T.DOC_IN - 0.349, 1 },
							{ T.DOC_IN + 0.5, 1 },
							{ T.DOC_IN + 0.501, 0 },
						},
					},
				},
				Gun = {
					{ 0, CFrame.identity },
					{ 0.9, CFrame.Angles(0.6, 0, 0), 0.4 },
					{ T.DOC_IN + 0.8, UPRIGHT, 0.6 },
				},
				Moods = {
					{ 0, "Worried" },
					{ T.DROP + 0.05, "Scared" },
					{ T.CAUGHT + 0.5, "Relieved" },
					{ T.PAT, "Glad" },
					{ T.LIFT - 0.5, "Worried" },
					{ T.CUT + 0.9, "Relieved" },
					{ T.CUT + 1.75, "Glad" },
					{ T.CUT + 2.5, "Laugh" },
				},
			})

			-- ---------------- Mira: her eyes on the rifle, so the door's post finds it first
			local onRamp, door = on("Mira", 0.2, -7.6), on("Mira", 0.35, -6.2)
			local dive = pose({
				Torso = { 0, 0, 0, 0, 0, 0 },
				Head = { 0.6, 0, 0 },
				ArmR = { 2.9, 0, 0.1 },
				ArmL = { 2.7, 0, -0.1 },
				LegR = { -0.25, 0, 0.12 },
				LegL = { 0.2, 0, -0.12 },
			})
			-- Her tell's line (MiraChase) over legs that run, then down on one knee for it, the other foot flat before
			-- her.
			local after = pose({
				Torso = { 0, -0.4, -0.3, -0.45, 0.4, -0.1 },
				Head = { 0.4, -0.3, 0 },
				ArmR = { 2.2, 0, 0.25 },
				ArmL = { -0.8, 0, -0.12 },
				FootR = { 0.45, 0.45, 0 },
				FootL = { -0.45, -0.6, 0.3 },
			})
			local grab = pose({
				Torso = { 0, -1.02, -0.25, -0.85, 0.35, -0.1 },
				Head = { -0.1, 0, 0 },
				ArmR = { 1.0, 0, 0.1 },
				ArmL = { 0.5, 0, -0.5 },
			})
			local rifleAt = function(_, actor)
				return if actor.Gun.Free then actor.Gun.Free.Frame.Position else Acts.Point(stage, actor, "Gun")
			end
			actors.Mira = rider("Mira", {
				In = T.DIVE,
				Keys = {
					{ 0, "Inspect" },
					{ 0.8, "InspectHigh" },
					{ 1.6, "InspectTilt" },
					{ T.BUMP - 0.1, "Inspect" },
					{ T.BUMP + 0.18, "MiraStartle" },
					{ T.BUMP + 0.5, after },
					{ T.GRAB - 0.05, grab },
					{ T.GRAB + 0.1, grab },
					{ T.GRAB + 0.35, "MiraLift" },
					{ T.DIVE, dive },
					{ T.MIRA_SAT + 1, dive },
				},
				Spring = { 17, 0.75 },
				Feet = { { 0, false }, { T.GRAB - 0.32, Acts.KNEEL_R }, { T.GRAB + 0.14, false } },
				Way = {
					{ 0, onRamp },
					{ T.BUMP - 0.3, door },
					{ T.BUMP + 0.12, on("Mira", 0.5, -6.9) },
					{ T.BUMP + 0.45, on("Mira", 0.3, -8.2) },
					{ T.GRAB - 0.08, on("Mira", -1, -10.9) },
					{ T.GRAB + 0.12, on("Mira", -1, -10.9) },
					{ T.DIVE, on("Mira", -0.1, -8.3) },
					{ T.DIVE + 0.21, on("Mira", 0.05, -6.4) },
				},
				Settle = Pods.Settle(0.3, { { T.DIVE - 0.019, 0.25 }, { T.MIRA_SAT - 0.349, 0.35 } }, function(t)
					return if t > T.GRAB and t < T.MIRA_SAT + 0.4 then actors.Mira.Rifle().Position else nil
				end),
				Turn = {
					{ 0, into("Mira") + 0.25 },
					{ T.BUMP + 0.1, into("Mira") },
					{ T.BUMP + 0.45, out("Mira") },
					{ T.GRAB + 0.03, out("Mira") },
					{ T.DIVE, into("Mira") + 0.001 },
				},
				Mode = { { 0, "Stand" }, { T.DIVE, "Air", 0.18 }, { T.SETTLE, "Clip" } },
				Clips = { { T.SETTLE, "Seat", 1, 0, 0.45 }, { T.LIFT, "Ride", 0.9, 0, 0.3 } },
				Looks = {
					{ 0, "Gun" },
					{ T.BUMP + 0.05, rifleAt, 0.12 },
					{ T.GRAB + 0.3, "Gun", 0.2 },
					{ T.GRAB + 0.5, "Reyes", 0.15 },
					{ T.DIVE, nil },
					{ T.MIRA_SAT + 0.2, "Gun", 0.4 },
					{ T.CUT + 2.1, "Kane", 0.35 },
					{ T.CUT + 2.7, "Lens", 0.35 },
					{ T.LET_GO + 0.6, "Gun", 0.4 },
				},
				Gun = {
					{ 0, CFrame.identity },
					{ T.GRAB, CFrame.Angles(0, math.rad(66), 0) * CFrame.Angles(math.rad(48), 0, 0), 0.01 },
				},
				Moods = {
					{ 0, "Neutral" },
					{ T.BUMP + 0.02, "Surprised" },
					{ T.GRAB + 0.1, "Relieved" },
					{ T.GRAB + 0.45, "Surprised" },
					{ T.DIVE, "Effort" },
					{ T.MIRA_SAT + 0.1, "Glad" },
					{ T.CUT + 2.3, "Grin" },
				},
			})
			-- Her rifle goes its own way from the knock to the seat, and her hands go to it: nothing it passes is hers.
			-- Told as (its grip, where its muzzle points, its top).
			local function lies(at: Vector3, muzzle: Vector3, top: Vector3): CFrame
				local back = -muzzle.Unit
				local side = top:Cross(back).Unit
				return CFrame.fromMatrix(at, side, back:Cross(side), back)
			end
			-- Knocked back past her right shoulder (the pod's frame): off the post in two frames, flat round as it
			-- flies, on the sand, once up off it.
			local SPUN = {
				{ T.BUMP, Vector3.new(0.38, -0.29, 0.88) },
				{ T.BUMP + 0.15, Vector3.new(0.02, 0.14, 1) },
				{ T.BUMP + 0.35, Vector3.new(-0.7, 0.16, 0.7) },
				{ T.BUMP + 0.55, Vector3.new(-1, 0, 0.02) },
				{ T.BUMP + 0.73, Vector3.new(-0.95, -0.12, -0.25) },
				{ T.BUMP + 0.85, Vector3.new(-0.95, 0.2, -0.3) },
				{ T.BUMP + 1.05, Vector3.new(-0.93, 0.05, -0.35) },
			}
			local ROLLED = {
				{ T.BUMP, Vector3.new(0.03, 0.95, 0.31) },
				{ T.BUMP + 0.2, Vector3.new(0, 1, -0.1) },
				{ T.BUMP + 0.5, Vector3.new(0, 0.7, -0.7) },
				{ T.BUMP + 0.73, Vector3.new(-0.1, 0.4, -0.9) },
				{ T.BUMP + 1.05, Vector3.new(-0.25, 0.6, -0.75) },
			}
			local LANDS = 0.695
			local function thrown(t: number): CFrame
				local since = math.max(t - T.BUMP, 0)
				local h = since - 0.035 * (1 - math.exp(-since / 0.035))
				local at = Vector3.new(-0.46 - 0.55 * h, 3 + 21 * h - 35.5 * h * h, -5.06 - 10.8 * h)
				if h > LANDS then
					local up = h - LANDS
					at = Vector3.new(
						-0.842 - 0.3 * up,
						0.45 + math.max(9.6 * up - 35.5 * up * up, 0),
						-12.566 - 2.3 * up
					)
				end
				return rest("Mira") * lies(at, curve(SPUN, t), curve(ROLLED, t))
			end
			-- In her hands (her own root's frame): up off the sand, before her chest as she turns, out ahead of her
			-- through the door, its muzzle up as she lands, round into her lap.
			local G, V, M = T.GRAB, T.DIVE, T.MIRA_SAT
			local CARRIED = {
				{ G, Vector3.new(0.15, -2.15, -1.8), Vector3.new(-0.93, 0.05, -0.35), Vector3.new(-0.25, 0.6, -0.75) },
				{
					G + 0.17,
					Vector3.new(0.85, -1.2, -1.62),
					Vector3.new(-0.75, 0.45, -0.5),
					Vector3.new(0.3, 0.7, -0.6),
				},
				{ V - 0.1, Vector3.new(1.05, 0, -1.58), Vector3.new(-0.67, 0.62, -0.4), Vector3.new(0.7, 0.66, -0.2) },
				{ V + 0.06, Vector3.new(1.05, 1.2, -1.2), Vector3.new(-0.55, 0.8, -0.25), Vector3.new(0.75, 0.6, 0.1) },
				{ V + 0.23, Vector3.new(1.0, 1.95, -0.6), Vector3.new(-0.35, 0.93, 0.1), Vector3.new(0.5, 0.1, 0.85) },
				{ V + 0.43, Vector3.new(1.15, 1.75, -0.6), Vector3.new(0.05, 0.5, 0.86), Vector3.new(0.2, -0.86, 0.5) },
				{ V + 0.73, Vector3.new(1.35, 0.9, -1.0), Vector3.new(-0.1, 0.9, 0.4), Vector3.new(0.5, -0.35, 0.8) },
				{ M - 0.3, Vector3.new(1.2, 0.1, -1.4), Vector3.new(-0.4, 0.85, -0.3), Vector3.new(0.85, 0.3, 0.3) },
				{ M, Vector3.new(1.0, -0.15, -1.45), Vector3.new(-0.67, 0.655, -0.355), Vector3.new(0.74, 0.64, -0.2) },
				{ 9, Vector3.new(1.0, -0.15, -1.45), Vector3.new(-0.67, 0.655, -0.355), Vector3.new(0.74, 0.64, -0.2) },
			}
			local grips, muzzles, tops = {}, {}, {}
			for i, at in CARRIED do
				grips[i], muzzles[i], tops[i] = { at[1], at[2] }, { at[1], at[3] }, { at[1], at[4] }
			end
			local rifle = CFrame.identity
			actors.Mira.Rifle = function()
				return rifle
			end
			local function rifleOf(t: number, root: CFrame): CFrame
				local inHands = root * lies(curve(grips, t), curve(muzzles, t), curve(tops, t))
				local share = ease((t - G + 0.05) / 0.2)
				return if share <= 0 then thrown(t) elseif share >= 1 then inHands else thrown(t):Lerp(inHands, share)
			end
			local LET = M + 0.4
			actors.Mira.Hands = {
				{
					Arm = "R",
					On = function()
						return rifle.Position
					end,
					Keys = { { G - 0.25, 0 }, { G - 0.03, 1 }, { LET, 1 }, { LET + 0.001, 0 } },
				},
				{ Arm = "R", On = pods.OnBody(1.0, -0.15, -1.45), Keys = { { LET, 0 }, { LET + 0.001, 1 } } },
				{
					Arm = "L",
					On = function()
						return rifle * Vector3.new(0, 0.2, -1.98)
					end,
					Keys = {
						{ G + 0.1, 0 },
						{ G + 0.42, 1 },
						{ V - 0.02, 1 },
						{ V - 0.019, 0 },
						{ M - 0.35, 0 },
						{ M - 0.349, 1 },
						{ LET, 1 },
						{ LET + 0.001, 0 },
					},
				},
				{ Arm = "L", On = "Fore", Keys = { { LET, 0 }, { LET + 0.001, 1 } } },
			}
			-- The dive: off the ramp's foot flat out through the door, her chest on the cushion, then up and round into
			-- the seat: one curve (the pod's frame; pitch, yaw, roll).
			local seatOf = actors.Mira.On
			local FLOWN = {
				{ G + 0.12, Vector3.new(-1, 3, -10.9) },
				{ V, Vector3.new(-0.1, 3, -8.3) },
				{ V + 0.21, Vector3.new(0.05, 4.1, -6.4) },
				{ V + 0.46, Vector3.new(0, 3.75, -3.1) },
				{ V + 0.73, Vector3.new(0.05, 3.75, -2.0) },
				{ M - 0.3, Vector3.new(0.08, 3.65, -1.05) },
				{ M, Vector3.new(0, 3.5, -0.4) },
				{ M + 0.2, Vector3.new(0, 3.5, -0.4) },
			}
			local TIPPED = {
				{ G + 0.12, Vector3.new(0, math.pi, 0) },
				{ V, Vector3.new(0, math.pi, 0) },
				{ V + 0.21, Vector3.new(-1.0, math.pi, 0) },
				{ V + 0.46, Vector3.new(-1.4, math.pi, 0) },
				{ V + 0.73, Vector3.new(-1.0, math.pi * 0.72, 0.15) },
				{ M - 0.3, Vector3.new(-0.4, math.pi * 0.3, 0.12) },
				{ M, Vector3.zero },
				{ M + 0.2, Vector3.zero },
			}
			actors.Mira.On = function(t, stage_, actor)
				local at
				if t < V then
					at = Acts.FrameAt(stage_, { Spec = { Way = actors.Mira.Way }, Turns = actor.Turns }, t)
				elseif t < M + 0.2 then
					pods.Step(t)
					local tip = curve(TIPPED, t)
					at = rest("Mira")
						* CFrame.new(curve(FLOWN, t))
						* CFrame.Angles(0, tip.Y, 0)
						* CFrame.Angles(tip.X, 0, 0)
						* CFrame.Angles(0, 0, tip.Z)
				else
					at = seatOf(t, stage_, actor)
				end
				local gun = actor.Gun
				if t >= T.BUMP and t < LET then
					rifle = rifleOf(t, at)
					if not gun.Free then
						gun.Grip.Enabled, gun.Handle.Anchored = false, true
						gun.Free = { Frame = rifle }
					end
					gun.Free.Frame = rifle
				elseif gun.Free then
					Acts.Take(stage_, actor, 0.3)
				end
				return at
			end

			-- ---------------- Reyes: counts them in, and is the last
			local stood, turned, reyesFoot = S(-1.5, -5), S(-1.9, -3.2), on("Reyes", 0, -6.6)
			local function yawTo(from, name)
				return Acts.YawTo(from, STANDS[name].Position)
			end
			local count = pose({
				Torso = { 0, 0, 0, 0.02, 0, 0 },
				Head = { 0.02, 0, 0.1 },
				ArmR = { 2.55, 0, 0.5 },
				ArmL = { 1.62, 0, -0.1 },
				LegR = { -0.1, 0, 0.1 },
				LegL = { 0.12, 0, -0.1 },
			})
			local dip = pose({
				Torso = { 0, -0.04, 0, -0.03, 0, 0 },
				Head = { -0.08, 0, 0.1 },
				ArmR = { 2.55, 0, 0.5 },
				ArmL = { 1.2, 0, -0.15 },
				LegR = { -0.1, 0, 0.1 },
				LegL = { 0.12, 0, -0.1 },
			})
			local quiet = pose({
				Torso = { 0, -0.03, 0, -0.05, 0, 0 },
				Head = { -0.08, 0, 0 },
				ArmR = { 0.12, 0, 0.1 },
				ArmL = { 0.08, 0, -0.14 },
				LegR = { -0.05, 0, 0.1 },
				LegL = { 0.05, 0, -0.1 },
			})
			local tall = pose({
				Torso = { 0, 0.02, 0, 0.07, 0, 0 },
				Head = { 0.06, 0, 0 },
				ArmR = { 0.05, 0, 0.1 },
				ArmL = { 2.35, 0, -0.62 },
				LegR = { 0, 0, 0.05 },
				LegL = { 0, 0, -0.05 },
			})
			actors.Reyes = rider("Reyes", {
				In = T.REYES_IN,
				Settle = Pods.Settle(0.3),
				Keys = {
					{ 0, "RadioOut" },
					{ 1.0, "RadioOut" },
					{ 1.6, count },
					{ 1.95, dip },
					{ 2.25, count },
					{ 2.6, dip },
					{ 2.9, count },
					{ 3.2, dip },
					{ 3.45, count },
					{ T.BACK - 0.05, count },
					{ T.BACK + 0.55, quiet },
					{ T.SALUTE - 0.35, quiet },
					{ T.SALUTE, tall },
					{ T.SALUTE + 0.36, tall },
					{ T.SALUTE + 0.6, "Stand" },
				},
				Spring = { 13, 0.8 },
				Breath = { 0.35, 1, 0 },
				Way = {
					{ 0, stood },
					{ T.BACK, stood },
					{ T.BACK + 0.8, turned },
					{ T.SALUTE + 0.38, turned },
					{ T.REYES_IN, reyesFoot },
					{ T.REYES_IN + 0.4, on("Reyes", 0, -4.4) },
				},
				Turn = {
					{ 0, yawTo(stood, "Doc") },
					{ 1.1, yawTo(stood, "Doc") },
					{ 1.6, yawTo(stood, "P1") },
					{ 1.95, yawTo(stood, "P1") },
					{ 2.45, yawTo(stood, "Kane") },
					{ 2.9, yawTo(stood, "Doc") },
					{ 3.45, yawTo(stood, "Mira") },
					{ T.BACK, yawTo(stood, "Mira") },
					{ T.BACK + 0.7, Acts.YawTo(turned, S(-3, 40)) },
					{ T.SALUTE - 0.5, Acts.YawTo(turned, S(-3, 40)) },
					{ T.SALUTE, yawTo(turned, "P1") },
					{ T.SALUTE + 0.32, yawTo(turned, "P1") },
					{ T.REYES_IN - 0.25, Acts.YawTo(turned, reyesFoot) },
					{ T.REYES_IN, into("Reyes") },
				},
				Mode = { { 0, "Stand" }, { T.SALUTE + 0.44, "Jog" }, { T.REYES_IN, "Clip" } },
				Clips = {
					{ T.REYES_IN, "GetIn", 1.85, 0.3, 0.25 },
					{ T.REYES_IN + 1.6, "Seat", 1, 0, 0.15 },
					{ T.LIFT, "Ride", 1, 0, 0.3 },
				},
				Looks = {
					{ 0, "Doc" },
					{ 1.35, "P1", 0.35 },
					{ 2.2, "Kane", 0.3 },
					{ 2.75, "Doc", 0.3 },
					{ 3.2, "Mira", 0.25 },
					{ T.BACK + 0.15, S(-3, 40, 2), 0.4 },
					{ T.SALUTE - 0.4, "P1", 0.35 },
					{ T.REYES_IN - 0.3, "Ahead", 0.3 },
					{ T.REYES_IN, nil },
					{ T.REYES_IN + 1.5, "P1", 0.3 },
					{ T.CUT + 0.9, "Kane", 0.4 },
					{ T.CUT + 1.9, "P1", 0.4 },
					{ T.LET_GO, "Ahead", 0.5 },
				},
				Hands = {
					{
						Arm = "L",
						On = function(_, actor)
							return Commander.PartNow(actor.Body, 2) * Vector3.new(-0.95, 0.42, -0.6)
						end,
						Keys = {
							{ T.SALUTE - 0.3, 0 },
							{ T.SALUTE - 0.05, 1 },
							{ T.SALUTE + 0.34, 1 },
							{ T.SALUTE + 0.5, 0 },
						},
					},
					{
						Arm = "L",
						On = pods.OnBody(-0.85, 1.7, -0.15),
						Keys = { { T.CUT - 0.5, 0 }, { T.CUT, 1 }, { 16, 1 } },
					},
				},
				Gun = { { 0, CFrame.identity }, { T.REYES_IN + 0.7, UPRIGHT, 0.5 } },
				Moods = {
					{ 0, "Determined" },
					{ 3.2, "Alarmed" },
					{ T.DIVE + 0.1, "Smirk" },
					{ T.BACK + 0.4, "Neutral" },
					{ T.SALUTE - 0.3, "Relieved" },
					{ T.SALUTE + 0.4, "Glad" },
				},
			})
			waiting("Kane", T.KANE_IN)
			waiting("Doc", T.DOC_IN)
			waiting("Reyes", T.REYES_IN)
			waiting("Mira", T.MIRA_SAT + 0.2)
			players(stage)
			for _, actor in actors do
				actor.IsSmooth = true
				actor.Settle = actor.Settle or Pods.Settle(0.3)
			end
			return actors
		end,
		Setup = function(stage: any)
			-- Where they were lost, seen through the gap between the pods: what is left of their crystals, by the
			-- breaker.
			local site = breakerTune.SITES[PodCore.HOME_MAP]
			for _, crystal in TutorialCore.BravoCrystals(site.Bravo, site.Faces) do
				for i, name in { "Stub", "Shard", "Shard" } do
					local piece = Kit.Prism(name, 1)
					if not piece then continue end
					local out = CFrame.new(crystal.At) * CFrame.Angles(0, crystal.Yaw + i * 2.3, 0)
					piece.CFrame = out
						* CFrame.new(0, piece.Size.Y * 0.3, if i == 1 then 0 else -2.2)
						* CFrame.Angles(if i == 1 then 0.12 else -0.5, 0, 0.1)
					piece.Parent = stage.Folder
				end
			end
		end,
		Cues = {
			{
				T.CAUGHT,
				function(stage: any)
					stage.Shake(1.1, 0.25)
					Kit.Clap(stage, pods.Rest("Doc") * Pods.VisorTip(0.47, 1.95), 0.8)
				end,
			},
			{
				T.PAT - 0.08,
				function(stage: any)
					Kit.Clap(stage, Acts.Point(stage, stage.Actors.Kane, "Kane.Chest"), 0.35)
				end,
			},
			{
				T.BUMP,
				function(stage: any)
					local mira = stage.Actors.Mira
					Kit.Clap(stage, Acts.Point(stage, mira, "Fore"), 0.4)
					stage.Shake(0.5, 0.2)
				end,
			},
			{
				T.GRAB - 0.1,
				function(stage: any)
					Kit.Skid(stage, pods.On("Mira", -1, -11.8), pods.Rest("Mira").LookVector, 0.6)
				end,
			},
			{
				T.BUMP + 0.73,
				function(stage: any)
					Kit.Skid(stage, pods.On("Mira", -0.9, -12.3), pods.Rest("Mira").LookVector, 0.35)
				end,
			},
			{
				T.DIVE + 0.02,
				function(stage: any)
					Kit.Skid(stage, pods.On("Mira", -0.1, -8.6), pods.Rest("Mira").LookVector, 0.8)
				end,
			},
			{
				T.DIVE + 0.45,
				function(stage: any)
					stage.Shake(0.6, 0.25)
				end,
			},
		},
		Lines = {
			{ 1.3, 2, "After you, Doc.", "Grin" },
			{ 3.0, 1, "Kane. Doc... Mira!", "Alarmed" },
			{ 5.7, 1, "That's everybody, Commander.", "Glad" },
			{ 7.6, 0, "Pods sealed. Bringing you all home!", "Tender" },
		},
		-- Flat: each mixed from its side of the picture.
		Sounds = {
			{ 0.68, "LidDrops" },
			{ 0.7, "HomeVoices" },
			{ 1.9, "DocBoards" },
			{ 2.27, "RifleOffPost" },
			{ 3.11, "LidUp" },
			{ 3.66, "MiraDives" },
			{ 3.86, "KaneBoards" },
			{ 4.4, "ReyesSalutes" },
			{ 6.4, "ReyesBoards" },
			{ 10.5, "SideBySide" },
			{ 14.55, "AwayHome" },
		},
		-- The lens and its field of view, in the stage's space.
		Lens = function(t: number): (CFrame, number)
			if t < T.CUT then
				cameraPath.Step(path, follow, t)
				return CFrame.lookAt(follow.Eye, follow.Look), follow.Fov
			end
			-- Up with them until they are let go of, and they climb on.
			local on = math.min(t, T.LET_GO)
			local after = math.max(t - T.LET_GO, 0)
			local speed = ACCEL * (T.CUT - T.LIFT - 0.4) + 4 * (T.LET_GO - T.CUT)
			local high = climbAt(on) + speed * (1 - math.exp(-after * 1.6)) / 1.6
			local eye = curve(fly, t) + Vector3.new(0, high, 0)
			local look = curve(gaze, t) + Vector3.new(0, high, 0)
			local middle = wayAt(t) + S(20.7, 2, 4)
			look = look:Lerp(middle, ease(after / 1.2))
			return CFrame.lookAt(eye, look), 48 - 12 * ease(after / 2.5)
		end,
		Clear = function()
			if pods then pods.Destroy() end
		end,
	}
end

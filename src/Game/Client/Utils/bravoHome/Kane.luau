-- Kane out of his crystal, the last one. He has held his gun up as a roof over Doc all this time, and he comes out
-- still holding it, over nobody. He waits for a blow that does not come, looks under it, and Doc is standing right
-- there. The two of them wind up at a run and DAP (left palms, the guns are in the right): the slap throws its blast
-- over the sand, the hands lock, one pull, and back to back. Never nearer than arm's length: two bodies under 3.3 studs
-- apart read as an embrace whatever their arms do, and the user does not want one here. Doc is watching the crystal
-- from beside it as this begins (the server keeps him there: bravoOut.Dap's Near).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Acts = require(script.Parent.Acts)
local Kit = require(script.Parent.Kit)
local Near = require(script.Parent.Near)
local bravoOut = require(ReplicatedStorage.Shared.Utils.bravoOut)

local B = 1.2 -- the burst
local SLAP = B + bravoOut.DAP -- the palms meet
local STOP = 0.12 -- both stopped dead on it; from here on their own clock is this much behind the film's
local GRIP = SLAP + 0.24 -- (their clock) the hands locked, forearms up
local FREE = SLAP + 1.0 -- (their clock) and let go
local KANE, DOC = Color3.fromRGB(255, 122, 79), Color3.fromRGB(140, 240, 122)
return function(): any
	local pose, UP = Acts.Pose, Vector3.yAxis
	local CH = Acts.Channel
	local K = {
		-- The roof (ShutKane's arms, never let down): in the air, the ground taken on both knees, held.
		Fly = pose({
			Torso = { 0, -0.1, -0.2, -0.3, 0, 0.05 },
			Head = { -0.3, 0, 0 },
			ArmR = { 2.75, 0, -0.1 },
			ArmL = { 2.6, 0, 0.25 },
			LegR = { 0.7, 0, 0.3 },
			LegL = { 0.15, 0, -0.34 },
		}),
		Land = pose({
			Torso = { 0, -1.08, 0, -0.5, 0, 0 },
			Head = { -0.2, 0, 0 },
			ArmR = { 2.6, 0, -0.1 },
			ArmL = { 2.5, 0, 0.25 },
		}),
		Brace = pose({
			Torso = { 0, -0.95, 0, -0.32, 0, 0 },
			Head = { -0.42, 0, 0 },
			ArmR = { 2.75, 0, -0.1 },
			ArmL = { 2.62, 0, 0.25 },
		}),
		-- The chin comes up, then the head out from under it.
		Peek = pose({
			Torso = { 0, -0.88, 0, -0.18, 0.12, 0.12 },
			Head = { -0.15, 0.1, 0.1 },
			ArmR = { 2.72, 0, 0.05 },
			ArmL = { 2.3, 0, 0.1 },
		}),
		Turn = pose({
			Torso = { 0, -0.15, 0, 0.02, 0.3, -0.05 },
			Head = { 0.05, 0.4, 0 },
			ArmR = { 2.2, 0, 0.7 },
			ArmL = { 1.5, 0, -0.6 },
			LegR = { 0.2, 0, 0.3 },
			LegL = { -0.2, 0, -0.3 },
		}),
		-- Oh, it is you: the gun let down, the chin up, a grin.
		Knows = pose({
			Torso = { 0, -0.02, 0.12, 0.16, 0.1, 0.05 },
			Head = { 0.12, 0.05, 0.12 },
			ArmR = { 0.25, 0, 0.5 },
			ArmL = { 0.5, 0, -0.75 },
			LegR = { 0.1, 0, 0.3 },
			LegL = { -0.1, 0, -0.3 },
		}),
		-- The whole left side drawn back behind him, low and wide, the other shoulder leading.
		Wind = pose({
			Torso = { 0, -0.12, -0.12, -0.22, 0.75, 0.1 },
			Head = { 0.2, -0.6, 0 },
			ArmR = { 0.7, 0, 0.6 },
			ArmL = { -1.0, 0, -0.95 },
			LegR = { 0.5, 0, 0.2 },
			LegL = { -0.5, 0, -0.2 },
		}),
		Deep = pose({
			Torso = { 0, -0.32, -0.2, -0.32, 1.05, 0.16 },
			Head = { 0.3, -0.8, 0 },
			ArmR = { 1.1, 0, 0.55 },
			ArmL = { -1.5, 0, -0.7 },
			LegR = { 0.7, 0, 0.2 },
			LegL = { -0.7, 0, -0.2 },
		}),
		-- Round and up out of it, wide.
		Swing = pose({
			Torso = { 0, -0.16, -0.18, -0.16, 0.1, 0 },
			Head = { 0.12, -0.1, 0 },
			ArmR = { 0.2, 0, 0.75 },
			ArmL = { 0.75, 0, -1.25 },
			LegR = { -0.3, 0, 0.2 },
			LegL = { 0.5, 0, -0.2 },
		}),
		-- The palms: all of him behind it, the left foot planted ahead.
		Slap = pose({
			Torso = { 0, -0.22, -0.3, -0.14, -0.55, 0 },
			Head = { 0.05, 0.42, 0 },
			ArmR = { -0.35, 0, 0.8 },
			ArmL = { 1.55, 0, 0.1 },
			FootR = { 0.68, 0.72, -0.34 },
			FootL = { -0.6, -0.4, 0.46 },
			LegR = { -0.5, 0, 0.2 },
			LegL = { 0.4, 0, -0.2 },
		}),
		-- Locked: forearms up, the weight sat back against the other's.
		Grip = pose({
			Torso = { 0, -0.1, -0.12, -0.1, -0.8, 0.02 },
			Head = { 0.18, 0.62, 0.06 },
			ArmR = { 0.1, 0, 0.65 },
			ArmL = { 1.95, 0, 0.1 },
			FootR = { 0.68, 0.72, -0.34 },
			FootL = { -0.6, -0.4, 0.46 },
			LegR = { -0.4, 0, 0.2 },
			LegL = { 0.4, 0, -0.2 },
		}),
		Pull = pose({
			Torso = { 0, -0.26, -0.02, 0.04, -0.72, 0.05 },
			Head = { 0.14, 0.56, 0.1 },
			ArmR = { 0.25, 0, 0.75 },
			ArmL = { 1.8, 0, 0.1 },
			FootR = { 0.68, 0.72, -0.34 },
			FootL = { -0.6, -0.4, 0.46 },
			LegR = { -0.4, 0, 0.2 },
			LegL = { 0.4, 0, -0.2 },
		}),
		-- Let go, the hand flung open past his shoulder.
		Off = pose({
			Torso = { 0, -0.05, 0.1, 0.12, 0.2, -0.04 },
			Head = { 0.2, 0.05, 0.05 },
			ArmR = { 1.2, 0, 0.7 },
			ArmL = { 2.3, 0, -0.25 },
			LegR = { 0.1, 0, 0.3 },
			LegL = { -0.1, 0, -0.3 },
		}),
		-- The laugh with the whole chest, the gun thrust up over them.
		Won = pose({
			Torso = { 0, 0, 0.14, 0.26, 0.05, -0.06 },
			Head = { 0.28, -0.05, 0.05 },
			ArmR = { 2.75, 0, 0.42 },
			ArmL = { 0.75, 0, -0.35 },
			LegR = { 0.2, 0, 0.3 },
			LegL = { -0.2, 0, -0.3 },
		}),
		Aim = pose({
			Torso = { 0, -0.22, -0.1, -0.08, 0.3, 0 },
			Head = { 0.05, -0.25, 0 },
			ArmR = { 1.3, 0, 0.05 },
			ArmL = { 1.2, 0, 0.7 },
			LegR = { -0.4, 0, 0.3 },
			LegL = { 0.4, 0, -0.3 },
			FootR = { 0.8, -0.55, 0.2 },
			FootL = { -0.78, 0.5, 0 },
		}),
	}
	local D = {
		Watch = pose({
			Torso = { 0, -0.15, -0.1, -0.12, -0.2, 0 },
			Head = { 0.2, 0.1, 0 },
			ArmR = { 0.85, 0, -0.45 },
			ArmL = { 1.8, 0, -0.1 },
			LegR = { -0.3, 0, 0.12 },
			LegL = { 0.3, 0, -0.12 },
		}),
		Blown = pose({
			Torso = { 0, -0.35, 0.2, 0.05, 0.3, -0.15 },
			Head = { -0.3, -0.2, -0.2 },
			ArmR = { 0.9, 0, -0.5 },
			ArmL = { 2.95, 0, 0.1 },
			LegR = { 0.5, 0, 0.16 },
			LegL = { -0.3, 0, -0.16 },
		}),
		Cover = pose({
			Torso = { 0, -1, 0, -0.36, 0.1, -0.16 },
			Head = { -0.2, -0.2, -0.22 },
			ArmR = { 1, 0, -0.55 },
			ArmL = { 2.95, 0, 0.1 },
		}),
		-- Out from under his own arm.
		Look = pose({
			Torso = { 0, -0.92, 0, -0.14, 0.05, -0.06 },
			Head = { 0.12, 0, 0 },
			ArmR = { 0.7, 0, -0.2 },
			ArmL = { 2.5, 0, -0.5 },
		}),
		Rise = pose({
			Torso = { 0, -0.05, 0.08, 0.06, 0, 0 },
			Head = { 0.05, 0, 0 },
			ArmR = { 0.3, 0, 0.15 },
			ArmL = { 0.9, 0, -0.45 },
			FootR = { 0.5, -0.4, 0.2 },
			FootL = { -0.5, 0.35, 0.04 },
			LegR = { -0.2, 0, 0.14 },
			LegL = { 0.3, 0, -0.14 },
		}),
		Wind = pose({
			Torso = { 0, -0.18, -0.2, -0.34, 0.8, 0.12 },
			Head = { 0.3, -0.62, 0 },
			ArmR = { 0.9, 0, 0.45 },
			ArmL = { -1.15, 0, -0.9 },
			LegR = { 0.6, 0, 0.1 },
			LegL = { -0.6, 0, -0.1 },
		}),
		Deep = pose({
			Torso = { 0, -0.3, -0.3, -0.42, 1.1, 0.18 },
			Head = { 0.36, -0.82, 0 },
			ArmR = { 1.3, 0, 0.4 },
			ArmL = { -1.7, 0, -0.65 },
			LegR = { 0.8, 0, 0.1 },
			LegL = { -0.8, 0, -0.1 },
		}),
		Swing = pose({
			Torso = { 0, -0.1, -0.22, -0.2, 0.1, 0 },
			Head = { 0.2, -0.1, 0 },
			ArmR = { 0.3, 0, 0.7 },
			ArmL = { 0.7, 0, -1.3 },
			LegR = { -0.4, 0, 0.1 },
			LegL = { 0.6, 0, -0.1 },
		}),
		Slap = pose({
			Torso = { 0, -0.16, -0.34, -0.12, -0.6, 0 },
			Head = { 0.12, 0.45, 0 },
			ArmR = { -0.6, 0, 0.7 },
			ArmL = { 1.6, 0, 0.1 },
			FootR = { 0.6, 0.95, 0.35 },
			FootL = { -0.5, -0.65, 0 },
			LegR = { -0.6, 0, 0.12 },
			LegL = { 0.5, 0, -0.12 },
		}),
		Grip = pose({
			Torso = { 0, -0.06, -0.14, -0.1, -0.85, 0 },
			Head = { 0.22, 0.66, -0.05 },
			ArmR = { -0.1, 0, 0.55 },
			ArmL = { 2.0, 0, 0.1 },
			FootR = { 0.6, 0.95, 0.35 },
			FootL = { -0.5, -0.65, 0 },
			LegR = { -0.5, 0, 0.12 },
			LegL = { 0.5, 0, -0.12 },
		}),
		Pull = pose({
			Torso = { 0, -0.2, -0.04, 0.04, -0.76, -0.03 },
			Head = { 0.2, 0.6, -0.08 },
			ArmR = { 0.1, 0, 0.65 },
			ArmL = { 1.85, 0, 0.1 },
			FootR = { 0.6, 0.95, 0.35 },
			FootL = { -0.5, -0.65, 0 },
			LegR = { -0.5, 0, 0.12 },
			LegL = { 0.5, 0, -0.12 },
		}),
		-- Relief bends him double.
		Laugh = pose({
			Torso = { 0, -0.3, 0.2, -0.4, 0, 0.05 },
			Head = { 0.25, 0, 0 },
			ArmR = { 0.3, 0, 0.3 },
			ArmL = { 1.3, 0, -0.2 },
			FootR = { 0.5, -0.3, 0.15 },
			FootL = { -0.5, 0.35, 0.02 },
			LegR = { -0.2, 0, 0.1 },
			LegL = { 0.2, 0, -0.1 },
		}),
		Aim = pose({
			Torso = { 0, -0.22, -0.15, -0.12, 0.3, 0 },
			Head = { 0.1, -0.25, 0 },
			ArmR = { 1.55, 0, -0.1 },
			ArmL = { 1.45, 0, 0.75 },
			FootR = { 0.6, -0.6, 0.25 },
			FootL = { -0.55, 0.55, 0 },
			LegR = { -0.5, 0, 0.14 },
			LegL = { 0.5, 0, -0.14 },
		}),
	}
	local function plan(stage: any)
		if stage.Plan then return stage.Plan end
		local _, squad = bravoOut.Ground(stage.Site, bravoOut.KANE)
		local shut = stage.Shut[bravoOut.KANE]
		local p: any = bravoOut.Dap(stage.Site)
		-- Over where Doc was; the burst turns him some of the way round to the side the squad comes from, so his face
		-- is seen under the roof.
		local was = Near.Yaw(shut.LookVector)
		local faced = was + math.clamp(Near.Wrap(Near.Yaw(squad) - was), -0.42, 0.42)
		p.From, p.Low = Near.At(shut.Position), shut.Position.Y - 3
		p.Was, p.Faced, p.Side = was, faced, p.To:Cross(UP)
		p.Face = -Vector3.new(math.sin(faced), 0, math.cos(faced))
		-- Where Doc was, under the roof.
		p.Empty = p.Slid + p.Face * 3 + UP * 1.6
		p.KaneTarget = p.KaneStands + p.KaneFights * 60 + UP * 3
		p.DocTarget = p.DocStands + p.DocFights * 60 + UP * 3
		stage.Plan = p
		return p
	end

	-- Where a palm is, by their own clock: the slap at the chest between them, up into the grip, one pull down against
	-- each other and back.
	local HIGH = {
		{ SLAP - 0.2, 4.0 },
		{ SLAP, 4.15 },
		{ SLAP + 0.03, 4.15 },
		{ GRIP, 4.6 },
		{ GRIP + 0.12, 4.55 },
		{ GRIP + 0.32, 4.0 },
		{ GRIP + 0.5, 4.6 },
		{ FREE, 4.6 },
		{ FREE + 0.2, 4.9 },
	}
	local function own(t)
		return if t < SLAP then t else math.max(SLAP, t - STOP)
	end
	-- Before it, the swing itself: from behind him, out wide on his left and round to it, faster and faster (an arm
	-- turned from pose to pose there goes over in a frame).
	local SWING = 0.17
	local BEHIND, WIDE = Vector3.new(-2.1, 0.35, 1.9), Vector3.new(-3.6, 1.0, -0.6)
	local function palm(side: number)
		return function(stage: any, actor: any)
			local p, t = plan(stage), own(stage.Clock)
			-- Each from his own left: the two arms lie against each other, palm to palm, never through.
			local meet = p.Middle + UP * Acts.Curve.At(HIGH, math.max(t, SLAP)) + p.Side * side * 0.42
			local u = math.clamp((t - SLAP + SWING) / SWING, 0, 1) ^ 1.5
			if u >= 1 or not actor then return meet end
			local frame = actor.Body.Frame
			local a, c = frame * BEHIND, frame * WIDE
			return a:Lerp(c, u):Lerp(c:Lerp(meet, u), u)
		end
	end
	local HOLD = { { SLAP - SWING - 0.16, 0 }, { SLAP - SWING, 1 }, { FREE - 0.02, 1 }, { FREE + 0.14, 0 } }

	local out: any = {
		Length = 8.4,
		Burst = B,
		-- (the scene's clock) The live bodies take over, side by side with their guns up.
		Hands = { Kane = B + bravoOut.FREE[bravoOut.KANE], Doc = B + bravoOut.FREE[bravoOut.KANE] },
	}
	out.Actors = function(stage: any)
		local p = plan(stage)
		local yawOf = Near.Yaw
		local faced, toDoc = p.Faced, yawOf(p.To)
		local docToKane = yawOf(-p.To)
		local toCrystal = Acts.YawTo(p.Near, p.From)
		local cast: any = {
			Kane = {
				Appears = B,
				IsSmooth = true,
				Holds = { { SLAP, STOP } },
				Springs = {
					{ B, 20, 0.7 },
					{ B + 0.85, 11, 0.8 },
					{ B + 1.6, 15, 0.7 },
					{ SLAP - 0.2, 26, 0.8 },
					{ SLAP + 0.02, 17, 0.55 },
					{ FREE - 0.02, 14, 0.7 },
				},
				Lag = { Torso = 0, Head = 0.03, ArmR = 0.03, ArmL = 0.03, Legs = 0 },
				Keys = {
					{ B, "ShutKane" },
					{ B + 0.08, "ShutKane" },
					{ B + 0.3, K.Fly },
					{ B + 0.5, K.Fly },
					{ B + 0.62, K.Land },
					{ B + 0.85, K.Brace },
					{ B + 1.3, K.Brace },
					{ B + 1.52, K.Peek },
					{ B + 1.8, K.Peek },
					{ B + 2.02, K.Turn },
					{ B + 2.18, K.Knows },
					{ B + 2.3, K.Knows },
					{ B + 2.46, K.Wind },
					{ SLAP - 0.2, K.Deep },
					{ SLAP - 0.09, K.Swing },
					{ SLAP, K.Slap },
					{ SLAP + 0.04, K.Slap },
					{ GRIP, K.Grip },
					{ GRIP + 0.14, K.Grip },
					{ GRIP + 0.34, K.Pull },
					{ GRIP + 0.54, K.Grip },
					{ FREE - 0.04, K.Grip },
					{ FREE + 0.14, K.Off },
					{ FREE + 0.36, K.Won },
					{ FREE + 0.54, K.Won },
					{ FREE + 0.86, K.Aim },
					{ 9, K.Aim },
				},
				Way = {
					{ B, p.From },
					{ B + 0.56, p.Land },
					{ B + 0.76, p.Slid },
					{ B + 1.0, p.Slid },
					{ B + 2.3, p.Slid },
					{ B + 2.44, p.Slid:Lerp(p.KaneAt, 0.08) },
					{ SLAP, p.KaneAt },
					{ SLAP + 0.06, p.KaneAt },
					{ GRIP, p.KaneAt - p.To * 0.08 },
					{ FREE, p.KaneAt - p.To * 0.08 },
					{ FREE + 0.4, p.KaneStands },
					{ 9, p.KaneStands },
				},
				Lift = { { B, p.Low }, { B + 0.26, p.Low + 1.9 }, { B + 0.56, 0 }, { 9, 0 } },
				Turn = {
					{ B, p.Was },
					{ B + 0.5, faced },
					{ B + 1.76, faced },
					{ B + 2.12, toDoc },
					{ FREE + 0.02, toDoc },
					{ FREE + 0.62, yawOf(p.KaneFights) },
					{ 9, yawOf(p.KaneFights) },
				},
				Mode = {
					{ B, "Air" },
					{ B + 0.56, "Stand", 0.12 },
					{ B + 2.34, "Jog", 0.12 },
					{ SLAP - 0.07, "Stand", 0.1 },
				},
				Keep = { { B + 2.3, 1, 1 } },
				Skate = { { B, false }, { B + 0.32, Acts.KNEEL_R, 0.24 } },
				Feet = { { B, false }, { B + 0.56, Acts.KNEEL_R }, { B + 1.74, false } },
				Gun = { { B, CFrame.Angles(-0.75, 0, 0) }, { B + 1.8, CFrame.identity, 0.4 } },
				Looks = {
					{ B, p.Empty },
					{
						B + 0.8,
						function(_, actor: any)
							return actor.Body.Frame * Vector3.new(0.4, 6, -3)
						end,
						0.2,
					},
					{ B + 1.36, p.Empty, 0.18 },
					{ B + 1.78, "Doc", 0.16 },
					{ FREE + 0.16, Near.Nearest(p.KaneTarget), 0.2 },
					{ FREE + 0.66, p.KaneTarget, 0.2 },
				},
				Hands = {
					{ Arm = "L", On = palm(-1), Keys = HOLD },
					{ Arm = "L", On = "Fore", Keys = { { FREE + 0.68, 0 }, { FREE + 0.88, 1 }, { 9, 1 } } },
				},
				Moods = {
					{ B, "Shout" },
					{ B + 0.6, "Effort" },
					{ B + 1.34, "Worried" },
					{ B + 1.8, "Surprised" },
					{ B + 2.1, "Grin" },
					{ SLAP - 0.2, "Effort" },
					{ SLAP + 0.05, "Laugh" },
					{ GRIP + 0.4, "Grin" },
					{ FREE + 0.1, "Laugh" },
					{ FREE + 0.7, "Grin" },
					{ FREE + 1.05, "Determined" },
				},
				Laughs = { { GRIP + 0.05, 0.6, 0.06, 3.6 }, { FREE + 0.15, 0.6, 0.09, 3.4 } },
				Kicks = {
					{ B + 1.22, CH.TORSO + 1, -1.4 },
					{ B + 1.22, CH.ARM_R, -1.2 },
					{ SLAP + 0.01, CH.TORSO + 3, 3.4 },
					{ SLAP + 0.01, CH.HEAD, 3 },
					{ SLAP + 0.01, CH.ARM_R, -3 },
					{ GRIP + 0.3, CH.TORSO + 1, -1.6 },
				},
			},
			Doc = {
				IsSmooth = true,
				Holds = { { SLAP, STOP } },
				Springs = {
					{ 0, 12, 0.8 },
					{ B, 22, 0.7 },
					{ B + 0.7, 13, 0.75 },
					{ B + 1.8, 17, 0.7 },
					{ SLAP - 0.2, 28, 0.8 },
					{ SLAP + 0.02, 18, 0.5 },
					{ FREE - 0.02, 14, 0.7 },
				},
				Keys = {
					{ 0, D.Watch },
					{ B, D.Watch },
					{ B + 0.12, D.Blown },
					{ B + 0.34, D.Blown },
					{ B + 0.52, D.Cover },
					{ B + 1.1, D.Cover },
					{ B + 1.36, D.Look },
					{ B + 1.6, D.Rise },
					{ B + 1.98, D.Rise },
					{ B + 2.26, D.Wind },
					{ SLAP - 0.19, D.Deep },
					{ SLAP - 0.09, D.Swing },
					{ SLAP, D.Slap },
					{ SLAP + 0.04, D.Slap },
					{ GRIP, D.Grip },
					{ GRIP + 0.14, D.Grip },
					{ GRIP + 0.34, D.Pull },
					{ GRIP + 0.54, D.Grip },
					{ FREE - 0.04, D.Grip },
					{ FREE + 0.2, D.Laugh },
					{ FREE + 0.46, D.Laugh },
					{ FREE + 0.78, D.Aim },
					{ 9, D.Aim },
				},
				Way = {
					{ 0, p.Near },
					{ B, p.Near },
					{ B + 0.3, p.Near:Lerp(p.Blown, 0.8) },
					{ B + 0.55, p.Blown },
					{ B + 2.04, p.Blown },
					{ B + 2.2, p.Blown:Lerp(p.DocAt, 0.08) },
					{ SLAP, p.DocAt },
					{ SLAP + 0.06, p.DocAt },
					{ GRIP, p.DocAt + p.To * 0.08 },
					{ FREE, p.DocAt + p.To * 0.08 },
					{ FREE + 0.4, p.DocStands },
					{ 9, p.DocStands },
				},
				Lift = { { 0, 0 }, { 9, 0 } },
				Turn = {
					{ 0, toCrystal },
					{ B, toCrystal },
					{ B + 1.2, docToKane },
					{ FREE + 0.02, docToKane },
					{ FREE + 0.62, yawOf(p.DocFights) },
					{ 9, yawOf(p.DocFights) },
				},
				Feet = { { 0, false }, { B + 0.42, Acts.KNEEL_R }, { B + 1.42, false } },
				Mode = { { 0, "Stand" }, { B + 2.08, "Jog", 0.14 }, { SLAP - 0.07, "Stand", 0.1 } },
				Keep = { { B + 2.0, 1, 1 } },
				Looks = {
					{ 0, p.From + UP * 7 },
					{ B + 0.02, nil },
					{ B + 1.24, "Kane", 0.2 },
					{ FREE + 0.6, p.DocTarget, 0.25 },
				},
				Hands = {
					{ Arm = "L", On = palm(1), Keys = HOLD },
					{ Arm = "L", On = "Fore", Keys = { { FREE + 0.62, 0 }, { FREE + 0.82, 1 }, { 9, 1 } } },
				},
				Moods = {
					{ 0, "Worried" },
					{ B, "Scared" },
					{ B + 1.25, "Surprised" },
					{ B + 1.75, "Shout" },
					{ B + 2.5, "Grin" },
					{ SLAP - 0.2, "Effort" },
					{ SLAP + 0.05, "Relieved" },
					{ GRIP + 0.4, "Glad" },
					{ FREE, "Laugh" },
					{ FREE + 0.8, "Determined" },
				},
				Laughs = { { FREE + 0.12, 0.6, 0.08, 3.1 } },
				Kicks = {
					{ SLAP + 0.01, CH.TORSO + 3, 4 },
					{ SLAP + 0.01, CH.HEAD, 3.4 },
					{ GRIP + 0.3, CH.TORSO + 1, -1.8 },
				},
			},
		}
		return Near.Settle(cast)
	end
	out.Order = { "Kane", "Doc" }
	-- (the film's clock)
	local AWAY = FREE + STOP
	out.Lines = {
		{ 0.15, 4, "Come on, come on...", "Worried" },
		{ B + 0.08, 2, "DOC, GET DOWN!", "Shout" },
		{ B + 1.4, 2, "...Doc?", "Worried" },
		{ B + 1.8, 4, "KANE!", "Shout" },
		{ SLAP + 0.22, 2, "HA! There you are!", "Laugh" },
		{ AWAY - 0.02, 4, "Don't you EVER do that again!", "Laugh" },
		{ AWAY + 1.22, 2, "Bravo's all here, commander!", "Grin" },
	}
	out.Sounds = {
		{ B, "KaneLands", "Kane" },
		{ B + 0.75, "LittleStone", "Kane" },
		{ B + 1.62, "KaneRises", "Kane" },
		{ 3.42, "WindUp", "Kane" },
		{ SLAP - 0.02, "Dap", "Kane" },
		{ GRIP + STOP - 0.03, "Grip", "Kane" },
		{ AWAY - 0.02, "GunThrustUp", "Kane" },
		{ 5.4, "KaneLaughs", "Kane" },
		{ 5.6, "BackToBack", "Kane" },
	}
	out.Setup = function(stage: any)
		local p = plan(stage)
		local crust = Kit.Crust(stage, "Kane", B)
		Kit.WarmDap(stage)
		local cue = stage.Cue
		-- The blow he waits for: one little stone, on the gun.
		local stone = Kit.Prism("Shard", 0.3)
		if stone then stone.Parent = stage.Folder end
		local tink, from, thrown = B + 1.22, nil, p.Face * 5 + UP * 7
		table.insert(stage.Steps, function(t)
			if not stone then return end
			local kane = stage.Actors.Kane
			local gun = if kane then Acts.Point(stage, kane, "Gun") else nil
			if t < tink - 0.7 or t > tink + 1.4 or not gun then
				stone.CFrame = CFrame.new(0, -600, 0)
				return
			end
			local left, past = math.max(tink - t, 0), math.max(t - tink, 0)
			if past == 0 or not from then from = gun + UP * 0.4 end
			local spot = from + UP * (3 * left + 30 * left * left) + thrown * past - UP * (28 * past * past)
			if spot.Y < 0.2 then spot = Vector3.new(spot.X, 0.2 - 0.6 * math.max(past - 1, 0), spot.Z) end
			stone.CFrame = stage.Origin * CFrame.new(spot) * CFrame.Angles(t * 7, t * 5, 0)
		end)
		cue(tink, function()
			Kit.Clap(stage, from or p.Slid + UP * 5, 0.35)
		end)
		cue(B + 0.56, function()
			Kit.Skid(stage, p.Land, p.Way, 1.2)
			stage.Shake(1.4, 0.3)
			crust.Shed(0.5, 1)
		end)
		cue(B + 0.7, function()
			Kit.Skid(stage, p.Land:Lerp(p.Slid, 0.7), p.Way, 0.8)
		end)
		cue(B + 0.3, function()
			Kit.Skid(stage, p.Blown, p.Blown - p.Near, 0.6)
		end)
		cue(B + 1.95, function()
			crust.Shed(0.5, 1.2)
		end)
		-- What each hand leaves in the air as it is drawn back and swung.
		table.insert(stage.Steps, function(t)
			if t < B + 2.4 or t >= SLAP then return end
			local share = math.clamp((t - B - 2.4) / (SLAP - B - 2.4), 0, 1)
			Kit.DapTrail(stage, Acts.Point(stage, stage.Actors.Kane, "Kane.HandL"), KANE, share)
			Kit.DapTrail(stage, Acts.Point(stage, stage.Actors.Doc, "Doc.HandL"), DOC, share)
		end)
		cue(SLAP, function()
			Kit.Dap(stage, p.Middle + UP * 4.15, 0, p.To, KANE, DOC)
			crust.Shed(1, 1.6)
			if stage.OnDap then stage.OnDap(stage.Origin * (p.Middle + UP * 4.15)) end
		end)
		cue(SLAP + STOP + 0.02, function()
			Kit.Skid(stage, p.KaneAt - p.To * 0.8, -p.To, 0.8)
			Kit.Skid(stage, p.DocAt + p.To * 0.8, p.To, 0.7)
			crust.Clear()
		end)
		cue(GRIP + 0.32 + STOP, function()
			Kit.DapGrip(stage, p.Middle + UP * 4.2, p.To, KANE, DOC)
		end)
		cue(AWAY + 0.04, function()
			Kit.Clap(stage, p.Middle + UP * 4.8, 0.5)
		end)
	end
	return out
end

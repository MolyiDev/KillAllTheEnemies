-- Doc out of his crystal, the third, Kane still shut beside him. It took him in the middle of "I can't reach hi--": he
-- comes out of it still reaching, thrown AWAY from Kane, scrambles back and hits the crystal: a palm, then two hard
-- knocks, as on a hatch (never a bowed head there: the user wants it tough). Then the big one that has come up out of
-- the sand for the two of them, and he puts himself between.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Acts = require(script.Parent.Acts)
local Kit = require(script.Parent.Kit)
local Near = require(script.Parent.Near)
local bravoOut = require(ReplicatedStorage.Shared.Utils.bravoOut)

local BURST = 1.2
return function(): any
	local pose, at = Acts.Pose, Near.At
	local ROCK = bravoOut.ROCK.High

	-- Blown back with the arm still out to Kane; down on his heels in the sand; the scramble; the hand there; up at the
	-- giant; the shotgun. The way he was shut (DocCover), his raised leg already going out from under the gun he hugs.
	local Out = pose({
		Torso = { 0, -0.72, 0.05, -0.5, 0.2, -0.2 },
		Head = { -0.3, -0.45, -0.25 },
		ArmR = { 1.05, 0, -0.45 },
		ArmL = { 2.95, 0, 0.1 },
		LegR = { 0.55, 0, 0.5 },
		LegL = { -0.51, 0, -0.18 },
	})
	local Reach = pose({
		Torso = { 0, -0.1, 0.15, 0.16, -0.25, 0.1 },
		Head = { 0.05, 0.2, 0 },
		ArmR = { 0.7, 0, 0.35 },
		ArmL = { 1.75, 0, -0.1 },
		LegR = { 0.75, 0, 0.16 },
		LegL = { 0.2, 0, -0.14 },
	})
	-- Down on one knee (Acts.KNEEL_R has the legs), the arm still out to him.
	local Skid = pose({
		Torso = { 0, -1, 0, -0.34, -0.25, 0 },
		Head = { 0.4, 0.2, 0 },
		ArmR = { 0.35, 0, 0.55 },
		ArmL = { 1.95, 0, -0.05 },
	})
	local Go = pose({
		Torso = { 0, -0.3, -0.2, -0.5, 0, 0 },
		Head = { 0.4, 0, 0 },
		ArmR = { 1.2, 0, -0.1 },
		ArmL = { 1.7, 0, 0 },
		LegR = { -0.4, 0, 0.1 },
		LegL = { 0.6, 0, -0.1 },
	})
	local Cover = pose({
		Torso = { 0, -0.35, -0.1, -0.5, 0.15, -0.2 },
		Head = { -0.1, -0.2, -0.25 },
		ArmR = { 1.4, 0, -0.3 },
		ArmL = { 2.95, 0, 0.1 },
		LegR = { -0.3, 0, 0.1 },
		LegL = { 0.5, 0, -0.1 },
	})
	-- The gun let down to the outside before he is at the crystal, clear of Kane's arm.
	local Nearer = pose({
		Torso = { 0, -0.35, -0.1, -0.5, 0.15, -0.2 },
		Head = { -0.1, -0.2, -0.25 },
		ArmR = { 0.45, 0, 0.6 },
		ArmL = { 2.95, 0, 0.1 },
		LegR = { -0.3, 0, 0.1 },
		LegL = { 0.5, 0, -0.1 },
	})
	local There = pose({
		Torso = { 0, -0.22, -0.2, -0.2, -0.1, 0 },
		Head = { 0.05, 0.1, 0 },
		ArmR = { -0.75, 0, 0.35 },
		ArmL = { 1.65, 0, -0.05 },
		FootR = { 0.5, -0.5, 0.2 },
		FootL = { -0.45, 0.4, 0.02 },
		LegR = { -0.2, 0, 0.1 },
		LegL = { 0.3, 0, -0.1 },
	})
	-- Two hard knocks on it, as on a hatch (the user, 2026-12-24: tougher than the bowed head that was here): the
	-- shoulder drawn back, all of it put into the blow.
	local Draw = pose({
		Torso = { 0, -0.16, -0.06, -0.06, 0.34, 0 },
		Head = { 0.16, -0.24, 0 },
		ArmR = { -0.6, 0, 0.4 },
		ArmL = { 1.9, 0, -0.5 },
		FootR = { 0.5, -0.5, 0.2 },
		FootL = { -0.45, 0.4, 0.02 },
		LegR = { -0.2, 0, 0.1 },
		LegL = { 0.3, 0, -0.1 },
	})
	local Knock = pose({
		Torso = { 0, -0.26, -0.3, -0.24, -0.24, 0 },
		Head = { 0.14, 0.2, 0 },
		ArmR = { -0.85, 0, 0.35 },
		ArmL = { 1.65, 0, -0.05 },
		FootR = { 0.5, -0.5, 0.2 },
		FootL = { -0.45, 0.4, 0.02 },
		LegR = { -0.2, 0, 0.1 },
		LegL = { 0.3, 0, -0.1 },
	})
	local Up = pose({
		Torso = { 0, -0.2, -0.1, -0.02, -0.4, 0 },
		Head = { 0.3, -0.15, 0 },
		ArmR = { 0.75, 0, 0.1 },
		ArmL = { 1.7, 0, -0.35 },
		FootR = { 0.6, -0.5, 0.15 },
		FootL = { -0.55, 0.4, 0 },
		LegR = { -0.2, 0, 0.1 },
		LegL = { 0.3, 0, -0.1 },
	})
	local Aim = pose({
		Torso = { 0, -0.22, -0.15, -0.12, 0.3, 0 },
		Head = { 0.1, -0.25, 0 },
		ArmR = { 1.62, 0, -0.1 },
		ArmL = { 1.45, 0, 0.75 },
		FootR = { 0.6, -0.6, 0.25 },
		FootL = { -0.55, 0.55, 0 },
		LegR = { -0.5, 0, 0.14 },
		LegL = { 0.5, 0, -0.14 },
	})

	local Drop = pose({
		Torso = { 0, -0.1, -0.05, -0.05, 0.25, 0 },
		Head = { 0.05, -0.2, 0 },
		ArmR = { 1.7, 0, -0.1 },
		ArmL = { 1.55, 0, 0.75 },
		LegR = { 0.55, 0, 0.16 },
		LegL = { -0.15, 0, -0.14 },
	})
	-- Planted before Kane's crystal.
	local Guard = pose({
		Torso = { 0, -0.3, -0.12, -0.12, 0.3, 0 },
		Head = { 0.1, -0.25, 0 },
		ArmR = { 1.68, 0, -0.1 },
		ArmL = { 1.5, 0, 0.75 },
		FootR = { 0.7, -0.65, 0.28 },
		FootL = { -0.62, 0.6, 0 },
		LegR = { -0.5, 0, 0.14 },
		LegL = { 0.5, 0, -0.14 },
	})

	-- Seconds: down, the hand on the crystal, the giant's step beside them, the first shot, off the rock.
	local LAND, THERE, STEP, SHOT, OFF = 1.66, 2.62, 3.86, 4.68, 5.48
	local ONE, TWO = 3.02, 3.34 -- the knocks
	local out: any = {
		Length = 7.6,
		Burst = BURST,
		Hands = { Doc = BURST + bravoOut.FREE[bravoOut.DOC] },
	}
	local function plan(stage: any)
		if stage.Plan then return stage.Plan end
		local shut, kane = stage.Shut[bravoOut.DOC], stage.Shut[bravoOut.KANE]
		local _, squad = bravoOut.Ground(stage.Site, bravoOut.DOC)
		local from = shut.Position - Vector3.new(0, 3, 0)
		local front, face = Near.At(stage.Places[bravoOut.KANE].LookVector).Unit, Near.At(kane.LookVector).Unit
		-- Kane's crystal beside his face; Doc turned half to the side the fight is on, so both faces and the hand
		-- between them are seen from there.
		local hand = kane.Position + face * 1.88 + face:Cross(Vector3.yAxis) * 0.86 + Vector3.new(0, 0.85, 0)
		local facing = (front * 0.5 - face).Unit
		local stand = at(hand) - facing * 2.35 + facing:Cross(Vector3.yAxis) * 1.3
		-- Out over the edge of the rock, between the way his crystal's face looks and the breaker.
		local way = (squad + Near.At(stage.Places[bravoOut.DOC].LookVector)).Unit
		local land = at(from) + way * 8
		local base = at(kane.Position)
		local p: any = {
			From = from,
			Way = way,
			Face = face,
			Front = front,
			Hand = hand,
			Stand = stand,
			Facing = facing,
			Land = land,
			Slid = land + way * 0.5,
			Kane = kane.Position + face * 1.1 + Vector3.new(0, 1.2, 0),
		}
		-- Where the server had it come up (BravoRaised), else where it always looks for room for it first.
		local _, comes = bravoOut.ComesFrom(stage.Site)
		p.Giant = stage.GiantAt or base + comes * bravoOut.COMES_OUT
		p.Before = base + front * 3.6 + face * 0.6
		p.Guard = base + front * 10.6 - face * 0.4
		p.Chest, p.GiantHead = p.Giant + Vector3.new(0, 7, 0), p.Giant + Vector3.new(0, 10, 0)
		stage.Plan = p
		return p
	end
	out.Actors = function(stage: any)
		local p = plan(stage)
		local yaw0 = select(2, stage.Shut[bravoOut.DOC]:ToEulerAnglesYXZ())
		local toKane, atKane, toGiant = Acts.YawTo(p.Slid, p.Kane), Near.Yaw(p.Facing), Acts.YawTo(p.Before, p.Giant)
		local mid = p.Slid:Lerp(p.Stand, 0.42) + p.Face * 0.7
		-- His fist: on the crystal, off it and back, twice; out along the crystal's own face, so it never goes in. Slow
		-- away, hard back.
		local FIST = {
			{ 2.5, 0 },
			{ 2.72, 0 },
			{ ONE - 0.13, 1 },
			{ ONE - 0.1, 1 },
			{ ONE, 0 },
			{ ONE + 0.04, 0 },
			{ TWO - 0.12, 1 },
			{ TWO - 0.09, 1 },
			{ TWO, 0 },
			{ TWO + 0.05, 0 },
			{ 9, 0 },
		}
		local off = (at(p.Stand) - at(p.Hand)).Unit * 1.15 + Vector3.new(0, 0.5, 0)
		local function fist(stage_: any)
			return p.Hand + off * math.clamp(Acts.Curve.At(FIST, stage_.Clock), 0, 1)
		end
		local cast: any = {
			Doc = {
				Appears = BURST,
				IsSmooth = true,
				Spring = { 15, 0.72 },
				Springs = {
					{ 1.2, 22, 0.8 },
					{ 1.62, 18, 0.65 },
					{ 1.98, 11, 0.8 },
					{ 2.1, 15, 0.75 },
					{ 2.6, 20, 0.75 },
					{ ONE - 0.2, 26, 0.8 },
					{ TWO + 0.1, 13, 0.85 },
					{ STEP, 20, 0.7 },
					{ OFF - 0.04, 11, 0.8 },
					{ OFF + 0.12, 16, 0.75 },
				},
				Lag = { Torso = 0, Head = 0.03, ArmR = 0.05, ArmL = 0.02, Legs = 0 },
				Keys = {
					{ 1.2, Out },
					{ 1.26, Out },
					{ 1.46, Reach },
					{ 1.6, Reach },
					{ 1.72, Skid },
					{ 1.92, Skid },
					{ 2.06, Go },
					{ 2.18, Cover },
					{ 2.3, Cover },
					{ 2.42, Nearer },
					{ 2.6, There },
					{ 2.7, There },
					{ ONE - 0.13, Draw },
					{ ONE, Knock },
					{ ONE + 0.04, Knock },
					{ TWO - 0.12, Draw },
					{ TWO, Knock },
					{ STEP - 0.02, Knock },
					{ STEP + 0.18, Up },
					{ STEP + 0.36, Up },
					{ STEP + 0.6, Aim },
					{ OFF - 0.14, Aim },
					{ OFF, Drop },
					{ OFF + 0.2, Drop },
					{ OFF + 0.4, Guard },
					{ 9, Guard },
				},
				Way = {
					{ 1.2, at(p.From) },
					{ LAND, p.Land },
					{ 1.84, p.Slid },
					{ 1.96, p.Slid },
					{ 2.3, mid },
					{ 2.6, p.Stand },
					{ 2.8, p.Stand },
					{ STEP + 0.3, p.Stand },
					{ STEP + 0.62, p.Before },
					{ STEP + 0.7, p.Before },
					{ OFF - 0.06, p.Before - p.Front * 0.3 },
					{ OFF + 0.28, p.Guard },
					{ OFF + 0.4, p.Guard },
					{ 9, p.Guard },
				},
				Lift = {
					{ 1.2, p.From.Y },
					{ 1.4, 4.1 },
					{ LAND, 0 },
					{ 2.12, 0 },
					{ 2.3, 1.7 },
					{ 2.48, ROCK },
					{ STEP + 0.3, 3.5 },
					{ STEP + 0.6, 3.1 },
					{ OFF - 0.06, 3.1 },
					{ OFF + 0.08, 3.4 },
					{ OFF + 0.28, 0 },
					{ 9, 0 },
				},
				Turn = {
					{ 1.2, yaw0 },
					{ 1.5, toKane },
					{ 2.3, toKane },
					{ 2.55, atKane },
					{ STEP + 0.24, atKane },
					{ STEP + 0.5, toGiant },
					{ OFF, toGiant },
					{ OFF + 0.3, Acts.YawTo(p.Guard, p.Giant) },
					{ 9, Acts.YawTo(p.Guard, p.Giant) },
				},
				Mode = {
					{ 1.2, "Air" },
					{ LAND, "Stand", 0.12 },
					{ 2.0, "Jog", 0.16 },
					{ 2.58, "Stand", 0.2 },
					{ OFF, "Air", 0.1 },
					{ OFF + 0.26, "Stand", 0.12 },
				},
				Skate = { { 1.2, false }, { LAND - 0.24, Acts.KNEEL_R, 0.24 }, { LAND + 0.4, false } },
				Feet = { { 1.2, false }, { LAND, Acts.KNEEL_R }, { 1.94, false } },
				Keep = { { 1.2, 0, 0 }, { 2.0, 1, 1 } },
				Hands = {
					{
						Arm = "L",
						On = fist,
						Keys = { { 2.48, 0 }, { THERE, 1 }, { STEP + 0.36, 1 }, { STEP + 0.5, 0 } },
					},
					{ Arm = "L", On = "Fore", Keys = { { STEP + 0.46, 0 }, { STEP + 0.64, 1 }, { 9, 1 } } },
				},
				Looks = {
					{ 1.2, p.Kane },
					{ STEP + 0.06, p.GiantHead, 0.16 },
					{ OFF + 0.12, Near.Nearest(p.GiantHead), 0.2 },
					{ OFF + 0.86, p.GiantHead, 0.2 },
				},
				Moods = {
					{ 1.2, "Shout" },
					{ 1.5, "Scared" },
					{ 1.9, "Shout" },
					{ 2.62, "Worried" },
					{ 2.86, "Shout" },
					{ TWO + 0.16, "Determined" },
					{ STEP + 0.1, "Surprised" },
					{ STEP + 0.4, "Determined" },
					{ SHOT, "Shout" },
					{ OFF + 0.8, "Aim" },
				},
				Kicks = {
					{ LAND, Acts.Channel.TORSO + 1, -3 },
					{ THERE, Acts.Channel.TORSO + 3, -2.4 },
					{ THERE, Acts.Channel.TORSO + 2, -3 },
					{ ONE, Acts.Channel.TORSO + 4, 2.2 },
					{ TWO, Acts.Channel.TORSO + 4, 2.6 },
					{ STEP, Acts.Channel.TORSO + 1, -1.6 },
					{ OFF + 0.28, Acts.Channel.TORSO + 1, -3 },
				},
			},
		}
		return Near.Settle(cast)
	end
	out.Order = { "Doc" }
	out.Lines = {
		{ 1.26, 4, "--im! KANE!", "Shout" },
		{ 2.84, 4, "Hang on, Kane!", "Shout" },
		{ SHOT - 0.12, 4, "Get AWAY from him!", "Shout" },
		{ OFF + 0.2, 4, "Kane's still in there! Hurry!", "Shout" },
	}
	out.Sounds = {
		{ BURST, "DocThrown", "Doc" },
		{ 1.98, "DocRuns", "Doc" },
		{ THERE - 0.03, "DocKnocks", "Doc" },
		{ STEP + 0.12, "DocTurns", "Doc" },
		{ OFF - 0.07, "DocJumps", "Doc" },
	}
	out.Setup = function(stage: any)
		local p = plan(stage)
		local crust = Kit.Crust(stage, "Doc", BURST)
		local cue = stage.Cue
		local back = (p.Giant - at(p.Before)).Unit
		local NEXT, ease = SHOT + 0.46, Acts.Curve.Ease
		-- One of the crystal's own pieces comes down by him as he scrambles: that is what the arm goes up for.
		local shard = Kit.Prism("Shard", 1.1)
		if shard then shard.Parent = stage.Folder end
		local fell, hits = p.Slid:Lerp(p.Stand, 0.3) + p.Face * 3.2, 2.24
		table.insert(stage.Steps, function(t)
			local left = math.max(hits - t, 0)
			local gone = ease((t - STEP) / 0.8)
			if not shard then return end
			shard.CFrame = if t < 1.4
				then CFrame.new(0, -600, 0)
				else stage.Origin * CFrame.new(
					fell + Vector3.new(left * 5, 1.1 + 26 * left + 20 * left * left - 4 * gone, -left * 3)
				) * CFrame.Angles(0.35 + left * 7, 0.4, 0.3 + left * 3)
		end)
		cue(hits, function()
			stage.Puff(fell, 0.4)
			Kit.Chips(stage, fell + Vector3.yAxis, Vector3.yAxis, 1)
			stage.Shake(0.4, 0.2)
		end)
		cue(LAND, function()
			Kit.Skid(stage, p.Land, p.Way, 0.9)
			crust.Shed(0.5, 1)
		end)
		cue(1.8, function()
			Kit.Skid(stage, p.Slid, p.Way, 0.4)
		end)
		cue(2.05, function()
			crust.Shed(0.4, 0.7)
		end)
		cue(THERE, function()
			Kit.Clap(stage, p.Hand, 0.6)
			crust.Shed(0.8, 0.8)
		end)
		for _, blow in { ONE, TWO } do
			cue(blow, function()
				Kit.Clap(stage, p.Hand, 0.7)
				Kit.Chips(stage, p.Hand, at(p.Stand) - at(p.Hand) + Vector3.yAxis, 0.7)
				stage.Shake(0.35, 0.14)
			end)
		end
		cue(STEP + 0.03, function()
			Kit.Clap(stage, p.Stand + Vector3.new(0, 9, 0), 0.5)
		end)
		for _, shot in { SHOT, NEXT } do
			cue(shot, function()
				stage.Fire("Doc", p.Chest)
				Kit.Clap(stage, p.Chest - back * 1.6, 1.3)
				stage.Shake(0.6, 0.16)
			end)
		end
		cue(OFF + 0.28, function()
			Kit.Skid(stage, p.Guard, p.Front, 0.8)
			crust.Clear()
		end)
	end
	return out
end

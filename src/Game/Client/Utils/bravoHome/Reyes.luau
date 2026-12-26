-- Reyes out of his crystal, the first (Bravo.md: an arm out to his people, he counts them, the other hand on the
-- radio). For him no time has passed: he comes out of the light still firing at a T-Rex who is not there, still holding
-- the others back with the arm behind him; the arm finds nobody. He goes round after it, one turn all the way: the
-- three in their crystals, counted, the call to the commander he was making when it took him, and who answers it by
-- being there. Seconds are after B, the burst.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Acts = require(script.Parent.Acts)
local Kit = require(script.Parent.Kit)
local Near = require(script.Parent.Near)
local bravoOut = require(ReplicatedStorage.Shared.Utils.bravoOut)

local FLAT = Vector3.new(1, 0, 1)
local UP = Vector3.yAxis
local B = 1.2 -- the burst
-- Seconds after it: down on a knee, the slide over.
local LAND, STOP = 0.58, 0.96
-- His shots at the beast: from inside the light on, never a stop.
local SHOTS = table.freeze({ 0.03, 0.13, 0.23, 0.33, 0.43, 0.53, 0.64, 0.74, 0.84, 0.92, 1.0 })
return function(): any
	local pose = Acts.Pose
	local P = {
		-- Out of the light in the lunge it took him in, longer: the gun arm on the beast, the other flung further back.
		Fly = pose({
			Torso = { 0, -0.1, -0.1, -0.05, 0.5, 0.05 },
			Head = { 0.12, -0.42, 0 },
			ArmR = { 1.75, 0, 0.12 },
			ArmL = { -1.35, 0, -0.85 },
			LegR = { 0.95, 0, 0.1 },
			LegL = { -0.85, 0, -0.14 },
		}),
		-- The ground is not where it was: down on the back knee.
		Land = pose({
			Torso = { 0, -1.12, -0.2, -0.42, 0.45, -0.08 },
			Head = { 0.42, -0.4, 0 },
			ArmR = { 1.95, 0, 0.15 },
			ArmL = { -1.0, 0, -1.2 },
			LegR = { 0.4, 0, 0.1 },
			LegL = { -0.4, 0, -0.1 },
		}),
		-- Sliding on it, the gun coming up after a head that stands as high as a house.
		Slide = pose({
			Torso = { 0, -0.95, 0, -0.05, 0.42, 0.05 },
			Head = { 0.3, -0.4, 0 },
			ArmR = { 1.95, 0, 0.12 },
			ArmL = { -1.25, 0, -0.95 },
			LegR = { 0.4, 0, 0.1 },
			LegL = { -0.4, 0, -0.1 },
		}),
		-- Nothing there. The gun stays up; the head comes out from behind it.
		Gone = pose({
			Torso = { 0, -0.4, 0.05, 0.08, 0.42, 0 },
			Head = { 0.25, -0.3, 0.1 },
			ArmR = { 1.6, 0, 0.12 },
			ArmL = { -1.0, 0, -0.75 },
			LegR = { 0.3, 0, 0.12 },
			LegL = { -0.3, 0, -0.12 },
		}),
		-- The arm behind him feels for them, and closes on air: he follows it round.
		Feel = pose({
			Torso = { 0, -0.2, 0.05, -0.05, 0.75, 0.05 },
			Head = { 0, 0.5, 0 },
			ArmR = { 1.05, 0, 0.35 },
			ArmL = { -0.75, 0, -1.25 },
			LegR = { 0.2, 0, 0.12 },
			LegL = { -0.2, 0, -0.12 },
		}),
		-- Out to each of them, his gun hand at the radio.
		Count = pose({
			Torso = { 0, -0.08, -0.08, -0.04, 0.1, 0.03 },
			Head = { 0.05, 0, 0.08 },
			ArmR = { 2.5, 0, 0.45 },
			ArmL = { 1.6, 0, -0.3 },
			LegR = { 0.12, 0, 0.12 },
			LegL = { -0.16, 0, -0.12 },
		}),
		CountOn = pose({
			Torso = { 0, -0.12, -0.12, -0.08, 0.3, 0.05 },
			Head = { 0.05, 0, 0.1 },
			ArmR = { 2.55, 0, 0.5 },
			ArmL = { 1.5, 0, -0.75 },
			LegR = { 0.12, 0, 0.12 },
			LegL = { -0.16, 0, -0.12 },
		}),
		-- He stops in the middle of the call. Everything he was holding up comes down, the gun with it (held up over a
		-- smile it read as a cheer).
		See = pose({
			Torso = { 0, 0.04, 0.14, 0.13, 0.08, 0.02 },
			Head = { 0.12, 0, 0.06 },
			ArmR = { 1.5, 0, 0.55 },
			ArmL = { 0.7, 0, -0.65 },
			LegR = { -0.05, 0, 0.1 },
			LegL = { 0.08, 0, -0.1 },
		}),
		Breathe = pose({
			Torso = { 0, -0.2, 0, -0.12, 0.05, 0.04 },
			Head = { 0.08, 0, 0.14 },
			ArmR = { 0.3, 0, 0.2 },
			ArmL = { 0.12, 0, -0.18 },
			LegR = { -0.05, 0, 0.1 },
			LegL = { 0.08, 0, -0.1 },
		}),
		-- The gun comes up again with the turn, on to them.
		Off = pose({
			Torso = { 0, -0.12, 0, -0.05, 0.25, 0.02 },
			Head = { 0.05, 0.15, 0.04 },
			ArmR = { 0.95, 0, 0.35 },
			ArmL = { 0.9, 0, -0.1 },
			LegR = { -0.2, 0, 0.14 },
			LegL = { 0.2, 0, -0.14 },
		}),
		Aim = pose({
			Torso = { 0, -0.2, 0, -0.14, -0.3, 0 },
			Head = { 0.05, 0.28, -0.06 },
			ArmR = { 1.6, 0, -0.32 },
			ArmL = { 1.5, 0, 0.7 },
			LegR = { -0.35, 0, 0.16 },
			LegL = { 0.35, 0, -0.16 },
		}),
	}
	local data = {}
	return {
		Length = 6.6,
		Burst = B,
		-- The live body takes over (the server walks him on from there).
		Hands = { Reyes = B + bravoOut.FREE[bravoOut.REYES] },
		Actors = function(stage: any)
			local shut, place = stage.Shut[bravoOut.REYES], stage.Places[bravoOut.REYES]
			local from, low = shut.Position * FLAT, shut.Position.Y - 3
			local out = (place.LookVector * FLAT).Unit
			-- Blown clear over the rock, down on the sand past it with room for the knee behind him.
			local land = from + out * (bravoOut.ROCK.End + 2)
			local stop = land + out * 2.4
			local mira, kane, doc, machine =
				stage.Shut[bravoOut.MIRA].Position,
				stage.Shut[bravoOut.KANE].Position,
				stage.Shut[bravoOut.DOC].Position,
				stage.Breaker
			local toThem = stop + ((kane - stop) * FLAT).Unit * 0.8
			local facing = Acts.YawTo(Vector3.zero, shut.LookVector * FLAT)
			local field = Acts.YawTo(Vector3.zero, out)
			-- The beast he is firing at stood out there, as high as a house.
			local beast = stop + shut.LookVector * FLAT * 60 + UP * 19
			local target = toThem + out * 50 + UP * 2.5
			data = { Beast = beast, Land = land, Stop = stop, Out = out }
			return {
				Reyes = {
					Appears = B,
					IsSmooth = true,
					Keys = {
						{ B, "ShutReyes" },
						{ B + 0.3, P.Fly },
						{ B + LAND + 0.04, P.Land },
						{ B + 0.86, P.Slide },
						{ B + 1.1, P.Gone },
						{ B + 1.26, P.Feel },
						{ B + 1.48, P.Count },
						{ B + 1.86, P.CountOn },
						{ B + 2.2, P.See },
						{ B + 2.6, P.Breathe },
						{ B + 2.85, P.Breathe },
						{ B + 3.08, P.Off },
						{ B + 3.34, P.Aim },
						{ B + 5.4, P.Aim },
					},
					Way = {
						{ B, from },
						{ B + LAND, land },
						{ B + STOP, stop },
						{ B + STOP + 0.04, stop },
						{ B + 1.25, stop },
						{ B + 1.75, toThem },
						{ B + 1.8, toThem },
					},
					Lift = {
						{ B, low },
						{ B + 0.2, low + 2.7 },
						{ B + LAND, 0 },
						{ B + LAND + 0.04, 0 },
						{ B + LAND + 0.08, 0 },
					},
					Turn = {
						{ B, facing },
						{ B + 1.04, facing },
						{ B + 1.45, Acts.YawTo(stop, kane) },
						{ B + 1.8, Acts.YawTo(stop, mira) },
						{ B + 2.25, Acts.YawTo(stop, machine) },
						{ B + 2.8, Acts.YawTo(stop, machine) + 0.06 },
						{ B + 3.35, field },
						{ B + 3.4, field },
					},
					Mode = { { B, "Air" }, { B + STOP, "Stand", 0.12 } },
					Skate = { { B + LAND - 0.1, Acts.KNEEL_L, 0.12 } },
					Feet = { { B, Acts.KNEEL_L }, { B + 1.0, false } },
					Lag = { Head = 0, ArmL = 0.05 },
					Springs = { { B, 17, 0.7 }, { B + 2.2, 12, 0.85 }, { B + 2.9, 17, 0.78 } },
					Looks = {
						{ B, beast },
						{ B + 1.08, kane, 0.2 },
						{ B + 1.46, doc, 0.15 },
						{ B + 1.68, mira, 0.16 },
						{ B + 1.95, Near.Nearest(machine + UP * 11), 0.24 },
						{ B + 2.95, target, 0.25 },
					},
					-- At the radio the gun lies back over his shoulder, out of his own face and off everybody; let
					-- down, it hangs a little ahead, its muzzle off the sand.
					Gun = {
						{ 0, CFrame.identity },
						{ B + 1.25, CFrame.Angles(0.8, 0, 0), 0.25 },
						{ B + 1.98, CFrame.Angles(0.6, 0, 0), 0.4 },
						{ B + 2.95, CFrame.identity, 0.4 },
					},
					Hands = { { Arm = "L", On = "Fore", Keys = { { B + 3.1, 0 }, { B + 3.36, 1 }, { B + 5.4, 1 } } } },
					Moods = {
						{ B, "Shout" },
						{ B + 0.98, "Surprised" },
						{ B + 1.3, "Alarmed" },
						{ B + 1.6, "Worried" },
						{ B + 2.08, "Surprised" },
						{ B + 2.35, "Relieved" },
						{ B + 2.72, "Grin" },
						{ B + 3.1, "Determined" },
					},
					Breath = { 0.7, 1.4 },
					Laughs = { { B + 2.5, 0.55, 0.05, 3 } },
				},
			}
		end,
		Setup = function(stage: any)
			local cue = stage.Cue
			local crust = Kit.Crust(stage, "Reyes", B)
			cue(B + LAND, function()
				Kit.Skid(stage, data.Land, data.Out, 1)
				stage.Shake(0.8, 0.25)
				crust.Shed(0.4, 1)
			end)
			cue(B + LAND + 0.18, function()
				Kit.Skid(stage, data.Land:Lerp(data.Stop, 0.7), data.Out, 0.6)
			end)
			cue(B + 1.25, function()
				crust.Shed(0.75, 1.3)
			end)
			cue(B + 2.35, function()
				crust.Shed(0.5, 0.3)
			end)
			cue(B + 3.05, function()
				crust.Shed(1, 0.8)
				crust.Clear()
			end)
			for _, at in SHOTS do
				cue(B + at, function()
					stage.Fire("Reyes", data.Beast + UP * stage.Random:NextNumber(-2, 2))
				end)
			end
		end,
		-- Heard on the radio by everybody. The call is the one he was still making in the station ("Commander...
		-- anyone...").
		Lines = {
			{ B + 0.05, 1, "Stay behind me! Stay be--", "Shout" },
			{ B + 1.2, 1, "Commander, come i--", "Worried" },
			{ B + 2.25, 1, "...You came back.", "Relieved" },
			{ B + 3.8, 1, "Three more. Let's get them out.", "Determined" },
		},
		Sounds = {
			{ B + 0.02, "ReyesLands", "Reyes" },
			{ B + 1.1, "ReyesTurns", "Reyes" },
			{ B + 2.14, "ReyesSees", "Reyes" },
			{ B + 2.98, "ReyesReady", "Reyes" },
		},
	}
end

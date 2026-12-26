-- Mira out of her crystal, the second (Bravo.md: lost in what is in her hands, and it always ends up out of them; she
-- looks up last of all). It took her at full stretch after her rifle. The burst lets go of both: the rifle first, blown
-- out of the next crystal and turning over in the air, and her after it, eyes on it and on nothing else. She has it out
-- of the air, comes down sliding on a knee with it, looks it over, pleased, and only then looks up. Seconds are after
-- B, the burst.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Acts = require(script.Parent.Acts)
local Kit = require(script.Parent.Kit)
local Near = require(script.Parent.Near)
local bravoOut = require(ReplicatedStorage.Shared.Utils.bravoOut)
local bravoShut = require(script.Parent.Parent.bravoShut)

local FLAT = Vector3.new(1, 0, 1)
local UP = Vector3.yAxis
local B = 1.2 -- the burst
-- Seconds after the burst: her boots down on the rock, off its edge after it, the rifle in her hand, down on a knee,
-- the slide over.
local LAND, LEAP, CATCH, DOWN, STOP = 0.3, 0.66, 0.96, 1.2, 1.6
local GRAVITY = 46
-- The rifle from the root in the crystal.
local CAUGHT = bravoShut.RIFLE
return function(): any
	local pose = Acts.Pose
	local P = {
		-- The reach the crystal took her in, let go: longer, thrown up off her feet.
		Fly = pose({
			Torso = { 0, 0, -0.2, -0.35, 0.35, -0.1 },
			Head = { 0.6, -0.3, 0 },
			ArmR = { 2.6, 0, 0.2 },
			ArmL = { -1.0, 0, -0.5 },
			LegR = { 0.7, 0, 0.1 },
			LegL = { -0.9, 0, -0.1 },
		}),
		-- Down on ground that is not where it was, nearly on her face, a hand to it, and never a look at it.
		Trip = pose({
			Torso = { 0, -0.7, -0.4, -0.85, 0.2, 0.1 },
			Head = { 0.95, -0.1, 0 },
			ArmR = { 1.5, 0, 0.7 },
			ArmL = { 0.9, 0, -0.9 },
			LegR = { 1.0, 0, 0.1 },
			LegL = { -0.8, 0, -0.1 },
		}),
		-- After it.
		Chase = pose({
			Torso = { 0, -0.2, -0.2, -0.35, 0.1, 0 },
			Head = { 0.75, 0, 0 },
			ArmR = { 2.2, 0, 0.2 },
			ArmL = { 0.6, 0, -0.8 },
			LegR = { 0.6, 0, 0.1 },
			LegL = { -0.6, 0, -0.1 },
		}),
		-- Off the ground whole, one long line from the back boot to the hand.
		Dive = pose({
			Torso = { 0, 0.1, -0.2, -0.4, 0.3, 0 },
			Head = { 0.75, -0.2, 0 },
			ArmR = { 2.75, 0, 0.1 },
			ArmL = { -0.7, 0, -0.75 },
			LegR = { 0.25, 0, 0.1 },
			LegL = { -1.0, 0, -0.12 },
		}),
		-- Down on a knee and sliding on it, sat back against the slide, the rifle held up in her fist.
		Knees = pose({
			Torso = { 0, -0.95, 0.12, 0.1, -0.15, 0.05 },
			Head = { 0.25, 0.1, 0 },
			ArmR = { 2.35, 0, 0.35 },
			ArmL = { 0.9, 0, -1.1 },
			LegR = { 0.4, 0, 0.1 },
			LegL = { -0.4, 0, -0.1 },
		}),
		-- Brought down before her, the other hand to it: hers again.
		Hug = pose({
			Torso = { 0, -1.0, 0, -0.3, -0.1, 0.03 },
			Head = { -0.35, 0.05, 0.05 },
			ArmR = { 1.25, 0, -0.58 },
			ArmL = { 1.35, 0, 0.3 },
		}),
		-- Turned to look at its other side, the head cocked the other way.
		Check = pose({
			Torso = { 0, -0.95, 0.03, -0.18, 0.2, -0.06 },
			Head = { -0.32, -0.1, -0.24 },
			ArmR = { 1.5, 0, -0.6 },
			ArmL = { 1.5, 0, 0.3 },
		}),
		-- Oh.
		Up = pose({
			Torso = { 0, -0.85, 0.06, 0.06, 0, 0 },
			Head = { 0.24, 0, 0.12 },
			ArmR = { 1.23, 0, -0.6 },
			ArmL = { 1.25, 0, 0.3 },
		}),
		Rise = pose({
			Torso = { 0, -0.4, -0.12, -0.24, 0.1, 0 },
			Head = { 0.22, 0, 0 },
			ArmR = { 1.7, 0, -0.5 },
			ArmL = { 1.45, 0, 0.35 },
			LegR = { 0.3, 0, 0.12 },
			LegL = { -0.3, 0, -0.12 },
		}),
		Aim = pose({
			Torso = { 0, -0.2, 0, -0.14, -0.3, 0 },
			Head = { -0.02, 0.26, -0.1 },
			ArmR = { 1.55, 0, -0.32 },
			ArmL = { 1.5, 0, 0.75 },
			LegR = { -0.35, 0, 0.16 },
			LegL = { 0.35, 0, -0.16 },
		}),
	}
	local data = {}
	-- The left hand against the fore end, not through it: its end a little short of the gun's line, the way the arm
	-- comes at it.
	local function support(stage: any, actor: any): Vector3
		local fore = Acts.Point(stage, actor, "Fore")
		local shoulder = Acts.Commander.PartNow(actor.Body, 1) * Vector3.new(-1, 0.5, 0)
		return fore - (fore - shoulder).Unit * 0.2
	end
	-- Where the rifle is, `t` seconds after the burst, and turned how: out of the crystal it was stuck in, up over her
	-- and down to her hand, once round on the way and into the line her fist takes it in.
	local function rifle(t: number): CFrame
		local at = data.From.Position + data.Speed * t - UP * (GRAVITY / 2 * t * t)
		return CFrame.new(at)
			* CFrame.fromAxisAngle(data.Axis, data.Angle * math.min(t / CATCH, 1.15))
			* data.From.Rotation
	end
	return {
		Length = 6.6,
		Burst = B,
		Hands = { Mira = B + bravoOut.FREE[bravoOut.MIRA] },
		Actors = function(stage: any)
			local shut, place, machine = stage.Shut[bravoOut.MIRA], stage.Places[bravoOut.MIRA], stage.Breaker
			local from, low = shut.Position * FLAT, shut.Position.Y - 3
			local out = (place.LookVector * FLAT).Unit
			-- Thrown on to the flat of the rock, off its edge, down on the sand past it.
			local land, dive, met, down, stop =
				from + out * 5,
				from + out * (bravoOut.ROCK.FlatTo + 0.4),
				from + out * 11.4,
				from + out * (bravoOut.ROCK.End + 2.4),
				from + out * (bravoOut.ROCK.End + 4.6)
			local rock = bravoOut.ROCK.High
			local lift = {
				{ B, low },
				{ B + 0.14, rock + 1.2 },
				{ B + LAND, rock },
				{ B + LAND + 0.04, rock },
				{ B + LEAP - 0.12, rock },
				{ B + LEAP - 0.04, rock + 0.1 },
				{ B + LEAP + 0.05, rock + 0.75 },
				{ B + 0.85, rock + 1.6 },
				{ B + DOWN, 0 },
				{ B + DOWN + 0.04, 0 },
				{ B + DOWN + 0.08, 0 },
			}
			local yaw0, yawOut = Acts.YawTo(Vector3.zero, shut.LookVector * FLAT), Acts.YawTo(Vector3.zero, out)
			-- The slide swings her round toward the machine's side, off the way she was going: never more than a skid
			-- gives.
			local swung = yawOut + math.clamp(Near.Wrap(Acts.YawTo(stop, machine) - yawOut), -1, 1)
			local target = stop + out * 50 + UP * 2.5
			data = {
				From = shut * CAUGHT,
				Out = out,
				Land = land,
				Down = down,
				Stop = stop,
			}
			-- The hand's place at the catch: over her in the dive; and the rifle's line there, its muzzle up ahead of
			-- her.
			data.Hold = met + UP * (Acts.Curve.At(lift, B + CATCH) + 4.95) + out * 1.1 + out:Cross(UP) * 0.45
			local grip = CFrame.lookAt(Vector3.zero, out + UP * 1.1)
			local axis, angle = (grip * data.From.Rotation:Inverse()):ToAxisAngle()
			if angle < 0 then
				axis, angle = -axis, -angle
			end
			-- Once round and that much more, whichever way is the shorter of the two.
			if angle > math.pi then
				axis, angle = -axis, 2 * math.pi - angle
			end
			data.Axis, data.Angle = axis, angle + 2 * math.pi
			return {
				Mira = {
					Appears = B,
					IsSmooth = true,
					Keys = {
						{ B, "MiraChase" },
						{ B + 0.14, P.Fly },
						{ B + LAND + 0.05, P.Trip },
						{ B + 0.56, P.Chase },
						{ B + LEAP + 0.09, P.Dive },
						{ B + CATCH, P.Dive },
						{ B + DOWN + 0.04, P.Knees },
						{ B + STOP - 0.14, P.Knees },
						{ B + 1.78, P.Hug },
						{ B + 2.08, P.Check },
						{ B + 2.28, P.Check },
						{ B + 2.45, P.Up },
						{ B + 2.88, P.Up },
						{ B + 3.08, P.Rise },
						{ B + 3.36, P.Aim },
						{ B + 5.4, P.Aim },
					},
					Way = {
						{ B, from },
						{ B + LAND, land },
						{ B + LEAP, dive },
						{ B + CATCH, met },
						{ B + DOWN, down },
						{ B + STOP, stop },
						{ B + STOP + 0.04, stop },
					},
					Lift = lift,
					Turn = {
						{ B, yaw0 },
						{ B + 0.42, yawOut },
						{ B + DOWN, yawOut },
						{ B + STOP - 0.02, swung },
						{ B + STOP + 0.02, swung },
						{ B + 2.9, swung },
						{ B + 3.35, yawOut },
						{ B + 3.4, yawOut },
					},
					Mode = {
						{ B, "Air" },
						{ B + LAND + 0.08, "Run", 0.12 },
						{ B + LEAP - 0.05, "Air", 0.16 },
						{ B + STOP, "Stand", 0.12 },
					},
					Skate = {
						{ B + LAND - 0.08, { { 0.5, 0.75, 0.05 }, { -0.5, -1.0, 0.7 } }, 0.1 },
						{ B + LEAP, false, 0.1 },
						{ B + DOWN - 0.1, Acts.KNEEL_L, 0.12 },
					},
					Feet = { { B, Acts.KNEEL_L }, { B + 2.86, false } },
					Keep = { { B, 1, 1 } },
					Lag = { Head = 0, ArmR = 0, ArmL = 0.06 },
					Springs = { { B, 18, 0.72 }, { B + STOP, 16, 0.78 }, { B + 2.4, 18, 0.7 } },
					Looks = {
						{
							B,
							function()
								return rifle(math.clamp(stage.Clock - B, 0, CATCH)).Position
							end,
						},
						{ B + CATCH, "Gun" },
						{ B + 2.36, stop + out * 30 + UP * 6, 0.18 },
						{ B + 2.62, Near.Nearest(machine + UP * 11), 0.22 },
						{ B + 3.08, target, 0.22 },
					},
					Hands = {
						{
							Arm = "R",
							On = function()
								local at = rifle(math.clamp(stage.Clock - B, 0, CATCH + 0.05))
								return (at * stage.Actors.Mira.Gun.C1).Position
							end,
							Keys = {
								{ B + 0.62, 0 },
								{ B + CATCH - 0.06, 1 },
								{ B + CATCH + 0.02, 1 },
								{ B + CATCH + 0.2, 0 },
							},
						},
						{ Arm = "L", On = support, Keys = { { B + STOP, 0 }, { B + 1.82, 1 }, { B + 5.4, 1 } } },
					},
					Moods = {
						{ B, "Scared" },
						{ B + LAND, "Effort" },
						{ B + CATCH, "Grin" },
						{ B + 1.8, "Glad" },
						{ B + 2.4, "Surprised" },
						{ B + 2.85, "Grin" },
						{ B + 3.2, "Determined" },
						{ B + 3.5, "Aim" },
					},
					-- Across her, to be looked over: turned in the fist as she turns it in the dig, then rolled to its
					-- other side; back in line to fire.
					Gun = {
						{ 0, CFrame.identity },
						{ B + STOP - 0.1, CFrame.Angles(0, 0.75, 0), 0.42 },
						{ B + 1.95, CFrame.Angles(0, 0.8, 0.7), 0.25 },
						{ B + 2.32, CFrame.Angles(0, 0.75, 0), 0.22 },
						{ B + 2.86, CFrame.identity, 0.46 },
					},
					-- The crystal shaken out of her hair like a dog shakes off water, and her eyes never leave it.
					Kicks = {
						{ B + 1.86, Acts.Channel.HEAD + 1, 11 },
						{ B + 1.9, Acts.Channel.TORSO + 4, 5 },
						{ B + 1.95, Acts.Channel.HEAD + 1, -20 },
						{ B + 1.99, Acts.Channel.TORSO + 4, -9 },
						{ B + 2.05, Acts.Channel.HEAD + 1, 18 },
						{ B + 2.09, Acts.Channel.TORSO + 4, 6 },
						{ B + 2.15, Acts.Channel.HEAD + 1, -9 },
					},
					Breath = { 0.7, 1.2 },
					Layer = function(_, t, _, _, actor: any)
						local gun = actor.Gun
						if gun.Free then gun.Free.Frame = rifle(t - B) end
					end,
				},
			}
		end,
		Setup = function(stage: any)
			local cue = stage.Cue
			local crust = Kit.Crust(stage, "Mira", B)
			local mira = stage.Actors.Mira
			local gun = mira.Gun
			-- Thrown so that its GRIP is at the hand's place at the catch.
			local offset = (CFrame.fromAxisAngle(data.Axis, data.Angle) * data.From.Rotation) * gun.C1.Position
			data.Speed = (data.Hold - offset - data.From.Position + UP * (GRAVITY / 2 * CATCH * CATCH)) / CATCH
			cue(B, function()
				gun.Grip.Enabled = false
				gun.Handle.Anchored = true
				-- On its own way (rifle): Still, so the engine's own fall leaves it alone.
				gun.Free = { Frame = data.From }
			end)
			cue(B + LAND, function()
				crust.Shed(0.35, 1)
			end)
			cue(B + CATCH, function()
				local hand = Acts.Commander.PartNow(mira.Body, 3) * Vector3.new(0, -1, 0)
				Acts.Take(stage, mira, 0.16)
				Kit.Clap(stage, hand, 0.5)
				Acts.Commander.Kick(mira.Body, Acts.Channel.ARM_R, 5)
			end)
			cue(B + DOWN, function()
				Kit.Skid(stage, data.Down, data.Out, 1)
				stage.Shake(0.7, 0.25)
				crust.Shed(0.5, 1.2)
			end)
			cue(B + DOWN + 0.18, function()
				Kit.Skid(stage, data.Down:Lerp(data.Stop, 0.6), data.Out, 0.7)
			end)
			cue(B + 1.92, function()
				crust.Shed(0.6, 1)
			end)
			cue(B + 2.06, function()
				crust.Shed(0.6, 0.8)
			end)
			cue(B + 2.95, function()
				crust.Shed(1, 0.8)
				crust.Clear()
			end)
		end,
		-- Heard on the radio by everybody; Reyes's from wherever he is.
		Lines = {
			{ B + CATCH, 3, "Got it!", "Grin" },
			{ B + 2.42, 3, "...Where did everybody go?", "Surprised" },
			{ B + 3.85, 1, "Mira! With me!", "Shout" },
		},
		Sounds = {
			{ B + 0.02, "RifleFlies", "Mira" },
			{ B + 0.93, "MiraCatches", "Mira" },
			{ B + 1.16, "MiraSlides", "Mira" },
			{ B + 1.66, "MiraChecks", "Mira" },
			{ B + 2.84, "MiraReady", "Mira" },
		},
	}
end

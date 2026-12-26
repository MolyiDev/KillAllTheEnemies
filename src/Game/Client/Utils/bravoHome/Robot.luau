-- GOOBER himself in the four's scenes: StallController's own robot, rig and thruster, with none of its clips' sounds (a
-- scene has its own). Made well before it is seen: a clip its Animator loads cold plays nothing at first.
local Workspace = game:GetService("Workspace")
local Pieces = require(script.Parent.Parent.Parent.Controllers.StallController.Pieces)
local Rig = require(script.Parent.Parent.Parent.Controllers.StallController.Rig)

local Robot = {}

-- Out of sight, far under the map.
local AWAY = CFrame.new(0, -600, 0)

export type TRobot = {
	Screen: SurfaceGui,
	-- His Heart at `frame`, in the world.
	Place: (frame: CFrame) -> (),
	-- A clip from `clock`, blended in (cut with a blend of 0).
	Play: (clip: string, clock: number, blend: number?) -> (),
	Step: (clock: number) -> (),
	Thrust: (power: number, dt: number) -> (),
	Destroy: () -> (),
}

function Robot.New(): TRobot
	local holder = Instance.new("Folder")
	holder.Name = "BravoRobot"
	holder.Parent = Workspace
	local robot = Pieces.NewRobot(AWAY, holder)
	local rig = robot.Rig
	if rig then Rig.Warm(rig) end
	return {
		Screen = robot.Screen,
		Place = function(frame: CFrame)
			if rig then
				Rig.Place(rig, frame)
			else
				robot.Model:PivotTo(frame)
			end
		end,
		Play = function(clip: string, clock: number, blend: number?)
			if not rig then return end
			Rig.Play(rig, clip, clock, if blend == 0 then nil else blend)
			if blend == 0 then rig.Blend:Cancel() end
		end,
		Step = function(clock: number)
			if rig then Rig.Step(rig, clock) end
		end,
		Thrust = function(power: number, dt: number)
			Pieces.ThrustRobot(robot, power, dt)
		end,
		Destroy = function()
			if rig then Rig.Destroy(rig) end
			holder:Destroy()
		end,
	}
end

return Robot

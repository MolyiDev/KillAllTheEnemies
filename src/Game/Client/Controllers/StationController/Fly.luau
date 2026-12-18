-- A camera flown round the station by hand, to look at it closely in its own light: WASD, Q and E down and up, Shift
-- faster, the view turned with the right mouse button held.
local UserInputService = game:GetService("UserInputService")

local Fly = {}

local SPEED, FAST = 16, 48
-- Radians a pixel.
local TURN = 0.004
local KEYS = {
	[Enum.KeyCode.W] = Vector3.new(0, 0, -1),
	[Enum.KeyCode.S] = Vector3.new(0, 0, 1),
	[Enum.KeyCode.A] = Vector3.new(-1, 0, 0),
	[Enum.KeyCode.D] = Vector3.new(1, 0, 0),
	[Enum.KeyCode.Q] = Vector3.new(0, -1, 0),
	[Enum.KeyCode.E] = Vector3.new(0, 1, 0),
}

export type TFly = { At: Vector3, Yaw: number, Pitch: number }

function Fly.New(from: Vector3, at: Vector3): TFly
	local pitch, yaw = CFrame.lookAt(from, at):ToEulerAnglesYXZ()
	return { At = from, Yaw = yaw, Pitch = pitch }
end

function Fly.Step(fly: TFly, dt: number): CFrame
	local isTurning = UserInputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton2)
	UserInputService.MouseBehavior = if isTurning
		then Enum.MouseBehavior.LockCurrentPosition
		else Enum.MouseBehavior.Default
	if isTurning then
		local moved = UserInputService:GetMouseDelta()
		fly.Yaw -= moved.X * TURN
		fly.Pitch = math.clamp(fly.Pitch - moved.Y * TURN, -1.5, 1.5)
	end
	local turn = CFrame.fromEulerAnglesYXZ(fly.Pitch, fly.Yaw, 0)
	local way = Vector3.zero
	if not UserInputService:GetFocusedTextBox() then
		for key, each in KEYS do
			if UserInputService:IsKeyDown(key) then
				way += each
			end
		end
	end
	if way.Magnitude > 0 then
		local isFast = UserInputService:IsKeyDown(Enum.KeyCode.LeftShift)
		fly.At += turn:VectorToWorldSpace(way.Unit) * (if isFast then FAST else SPEED) * dt
	end

	return turn + fly.At
end

return Fly

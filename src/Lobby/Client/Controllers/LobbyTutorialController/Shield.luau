-- What takes every press but the one the tutorial asks for: four catchers round the lit button, or one over the whole
-- screen while none is lit. The spotlight only dims: under it a press on a dimmed EXIT would still go through. The call
-- beside the target stands over it (UI/Spotlight's own gui).
local Players = game:GetService("Players")

export type TShield = {
	-- Leaves `target` open, or nothing.
	SetHole: (target: GuiObject?) -> (),
	-- Follows its target: every frame while it is up.
	Step: () -> (),
	-- Takes no press any more; Foot still answers.
	Lift: () -> (),
	-- The screen's very bottom, in AbsolutePosition's px: the HUD's own gui stops short of it on a phone.
	Foot: () -> number,
	Destroy: () -> (),
}

-- Px at 1080 round the target its own hand and brackets reach.
local PAD = 10

local Shield = {}

function Shield.New(order: number): TShield
	local screen = Instance.new("ScreenGui")
	screen.Name = "TutorialShield"
	screen.DisplayOrder = order
	screen.ResetOnSpawn = false
	screen.ScreenInsets = Enum.ScreenInsets.None
	-- Its px start where every GuiObject's AbsolutePosition does.
	local origin = Instance.new("Frame")
	origin.Name = "Origin"
	origin.BackgroundTransparency = 1
	origin.Size = UDim2.fromOffset(0, 0)
	origin.Parent = screen

	local sides: { TextButton } = table.create(4)
	for index = 1, 4 do
		local side = Instance.new("TextButton")
		-- Never a place for a pad's selection (GamepadController's catchers).
		side.Name = "Catcher"
		side.Text = ""
		side.AutoButtonColor = false
		side.Selectable = false
		side.BackgroundTransparency = 1
		side.BorderSizePixel = 0
		side.Parent = screen
		sides[index] = side
	end

	local hole: GuiObject? = nil
	local drawnFrom, drawnTo = Vector2.new(-1, -1), Vector2.new(-1, -1)
	local drawnSize = Vector2.zero

	local function step()
		local size = screen.AbsoluteSize
		local from, to = Vector2.zero, Vector2.zero
		local target = hole
		if target and target.Parent and target.AbsoluteSize.X > 0 then
			local pad = math.round(PAD * size.Y / 1080)
			local at = target.AbsolutePosition - origin.AbsolutePosition
			from = Vector2.new(math.round(at.X) - pad, math.round(at.Y) - pad)
			to = from + Vector2.new(math.round(target.AbsoluteSize.X), math.round(target.AbsoluteSize.Y))
			to += Vector2.new(2 * pad, 2 * pad)
		end
		if from == drawnFrom and to == drawnTo and size == drawnSize then return end
		drawnFrom, drawnTo, drawnSize = from, to, size
		local tall = to.Y - from.Y
		-- Over it, under it, and either side of it; with no hole the one under it is the whole screen.
		sides[1].Size = UDim2.new(1, 0, 0, math.max(from.Y, 0))
		sides[2].Position = UDim2.fromOffset(0, to.Y)
		sides[2].Size = UDim2.new(1, 0, 1, -to.Y)
		sides[3].Position = UDim2.fromOffset(0, from.Y)
		sides[3].Size = UDim2.fromOffset(math.max(from.X, 0), tall)
		sides[4].Position = UDim2.fromOffset(to.X, from.Y)
		sides[4].Size = UDim2.new(1, -to.X, 0, tall)
	end

	screen.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	step()

	return {
		SetHole = function(target: GuiObject?)
			hole = target
			step()
		end,
		Step = step,
		Lift = function()
			for _, side in sides do
				side.Visible = false
			end
		end,
		Foot = function(): number
			return origin.AbsolutePosition.Y + screen.AbsoluteSize.Y
		end,
		Destroy = function()
			screen:Destroy()
		end,
	}
end

return Shield

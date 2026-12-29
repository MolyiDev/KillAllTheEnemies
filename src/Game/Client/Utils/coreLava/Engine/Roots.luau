-- The living crystal's own, breaking out of the floor on the lava's banks (the field's Crystals): the shower's crystal in
-- violet, driven up out of the floor as the mission's is (meteorPieces.Drive, VFX.md 125), its light with it. Violet is the
-- living crystal's alone. And the map's blue ones going out before it, one after another, their light drawn in to where it
-- breaks out: who owns them hands them over in Roots.Blue.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local coreField = require(ReplicatedStorage.Shared.Utils.coreField)
local meteorFx = require(script.Parent.Parent.Parent.meteorFx)
local meteorPieces = require(script.Parent.Parent.Parent.meteorPieces)
local Air = require(script.Parent.Air)
local Pace = require(script.Parent.Pace)
local Sight = require(script.Parent.Sight)
local Tune = require(script.Parent.Tune)

local Roots = {}

local UP = Vector3.yAxis
-- No blue in it: that is the cave's own crystals' (meteorLayouts.PALETTES).
local PALETTE = "Living"
local PACE = 2.1
-- How it beats at rest: a fuse of FUSE seconds with this much of it left.
local FUSE, REST = 13, 11.5
local BLOW = 45
-- The blue ones that hang on give up the last of their light over this long, the farthest first.
local DARKENS = 3

type TRoot = {
	Drawn: meteorPieces.TCrystal,
	Feet: Vector3,
	At: number,
	IsOut: boolean,
	IsStood: boolean,
	IsDead: boolean,
}

-- The map's blue crystals: the middle of each, the box it fills, what puts it out, and what breaks it once it is dark (nil for one that stays;
-- `isLate`: long broken, so gone at once).
export type TBlue = {
	At: Vector3,
	Frame: CFrame,
	Size: Vector3,
	Out: () -> (),
	-- What takes the last of its light, from the second stage on (nil: it keeps what Out left it).
	Dark: (() -> ())?,
	Break: ((isLate: boolean) -> ())?,
	IsOut: boolean?,
	IsDark: boolean?,
}
Roots.Blue = {} :: { TBlue }

local roots: { TRoot } = {}
local going: { { At: Vector3, When: number, Out: (isLate: boolean) -> (), Blue: TBlue, IsBreak: boolean, IsDark: boolean } } =
	{}
local reusableParts: { BasePart } = {}
local reusableFrames: { CFrame } = {}

local function turnOf(up: Vector3, degrees: number): CFrame
	local side = if math.abs(up.X) < 0.9 then Vector3.xAxis else Vector3.zAxis
	local right = side:Cross(up).Unit
	return CFrame.fromMatrix(Vector3.zero, right, up) * CFrame.Angles(0, math.rad(degrees), 0)
end

-- What is due done; `isLate` for a player who comes in after it.
local function putOut(clock: number, isLate: boolean)
	for index = #going, 1, -1 do
		local blue = going[index]
		if clock < blue.When then continue end
		going[index] = going[#going]
		going[#going] = nil
		-- A stage before did it.
		if isLate and not blue.IsBreak and not blue.IsDark and blue.Blue.IsOut then continue end
		if not blue.IsBreak then blue.Blue.IsOut = true end
		blue.Out(isLate)
		if isLate then continue end
		if blue.IsBreak then Air.Splinter(blue.Blue.Frame, blue.Blue.Size) end
	end
end

function Roots.Start(field: coreField.TField, home: Instance, clock: number)
	for index, row in field.Crystals do
		Pace.Wait()
		local up = if row.up
			then Vector3.new(row.up.x or row.up[1], row.up.y or row.up[2], row.up.z or row.up[3])
			else UP
		local feet = Vector3.new(row.x, row.y, row.z)
		local drawn = meteorPieces.NewCrystal(
				-- One stage's are drawn while the one's before still stand.
			-(Tune.Stage * 100 + index),
			row.kind or index,
			feet,
			turnOf(up.Unit, row.turn or 0),
			1,
			row.size,
			PALETTE
		)
		-- The lava's lamps are the budget: its own glow is enough.
		drawn.Light.Enabled = false
		meteorPieces.DropShine(drawn)
		drawn.Model.Parent = home
		local isOut = clock > row.at + 2
		if isOut then
			meteorPieces.Show(drawn)
		else
			drawn.GrownFrom = math.huge
		end
		table.insert(roots, { Drawn = drawn, Feet = feet, At = row.at, IsOut = isOut, IsStood = false, IsDead = false })
	end

	local far = 1
	for _, blue in Roots.Blue do
		Pace.Wait()
		far = math.max(far, (blue.At - field.Origin).Magnitude)
	end
	-- The dark ones come to pieces as the blow of the burst gets there.
	for _, blue in Roots.Blue do
		Pace.Wait()
		if not blue.Break then continue end
		table.insert(going, {
			At = blue.At,
			When = Tune.BURST + 0.15 + (blue.At - field.Origin).Magnitude / BLOW,
			Out = blue.Break,
			Blue = blue,
			IsBreak = true,
			IsDark = false,
		})
	end
	for _, blue in Roots.Blue do
		Pace.Wait()
		local share = 1 - (blue.At - field.Origin).Magnitude / far
		local dark = blue.Dark
		if Tune.Stage > 1 and dark then
			if blue.IsDark then continue end
			blue.IsDark = true
			-- Who comes in now has not seen the first stage take most of it.
			if not blue.IsOut then blue.Out() end
			blue.IsOut = true
			table.insert(going, {
				At = blue.At,
				When = Tune.LATER + DARKENS * share,
				Out = dark,
				Blue = blue,
				IsBreak = false,
				IsDark = true,
			})
			continue
		end
		table.insert(going, {
			At = blue.At,
			When = Tune.DRAIN_FROM + (Tune.DRAIN_TO - Tune.DRAIN_FROM) * share,
			Out = blue.Out,
			Blue = blue,
			IsBreak = false,
			IsDark = false,
		})
	end
	putOut(clock - 0.5, true)
end

-- Nothing more moves on it, nor flies off it.
local function still(root: TRoot)
	root.IsDead = true
	local hum = root.Drawn.Hum
	hum.Rate, hum.Motes.Rate = 0, 0
	-- Nobody steps it from here on, so it is watched with the rest.
	local parts: { BasePart } = {}
	for _, thing in root.Drawn.Model:GetDescendants() do
		if thing:IsA("BasePart") then table.insert(parts, thing) end
	end
	Sight.One(parts, meteorPieces.MiddleOf(root.Drawn), 0, Sight.CLEAR, root.Drawn.Faded)
end

function Roots.Step(clock: number, dt: number)
	putOut(clock, false)

	local count = 0
	table.clear(reusableParts)
	table.clear(reusableFrames)
	for _, root in roots do
		-- Dead: Dead puts it out, and nothing lights it again.
		if not root.IsDead and Tune.Stage > 4 and root.IsStood then still(root) end
		if root.IsDead then continue end
		if not root.IsOut and clock >= root.At then
			root.IsOut = true
			local floor = root.Feet.Y
			meteorPieces.Drive(
				root.Drawn,
				clock,
				PACE,
				function(at: Vector3, way: Vector3, _color: Color3, isLast: boolean)
					meteorFx.Shove(at, way, floor)
					if not isLast then return end
					meteorFx.Grow(root.Feet, meteorPieces.MiddleOf(root.Drawn))
					Air.OnFeel(root.Feet, 0.9, 0.3)
				end
			)
			Air.OnFeel(root.Feet, 0.8, 0.3)
		end
		if not root.IsOut then continue end
		root.IsStood = true
		count = meteorPieces.Step(root.Drawn, clock, dt, REST, FUSE, reusableParts, reusableFrames, count)
	end
	if count > 0 then Workspace:BulkMoveTo(reusableParts, reusableFrames, Enum.BulkMoveMode.FireCFrameChanged) end
end

-- Every one that stands: its middle, where it grows from, what it is drawn by and what leaves it still.
export type TLiving = { At: Vector3, Feet: Vector3, Parts: { Instance }, Stop: () -> () }
function Roots.Living(): { TLiving }
	local living = {}
	for _, root in roots do
		if not root.IsStood or root.IsDead then continue end
		table.insert(living, {
			At = meteorPieces.MiddleOf(root.Drawn),
			Feet = root.Feet,
			Parts = root.Drawn.Model:GetDescendants(),
			Stop = function()
				still(root)
			end,
		})
	end
	return living
end

function Roots.Clear()
	for _, root in roots do
		meteorPieces.FreeCrystal(root.Drawn)
	end
	table.clear(roots)
	table.clear(going)
end

return Roots

-- Pictures streamed in at full size before they are first shown. The engine loads a SurfaceAppearance's maps only once
-- they are drawn, and only as sharp as they are drawn: PreloadAsync skips them, and a copy parked under the world gets
-- their smallest one, so a dome came up bare or blurred and its pattern snapped on. So a copy is drawn before the lens for
-- a while, too faint to be seen (as the tutorial's planet and its Ghosts are), then parked under the world, for good.
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")
local frameLabel = require(script.Parent.frameLabel)

local ghostPictures = {}

local Tune = table.freeze({
	-- This see-through, this wide (studs), this far ahead of the lens (Planet's GHOST, StationController/Ghosts).
	CLEAR = 0.995,
	WIDE = 2,
	AT = CFrame.new(0, 0, -3.2),
	-- Drawn on this long past the moment it is wanted, which may come a little late.
	PAST = 0.5,
	PARKED = CFrame.new(0, -4400, 0),
})

type TGhost = { Part: BasePart, Until: number }

local ghosts: { [string]: TGhost } = {}
local drawn: { TGhost } = {}
local step: RBXScriptConnection? = nil

local function place()
	local now = os.clock()
	local at = Workspace.CurrentCamera.CFrame * Tune.AT
	for i = #drawn, 1, -1 do
		local ghost = drawn[i]
		if now < ghost.Until then
			ghost.Part.CFrame = at
			continue
		end
		ghost.Part.CFrame = Tune.PARKED
		drawn[i] = drawn[#drawn]
		drawn[#drawn] = nil
	end
	if drawn[1] or not step then return end
	step:Disconnect()
	step = nil
end

-- Keeps `part`, a copy wearing the picture, as ghost `name`: parked until it is drawn.
function ghostPictures.Keep(name: string, part: BasePart)
	if ghosts[name] then return end
	part.Name = "GhostPicture"
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Transparency = Tune.CLEAR
	-- (A Texture on it has a see-through of its own.)
	for _, item in part:GetDescendants() do
		if item:IsA("Decal") then item.Transparency = Tune.CLEAR end
	end
	part.Size *= Tune.WIDE / math.max(part.Size.X, part.Size.Y, part.Size.Z)
	part.CFrame = Tune.PARKED
	part.Parent = Workspace
	ghosts[name] = { Part = part, Until = 0 }
end

function ghostPictures.IsKept(name: string): boolean
	return ghosts[name] ~= nil
end

-- Ghost `name`'s picture is wanted `seconds` from now: drawn until then. Asked again, until the later of the two.
function ghostPictures.Draw(name: string, seconds: number)
	local ghost = ghosts[name]
	if not ghost then return end
	ghost.Until = math.max(ghost.Until, os.clock() + seconds + Tune.PAST)
	if not table.find(drawn, ghost) then table.insert(drawn, ghost) end
	if not step then step = RunService.PreRender:Connect(frameLabel("GhostPictures", place)) end
end

return ghostPictures

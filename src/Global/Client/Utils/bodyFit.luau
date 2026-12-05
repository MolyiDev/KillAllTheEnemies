-- A pose keyed in studs for an avatar's own size, laid on a body of another (a class's own, an ultimate's:
-- GlobalServer/Utils/bodySize, GlobalClient/Utils/bodyScale). A weapon that poses its holder's arm keeps what it
-- measures of its tool at the tool's unit size (Unit) and grows its frames by the body's size as it writes them
-- (Sized): the tool in the hands was grown with the body. First person's copy of a tool is always drawn at its unit
-- size, so a controller draws by `Of` in third person and by 1 in its own view. A rigid R6 arm is turned onto its hand
-- by ReachArm.
local bodyFit = {}

-- An R6 root's height: a body's size is its root's over it.
local ROOT_HEIGHT = 2

-- How many times an avatar's own size the body of `root` is.
function bodyFit.Of(root: BasePart?): number
	return if root then root.Size.Y / ROOT_HEIGHT else 1
end

-- How many times its own size `tool` has been grown (with the body holding it): what a point measured on it now is
-- divided by to keep it at the tool's unit size.
function bodyFit.Unit(tool: Tool): number
	local scale = tool:GetScale()
	return if scale > 0 then scale else 1
end

-- `frame`, worked out for an avatar's own size, on a body `scale` times as big: its offset grown, its turn kept.
function bodyFit.Sized(frame: CFrame, scale: number): CFrame
	return if scale == 1 then frame else CFrame.new(frame.Position * scale) * frame.Rotation
end

-- Turns the shoulder `joint` of `torso` the least that points its arm's hand end (`handEnd`, in the arm's space, at the
-- body's size) at `target` (world), written over the Animator's pose; returns the arm's frame.
function bodyFit.ReachArm(torso: BasePart, joint: Motor6D, target: Vector3, handEnd: CFrame): CFrame
	local jointWorld = torso.CFrame * joint.C0
	local c1Inverse = joint.C1:Inverse()
	local rest = (c1Inverse * handEnd).Position
	local to = jointWorld:PointToObjectSpace(target)
	local rotation = CFrame.identity
	if rest.Magnitude > 1e-3 and to.Magnitude > 1e-3 then
		local axis = rest.Unit:Cross(to.Unit)
		local angle = math.acos(math.clamp(rest.Unit:Dot(to.Unit), -1, 1))
		if axis.Magnitude > 1e-5 then rotation = CFrame.fromAxisAngle(axis.Unit, angle) end
	end
	joint.Transform = rotation
	return jointWorld * rotation * c1Inverse
end

return bodyFit

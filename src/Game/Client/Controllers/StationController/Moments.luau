-- The commander's moments on the dig (PlanTutorial.md section 3), each a short scene with the player's avatar copied
-- as the commander (Commander) while the match runs on under it: the Orbital Cannon as a scene of its own (Cannon: it
-- waits for the press, Press, and says Prompt, Press and Land). The scan is no moment (the user's, 2026-12-20: a ray
-- from the sky in play, TutorialController/Ray). Gestures are made with the whole arm, the head and the body: an R6
-- hand has no fingers.
-- A plain module: StationController makes one, steps it as the camera's script and hands the camera back after.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local Cannon = require(script.Parent.Cannon)
local Clips = require(script.Parent.Clips)
local Commander = require(script.Parent.Commander)
local Overlay = require(script.Parent.Overlay)
local Shard = require(script.Parent.Shard)

local Moments = {}

export type TKind = "Cannon"

-- What a moment is about: where it looks (the T-Rex), and that thing's size.
export type TArgs = {
	Target: Vector3,
	Size: number?,
	-- Each named beat as it comes (Prompt, Press, Land).
	OnBeat: (name: string) -> (),
}

export type TMoment = {
	Kind: TKind,
	Args: TArgs,
	Clock: number,
	Body: Commander.TBody,
	Model: Model,
	-- Where the commander stands (the root's frame, turned to the target) and where they end (handed back to the body).
	Frame: CFrame,
	EndFrame: CFrame,
	Overlay: Overlay.TOverlay,
	Caller: Model?,
	-- The caller's button's weld to its body, pressed in on "Press".
	Button: Weld?,
	-- The Cannon's scene, for that kind.
	Cannon: Cannon.TCannon?,
	-- The shard once it is in their hand, and for how long it has been.
	Shard: Shard.TShard?,
	ShardFor: number,
}

local FLAT = Vector3.new(1, 0, 1)
-- Seconds from the catch the shard is thrust all the way up, and its shine opens.
local PRESENT = Cannon.T.RAISE + 0.12

local function still(part: BasePart)
	part.Anchored = false
	part.CanCollide, part.CanQuery, part.CanTouch, part.Massless = false, false, false, true
	part.CastShadow = false
end

-- The caller (Models.OrbitalCaller, Models.md section 103): its parts welded to its Body, the Body to the hand by its
-- Grip; or a stand-in of its size while it is not in the place. Its Button rides a weld of its own (pressed: Press).
local function newCaller(): (Model, Weld?)
	local models = ReplicatedStorage:FindFirstChild("Models")
	local source = if models then models:FindFirstChild("OrbitalCaller") else nil
	if source and source:IsA("Model") and source.PrimaryPart then
		local model = source:Clone()
		local body = model.PrimaryPart :: BasePart
		local buttonWeld: Weld? = nil
		for _, item in model:GetDescendants() do
			if not item:IsA("BasePart") then continue end
			still(item)
			if item == body then continue end
			local weld = Instance.new("Weld")
			weld.Part0, weld.Part1 = body, item
			weld.C0 = body.CFrame:ToObjectSpace(item.CFrame)
			weld.Parent = item
			if item.Name == "Button" then buttonWeld = weld end
		end
		return model, buttonWeld
	end
	local model = Instance.new("Model")
	model.Name = "OrbitalCaller"
	local body = Instance.new("Part")
	body.Name = "Body"
	body.Size = Vector3.new(0.96, 1.5, 0.4)
	body.Color = Color3.fromRGB(46, 50, 62)
	still(body)
	body.Parent = model
	model.PrimaryPart = body
	return model, nil
end

-- `kind` played on a copy of `character` (its root's frame turned to the target), lit and letterboxed.
function Moments.New(kind: TKind, character: Model, args: TArgs): TMoment?
	local root = character:FindFirstChild("HumanoidRootPart")
	if not root or not root:IsA("BasePart") then return nil end
	local copy = Commander.Copy(character)
	if not copy then return nil end
	local models = ReplicatedStorage:FindFirstChild("Models")
	local clips = if models then models:FindFirstChild("StationClips") else nil
	copy.Parent = Workspace
	local body = Commander.New(copy, if clips then Clips.From(clips) else nil)
	local at = root.Position
	local toward = (args.Target - at) * FLAT
	if toward.Magnitude < 1e-3 then toward = root.CFrame.LookVector * FLAT end
	local frame = CFrame.lookAt(at, at + toward.Unit)
	Commander.Place(body, frame)
	Commander.Face(body, toward.Unit)
	local moment: TMoment = {
		Kind = kind,
		Args = args,
		Clock = 0,
		Body = body,
		Model = copy,
		Frame = frame,
		EndFrame = frame,
		Overlay = Overlay.New(),
		Caller = nil,
		Button = nil,
		Cannon = nil,
		Shard = nil,
		ShardFor = 0,
	}
	-- The overlay opens in the black (the intro's way): a moment cuts in on the letterbox at once.
	Overlay.Black(moment.Overlay, 0, 60)
	if kind == "Cannon" then
		-- Held in both hands before the chest (Commander.Device), not in the fist.
		local caller, button = newCaller()
		caller.Parent = copy
		moment.Caller, moment.Button = caller, button
	end
	if kind == "Cannon" then
		moment.Cannon = Cannon.New(body, moment.Overlay, frame, args.Target, moment.Caller, moment.Button, args.OnBeat)
	end
	return moment
end

-- The Cannon is called (the player's press, or for them): its scene goes on from where it waits.
function Moments.Press(moment: TMoment)
	if moment.Cannon then Cannon.Press(moment.Cannon) end
end

-- The shard his armor threw out flies to the commander over `flight` seconds: the Cannon's scene has a hand go up for
-- it. Gives back where it sits in that hand, asked each frame (nil with no Cannon's scene).
function Moments.Shard(moment: TMoment, flight: number): (() -> CFrame)?
	local cannon = moment.Cannon
	if not cannon then return nil end
	Cannon.Shard(cannon, flight)
	return function(): CFrame
		return Shard.CatchFrame(moment.Body)
	end
end

-- It is there: `model` is in that hand from now on.
function Moments.Caught(moment: TMoment, model: Model)
	local shard = Shard.Hold(model, moment.Body)
	moment.Shard = shard
	Shard.Strike(shard)
end

-- They flip it into the other hand (Shard.Flip), once it is held up.
function Moments.Flip(moment: TMoment)
	if moment.Shard then Shard.Flip(moment.Shard) end
end

-- A frame of the moment; gives back the camera, and whether it is over.
function Moments.Step(moment: TMoment, dt: number): (CFrame, number, boolean)
	moment.Clock += dt
	local cannon = moment.Cannon
	if not cannon then
		local camera = Workspace.CurrentCamera
		return camera.CFrame, camera.FieldOfView, true
	end
	local frame, fov, isOver = Cannon.Step(cannon, dt)
	Commander.Step(moment.Body, dt)
	local shard = moment.Shard
	if shard then
		local was = moment.ShardFor
		moment.ShardFor = was + dt
		-- Thrust up: what a find out of a chest has round it opens behind it.
		if was < PRESENT and moment.ShardFor >= PRESENT then Shard.Present(shard) end
		Shard.Step(shard, moment.Body, dt, frame.Position)
		-- The lens goes with it from hand to hand, most of the way and a beat behind.
		local head = Commander.HeadNow(moment.Body).Position
		local want = Shard.Position(shard):Lerp(head, 0.3)
		local look = cannon.LookAt or Commander.HandNow(moment.Body).Position + Vector3.yAxis * 0.7
		cannon.LookAt = look:Lerp(want, 1 - math.exp(-3.5 * dt))
	end
	Overlay.Step(moment.Overlay, dt)
	return frame, fov, isOver
end

-- Its scene let go of, the commander and the letterbox left standing for what goes on from it (Boarding's THeld).
function Moments.Release(moment: TMoment)
	if moment.Cannon then Cannon.Destroy(moment.Cannon) end
end

-- Its letterbox slides away over the player's view (Overlay.Leave), never cut.
function Moments.Destroy(moment: TMoment)
	Moments.Release(moment)
	if moment.Shard then Shard.Destroy(moment.Shard) end
	Overlay.Leave(moment.Overlay)
	moment.Model:Destroy()
end

return Moments

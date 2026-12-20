-- The commander's moments on the dig (PlanTutorial.md section 3), each a short scene with the player's avatar copied
-- as the commander (Commander) while the match runs on under it: the caller raised for the scan (its ring rings out on
-- the beat "Pulse"), the head shaken at five pods and a hand to the chest for one ("One"), and the Orbital Cannon as a
-- scene of its own (Cannon: it waits for the press, Press, and says Prompt, Press and Land). Gestures are made with the
-- whole arm, the head and the body: an R6 hand has no fingers.
-- A plain module: StationController makes one, steps it as the camera's script and hands the camera back after.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local Cannon = require(script.Parent.Cannon)
local Clips = require(script.Parent.Clips)
local Commander = require(script.Parent.Commander)
local Overlay = require(script.Parent.Overlay)

local Moments = {}

export type TKind = "Scan" | "OnePod" | "Cannon"

-- What a moment is about: where it looks (Bravo's middle, the crystal, the T-Rex), and that thing's size.
export type TArgs = {
	Target: Vector3,
	Size: number?,
	-- Each named beat as it comes (Pulse, One, Prompt, Press, Land).
	OnBeat: (name: string) -> (),
}

export type TMoment = {
	Kind: TKind,
	Args: TArgs,
	Clock: number,
	Done: { [string]: boolean },
	Body: Commander.TBody,
	Model: Model,
	-- Where the commander stands (the root's frame, turned to the target) and where they end (handed back to the body).
	Frame: CFrame,
	EndFrame: CFrame,
	Overlay: Overlay.TOverlay,
	Caller: Model?,
	CallerWeld: Weld?,
	-- The caller's button's weld to its body, pressed in on "Press".
	Button: Weld?,
	Shake: number,
	-- The lens kicked wider by a blow, easing back.
	Kick: number,
	Random: Random,
	-- The Cannon's scene, for that kind.
	Cannon: Cannon.TCannon?,
}

local Tune = table.freeze({
	-- The Cannon's is its own (Cannon: it waits for the press).
	LENGTHS = table.freeze({ Scan = 5.6, OnePod = 4.4 }),
	-- The scan: the caller up, the ring out on PULSE (StationController starts it so that falls on the server's wave).
	PULSE = 1.25,
	-- The caller in the right hand (from the Right Arm's middle): at the hand's end, standing up out of the fist when
	-- the arm is held out ahead (its +Y along the arm's -Z), its button's face out along the arm.
	GRIP = CFrame.new(0, -1.0, -0.15) * CFrame.Angles(-math.pi / 2, 0, 0),
	HAND = Vector3.new(0, -1, 0),
})
Moments.LENGTHS = Tune.LENGTHS
Moments.PULSE = Tune.PULSE

local UP = Vector3.yAxis
local FLAT = Vector3.new(1, 0, 1)

local function ease(share: number): number
	share = math.clamp(share, 0, 1)
	return share * share * (3 - 2 * share)
end

local function span(t: number, from: number, to: number): number
	return math.clamp((t - from) / (to - from), 0, 1)
end

local function shake(clock: number, magnitude: number): CFrame
	if magnitude <= 0 then return CFrame.identity end
	local x = math.sin(clock * 31.7) * 0.5 + math.sin(clock * 53.3 + 1.3) * 0.3
	local y = math.sin(clock * 37.9 + 2) * 0.5 + math.sin(clock * 47.1 + 0.4) * 0.3
	return CFrame.new(x * 0.4 * magnitude, y * 0.4 * magnitude, 0)
		* CFrame.Angles(y * 0.015 * magnitude, x * 0.015 * magnitude, 0)
end

local function once(moment: TMoment, name: string, at: number): boolean
	if moment.Clock < at or moment.Done[name] then return false end
	moment.Done[name] = true
	return true
end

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

-- Where the caller is held: its Grip (on its Body), in the Body's own space.
local function gripOf(caller: Model): CFrame
	local body = caller.PrimaryPart :: BasePart
	local grip = body:FindFirstChild("Grip")
	return if grip and grip:IsA("Attachment") then grip.CFrame else CFrame.new(0, -0.6, 0)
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
		Done = {},
		Body = body,
		Model = copy,
		Frame = frame,
		EndFrame = frame,
		Overlay = Overlay.New(),
		Caller = nil,
		CallerWeld = nil,
		Button = nil,
		Shake = 0,
		Kick = 0,
		Random = Random.new(),
		Cannon = nil,
	}
	-- The overlay opens in the black (the intro's way): a moment cuts in on the letterbox at once.
	Overlay.Black(moment.Overlay, 0, 60)
	if kind == "Scan" or kind == "Cannon" then
		local caller, button = newCaller()
		local arm = copy:FindFirstChild("Right Arm")
		-- The Cannon's is held in both hands before the chest (Commander.Device), not in the fist.
		if kind == "Scan" and arm and arm:IsA("BasePart") and caller.PrimaryPart then
			local weld = Instance.new("Weld")
			weld.Part0, weld.Part1 = arm, caller.PrimaryPart
			weld.C0 = Tune.GRIP
			weld.C1 = gripOf(caller)
			weld.Parent = caller.PrimaryPart
			moment.CallerWeld = weld
		end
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

local function scan(moment: TMoment, t: number): (Vector3, Vector3, number)
	local body = moment.Body
	if once(moment, "ready", 0) then Commander.Pose(body, Commander.POSES.CallerReady, 6, 0.8) end
	if once(moment, "up", Tune.PULSE - 0.32) then Commander.Pose(body, Commander.POSES.CallerUp, 11, 0.62) end
	if once(moment, "pulse", Tune.PULSE) then
		moment.Args.OnBeat("Pulse")
		Overlay.Flash(moment.Overlay, 0.55, 3.2, Color3.fromRGB(214, 170, 255))
		moment.Shake = 2.2
		moment.Kick = 7
	end
	if once(moment, "down", Tune.PULSE + 2.4) then Commander.Pose(body, Commander.POSES.Cool, 4, 1) end
	local frame = moment.Frame
	if t < Tune.PULSE then
		-- Low in front and to the side, looking up past the caller as it goes up.
		local u = ease(t / Tune.PULSE)
		-- Off the shoulder and over the heads round them, the caller going up past the lens.
		local eye = frame * Vector3.new(-4.2 + u * 0.6, 3.4 - u * 0.6, -7.4 + u * 1.2)
		return eye, frame.Position + UP * (1.5 + u * 1.8), 58 - u * 4
	end
	-- Up and back over them: the wave runs out across the field to the four, seen from inside it.
	local u = ease(span(t, Tune.PULSE, Tune.PULSE + 2.2))
	local near = frame * Vector3.new(-3, 0.8, -5)
	local far = frame * Vector3.new(5, 20, 24)
	local look = (frame.Position + UP * 3):Lerp(moment.Args.Target + UP * 4, u)
	return near:Lerp(far, u), look, 56 + u * 12
end

local function onePod(moment: TMoment, t: number): (Vector3, Vector3, number)
	local body = moment.Body
	local poses = Commander.POSES
	for i, at in { 0.15, 0.5, 0.85, 1.2 } do
		if once(moment, `shake{i}`, at) then
			Commander.Pose(body, if i % 2 == 1 then poses.ShakeL else poses.ShakeR, 9, 0.7)
		end
	end
	if once(moment, "still", 1.55) then Commander.Pose(body, poses.Cool, 5, 1) end
	if once(moment, "chest", 1.95) then
		Commander.Pose(body, poses.ChestHand, 5, 0.85)
		Commander.Reach(body, function(): Vector3
			local head = Commander.HeadNow(body)
			return head.Position - UP * 1.55 + head.LookVector * 0.62 - head.RightVector * 0.15
		end, 1)
	end
	if once(moment, "one", 2.6) then moment.Args.OnBeat("One") end
	if once(moment, "down", 3.75) then
		Commander.Reach(body, nil)
		Commander.Pose(body, poses.Cool, 4, 1)
	end
	-- In front of them, a little low, pushing in slowly.
	local frame = moment.Frame
	local u = ease(t / Tune.LENGTHS.OnePod)
	local eye = frame * Vector3.new(1.4 - u * 0.4, 1.0, -7.8 + u * 1.6)
	return eye, frame.Position + UP * 1.6, 46 - u * 4
end

-- A frame of the moment; gives back the camera, and whether it is over.
function Moments.Step(moment: TMoment, dt: number): (CFrame, number, boolean)
	moment.Clock += dt
	local t = moment.Clock
	local cannon = moment.Cannon
	if cannon then
		local frame, fov, isOver = Cannon.Step(cannon, dt)
		Commander.Step(moment.Body, dt)
		Overlay.Step(moment.Overlay, dt)
		return frame, fov, isOver
	end
	local eye, look, fov
	if moment.Kind == "Scan" then
		eye, look, fov = scan(moment, t)
	else
		eye, look, fov = onePod(moment, t)
	end
	Commander.Step(moment.Body, dt)
	Overlay.Step(moment.Overlay, dt)
	moment.Shake = math.max(0, moment.Shake - dt * 3)
	local frame = CFrame.lookAt(eye, look) * shake(t, moment.Shake)
	Workspace.CurrentCamera.Focus = frame * CFrame.new(0, 0, -12)
	moment.Kick *= math.exp(-dt * 5)
	return frame, fov + moment.Kick, t >= (Tune.LENGTHS :: any)[moment.Kind]
end

function Moments.Destroy(moment: TMoment)
	if moment.Cannon then Cannon.Destroy(moment.Cannon) end
	moment.Overlay.Destroy()
	moment.Model:Destroy()
end

return Moments

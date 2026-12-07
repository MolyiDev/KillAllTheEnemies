-- A gun's moving pieces working on a shot: a slide or a bolt running back and home, a hammer, a revolver's cylinder
-- turning a chamber on, a pump worked by the left hand, a break-action's barrels dropping open, a heavy barrel
-- recoiling, a launcher's next rocket pushed in from the front. Each is a child Model of the gun's model named in GunsCore.PIECES, hung by buildGunTool on a Weld of
-- that name; where it goes is on the model (its body's `Pivot` and `Peak` attachments, Models.md section 20), how it
-- gets there is its name's motion here. A picture only, written on this client for every gun it sees fire: nothing
-- replicates. The first-person copy places its own pieces from `Amount`. The Hand Crossbow's pieces are posed together
-- by crossbowAction, the Flare Gun's barrel, shell and ring by flareAction, which a shot and the frame's step here hand
-- on to.
local crossbowAction = require(script.Parent.crossbowAction)
local flareAction = require(script.Parent.flareAction)

local gunAction = {}

-- How a piece moves after a shot, seconds: it waits Delay, goes to the end of its travel over Back, stays Hold and
-- comes home over Home. A snapped piece (thrown by the shot) is out fast and coasts home; a worked one (moved by a
-- hand) eases both ways. A stepped piece never comes home: each shot leaves it one travel further round. A piece that
-- is what the shot sends off (a rocket) is gone from the shot until its Hold is over, then the next one comes home
-- from the far end of its travel.
export type TMotion = {
	Delay: number,
	Back: number,
	Hold: number,
	Home: number,
	IsWorked: boolean?,
	IsStepped: boolean?,
	IsSpent: boolean?,
}

gunAction.MOTIONS = table.freeze({
	-- Back in a blink, home slower: the way out is the hit, the way home is what the eye follows.
	Slide = table.freeze({ Delay = 0, Back = 0.035, Hold = 0, Home = 0.13 }),
	Bolt = table.freeze({ Delay = 0, Back = 0.03, Hold = 0, Home = 0.09 }),
	Barrel = table.freeze({ Delay = 0, Back = 0.04, Hold = 0.02, Home = 0.3 }),
	Hammer = table.freeze({ Delay = 0, Back = 0.05, Hold = 0.07, Home = 0.12 }),
	Cylinder = table.freeze({ Delay = 0.03, Back = 0.14, Hold = 0, Home = 0, IsStepped = true }),
	-- Both land their far end on the cycle sound (WeaponController's CYCLE_DELAY, 0.32 s after the shot).
	Pump = table.freeze({ Delay = 0.2, Back = 0.11, Hold = 0.04, Home = 0.11, IsWorked = true }),
	Break = table.freeze({ Delay = 0.14, Back = 0.14, Hold = 0.16, Home = 0.14, IsWorked = true }),
	-- The launcher's rocket flies off on the shot (gunFx draws it from the muzzle); the next one is pushed in from
	-- the front and coasts into its seat, done in 0.5 s, well inside the Rocket Launcher's second between shots.
	Rocket = table.freeze({ Delay = 0, Back = 0, Hold = 0.22, Home = 0.28, IsSpent = true }),
}) :: { [string]: TMotion }

type TPiece = {
	Name: string,
	Weld: Weld,
	Body: BasePart,
	-- Gone this frame (TMotion.IsSpent), as last written to Body.
	IsGone: boolean,
	Motion: TMotion,
	-- The Weld's C0 at rest, read once, when the gun first fires (one read later may be mid-travel), its inverse,
	-- and where it is now.
	Rest: CFrame,
	Unrest: CFrame,
	Placed: CFrame,
	-- The travel's Pivot in the Handle's space (Rest * Pivot), and back out of the Pivot's space.
	Frame: CFrame,
	Unpivot: CFrame,
	Slide: Vector3,
	Turn: number,
	-- A stepped piece is back where it began after this many steps.
	StepsRound: number,
	At: number,
	-- Where it was when the shot came: a piece still on its way home goes back out from there, never from rest.
	From: number,
	Steps: number,
	IsStepping: boolean,
	Amount: number,
}

type TAction = { Pieces: { TPiece }, ByName: { [string]: TPiece }, IsMoving: boolean }

-- false: a gun already looked at that has no moving piece
local actions: { [Tool]: TAction | false } = {}
local moving: { TAction } = {}

-- Where a piece's travel is read from: its body's Pivot attachment, and what takes Pivot to Peak, as a slide (in
-- Pivot's space) and a turn about Pivot's X (radians). Scaled copies carry scaled attachments, so each reads its own.
function gunAction.Travel(body: BasePart): (CFrame, Vector3, number)
	local pivot = body:FindFirstChild("Pivot")
	local peak = body:FindFirstChild("Peak")
	if not (pivot and pivot:IsA("Attachment") and peak and peak:IsA("Attachment")) then
		return CFrame.identity, Vector3.zero, 0
	end

	local travel = pivot.CFrame:ToObjectSpace(peak.CFrame)
	local up = travel.YVector
	return pivot.CFrame, travel.Position, math.atan2(up.Z, up.Y)
end

-- A piece `amount` of its travel along (1 is its far end, more is further round), in its Pivot's space.
function gunAction.Moved(slide: Vector3, turn: number, amount: number): CFrame
	return CFrame.new(slide * amount) * CFrame.Angles(turn * amount, 0, 0)
end

-- How far along its travel the piece named `name` of `tool` is now: 0 at rest and for a gun with no such piece.
function gunAction.Amount(tool: Tool, name: string): number
	local action = actions[tool]
	local piece = if action then action.ByName[name] else nil
	return if piece then piece.Amount else 0
end

-- Whether the piece named `name` of `tool` is gone now (TMotion.IsSpent): what the first-person copy hides too.
function gunAction.IsGone(tool: Tool, name: string): boolean
	local action = actions[tool]
	local piece = if action then action.ByName[name] else nil
	return piece ~= nil and piece.IsGone
end

-- Where the piece named `name` of `tool` has gone from its rest, in the Handle's space: what a hand holding it goes
-- with. nil at rest and for a gun with no such piece.
function gunAction.Shift(tool: Tool, name: string): CFrame?
	local action = actions[tool]
	local piece = if action then action.ByName[name] else nil
	if not piece or piece.Amount == 0 then return nil end
	return piece.Placed * piece.Unrest
end

-- How far out a piece is `age` seconds after its shot, having been at `from` when it came.
function gunAction.Offset(motion: TMotion, age: number, from: number): number
	age -= motion.Delay
	if age <= 0 then return from end
	if age < motion.Back then
		local left = 1 - age / motion.Back
		local share = if motion.IsWorked then 1 - left * left * (3 - 2 * left) else 1 - left * left
		return from + (1 - from) * share
	end

	age -= motion.Back + motion.Hold
	if age <= 0 then return 1 end
	if age >= motion.Home then return 0 end
	local left = 1 - age / motion.Home
	return if motion.IsWorked then left * left * (3 - 2 * left) else left * left
end

local function find(tool: Tool): TAction | false
	local handle = tool:FindFirstChild("Handle")
	if not handle then return false end

	local pieces: { TPiece } = {}
	local byName: { [string]: TPiece } = {}
	for name, motion in gunAction.MOTIONS do
		local weld = handle:FindFirstChild(name)
		local body = if weld and weld:IsA("Weld") then weld.Part1 else nil
		if not body then continue end

		local pivot, slide, turn = gunAction.Travel(body)
		local rest = (weld :: Weld).C0
		local piece: TPiece = {
			Name = name,
			Weld = weld :: Weld,
			Body = body,
			IsGone = false,
			Motion = motion,
			Rest = rest,
			Unrest = rest:Inverse(),
			Placed = rest,
			Frame = rest * pivot,
			Unpivot = pivot:Inverse(),
			Slide = slide,
			Turn = turn,
			StepsRound = if turn ~= 0 then math.max(1, math.round(2 * math.pi / math.abs(turn))) else 1,
			At = 0,
			From = 0,
			Steps = 0,
			IsStepping = false,
			Amount = 0,
		}
		pieces[#pieces + 1] = piece
		byName[name] = piece
	end
	if #pieces == 0 then return false end

	return { Pieces = pieces, ByName = byName, IsMoving = false }
end

-- A shot: every moving piece of `tool` is set going.
function gunAction.Kick(tool: Tool)
	crossbowAction.Kick(tool)
	flareAction.Kick(tool)
	local action = actions[tool]
	if action == nil then
		action = find(tool)
		actions[tool] = action
		tool.Destroying:Once(function()
			actions[tool] = nil
		end)
	end
	if not action then return end

	local now = os.clock()
	for _, piece in action.Pieces do
		piece.At = now
		if piece.Motion.IsStepped then
			-- A step still turning is finished at once: the new shot's own step follows it.
			if piece.IsStepping then piece.Steps = (piece.Steps + 1) % piece.StepsRound end
			piece.IsStepping = true
		else
			piece.From = piece.Amount
		end
	end

	if action.IsMoving then return end
	action.IsMoving = true
	moving[#moving + 1] = action
end

function gunAction.Step(now: number)
	crossbowAction.Step(now)
	flareAction.Step(now)
	for index = #moving, 1, -1 do
		local action = moving[index]
		local isMoving = false
		for _, piece in action.Pieces do
			local motion = piece.Motion
			local age = now - piece.At
			local amount
			if motion.IsStepped then
				local share = math.clamp((age - motion.Delay) / motion.Back, 0, 1)
				if share >= 1 and piece.IsStepping then
					piece.IsStepping = false
					piece.Steps = (piece.Steps + 1) % piece.StepsRound
				end
				amount = piece.Steps + if piece.IsStepping then 1 - (1 - share) * (1 - share) else 0
				isMoving = isMoving or piece.IsStepping
			else
				amount = gunAction.Offset(motion, age, piece.From)
				isMoving = isMoving or age < motion.Delay + motion.Back + motion.Hold + motion.Home
			end
			if motion.IsSpent then
				-- Transparency, not LocalTransparencyModifier: first person and the scene cameras own that one.
				local isGone = age < motion.Delay + motion.Back + motion.Hold
				if isGone ~= piece.IsGone then
					piece.IsGone = isGone
					piece.Body.Transparency = if isGone then 1 else 0
				end
			end
			if amount == piece.Amount then continue end

			piece.Amount = amount
			piece.Placed = if amount == 0
				then piece.Rest
				else piece.Frame * gunAction.Moved(piece.Slide, piece.Turn, amount) * piece.Unpivot
			piece.Weld.C0 = piece.Placed
		end
		if isMoving then continue end

		action.IsMoving = false
		moving[index] = moving[#moving]
		moving[#moving] = nil
	end
end

return gunAction

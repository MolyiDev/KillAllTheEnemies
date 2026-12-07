-- A champion's crown floating over its statue's head: the uploaded crown (Assets/models/Equipment/blocky/
-- make_champion.py: ReplicatedStorage.Models.Equipment.ChampionCrown<Kills|Wave|Both>, a hat whose HatAttachment is
-- the crown's own origin, the middle of its band's foot) at the statue's scale, turning slowly and bobbing, its stones
-- breathing. The grand one (#1 ON BOTH) turns its jewel against the crown and carries its shards round it. At its
-- statue's flare it hops, spins a half turn more and its stones blaze. Its handles are anchored and moved here.
local Players = game:GetService("Players")
local StarterPlayer = game:GetService("StarterPlayer")
local Motion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Motion)
local equipmentPieces = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.equipmentPieces)

local Crown = {}

local Tune = table.freeze({
	-- Degrees a second: the crown, the jewel against it, the shards round it.
	TURN = 35,
	JEWEL_TURN = -80,
	SHARDS_TURN = 110,
	-- The jewel's and the shards' bob over where they rest (studs at an avatar's size, only up: under it the jewel
	-- meets the band's keel), and its period.
	LIFT = 0.05,
	LIFT_SECONDS = 2.1,
	-- The stones' glow: a share of the model's own strength, breathing between BREATH_LOW and 1 every BREATH_SECONDS,
	-- blazing to BLAZE times it at a flare and easing back over BLAZE_SECONDS.
	BREATH_LOW = 0.6,
	BREATH_SECONDS = 2.6,
	BLAZE = 4,
	BLAZE_SECONDS = 1.1,
	-- The hop at a flare: up HOP studs (at an avatar's size) and down again over HOP_SECONDS, a half turn more with it.
	-- Every crown is the same every quarter turn (jewel and shards too), so the turn ends where it began.
	HOP = 0.45,
	HOP_SECONDS = 0.7,
	HOP_TURN = 180,
})

type TPiece = {
	Part: BasePart,
	-- The handle from the crown's origin, and where it turns from that origin (its Pivot), both at the statue's size.
	Offset: CFrame,
	Pivot: Vector3?,
}

export type TCrown = {
	Model: Model,
	Pieces: { [string]: TPiece },
	Surfaces: { SurfaceAppearance },
	Strength: number,
	FlaredAt: number,
}

-- `kind`'s crown at `scale` (the statue's), in `folder`; nil when the place has no such model yet.
function Crown.New(kind: string, scale: number, folder: Instance): TCrown?
	local accessories = equipmentPieces.CloneModel(`ChampionCrown{kind}`)
	if #accessories == 0 then return nil end

	local model = Instance.new("Model")
	model.Name = `Crown{kind}`
	local pieces, surfaces, strength = {}, {}, 0
	for _, accessory in accessories do
		local handle = accessory:FindFirstChild("Handle")
		local worn = handle and handle:FindFirstChild("HatAttachment")
		if not (handle and handle:IsA("BasePart") and worn and worn:IsA("Attachment")) then
			accessory:Destroy()
			continue
		end
		local pivot = handle:FindFirstChild("Pivot")
		local at = worn.Position
		pieces[accessory.Name] = {
			Part = handle,
			Offset = CFrame.new(-at * scale),
			Pivot = if pivot and pivot:IsA("Attachment") then (pivot.Position - at) * scale else nil,
		}
		-- Its attachments are read into the piece: it is placed here, never worn.
		for _, child in handle:GetChildren() do
			if child:IsA("Attachment") then child:Destroy() end
		end
		local surface = handle:FindFirstChildOfClass("SurfaceAppearance")
		if surface then
			table.insert(surfaces, surface)
			strength = math.max(strength, surface.EmissiveStrength)
		end
		handle.Size *= scale
		handle.Anchored = true
		handle.CanCollide = false
		handle.CanQuery = false
		handle.CanTouch = false
		handle.Name = accessory.Name
		handle.Parent = model
		accessory:Destroy()
	end
	if not pieces.Crown then
		model:Destroy()
		return nil
	end
	model.Parent = folder

	return { Model = model, Pieces = pieces, Surfaces = surfaces, Strength = strength, FlaredAt = -math.huge }
end

-- Its stones blaze and it hops, from `now` (os.clock()).
function Crown.Flare(crown: TCrown, now: number)
	crown.FlaredAt = now
end

-- A piece turned `degrees` about its own pivot (or not at all), lifted `lift`, from the crown's origin `at`.
local function place(piece: TPiece?, at: CFrame, degrees: number, lift: number)
	if not piece then return end
	local pivot = piece.Pivot
	if not pivot then
		piece.Part.CFrame = at * piece.Offset
		return
	end
	piece.Part.CFrame = at
		* CFrame.new(pivot + Vector3.new(0, lift, 0))
		* CFrame.Angles(0, math.rad(degrees), 0)
		* CFrame.new(-pivot)
		* piece.Offset
end

-- One frame: the crown's origin at `top` (a point over the head), facing `facing`'s way, at `scale`.
function Crown.Step(crown: TCrown, top: Vector3, facing: CFrame, scale: number, now: number)
	local since = now - crown.FlaredAt
	local hop, spin, blaze = 0, 0, 0
	if since < Tune.HOP_SECONDS then
		local t = since / Tune.HOP_SECONDS
		hop = math.sin(math.pi * Motion.Decelerate(t)) * Tune.HOP * scale
		spin = Tune.HOP_TURN * Motion.Decelerate(t)
	end
	if since < Tune.BLAZE_SECONDS then blaze = 1 - Motion.Decelerate(since / Tune.BLAZE_SECONDS) end

	local turn = Tune.TURN * now + spin
	local at = CFrame.new(top + Vector3.new(0, hop, 0)) * facing.Rotation * CFrame.Angles(0, math.rad(turn), 0)
	local pieces = crown.Pieces
	place(pieces.Crown, at, 0, 0)
	local lift = Tune.LIFT * scale * (0.5 - 0.5 * math.cos(now * 2 * math.pi / Tune.LIFT_SECONDS))
	place(pieces.Jewel, at, (Tune.JEWEL_TURN - Tune.TURN) * now, lift)
	place(pieces.Shards, at, (Tune.SHARDS_TURN - Tune.TURN) * now, lift * 1.6)

	local breath = Tune.BREATH_LOW
		+ (1 - Tune.BREATH_LOW) * (0.5 + 0.5 * math.sin(now * 2 * math.pi / Tune.BREATH_SECONDS))
	local strength = crown.Strength * (breath + (Tune.BLAZE - breath) * blaze)
	for _, surface in crown.Surfaces do
		surface.EmissiveStrength = strength
	end
end

function Crown.Destroy(crown: TCrown)
	crown.Model:Destroy()
end

return Crown

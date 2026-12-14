-- A pad's drop bay as the place holds it (Workspace.Lobby.DropBays.<Pad>, built by tools/lobby/drop_bays.py: Maps.md
-- 15): under each pod a hole through the hall's floor, closed by two leaves that swing down into its chute, and the
-- pod itself standing on them. This finds those pieces and moves the leaves; the place's pods are stand-ins for
-- Studio and the server, taken out here for the rigs DropBayController draws. A place with no bays built still gets
-- its pods, over a floor that never opens.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local PadsCore = require(ReplicatedStorage.Shared.Core.PadsCore)

local Bay = {}

local SOFT = "rbxassetid://131076345923453"

Bay.Tune = table.freeze({
	-- A leaf hangs this far down, open.
	LEAF_OPEN = math.rad(86),
	-- The light up out of an open hatch: how wide at the floor and how tall.
	SHAFT_WIDE = 8.2,
	SHAFT_TALL = 20,
})
local Tune = Bay.Tune

type TLeaf = {
	Part: BasePart,
	Rest: CFrame,
	-- Its hinge in its own space (the top of its outer edge) and which way it swings down.
	Hinge: CFrame,
	Turn: number,
}

export type TPlace = {
	-- The pod's frame at rest in the world.
	Home: CFrame,
	Leaves: { TLeaf },
	Shaft: Beam,
	-- Where the air rushes out as the leaves let go.
	Puff: Attachment,
	-- What was last written (0 shut, 1 open), so a bay at rest writes nothing.
	Hatch: number,
}

export type TBay = { Places: { TPlace } }

-- The pieces the place holds for `pad`, or nil when it has none.
local function built(pad: BasePart): Instance?
	local lobby = Workspace:FindFirstChild("Lobby")
	local bays = if lobby then lobby:WaitForChild("DropBays", 5) else nil
	return if bays then bays:FindFirstChild(pad.Name) else nil
end

local function leafOf(part: Instance?, home: CFrame): TLeaf?
	if not part or not part:IsA("BasePart") then return nil end
	-- Hinged along its edge away from the hole's middle.
	local toMiddle = part.CFrame:PointToObjectSpace(home.Position).X
	local side = if toMiddle > 0 then -1 else 1
	return {
		Part = part,
		Rest = part.CFrame,
		Hinge = CFrame.new(side * part.Size.X / 2, part.Size.Y / 2, 0),
		Turn = side,
	}
end

local function shaftOf(holder: Instance, home: CFrame): (Beam, Attachment)
	local anchor = Instance.new("Part")
	anchor.Name = "ShaftAnchor"
	anchor.Size = Vector3.one
	anchor.Transparency = 1
	anchor.Anchored = true
	anchor.CanCollide = false
	anchor.CanQuery = false
	anchor.CanTouch = false
	anchor.CastShadow = false
	anchor.CFrame = home
	local foot, top, puff = Instance.new("Attachment"), Instance.new("Attachment"), Instance.new("Attachment")
	foot.CFrame = CFrame.new(0, -3, 0)
	top.CFrame = CFrame.new(0, Tune.SHAFT_TALL, 0)
	puff.Name = "Puff"
	puff.CFrame = CFrame.new(0, 0.2, 0)
	foot.Parent, top.Parent, puff.Parent = anchor, anchor, anchor
	local shaft = Instance.new("Beam")
	shaft.Name = "Shaft"
	shaft.Attachment0, shaft.Attachment1 = foot, top
	shaft.Texture = SOFT
	shaft.TextureMode = Enum.TextureMode.Stretch
	shaft.FaceCamera = true
	shaft.Width0, shaft.Width1 = Tune.SHAFT_WIDE, Tune.SHAFT_WIDE * 0.5
	shaft.Color = ColorSequence.new(Color3.fromRGB(170, 230, 255))
	shaft.LightEmission = 1
	shaft.LightInfluence = 0
	shaft.Transparency = NumberSequence.new(1)
	shaft.Enabled = false
	shaft.Parent = anchor
	anchor.Parent = holder
	return shaft, puff
end

-- The bay of `pad`: its hatches found in the place, its light shafts made under `holder`.
function Bay.Find(pad: BasePart, holder: Instance): TBay
	local pieces = built(pad)
	if not pieces then warn(`DropBayController: no Workspace.Lobby.DropBays.{pad.Name}: its floor will not open`) end

	local places = table.create(#PadsCore.PODS)
	for index in PadsCore.PODS do
		local home = PadsCore.PodAt(pad, index)
		local hatch = if pieces then pieces:FindFirstChild(`Hatch{index}`) else nil
		local leaves = {}
		if hatch then
			for _, name in { "LeafLeft", "LeafRight" } do
				local leaf = leafOf(hatch:FindFirstChild(name), home)
				if leaf then table.insert(leaves, leaf) end
			end
		end
		-- The place's own pod: this client draws a rig in its stead.
		local standIn = if pieces then pieces:FindFirstChild(`Pod{index}`) else nil
		if standIn then standIn.Parent = nil end
		local shaft, puff = shaftOf(holder, home)
		places[index] = { Home = home, Leaves = leaves, Shaft = shaft, Puff = puff, Hatch = 0 }
	end
	return { Places = places }
end

-- The hatch of `spot` at `share` open (0 shut; 1 its leaves hanging down its chute and its light up; past 1 as they
-- swing through).
function Bay.Hatch(spot: TPlace, share: number)
	local open = math.clamp(share, 0, 1.2)
	if math.abs(open - spot.Hatch) < 1e-3 then return end
	spot.Hatch = open
	for _, leaf in spot.Leaves do
		leaf.Part.CFrame = leaf.Rest
			* leaf.Hinge
			* CFrame.Angles(0, 0, leaf.Turn * Tune.LEAF_OPEN * open)
			* leaf.Hinge:Inverse()
		-- Hanging open it holds nobody up.
		leaf.Part.CanCollide = open < 0.05
	end
	local shaft = spot.Shaft
	local lit = math.min(open, 1)
	shaft.Enabled = lit > 0 and #spot.Leaves > 0
	if lit > 0 then
		shaft.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1 - 0.55 * lit),
			NumberSequenceKeypoint.new(0.5, 1 - 0.3 * lit),
			NumberSequenceKeypoint.new(1, 1),
		})
	end
end

return Bay

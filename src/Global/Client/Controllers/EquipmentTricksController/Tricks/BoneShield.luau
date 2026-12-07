-- The Fossil Plate's bone shield drawn: as one grows, the boss's bones knocking together on the back and its shield
-- rising round the body at a player's size, a faint bubble of the boss's green standing round the body while it is up
-- and the plate's crystal held bright; as it takes a blow, the bubble ringing on that side and shattering into shards
-- and bone, what its burst kills thrown out of it.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local blasts = require(script.Parent.Parent.Parent.Parent.Utils.blasts)
local trexFx = require(script.Parent.Parent.Parent.Parent.Utils.trexFx)
local Local = require(script.Parent.Parent.Local)
local TricksCore = require(ReplicatedStorage.GlobalShared.Core.TricksCore)

local SHIELD = TricksCore.TRICKS.BoneShield

local Tune = table.freeze({
	-- The bubble: across, its middle this far up the Torso from the Torso's middle (along the Torso, so a lean takes it
	-- along); seconds to grow in from GROW_FROM of its size, how see through it stands and how much it breathes.
	-- Measured round the body with the whole Tyrant set on, posed every way the game poses it, at the bottom of its
	-- breath and 0.3 studs off it (Assets/models/Equipment/blocky/study/shield_fit.py: BREATHE is its figure too);
	-- its foot is under the floor, so the feet are inside it.
	BUBBLE = 8.05,
	BUBBLE_UP = 0.1,
	GROW_SECONDS = 0.45,
	GROW_FROM = 0.35,
	TRANSPARENCY = 0.8,
	BREATHE = 0.035,
	BREATHE_HZ = 0.9,
	COLOR = Color3.fromRGB(90, 255, 140),
	-- The local camera this near the bubble's middle (first person) sees no bubble.
	CAMERA_INSIDE = 2.5,
	-- The boss's effects at these sizes (each one's ring sized whole): the bones knocking together (a 2.4 stud ring),
	-- the shield rising (its ring out to the bubble), a blow on it, its break (its ring's corners on the burst's reach,
	-- measured from above in ror: 0.25 drew it to 13 studs of 11.5), the bone thrown.
	RATTLE = 0.3,
	RISE = 0.16,
	HIT = 0.3,
	BREAK = 0.16,
	BONE = 0.35,
	-- The plate's crystal: held this bright, pulsing this either side, while it is up; a flare as it grows and a
	-- bigger one as it bursts.
	HOLD = 1.8,
	PULSE = 0.5,
	GROW_FLARE = 6,
	BURST_FLARE = 10,
	FLARE_SECONDS = 0.6,
	-- Felt as { magnitude, seconds }.
	GROW_SHAKE = { 0.6, 0.3 },
	BURST_SHAKE = { 2.2, 0.45 },
})

type TBubble = { Part: BasePart, Torso: BasePart, GrewAt: number, IsSelf: boolean }

local BoneShield = {}

local bubbles: { [Model]: TBubble } = {}

-- The bubble's middle on `torso`, up along the Torso as a lean tips it.
local function middleOf(torso: BasePart): Vector3
	local frame = torso.CFrame
	return frame.Position + frame.UpVector * Tune.BUBBLE_UP
end

local function chestOf(character: Model, root: BasePart): (Vector3, BasePart)
	local torso = character:FindFirstChild("Torso")
	local part = if torso and torso:IsA("BasePart") then torso else root
	return middleOf(part), part
end

local function burst(character: Model, root: BasePart, from: Vector3, isSelf: boolean, now: number)
	local bubble = bubbles[character]
	if bubble then
		bubbles[character] = nil
		bubble.Part:Destroy()
	end
	local chest = chestOf(character, root)
	local radius = Tune.BUBBLE / 2
	-- In the colour the plate's crystals are painted.
	trexFx.Painted(Local.GlowOf(character, "BoneShield"), function()
		trexFx.ShieldHit(chest, radius, from, nil, Tune.HIT)
		trexFx.ShieldBreak(chest, radius, nil, Tune.BREAK)
		trexFx.Launch(chest, Tune.BONE)
	end)
	blasts.Add(chest, SHIELD.RADIUS)
	Local.Hold(character, "BoneShield", nil)
	Local.Flare(character, "BoneShield", Tune.BURST_FLARE, Tune.FLARE_SECONDS, now)
	Local.Shake(chest, Tune.BURST_SHAKE, if isSelf then 1 else 0.6)
	Local.Jolt(character, "ShieldBurst")
	Local.Play("ShieldBurst", chest)
end

local function grow(character: Model, root: BasePart, isSelf: boolean, now: number)
	local chest, torso = chestOf(character, root)
	local glow = Local.GlowOf(character, "BoneShield")
	if not bubbles[character] then
		local part = Instance.new("Part")
		part.Name = "BoneShield"
		part.Shape = Enum.PartType.Ball
		part.Material = Enum.Material.ForceField
		part.Color = trexFx.PaintedColor(Tune.COLOR, glow)
		part.Anchored = true
		part.CanCollide = false
		part.CanQuery = false
		part.CanTouch = false
		part.CastShadow = false
		part.Transparency = 1
		part.Size = Vector3.one * Tune.BUBBLE * Tune.GROW_FROM
		part.CFrame = CFrame.new(chest)
		part.Parent = Workspace
		bubbles[character] = { Part = part, Torso = torso, GrewAt = now, IsSelf = isSelf }
	end
	trexFx.Painted(glow, function()
		trexFx.Rattle(chest - torso.CFrame.LookVector * 0.6, Tune.RATTLE)
		trexFx.ShieldUp(chest, nil, Tune.RISE)
	end)
	Local.Hold(character, "BoneShield", Tune.HOLD, Tune.PULSE)
	Local.Flare(character, "BoneShield", Tune.GROW_FLARE, Tune.FLARE_SECONDS, now)
	Local.Shake(chest, Tune.GROW_SHAKE, if isSelf then 1 else 0.5)
	Local.Jolt(character, "ShieldGrown")
	Local.PlayOn("ShieldGrow", torso)
end

function BoneShield.Fired(what: number, character: Model, root: BasePart, at: Vector3, isSelf: boolean)
	local now = os.clock()
	if what == TricksCore.FIRED.ShieldGrown then
		grow(character, root, isSelf, now)
	elseif what == TricksCore.FIRED.ShieldBurst then
		burst(character, root, at, isSelf, now)
	elseif what == TricksCore.FIRED.ShieldGone then
		-- Its wearer is down or out of the range: the bubble goes quietly.
		local bubble = bubbles[character]
		if bubble then
			bubbles[character] = nil
			bubble.Part:Destroy()
		end
		Local.Hold(character, "BoneShield", nil)
	end
end

function BoneShield.Step(_dt: number, now: number)
	local camera = Workspace.CurrentCamera.CFrame.Position
	for character, bubble in bubbles do
		local part = bubble.Part
		if not character.Parent or not bubble.Torso.Parent then
			bubbles[character] = nil
			part:Destroy()
			Local.Hold(character, "BoneShield", nil)
			continue
		end
		local u = math.min((now - bubble.GrewAt) / Tune.GROW_SECONDS, 1)
		-- Out past its size and back, as it pops up.
		local grown = 1 - (1 - u) * (1 - u) * (1 - u)
		local overshoot = math.sin(u * math.pi) * 0.12
		local scale = Tune.GROW_FROM + (1 - Tune.GROW_FROM) * grown + overshoot
		local breathe = 1 + math.sin(now * Tune.BREATHE_HZ * math.pi * 2) * Tune.BREATHE
		local center = middleOf(bubble.Torso)
		part.Size = Vector3.one * (Tune.BUBBLE * scale * breathe)
		part.CFrame = CFrame.new(center)
		part.Transparency = 1 - (1 - Tune.TRANSPARENCY) * u
		part.LocalTransparencyModifier = if bubble.IsSelf and (camera - center).Magnitude < Tune.CAMERA_INSIDE
			then 1
			else 0
	end
end

-- The local body going: its bubble goes with it (the server grows a new one as it stands again).
function BoneShield.SelfCharacter(character: Model?)
	if character then return end
	for model, bubble in bubbles do
		if not bubble.IsSelf then continue end
		bubbles[model] = nil
		bubble.Part:Destroy()
	end
end

return BoneShield

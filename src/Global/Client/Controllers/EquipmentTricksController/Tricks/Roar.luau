-- The Rex Skull's roar drawn: its wearer rearing back and shaking their head as its jaw eases open, the boss's own roar
-- out of it at a player's size (rings of sound and breath in its crystals' colour, the floor struck and a wave rolled out to the shove's
-- reach), the tail raised and lashing, its crystal flaring white-hot and then held bright, pulsing, while every blow
-- takes half.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local trexFx = require(script.Parent.Parent.Parent.Parent.Utils.trexFx)
local Local = require(script.Parent.Parent.Local)
local TricksCore = require(ReplicatedStorage.GlobalShared.Core.TricksCore)

local ROAR = TricksCore.TRICKS.Roar

local Tune = table.freeze({
	-- The boss's roar at this size, breathing out for this long; what it strikes on the floor at FLOOR_SIZE, its square
	-- rings' corners on the shove's reach (measured from above in ror: at 0.35 they stood 24 studs out of 21.5).
	SIZE = 0.35,
	FLOOR_SIZE = 0.31,
	SECONDS = 1.1,
	-- The jaws, in the head's own frame (it rears back and shakes as it roars: roarPose): between the upper teeth and the
	-- open lower jaw two thirds along the snout, breathing along the head's look tipped down with the jaw. Taken off a
	-- level look from the head's middle, the breath stayed put as the head rose and came from under the jaw.
	MOUTH = Vector3.new(0, -0.1, -1.5),
	BREATH_DIP = math.rad(10),
	-- The skull's crystal: a flare of this over its level for this long, then held at HOLD, pulsing PULSE either side,
	-- while blows take half.
	FLARE = 9,
	FLARE_SECONDS = 1,
	HOLD = 2.6,
	PULSE = 0.8,
	-- Felt by the wearer as { magnitude, seconds }, and by others by how near they stand.
	SHAKE = { 2.2, 1.1 },
})

local Roar = {}

-- Each roaring body, and the clock its halving ends at.
local roaring: { [Model]: number } = {}

function Roar.Fired(_what: number, character: Model, root: BasePart, _at: Vector3, isSelf: boolean)
	local head = character:FindFirstChild("Head")
	if not head or not head:IsA("BasePart") then return end
	local now = os.clock()
	local function mouth(): (Vector3?, Vector3?)
		if not head.Parent then return nil, nil end
		local frame = head.CFrame
		return frame * Tune.MOUTH, (frame * CFrame.Angles(-Tune.BREATH_DIP, 0, 0)).LookVector
	end
	local floor, _, color = trexFx.FloorUnder(root.Position)
	-- In the colour the skull's crystals are painted.
	trexFx.Painted(Local.GlowOf(character, "Roar"), function()
		trexFx.Roar(mouth, Tune.SECONDS, floor, color, ROAR.RADIUS, Tune.SIZE, Tune.FLOOR_SIZE)
	end)
	Local.Flare(character, "Roar", Tune.FLARE, Tune.FLARE_SECONDS, now)
	Local.Hold(character, "Roar", Tune.HOLD, Tune.PULSE)
	roaring[character] = now + ROAR.SECONDS
	Local.Shake(root.Position, Tune.SHAKE, if isSelf then 1 else 0.6)
	-- The body throws its chest back and rears and shakes its head, the skull's jaw easing open for the breath and the
	-- tail rising, lashing: one timeline (roarPose).
	Local.Roar(character, Tune.SECONDS)
	Local.Jolt(character, "Roar", Tune.SECONDS)
	Local.PlayOn("Roar", head)
end

function Roar.Step(_dt: number, now: number)
	for character, endsAt in roaring do
		if now < endsAt and character.Parent then continue end
		roaring[character] = nil
		Local.Hold(character, "Roar", nil)
	end
end

return Roar

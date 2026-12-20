-- The Donor Shades on the #1 donor's statue (ReplicatedStorage.Models.Equipment.DonorShades, Data/Cosmetics/DonorShades):
-- welded to the statue's Head at its HatAttachment, at the statue's scale, drawn in the statue's folder and never
-- inside its model (a part added to an avatar's model rebuilds its whole cluster). As the statue lands they come down
-- from over its head onto its face, slowly, and settle; at each flare of its aura they slide down its nose and back.
-- Only the Weld's C0 moves, which costs the renderer nothing.
local Players = game:GetService("Players")
local StarterPlayer = game:GetService("StarterPlayer")
local Motion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Motion)
local equipmentPieces = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.equipmentPieces)

local Shades = {}

local Tune = table.freeze({
	-- The drop: from DROP studs over the face (at an avatar's size) over DROP_SECONDS, decelerating as the meme's do,
	-- overshooting a little under its rest and settling.
	DROP = 2.6,
	DROP_SECONDS = 1.3,
	SETTLE = 0.05,
	SETTLE_SECONDS = 0.35,
	-- The peek: down the nose PEEK studs and tipped PEEK_DEG degrees forward, held and back over PEEK_SECONDS.
	PEEK = 0.14,
	PEEK_DEG = 14,
	PEEK_SECONDS = 1.1,
})

-- The lenses' middle from the model's HatAttachment (blocky/export/DonorShades/DonorShades.json's attachment_from_middle,
-- turned round), at an avatar's size.
local MIDDLE = Vector3.new(0, -0.5, -0.2)
-- An R6 head's HatAttachment from its FaceFrontAttachment (0, 0.6, 0) and (0, 0, -0.6), at an avatar's size.
local FACE_TO_HAT = Vector3.new(0, 0.6, 0.6)

export type TShades = {
	Part: BasePart,
	Weld: Weld,
	-- The weld's C0 at rest: where the model's HatAttachment goes on the head (restOf).
	Rest: CFrame,
	Scale: number,
	DroppedAt: number,
	PeekedAt: number,
	-- Whether the weld was last written at rest: the frames between gestures write nothing.
	IsAtRest: boolean,
}

-- Where the model's HatAttachment goes on `head` at `scale`: placed from the face, as far from it as an R6 head's hat is
-- from its face (an R15 head carries its HatAttachment higher, and the shades sat over the eyes). Nil for a head with
-- neither.
local function restOf(head: BasePart, scale: number): CFrame?
	local face = head:FindFirstChild("FaceFrontAttachment")
	if face and face:IsA("Attachment") then return face.CFrame * CFrame.new(FACE_TO_HAT * scale) end
	local hat = head:FindFirstChild("HatAttachment")
	return if hat and hat:IsA("Attachment") then hat.CFrame else nil
end

-- The shades on `head` (a statue's) at `scale`, drawn in `folder`; nil when the place has no such model, or the head
-- no face or hat attachment to wear them by.
function Shades.New(head: BasePart, scale: number, folder: Instance): TShades?
	local rest = restOf(head, scale)
	if not rest then return nil end
	local accessories = equipmentPieces.CloneModel("DonorShades")
	local accessory = accessories[1]
	for index = 2, #accessories do
		accessories[index]:Destroy()
	end
	local handle = if accessory then accessory:FindFirstChild("Handle") else nil
	local worn = if handle then handle:FindFirstChild("HatAttachment") else nil
	if not (handle and handle:IsA("BasePart") and worn and worn:IsA("Attachment")) then
		if accessory then accessory:Destroy() end
		return nil
	end

	local at = worn.Position * scale
	for _, child in handle:GetChildren() do
		if child:IsA("Attachment") then child:Destroy() end
	end
	handle.Size *= scale
	handle.Anchored = false
	handle.Massless = true
	handle.CanCollide = false
	handle.CanQuery = false
	handle.CanTouch = false
	handle.Name = "DonorShades"
	local weld = Instance.new("Weld")
	weld.Part0 = head
	weld.Part1 = handle
	weld.C0 = rest
	weld.C1 = CFrame.new(at)
	weld.Parent = handle
	handle.Parent = folder
	accessory:Destroy()

	return {
		Part = handle,
		Weld = weld,
		Rest = rest,
		Scale = scale,
		DroppedAt = -math.huge,
		PeekedAt = -math.huge,
		IsAtRest = true,
	}
end

-- They come down onto the face from over the head, from `now` (os.clock()).
function Shades.Drop(shades: TShades, now: number)
	shades.DroppedAt = now
end

-- They slide down the nose and back, from `now`.
function Shades.Peek(shades: TShades, now: number)
	if now - shades.DroppedAt < Tune.DROP_SECONDS + Tune.SETTLE_SECONDS then return end
	shades.PeekedAt = now
end

-- Where they sit at `now`, off their rest: how far up, how far down the nose, how far tipped.
local function offsetAt(shades: TShades, now: number): (number, number, number)
	local dropped = now - shades.DroppedAt
	if dropped < Tune.DROP_SECONDS then
		return Tune.DROP * (1 - Motion.Decelerate(dropped / Tune.DROP_SECONDS)), 0, 0
	end
	local settle = dropped - Tune.DROP_SECONDS
	if settle < Tune.SETTLE_SECONDS then
		return -Tune.SETTLE * math.sin(math.pi * settle / Tune.SETTLE_SECONDS), 0, 0
	end
	local peeked = now - shades.PeekedAt
	if peeked < Tune.PEEK_SECONDS then
		local share = math.sin(math.pi * Motion.Decelerate(peeked / Tune.PEEK_SECONDS))
		return 0, Tune.PEEK * share, Tune.PEEK_DEG * share
	end

	return 0, 0, 0
end

-- One frame, while a player is near.
function Shades.Step(shades: TShades, now: number)
	local up, down, tip = offsetAt(shades, now)
	local isAtRest = up == 0 and down == 0 and tip == 0
	if isAtRest and shades.IsAtRest then return end
	shades.IsAtRest = isAtRest
	local scale = shades.Scale
	-- The face is the head's -Z: down the nose is down and a little forward, the top tipped forward about their own
	-- middle (MIDDLE under the HatAttachment), never about the attachment over the head.
	local middle = MIDDLE * scale
	shades.Weld.C0 = shades.Rest
		* CFrame.new(0, (up - down) * scale, -down * 0.4 * scale)
		* CFrame.new(middle)
		* CFrame.Angles(math.rad(-tip), 0, 0)
		* CFrame.new(-middle)
end

function Shades.Destroy(shades: TShades)
	shades.Part:Destroy()
end

return Shades

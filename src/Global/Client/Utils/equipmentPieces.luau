-- A piece of equipment's accessories (ReplicatedStorage.Models.Equipment, one per body attachment), and the ways they
-- are put on: welded to a body by the attachment each one names, as Roblox's own accessories are (R6 bodies carry every
-- attachment these use: HatAttachment on the Head, Left/RightShoulderAttachment on the arms, NeckAttachment and
-- WaistCenterAttachment on the Torso, Left/RightFootAttachment on the legs), or laid out as they would sit on a body,
-- for a picture. A handle is a MeshPart with its colour map on a SurfaceAppearance, pixel art drawn with crisp texels.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Motion = require(script.Parent.Parent.UI.Motion)
local bodyFit = require(script.Parent.bodyFit)
local headFit = require(ReplicatedStorage.GlobalShared.Utils.headFit)
local TData = require(ReplicatedStorage.Types.TData)

-- Where each attachment sits on a standard R6 body, from the Torso's middle: the Head 1.5 up with HatAttachment 0.6 up
-- in it, the arms 1.5 out with their shoulder attachments 1 up, the waist 1 down, the legs half a stud out with
-- their foot attachments at the soles.
local BODY_ATTACHMENTS = table.freeze({
	HatAttachment = CFrame.new(0, 2.1, 0),
	HairAttachment = CFrame.new(0, 2.1, 0),
	LeftShoulderAttachment = CFrame.new(-1.5, 1, 0),
	RightShoulderAttachment = CFrame.new(1.5, 1, 0),
	NeckAttachment = CFrame.new(0, 1, 0),
	WaistCenterAttachment = CFrame.new(0, -1, 0),
	LeftFootAttachment = CFrame.new(-0.5, -3, 0),
	RightFootAttachment = CFrame.new(0.5, -3, 0),
})

-- The avatar's own accessories a piece on an attachment covers, hidden while it is shown: a closed helm hides the hats,
-- the hair and anything on the face; elsewhere only what is on the same attachment.
local COVERS = table.freeze({
	HatAttachment = table.freeze({
		HatAttachment = true,
		HairAttachment = true,
		FaceFrontAttachment = true,
		FaceCenterAttachment = true,
	}),
})

-- The body part an R6 package's CharacterMesh draws.
local PACKAGE_PARTS = table.freeze({
	[Enum.BodyPart.Torso] = "Torso",
	[Enum.BodyPart.LeftArm] = "Left Arm",
	[Enum.BodyPart.RightArm] = "Right Arm",
	[Enum.BodyPart.LeftLeg] = "Left Leg",
	[Enum.BodyPart.RightLeg] = "Right Leg",
})
-- R6's round head, which the pieces are cut to: its SpecialMesh's Head type drawn at this scale.
local ROUND_HEAD_SCALE = Vector3.new(1.25, 1.25, 1.25)
-- The folder in a body that holds what CoverAvatar took off it to draw a part plain: its package's CharacterMeshes
-- (applied only as the body's own children) and a copy of the head's own SpecialMesh named "Head". In the body, so a
-- copy of it carries them and Strip can put them back.
local PARKED_NAME = "OwnParts"
-- The one that holds what HoldPlain did.
local HELD_NAME = "HeldParts"

-- The bodies whose head plainParts is measuring, each with what it was last asked to draw.
type TAsked = { Plain: { [string]: boolean }, Lift: number? }
local headWaits: { [Model]: TAsked } = setmetatable({}, { __mode = "k" }) :: any

-- A piece put on falls onto its spot from over it, small and turning, growing as it falls, still picking up speed as
-- it lands so it knocks; then it squashes, bounces a little and jellies still. Taken off, it is flicked up turning and
-- shrinks to nothing. Seconds, studs up from its spot, shares of its size and degrees about its up axis.
local Fall = table.freeze({
	ARRIVE = 0.3,
	FROM_HEIGHT = 2.6,
	FROM_SCALE = 0.3,
	FROM_SPIN_DEG = 220,
	SETTLE = 0.5,
	SQUASH = 0.22,
	BOUNCE = 0.16,
	BOUNCE_SHARE = 0.4,
	LEAVE = 0.26,
	LEAVE_RISE = 1.8,
	LEAVE_SPIN_DEG = 140,
	MIN_SCALE = 0.04,
})

-- The name of the weld Attach puts on a piece's handle, by which a copy of a body tells its pieces from its own hats.
local WELD_NAME = "EquipmentWeld"
-- A piece whose attachment is this near its handle's middle across (studs) hangs in the middle: Spread leaves it.
local SIDE_SLACK = 0.05
-- The handle's attachment that says where a moving piece turns (build_models.luau), never the one it is worn by.
local PIVOT_NAME = "Pivot"

export type TPiece = {
	Accessory: Accessory,
	Handle: BasePart,
	Mesh: SpecialMesh?,
	-- The attachment in the handle it is worn by, and the one on the body it is welded to (nil when the body has none).
	Attachment: Attachment,
	BodyAttachment: Attachment?,
	-- Where a piece that turns on a joint turns (a tail bone, a jaw: EquipmentWearController's Joints), in the handle.
	Pivot: Attachment?,
	-- The other faces of a screen (an accessory's Faces: the Mini GOOBER's), each an appearance by its name, the one shown
	-- on its handle (ShowFace). Never painted, and no part of the piece's glow.
	Faces: Folder?,
	-- A Motor6D, its C1 the piece's rest: what moves it every frame writes its Transform (Move).
	Weld: Motor6D?,
	-- Where the cosmetics locker's ADJUST moves it, in its body attachment's space (EquipmentCore.AdjustFrame, its
	-- Spread along its side in): the weld's C0 past the attachment, which code that welds a piece elsewhere (a crown or a
	-- jar riding the root) carries on.
	Adjust: CFrame,
	-- Which side of the body attachment it hangs (-1 the body's left, 1 its right, 0 the middle): where Spread moves it.
	Side: number,
	-- The mesh's own scale, as it rests, and the handle's size (what a handle with no SpecialMesh is scaled by).
	BaseScale: Vector3,
	BaseSize: Vector3,
	-- How many times its model's own size it is drawn: the body's (BodyScale) times ADJUST's size. What hangs effects
	-- or a light on it sizes them by this (the crown's fire).
	Scale: number,
	-- The whole look it is one of drawn this many times its size about its spot (Grow), nil: its own; and what the piece
	-- was last asked for meanwhile, without it (its weld's Transform, its scale on top of its base).
	Grown: number?,
	GrownAbout: Vector3?,
	Plain: CFrame?,
	PlainScale: Vector3?,
}

local equipmentPieces = {}

-- A fresh copy of each of `item`'s accessories (a piece, or one of its looks: EquipmentCore.Look), unparented; empty
-- when its model is missing (warned once). Its pixels are sharp from the model file (Pixelated, written by
-- build_models.luau).
local warned: { [string]: boolean } = {}
function equipmentPieces.Clone(item: TData.TEquipment): { Accessory }
	return equipmentPieces.CloneModel(item.ModelName)
end

-- The same by the model's name in ReplicatedStorage.Models.Equipment (a look's: EquipmentCore.TLook.ModelName).
function equipmentPieces.CloneModel(modelName: string): { Accessory }
	-- Looked up here, not waited for at require: every screen that draws a picture requires this module.
	local models = ReplicatedStorage:FindFirstChild("Models")
	local equipment = if models then models:FindFirstChild("Equipment") else nil
	local folder = if equipment then equipment:FindFirstChild(modelName) else nil
	if not folder then
		if not warned[modelName] then
			warned[modelName] = true
			warn(`[equipmentPieces] no ReplicatedStorage.Models.Equipment.{modelName}`)
		end
		return {}
	end

	local copies = {}
	for _, child in folder:GetChildren() do
		if child:IsA("Accessory") then table.insert(copies, child:Clone()) end
	end

	return copies
end

-- The body's own attachment called `name`: on one of its parts, never inside an accessory.
local function findBodyAttachment(body: Model, name: string): Attachment?
	for _, part in body:GetChildren() do
		if not part:IsA("BasePart") then continue end
		local attachment = part:FindFirstChild(name)
		if attachment and attachment:IsA("Attachment") then return attachment end
	end

	return nil
end

local function pieceOf(accessory: Accessory): TPiece?
	local handle = accessory:FindFirstChild("Handle")
	if not handle or not handle:IsA("BasePart") then return nil end
	local attachment, pivot = nil, nil
	for _, child in handle:GetChildren() do
		if not child:IsA("Attachment") then continue end
		if child.Name == PIVOT_NAME then
			pivot = child
		else
			attachment = child
		end
	end
	if not attachment then return nil end
	local mesh = handle:FindFirstChildOfClass("SpecialMesh")
	local faces = accessory:FindFirstChild("Faces")

	return {
		Accessory = accessory,
		Handle = handle,
		Mesh = mesh,
		Attachment = attachment,
		BodyAttachment = nil,
		Pivot = pivot,
		Faces = if faces and faces:IsA("Folder") then faces else nil,
		Weld = nil,
		Adjust = CFrame.identity,
		-- Its handle hangs the other way from the attachment it is worn by.
		Side = if math.abs(attachment.Position.X) < SIDE_SLACK then 0 else -math.sign(attachment.Position.X),
		BaseScale = if mesh then mesh.Scale else Vector3.one,
		BaseSize = handle.Size,
		Scale = 1,
	}
end

-- How many times an avatar's own size `body` is (bodyFit.Of its root: a class's body, an ultimate's). 1 for a body
-- with no root (a stand for a picture).
function equipmentPieces.BodyScale(body: Model): number
	local root = body:FindFirstChild("HumanoidRootPart")
	return bodyFit.Of(if root and root:IsA("BasePart") then root else nil)
end

-- `accessory`, as its model is made for an avatar's own size, grown to a body `scale` times that: its handle (or its
-- mesh) and where each of its attachments sits in it. The server's scale never reaches it: it is this client's own.
local function fit(accessory: Accessory, scale: number)
	local handle = accessory:FindFirstChild("Handle")
	if not handle or not handle:IsA("BasePart") then return end
	local mesh = handle:FindFirstChildOfClass("SpecialMesh")
	if mesh then
		mesh.Scale *= scale
	else
		handle.Size *= scale
	end
	for _, child in handle:GetChildren() do
		if child:IsA("Attachment") then
			child.Position *= scale
		end
	end
end

-- Welds `accessory` to `body` by its attachment and parents it to `parent` (under the body), grown to the body's own
-- size times `size` (ADJUST's), moved by `adjust` (ADJUST's, in the body attachment's space) and `spread` studs out to
-- its side. The weld is the handle's own child, a Motor6D, so moving the piece is writing its Transform: a C1 write
-- solves the whole body's assembly again (4.7 us on a dressed stage copy of 51 parts, Transform 0.23 us; a dress of
-- 32 moving pieces spent 0.8 ms a frame on C1, performance/18). Nil when the body has no such attachment.
function equipmentPieces.Attach(
	body: Model,
	accessory: Accessory,
	parent: Instance,
	adjust: CFrame?,
	size: number?,
	spread: number?
): TPiece?
	local scale = equipmentPieces.BodyScale(body) * (size or 1)
	if math.abs(scale - 1) > 1e-3 then fit(accessory, scale) end
	local piece = pieceOf(accessory)
	if not piece then return nil end
	local bodyAttachment = findBodyAttachment(body, piece.Attachment.Name)
	if not bodyAttachment then return nil end
	local bodyPart = bodyAttachment.Parent :: BasePart
	local moved = (adjust or CFrame.identity) * CFrame.new(piece.Side * (spread or 0), 0, 0)

	local weld = Instance.new("Motor6D")
	weld.Name = WELD_NAME
	weld.Part0 = bodyPart
	weld.Part1 = piece.Handle
	weld.C0 = bodyAttachment.CFrame * moved
	weld.C1 = piece.Attachment.CFrame
	weld.Parent = piece.Handle
	piece.BodyAttachment = bodyAttachment
	piece.Weld = weld
	piece.Adjust = moved
	piece.Scale = scale
	accessory.Parent = parent

	return piece
end

-- Moves `piece` (already on a body) where ADJUST's `adjust` and `spread` put it and grows it `ratio` times (the size ADJUST asks
-- against the size it was put on at), writing only its weld and its mesh: a slider dragged moves it every frame, where
-- putting it on again cloned and repainted it each time.
function equipmentPieces.Readjust(piece: TPiece, adjust: CFrame, ratio: number, spread: number)
	local weld, bodyAttachment = piece.Weld, piece.BodyAttachment
	if not weld or not bodyAttachment then return end
	if math.abs(ratio - 1) > 1e-4 then
		local handle = piece.Handle
		if piece.Mesh then
			piece.Mesh.Scale *= ratio
		else
			handle.Size *= ratio
		end
		piece.BaseScale *= ratio
		piece.BaseSize *= ratio
		piece.Scale *= ratio
		for _, child in handle:GetChildren() do
			if child:IsA("Attachment") then
				child.Position *= ratio
			end
		end
		weld.C1 = piece.Attachment.CFrame
	end
	local moved = adjust * CFrame.new(piece.Side * spread, 0, 0)
	weld.C0 = bodyAttachment.CFrame * moved
	piece.Adjust = moved
end

-- How long a piece takes to land and settle, and to leave.
equipmentPieces.ARRIVE_SECONDS = Fall.ARRIVE
equipmentPieces.SETTLE_SECONDS = Fall.ARRIVE + Fall.SETTLE
equipmentPieces.LEAVE_SECONDS = Fall.LEAVE

-- Holds `piece` `offset` (studs, in its spot's space) off its spot, turned `spinDeg` about its up axis and scaled by
-- `scale` (per axis) about its spot, by writing its weld and its mesh (a MeshPart's size) only: the body it is welded
-- to never moves for it.
local function pose(piece: TPiece, offset: Vector3, spinDeg: number, scale: Vector3)
	local weld = piece.Weld
	if not weld then return end
	if piece.Mesh then
		piece.Mesh.Scale = piece.BaseScale * scale
	else
		piece.Handle.Size = piece.BaseSize * scale
	end
	local own = piece.Attachment.CFrame
	local moved = CFrame.new(offset) * CFrame.Angles(0, math.rad(spinDeg), 0)
	weld.C1 = CFrame.new(own.Position * scale) * own.Rotation * moved:Inverse()
	-- Its way on and off is written to the C1 (a few frames, scaled about its spot): a joint's Transform is let go.
	weld.Transform = CFrame.identity
end

-- Shows face `name` on a screen (TPiece.Faces); nothing when it shows it already.
function equipmentPieces.ShowFace(piece: TPiece, name: string)
	local faces = piece.Faces
	local face = if faces then faces:FindFirstChild(name) else nil
	if not face then return end
	local shown = piece.Handle:FindFirstChildOfClass("SurfaceAppearance")
	if shown then shown.Parent = faces end
	face.Parent = piece.Handle
end

-- A grown piece as it was last asked for, that many times as large about its spot.
local function drawGrown(piece: TPiece)
	local weld, grown = piece.Weld, piece.Grown
	if not weld or not grown then return end
	local scale = (piece.PlainScale or Vector3.one) * grown
	if piece.Mesh then
		piece.Mesh.Scale = piece.BaseScale * scale
	else
		piece.Handle.Size = piece.BaseSize * scale
	end
	local own = piece.Attachment.CFrame
	local at = (piece.Plain or CFrame.identity) * own:Inverse()
	local about = piece.GrownAbout or Vector3.zero
	weld.Transform = CFrame.new(about + (at.Position - about) * grown) * at.Rotation * own
end

-- Draws `piece` `share` times as large about its spot, whatever else moves it meanwhile (Move, MoveAt, MoveScaled): one piece
-- of a look that grows out of the body. nil: as it was last asked for. `about`: another point of its spot's space to grow about.
function equipmentPieces.Grow(piece: TPiece, share: number?, about: Vector3?)
	local weld = piece.Weld
	if not weld or piece.Grown == share then return end
	if not piece.Grown then
		piece.Plain = weld.Transform
		piece.PlainScale = if piece.Mesh then piece.Mesh.Scale / piece.BaseScale else piece.Handle.Size / piece.BaseSize
	end
	piece.Grown, piece.GrownAbout = share or 1, about
	drawGrown(piece)
	if share then return end
	piece.Grown, piece.GrownAbout, piece.Plain, piece.PlainScale = nil, nil, nil, nil
end

-- Holds `piece` moved by `moved` (in its spot's space: the body attachment's), as a joint turns it; identity is its
-- rest. Writes its weld's Transform only (its C1 stays at rest: Attach).
function equipmentPieces.Move(piece: TPiece, moved: CFrame)
	local weld = piece.Weld
	if not weld then return end
	if piece.Grown then
		piece.Plain = moved
		drawGrown(piece)
		return
	end
	weld.Transform = moved
end

-- Holds `piece`, already drawn at `scale` (MoveScaled's), moved by `moved` about `about` as MoveScaled would, writing
-- only its weld: a size that has not changed since is not written again.
function equipmentPieces.MoveAt(piece: TPiece, moved: CFrame, about: Vector3, scale: Vector3)
	local weld = piece.Weld
	if not weld then return end
	-- The C1 it would take (shifted * own * moved:Inverse()) as a Transform over its rest C1 (own).
	local own = piece.Attachment.CFrame
	local transform = moved * own:Inverse() * CFrame.new(-about * (scale - Vector3.one)) * own
	if piece.Grown then
		piece.Plain = transform
		drawGrown(piece)
		return
	end
	weld.Transform = transform
end

-- Holds `piece` moved by `moved` as Move does, its mesh scaled by `scale` (per axis, in its handle's own axes) about
-- `about` (a point in its handle, its Pivot's): a flame grown from its floor, a skull popping onto its hook. The
-- geometry at `about` stays where Move would put it: the handle is shifted by about * (1 - scale) in its own space.
function equipmentPieces.MoveScaled(piece: TPiece, moved: CFrame, about: Vector3, scale: Vector3)
	if not piece.Weld then return end
	if piece.Grown then
		piece.PlainScale = scale
	elseif piece.Mesh then
		piece.Mesh.Scale = piece.BaseScale * scale
	else
		piece.Handle.Size = piece.BaseSize * scale
	end
	equipmentPieces.MoveAt(piece, moved, about, scale)
end

-- `elapsed` seconds into `piece`'s way on (or off, `isLeaving`), posed there. True once that way is over: on, the piece
-- is back at rest on its spot.
function equipmentPieces.Step(piece: TPiece, elapsed: number, isLeaving: boolean): boolean
	if isLeaving then
		local t = math.clamp(elapsed / Fall.LEAVE, 0, 1)
		local flicked = Motion.Out(t)
		local size = Motion.Lerp(1, Fall.MIN_SCALE, t * t)
		pose(piece, Vector3.yAxis * Fall.LEAVE_RISE * flicked, Fall.LEAVE_SPIN_DEG * flicked, Vector3.one * size)
		return t >= 1
	end

	local t = math.clamp(elapsed / Fall.ARRIVE, 0, 1)
	local settled = math.clamp((elapsed - Fall.ARRIVE) / Fall.SETTLE, 0, 1)
	if settled >= 1 then
		pose(piece, Vector3.zero, 0, Vector3.one)
		return true
	end

	-- The fall is t squared: still over the spot, fastest on it. It turns and grows early, so it lands square.
	local fallen = t * t
	local grown = Motion.Decelerate(t)
	local jelly = Motion.Swing(settled)
	local bounce = Fall.BOUNCE * Motion.Bump(settled / Fall.BOUNCE_SHARE)
	local size = Motion.Lerp(Fall.FROM_SCALE, 1, grown)
	local squash = Fall.SQUASH * jelly
	pose(
		piece,
		Vector3.yAxis * (Fall.FROM_HEIGHT * (1 - fallen) + bounce),
		Fall.FROM_SPIN_DEG * (1 - grown),
		Vector3.new(size * (1 + 0.6 * squash), size * (1 - squash), size * (1 + 0.6 * squash))
	)
	return false
end

-- Whether a piece on `pieceAttachment` covers the avatar's own accessory on `attachment`.
function equipmentPieces.Covers(pieceAttachment: string, attachment: string): boolean
	local covered = COVERS[pieceAttachment]
	if covered then return covered[attachment] == true end
	return pieceAttachment == attachment
end

-- The head's SpecialMesh, and the copy of its own one CoverAvatar parked while it draws it plain.
local function headMeshesOf(body: Model): (SpecialMesh?, SpecialMesh?)
	local head = body:FindFirstChild("Head")
	local mesh = if head then head:FindFirstChildOfClass("SpecialMesh") else nil
	local parked = body:FindFirstChild(PARKED_NAME)
	local own = if parked then parked:FindFirstChild("Head") else nil
	return mesh, if own and own:IsA("SpecialMesh") then own else nil
end

local function parkedFolder(body: Model, name: string): Folder
	local folder = Instance.new("Folder")
	folder.Name = name
	folder.Parent = body
	return folder
end

-- Draws each of `body`'s parts in `plain` (part name -> true) as R6's own part (its package's CharacterMesh taken off,
-- a head bigger than the round one drawn round) and every other part as the avatar's own again. A plain head loses
-- the face its mesh draws, as a helm covers most of it. With `lift` the head is in a screen (TCosmetic.HeadLift): it keeps
-- its face, drawn that many studs up and, a big one, small enough to be in there. A head not yet measured (headFit) is
-- kept and measured, and what the body was last asked for drawn again once it is.
local function plainParts(body: Model, plain: { [string]: boolean }, lift: number?)
	local parked = body:FindFirstChild(PARKED_NAME)
	for _, child in body:GetChildren() do
		if not child:IsA("CharacterMesh") then continue end
		local part = PACKAGE_PARTS[child.BodyPart]
		if not part or not plain[part] then continue end
		parked = parked or parkedFolder(body, PARKED_NAME)
		child.Parent = parked
	end
	if parked then
		for _, child in parked:GetChildren() do
			if child:IsA("CharacterMesh") and not plain[PACKAGE_PARTS[child.BodyPart]] then child.Parent = body end
		end
	end

	local mesh, own = headMeshesOf(body)
	local humanoid = body:FindFirstChildOfClass("Humanoid")
	if not mesh or not humanoid then return end
	local meshId = if own then own.MeshId else mesh.MeshId
	local fits = headFit.Of(meshId)
	local isWaiting = headWaits[body] ~= nil
	if plain.Head and fits == nil and not isWaiting then
		isWaiting = true
		task.spawn(function()
			-- Failed: left until the next cover asks again.
			local isMeasured = headFit.MeasureAsync(humanoid, meshId) ~= nil
			local latest = headWaits[body]
			headWaits[body] = nil
			if isMeasured and latest and body:IsDescendantOf(game) then plainParts(body, latest.Plain, latest.Lift) end
		end)
	end
	-- What the body asks for last is drawn once its head is measured.
	if isWaiting then headWaits[body] = { Plain = plain, Lift = lift } end

	local isPlain = plain.Head == true and fits == false and not lift
	if (isPlain or lift) and not own then
		local kept = mesh:Clone()
		kept.Name = "Head"
		kept.Parent = parked or parkedFolder(body, PARKED_NAME)
		own = kept
	end
	if not own then return end

	if isPlain then
		-- Writing MeshId makes the mesh a FileMesh again: the type goes after it.
		mesh.MeshId = ""
		mesh.TextureId = ""
		mesh.MeshType = Enum.MeshType.Head
		-- A class's body is grown by ScaleTo, which grows the head's mesh with it.
		mesh.Offset = own.Offset
		mesh.Scale = ROUND_HEAD_SCALE * equipmentPieces.BodyScale(body)
		return
	end
	mesh.MeshId = own.MeshId
	mesh.TextureId = own.TextureId
	mesh.MeshType = own.MeshType
	if lift then
		mesh.Offset = own.Offset + Vector3.yAxis * lift * equipmentPieces.BodyScale(body)
		mesh.Scale = own.Scale * (headFit.ShareOf(meshId) or 1)
	else
		mesh.Offset = own.Offset
		mesh.Scale = own.Scale
		own:Destroy()
	end
end

-- Draws the parts of `body` named in `parts` as R6's own too, whatever it wears, until told nil: under a hand with fingers,
-- which is cut to R6's own arm (Bodies).
function equipmentPieces.HoldPlain(body: Model, parts: { [string]: boolean }?)
	local held = body:FindFirstChild(HELD_NAME)
	if not parts then
		if not held then return end
		for _, mesh in held:GetChildren() do
			mesh.Parent = body
		end
		held:Destroy()
		return
	end

	for _, child in body:GetChildren() do
		if not child:IsA("CharacterMesh") or not parts[PACKAGE_PARTS[child.BodyPart]] then continue end
		held = held or parkedFolder(body, HELD_NAME)
		child.Parent = held
	end
end

-- Hides `body`'s own accessories that the pieces worn on `attachments` (attachment name -> true) cover, and shows the
-- rest again; draws each body part a piece sits on (`sitsOn`: the attachments of every look on, covering or not) as
-- R6's own, which the pieces are cut to, and the rest as the avatar's own (plainParts). A hidden handle's transparency
-- is kept in `kept` to be put back; without `kept` (a copy of a body) a shown one is opaque, as an avatar's accessories
-- are. `lift`: the head is in a look's screen, this far up
-- (EquipmentCore.LiftOf).
function equipmentPieces.CoverAvatar(
	body: Model,
	attachments: { [string]: boolean },
	sitsOn: { [string]: boolean },
	kept: { [BasePart]: number }?,
	lift: number?
)
	local plain = {}
	for name in sitsOn do
		local attachment = findBodyAttachment(body, name)
		local part = if attachment then attachment.Parent else nil
		if part then plain[part.Name] = true end
	end
	plainParts(body, plain, lift)

	for _, accessory in body:GetChildren() do
		if not accessory:IsA("Accessory") then continue end
		local handle = accessory:FindFirstChild("Handle")
		local own = if handle then handle:FindFirstChildOfClass("Attachment") else nil
		if not handle or not handle:IsA("BasePart") or not own then continue end

		local isCovered = false
		for name in attachments do
			if equipmentPieces.Covers(name, own.Name) then
				isCovered = true
				break
			end
		end

		if isCovered then
			if kept and kept[handle] == nil then kept[handle] = handle.Transparency end
			handle.Transparency = 1
		elseif kept then
			local was = kept[handle]
			if was then
				handle.Transparency = was
				kept[handle] = nil
			end
		else
			handle.Transparency = 0
		end
	end
end

-- Takes the pieces put on by Attach (and the wornLooks folder copyCharacter brings over: equipment, aura boxes, back
-- guns) off `body`, a copy of a worn one, and shows the accessories they covered again.
function equipmentPieces.Strip(body: Model)
	local worn = body:FindFirstChild("Equipment")
	if worn and worn:IsA("Folder") then worn:Destroy() end
	-- GetDescendants is a copy of the list: a piece destroyed in the loop is safe.
	for _, weld in body:GetDescendants() do
		if weld.Name ~= WELD_NAME or not weld:IsA("JointInstance") then continue end
		local accessory = weld:FindFirstAncestorOfClass("Accessory")
		if accessory then accessory:Destroy() end
	end

	equipmentPieces.HoldPlain(body, nil)
	equipmentPieces.CoverAvatar(body, {}, {})
end

-- `accessories` anchored in a Model as they would sit on an R6 body standing at the origin facing -Z, for a picture.
-- `spread` scales how far apart they stand across the body: a pair worn on both shoulders reads small framed whole, so a
-- picture pulls it in.
function equipmentPieces.Arrange(accessories: { Accessory }, spread: number?): Model
	local across = spread or 1
	local model = Instance.new("Model")
	for _, accessory in accessories do
		local piece = pieceOf(accessory)
		if not piece then continue end
		local at = BODY_ATTACHMENTS[piece.Attachment.Name] or CFrame.identity
		at = at - Vector3.xAxis * at.Position.X * (1 - across)
		piece.Handle.Anchored = true
		piece.Handle.CFrame = at * piece.Attachment.CFrame:Inverse()
		accessory.Parent = model
	end

	return model
end

return equipmentPieces

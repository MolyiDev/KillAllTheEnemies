-- The Eye Book in every hand, in the match and the lobby's range (PlanWeapons.md, the tier 4 Mythic): the book
-- floating open over the right palm, its covers spread and its leaves turning without end, shut a moment after the last
-- cast and thrown open by the next, the arms casting, its pages' marks and cover's eye lit as it casts
-- (Client/Utils/eyeBookMotion), glowing and shedding light while it rests, and every shot drawn
-- (Client/Utils/eyeBookFx): a small eye rising off the pages and homing on the body it was aimed at, the big one
-- filling over the book as the cooldown and thrown on the hole's shot.
-- The shots come from WeaponController (SpellCasters.Eye), own and others'; what they do is the server's (WeaponService,
-- RangeService), on EyeBookCore's beats. In first person ViewmodelController draws it, as it draws a gun, posed from
-- here (Pose: the book pushed out from the eye, eyeBookMotion.Drawn) and following the held book's pieces. The book's
-- covers and leaves hang on Welds of their names (buildGunTool's book path): their C0s and the leaves' fade are written
-- here, on each client, for every book it sees. A copy that only stands somewhere has its eye alive from Utils/shownBooks.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")
local Ignis = require(ReplicatedStorage.Packages.Ignis)
local GraphicsQualityController = require(script.Parent.GraphicsQualityController)
local ViewmodelController = require(script.Parent.ViewmodelController)
local WeaponController = require(script.Parent.WeaponController)
local bodyFit = require(script.Parent.Parent.Utils.bodyFit)
local bookEye = require(script.Parent.Parent.Utils.bookEye)
local jointWrites = require(script.Parent.Parent.Utils.jointWrites)
local shownBooks = require(script.Parent.Parent.Utils.shownBooks)
local eyeBookFx = require(script.Parent.Parent.Utils.eyeBookFx)
local eyeBookMotion = require(script.Parent.Parent.Utils.eyeBookMotion)
local wornEquipment = require(script.Parent.Parent.Utils.wornEquipment)
local wornLooks = require(script.Parent.Parent.Utils.wornLooks)
local wholeTool = require(script.Parent.Parent.Utils.wholeTool)
local EyeBookCore = require(ReplicatedStorage.GlobalShared.Core.EyeBookCore)
local GunsCore = require(ReplicatedStorage.GlobalShared.Core.GunsCore)
local SoundsCore = require(ReplicatedStorage.GlobalShared.Core.SoundsCore)
local Components = require(ReplicatedStorage.GlobalShared.ECS.Components)
local Tags = require(ReplicatedStorage.GlobalShared.ECS.Tags)
local EnemyWorld = require(ReplicatedStorage.GlobalShared.ECS.Worlds.EnemyWorld)
local TData = require(ReplicatedStorage.Types.TData)
local frameLabel = require(script.Parent.Parent.Utils.frameLabel)

local LocalPlayer = Players.LocalPlayer
local MotionTune = eyeBookMotion.Tune
local HomingQuery = EnemyWorld:query(Components.CFrame):with(Tags.Enemy):cached()

local EyeBookController = {}

-- A frame's seconds on the place's clock: the lobby's as they are, the match's scaled by its time scale
-- (WeaponRunController sets it).
EyeBookController.GetDeltaTime = function(dt: number): number
	return dt
end

local Tune = table.freeze({
	-- A small eye homes on the body whose feet are nearest its aim within this many flat studs (WeaponService's).
	MARK_RADIUS = 3,
	-- The pages' and the eye's glow: EmissiveStrength a unit of eyeBookMotion.Glow, written when it moves this much.
	GLOW_STRENGTH = 1.6,
	GLOW_STEP = 0.05,
	-- Voices a take for the cast, a stream of six a second like a gun's shots (WeaponController's SOUND_VOICES).
	CAST_VOICES = 4,
	-- A close a cast catches before its clap: its rising sound fades out over this many seconds.
	CLOSE_FADE_SECONDS = 0.08,
})

-- The book's sounds (Assets/sounds/Review/EyeBook): the cast pooled like a gun's shot, the rest on the holder's body.
local SOUND_GROUP = "Guns.EyeBook"

-- A shut leaf's half lies along -X from the hinge; its outer half turns about the line half a leaf out.
local LEAF_HALF = 0.72
local HAND_END = CFrame.new(0, -1, 0)
-- The pieces of the cover's eye (bookEye), which ride the front cover.
local EYE_PIECES: { [string]: boolean } = {}
for _, name in bookEye.PIECES do
	EYE_PIECES[name] = true
end
local random = Random.new()

-- A piece of the book on its Weld off the Handle. Its rest is at the tool's unit size (the tool is grown with the body
-- that holds it, bodyFit), and written at the size it is now.
type TPiece = { Name: string, Weld: Weld?, Part: BasePart, Rest: CFrame }

type TBook = {
	Character: Model,
	Tool: Tool,
	-- The book as its holder has it (their passives on it): its hole's count and its reaches.
	Gun: TData.TGun?,
	State: eyeBookMotion.TState,
	-- The living eye in its front cover.
	Eye: bookEye.TState,
	Pieces: { TPiece },
	Leaves: { { In: TPiece, Out: TPiece } },
	Shown: { number },
	Surfaces: { SurfaceAppearance },
	Glow: number,
	-- The share its glow was last tinted at (eyeBookFx.ChargeColor).
	TintShare: number,
	Torso: BasePart?,
	Root: BasePart?,
	Humanoid: Humanoid?,
	RightShoulder: Motor6D?,
	LeftShoulder: Motor6D?,
	Grip: Weld?,
	-- How many times an avatar's own size the holder's body is this frame: the motion is keyed for an avatar, and
	-- grown as it is written.
	Scale: number,
	-- The count of the last shot (the server's since the gun was handed over): the fill is its share of the hole's.
	Count: number,
	-- Where the effects leave from this frame (world): over the pages, the big one, the open spread, the hinge.
	Above: Vector3,
	CubeAt: Vector3,
	Pages: CFrame,
	Hinge: CFrame,
	-- The motion's last close, clap and wake this client has voiced or drawn, and the close's sound while it rises; a
	-- book already out when its holder arrived wakes and next shuts silently (Sounds.md, "Nothing sounds on load").
	CloseHeard: number,
	CloseSound: Sound?,
	IsQuietClose: boolean,
	ClapDrawn: number,
	WakeHeard: number,
	FlingDrawn: number,
	IsQuietWake: boolean,
}

local books: { [Model]: TBook } = {}
-- Characters a track has looked at: a book first seen on one of these was just taken out, one on a character seen
-- for the first time was already out when it arrived and opens silently (Sounds.md, "Nothing sounds on load").
local seenCharacters: { [Model]: boolean } = {}
local castPools: { SoundsCore.TSoundPool }? = nil
-- Scratch for the arms' and the book's frames this frame, by character, written after the Animator.
local hingeFrames: { [Model]: CFrame } = {}

-- ================================================================ Building

local function piecesOf(tool: Tool): { TPiece }
	local handle = tool:FindFirstChild("Handle")
	local pieces = {}
	if not handle then return pieces end
	local shrink = 1 / bodyFit.Unit(tool)
	for _, weld in handle:GetChildren() do
		if not weld:IsA("Weld") or not weld.Part1 then continue end
		pieces[#pieces + 1] = {
			Name = weld.Name,
			Weld = weld,
			Part = weld.Part1 :: BasePart,
			Rest = bodyFit.Sized(weld.C0, shrink),
		}
	end
	return pieces
end

local function leavesOf(pieces: { TPiece }): { { In: TPiece, Out: TPiece } }
	local byName = {}
	for _, piece in pieces do
		byName[piece.Name] = piece
	end
	local leaves = {}
	for index = 1, MotionTune.LEAVES do
		local inner, outer = byName[`Leaf{index}In`], byName[`Leaf{index}Out`]
		if inner and outer then leaves[#leaves + 1] = { In = inner, Out = outer } end
	end
	return leaves
end

local function surfacesOf(tool: Tool): { SurfaceAppearance }
	local surfaces = {}
	for _, descendant in wornLooks.ToolDescendants(tool) do
		if descendant:IsA("SurfaceAppearance") then surfaces[#surfaces + 1] = descendant end
	end
	return surfaces
end

local function newBook(character: Model, tool: Tool, gun: TData.TGun?): TBook
	local torso = character:FindFirstChild("Torso") :: BasePart?
	local pieces = piecesOf(tool)
	return {
		Character = character,
		Tool = tool,
		Gun = gun,
		State = eyeBookMotion.New(),
		Eye = bookEye.New(random:NextInteger(1, 1e6)),
		Pieces = pieces,
		Leaves = leavesOf(pieces),
		Shown = {},
		Surfaces = surfacesOf(tool),
		Glow = -1,
		TintShare = -1,
		Torso = torso,
		Root = character:FindFirstChild("HumanoidRootPart") :: BasePart?,
		Humanoid = character:FindFirstChildOfClass("Humanoid"),
		RightShoulder = if torso then torso:FindFirstChild("Right Shoulder") :: Motor6D? else nil,
		LeftShoulder = if torso then torso:FindFirstChild("Left Shoulder") :: Motor6D? else nil,
		Grip = nil,
		Scale = 1,
		Count = 0,
		Above = Vector3.zero,
		CubeAt = Vector3.zero,
		Pages = CFrame.identity,
		Hinge = CFrame.identity,
		CloseHeard = -math.huge,
		CloseSound = nil,
		IsQuietClose = false,
		ClapDrawn = -math.huge,
		WakeHeard = -math.huge,
		FlingDrawn = -math.huge,
		IsQuietWake = false,
	}
end

local function dropBook(character: Model)
	local book = books[character]
	if not book then return end
	books[character] = nil
	hingeFrames[character] = nil
	eyeBookFx.Empty(book.Tool)
end

-- ================================================================ Posing

-- Each piece's turn about the hinge in the book's space this frame (its weld's C0).
local function pieceFrame(piece: TPiece, cover: number, turns: { [string]: CFrame }, eye: bookEye.TState): CFrame
	local name = piece.Name
	if name == "Front" then return CFrame.Angles(0, -cover, 0) * piece.Rest end
	if name == "Back" then return CFrame.Angles(0, cover, 0) * piece.Rest end
	if EYE_PIECES[name] then return CFrame.Angles(0, -cover, 0) * CFrame.new(bookEye.Offset(eye, name)) * piece.Rest end
	local turn = turns[name]
	return if turn then turn * piece.Rest else piece.Rest
end

-- This frame's turn for every leaf's half, and how much of each shows.
local function leafTurnsOf(book: TBook, into: { [string]: CFrame })
	for index, leaf in book.Leaves do
		local inner, outer, shown = eyeBookMotion.Leaf(book.State, index)
		local turned = CFrame.Angles(0, inner, 0)
		into[leaf.In.Name] = turned
		into[leaf.Out.Name] = turned
			* CFrame.new(-LEAF_HALF, 0, 0)
			* CFrame.Angles(0, outer - inner, 0)
			* CFrame.new(LEAF_HALF, 0, 0)
		book.Shown[index] = shown
	end
end

local leafTurns: { [string]: CFrame } = {}

-- The front cover's frame in the world, for where a point of it is to its eye (as it was last drawn).
local function coverFrame(book: TBook): CFrame
	return book.Hinge * CFrame.Angles(0, -eyeBookMotion.Cover(book.State), 0)
end

-- The cover's eye and the pages' marks in the big one's colour, so a shut book shows its charge too.
local function setTint(book: TBook, surfaces: { SurfaceAppearance }, share: number)
	if share == book.TintShare then return end
	book.TintShare = share
	local tint = eyeBookFx.ChargeColor(share)
	for _, surface in surfaces do
		surface.EmissiveTint = tint
	end
end

-- `rest` is the EmissiveStrength the book at rest adds (eyeBookFx.Idle).
local function setGlow(book: TBook, surfaces: { SurfaceAppearance }, rest: number)
	local glow = eyeBookMotion.Glow(book.State) * Tune.GLOW_STRENGTH + rest
	if math.abs(glow - book.Glow) < Tune.GLOW_STEP then return end
	book.Glow = glow
	for _, surface in surfaces do
		surface.EmissiveStrength = glow
	end
end

-- The torso's frame the motion is written in: the torso's place, the body's facing (it faces the aim while armed).
local function torsoFrameOf(book: TBook): CFrame?
	local torso, root = book.Torso, book.Root
	if not torso or not root then return nil end
	local look = root.CFrame.LookVector
	local flat = Vector3.new(look.X, 0, look.Z)
	if flat.Magnitude < 1e-3 then flat = -Vector3.zAxis end
	return CFrame.lookAt(torso.Position, torso.Position + flat)
end

-- The hinge as first person draws it, in the view's space (+X right, +Y up, -Z ahead of the eye): pushed out from the
-- eye (eyeBookMotion.Drawn).
local function viewHinge(state: eyeBookMotion.TState): CFrame
	local hinge = eyeBookMotion.Book(state)
	return CFrame.new(eyeBookMotion.Drawn(state, hinge.Position, true) - MotionTune.FIRST_PERSON_EYE) * hinge.Rotation
end

-- Where the effects leave from: off the book where it is drawn, `drawn` its hinge (in first person, ViewmodelController's
-- copy, swaying and bobbing off the pose, at the book's unit size), else the held book's on `torsoFrame`, as big as
-- its holder's body.
local function placeEffects(book: TBook, torsoFrame: CFrame, drawn: CFrame?)
	local state = book.State
	local hinge = eyeBookMotion.Book(state)
	local scale = if drawn then 1 else book.Scale
	local at = drawn or torsoFrame * bodyFit.Sized(hinge, scale)
	book.Above = at * (hinge:PointToObjectSpace(eyeBookMotion.Above(state)) * scale)
	book.CubeAt = at * (hinge:PointToObjectSpace(eyeBookMotion.CubeAt(state)) * scale)
	book.Pages = at * bodyFit.Sized(hinge:ToObjectSpace(eyeBookMotion.Pages(state)), scale)
	book.Hinge = at
end

-- The covers' and leaves' welds and the leaves' fade (ViewmodelController's copy follows them in first person). In
-- third person the book's place and the arms come after the Animator (animate).
local function poseHeld(book: TBook, torsoFrame: CFrame, cover: number, isOwnView: boolean)
	book.Scale = bodyFit.Of(book.Root)
	-- A Weld written at the size it was measured at stays there as the tool grows: written at the tool's size now.
	local grown = bodyFit.Unit(book.Tool)
	for _, piece in book.Pieces do
		local weld = piece.Weld
		if weld and piece.Name ~= "Spine" then
			jointWrites.C0(weld, bodyFit.Sized(pieceFrame(piece, cover, leafTurns, book.Eye), grown))
		end
	end
	-- Transparency, not LocalTransparencyModifier: first person hides the held book by that.
	for index, leaf in book.Leaves do
		local hidden = 1 - (book.Shown[index] or 1)
		leaf.In.Part.Transparency = hidden
		leaf.Out.Part.Transparency = hidden
	end

	if not isOwnView then
		hingeFrames[book.Character] = torsoFrame * bodyFit.Sized(eyeBookMotion.Book(book.State), book.Scale)
		placeEffects(book, torsoFrame, nil)
		return
	end
	hingeFrames[book.Character] = nil
	local camera = Workspace.CurrentCamera
	local drawn = ViewmodelController.GetHandle() or if camera then camera.CFrame * viewHinge(book.State) else nil
	placeEffects(book, torsoFrame, drawn)
end

local function share(count: number, gun: TData.TGun?): number
	local every = EyeBookCore.HoleEvery(gun)
	return (count % every) / (every - 1)
end

-- The close's sound from its first frame (its rise is the covers' breath, its slap lands on the clap), faded out when a
-- cast catches the book before the clap.
local function voiceClose(book: TBook)
	local state = book.State
	local closingAt = state.ClosingAt
	if closingAt and closingAt ~= book.CloseHeard then
		book.CloseHeard = closingAt
		local take = if book.IsQuietClose then nil else SoundsCore.FindRandom(SOUND_GROUP, "BookShut")
		book.IsQuietClose = false
		if take and book.Root then book.CloseSound = SoundsCore.PlaySoundOnPart(take, book.Root) end
	end

	local sound = book.CloseSound
	if not sound or closingAt then return end
	book.CloseSound = nil
	-- Clapped: it rings on.
	if state.ClapAt >= book.CloseHeard then return end
	TweenService:Create(sound, TweenInfo.new(Tune.CLOSE_FADE_SECONDS), { Volume = 0 }):Play()
end

-- The clap, the wake and the fling, each once where the book is this frame: the shut book's edge puffs, the book's
-- opening is heard as the cast wakes it (the hand-over's too: it is the first wake), and the pages flare as the covers
-- reach wide open.
local function voiceShutAndWake(book: TBook)
	local state = book.State
	voiceClose(book)
	if state.ClapAt ~= book.ClapDrawn then
		book.ClapDrawn = state.ClapAt
		eyeBookFx.Shut(book.Hinge * eyeBookMotion.EDGE)
		bookEye.Flinch(book.Eye)
	end
	if state.FlungAt ~= book.FlingDrawn then
		book.FlingDrawn = state.FlungAt
		eyeBookFx.Wake(book.Tool)
	end
	if state.WokeAt == book.WakeHeard then return end
	book.WakeHeard = state.WokeAt
	if book.IsQuietWake then
		book.IsQuietWake = false
		book.IsQuietClose = true
		return
	end
	if book.Root then SoundsCore.PlayNamedOnPart(SOUND_GROUP, "BookOpen", book.Root) end
end

local function stepBook(book: TBook, dt: number)
	local state = book.State
	eyeBookMotion.Step(state, dt, true, share(book.Count, book.Gun))
	bookEye.Step(book.Eye, dt)
	local cover = eyeBookMotion.Cover(state)
	table.clear(leafTurns)
	leafTurnsOf(book, leafTurns)

	local torsoFrame = torsoFrameOf(book)
	if not torsoFrame then return end
	local isOwnView = book.Character == LocalPlayer.Character and ViewmodelController.IsActive
	poseHeld(book, torsoFrame, cover, isOwnView)
	eyeBookFx.Follow(book.Tool, book.Above, book.Pages)
	-- The rest shows as the covers close and is gone while they are open: the casts draw their own.
	local rest = eyeBookFx.Idle(book.Tool, book.Hinge, state.Fill, 1 - math.clamp(state.Open, 0, 1))
	setTint(book, book.Surfaces, state.Fill)
	setGlow(book, book.Surfaces, rest)
	voiceShutAndWake(book)

	-- The runes lift off the pages only while they are open to the cube.
	local pages = if state.Open > 0.6 then book.Pages else nil
	eyeBookFx.Fill(book.Tool, book.CubeAt, share(book.Count, book.Gun), pages, eyeBookMotion.CubeShown(state))
end

-- Every character holding a book gets one; a book whose tool is gone, or whose holder is down, is dropped.
local function track()
	for _, player in Players:GetPlayers() do
		local character = player.Character
		if not character then continue end
		local tool = character:FindFirstChildOfClass("Tool")
		local gun = if tool then GunsCore.FromToolName(tool.Name) else nil
		local book = books[character]
		local wasSeen = seenCharacters[character] == true
		seenCharacters[character] = true
		if book and book.Tool ~= tool then
			dropBook(character)
			book = nil
		end
		if not book and tool and gun and gun.Hold == "Book" and wholeTool(tool) then
			book = newBook(character, tool, wornEquipment.Shape(gun, player))
			book.IsQuietWake = not wasSeen
			books[character] = book
		end
	end

	for character, book in books do
		local humanoid = book.Humanoid
		if not character.Parent or not book.Tool.Parent or (humanoid and humanoid.Health <= 0) then
			dropBook(character)
		end
	end
end

local function render(dt: number)
	track()
	local gameDt = EyeBookController.GetDeltaTime(dt)
	for _, book in books do
		stepBook(book, gameDt)
	end
	eyeBookFx.Step(gameDt)
	shownBooks.Step(gameDt, GraphicsQualityController.Scale())
end

-- After the Animator: the arms on their hands and the book over the palm, through the tool's grip weld.
local function animate()
	for character, hinge in hingeFrames do
		local book = books[character]
		local torso = if book then book.Torso else nil
		if not book or not torso then continue end
		local torsoFrame = torsoFrameOf(book)
		if not torsoFrame then continue end
		local state = book.State
		local right, left = book.RightShoulder, book.LeftShoulder
		-- The hands are worked out for an avatar's own size, grown as they are written.
		local scale = book.Scale
		local handEnd = bodyFit.Sized(HAND_END, scale)
		local rightArm = if right
			then bodyFit.ReachArm(torso, right, torsoFrame * (state.PalmHand * scale), handEnd)
			else nil
		if left then bodyFit.ReachArm(torso, left, torsoFrame * (state.CastHand * scale), handEnd) end

		local grip = book.Grip
		if not grip or not grip.Parent then
			local arm = character:FindFirstChild("Right Arm")
			local found = if arm then arm:FindFirstChild("RightGrip") else nil
			grip = if found and found:IsA("Weld") then found else nil
			book.Grip = grip
		end
		if grip and rightArm then jointWrites.Grip(grip, rightArm, hinge) end
	end
end

-- The body nearest the aim, followed: where it is now, at the height the aim was over its feet.
local function homing(target: Vector3): (() -> Vector3?)?
	local best, bestSq, lift = nil, Tune.MARK_RADIUS * Tune.MARK_RADIUS, 0
	for entity, cframe in HomingQuery do
		local position = cframe.Position
		local dx, dz = position.X - target.X, position.Z - target.Z
		local distanceSq = dx * dx + dz * dz
		if distanceSq < bestSq then
			best, bestSq, lift = entity, distanceSq, target.Y - position.Y
		end
	end

	if not best then return nil end
	local up = Vector3.new(0, lift, 0)
	return function(): Vector3?
		if not EnemyWorld:contains(best) then return nil end
		local cframe = EnemyWorld:get(best, Components.CFrame)
		return if cframe then cframe.Position + up else nil
	end
end

-- ViewmodelController's Pose: the held book's hinge and both hands as first person draws them, in the view's space.
local function pose(tool: Tool): (CFrame?, Vector3?, Vector3?)
	local character = tool.Parent
	local book = if character and character:IsA("Model") then books[character] else nil
	if not book or book.Tool ~= tool then return nil, nil, nil end
	local state = book.State
	local eye = MotionTune.FIRST_PERSON_EYE
	return viewHinge(state),
		eyeBookMotion.Drawn(state, state.PalmHand, true) - eye,
		eyeBookMotion.LeftHand(state, true) - eye
end

-- The cast's pools, made once its bag is in the tree (an empty answer is asked again on the next cast).
local function castPoolsOf(): { SoundsCore.TSoundPool }
	if castPools then return castPools end
	local pools = SoundsCore.CreateVariantPools(SOUND_GROUP, "Cast", Tune.CAST_VOICES)
	if #pools > 0 then castPools = pools end
	return pools
end

local function cast(gun: TData.TGun, shooter: Model, target: Vector3, count: number, isOwn: boolean)
	local book = books[shooter]
	if not book then
		local tool = shooter:FindFirstChildOfClass("Tool")
		if not tool or not wholeTool(tool) then return end
		book = newBook(shooter, tool, gun)
		book.IsQuietWake = seenCharacters[shooter] ~= true
		books[shooter] = book
	end

	book.Gun = gun
	book.Count = count
	book.IsQuietClose = false
	bookEye.Attack(book.Eye, bookEye.Toward(coverFrame(book), target))
	if EyeBookCore.IsHole(count, gun) then
		eyeBookMotion.Throw(book.State)
		eyeBookFx.Fill(book.Tool, book.CubeAt, 1, book.Pages)
		eyeBookFx.Release(book.Tool, target, gun)
		if book.Root then SoundsCore.PlayNamedOnPart(SOUND_GROUP, "Throw", book.Root) end
		return
	end

	-- A shot that throws the shut book open leaves its page seal to the wake's.
	local sealOn = if book.State.IsShut then nil else book.Tool
	eyeBookMotion.Shot(book.State)
	eyeBookFx.Shot(book.Above, target, sealOn, homing(target), isOwn, gun)
	SoundsCore.PlayPooledRandom(castPoolsOf(), book.Above)
	-- This cast filled the big one: the next throws it.
	if EyeBookCore.IsHole(count + 1, gun) and book.Root then
		SoundsCore.PlayNamedOnPart(SOUND_GROUP, "Full", book.Root)
	end
end

EyeBookController.OnCharacterRemoving = function(character: Model)
	dropBook(character)
	seenCharacters[character] = nil
end

EyeBookController.OnStart = function()
	eyeBookFx.Ready()
	WeaponController.SpellCasters.Eye = cast
	ViewmodelController.Posers.Book = pose
	-- After the camera's and WeaponController's PreRender: the view and the aim are this frame's.
	RunService.PreRender:Connect(frameLabel("EyeBookController1", render))
	RunService.PreSimulation:Connect(frameLabel("EyeBookController2", animate))
end

return Ignis.Register(EyeBookController)

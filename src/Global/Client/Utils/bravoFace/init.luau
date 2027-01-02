--!strict
-- Bravo's four faces, drawn live (Assets/models/Bravo/faces, round 3: one drawing for the head and the dialogue, as
-- GOOBER's is): each trooper's face on their head under the helmet (Wear) and in their portrait (the radio's, the
-- tutorial's results), both drawn from the one Clock at UiClock's time, so the mouth on the head moves with the line
-- on the radio. Drawn into EditableImages at SCALE texels a pixel and sampled smoothly (never Pixelated on an
-- EditableImage: the engine then samples a tiny copy); a client that refuses one shows the uploaded still face.
local AssetService = game:GetService("AssetService")
local StarterPlayer = game:GetService("StarterPlayer")
local UiClock = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.UiClock)
local Clock = require(script.Clock)
local Data = require(script.Data)
local Draw = require(script.Draw)

local bravoFace = {}

-- Texels a face pixel in the images: enough that smooth sampling only softens a pixel's edge.
local SCALE = 8
-- The portrait's canvas: the head with a pixel round it to hop and shake in, and one more for the outline.
local MOVE = 1
local CANVAS = Vector2.new(Draw.W + 2 * MOVE, Draw.H + 2 * MOVE)
local OUTLINED = CANVAS + Vector2.new(2, 2)
-- The stills a client with no EditableImage shows (Assets/models/Bravo/faces/upload_stills.py): each trooper's Neutral
-- face on the head, and their portraits on one sheet, a cell a trooper, side by side.
local STILLS = table.freeze({
	Heads = table.freeze({
		"rbxassetid://109406513917999",
		"rbxassetid://71514006736206",
		"rbxassetid://105613866670912",
		"rbxassetid://101428187910261",
	}),
	Portraits = "rbxassetid://139422710193081",
	Outlined = "rbxassetid://138858812769645",
	-- Texels a pixel on the sheets (four to a sheet under Roblox's 1024).
	SCALE = 4,
})
local CUT_FRAMES = 30
-- The part a head's face is worn on, and how much bigger than the head it is: over its skin, under its helmet.
local FACE = "Face"
local OVER = 1.006

export type TPortrait = {
	Index: number,
	-- The picture: fill a box CANVAS's shape (Draw.W + 2 by Draw.H + 2, one more each way outlined) with it.
	Label: ImageLabel,
	Step: (now: number) -> (),
	Destroy: () -> (),
}

type TTrooper = {
	State: Clock.TState,
	-- Their own state while a stage has them (Stage).
	Kept: Clock.TState?,
	-- The look last sampled, and the face drawn into Grid: drawn again only when the face's own fields change, each
	-- drawing a new Version.
	Look: Draw.TLook,
	Drawn: Draw.TLook,
	Grid: { number },
	Version: number,
	-- The head's picture, shared by every head of theirs, and the Version it shows.
	Head: EditableImage?,
	HeadPixels: buffer?,
	HeadVersion: number,
	HasHeadFailed: boolean,
}

-- The time every face is drawn at (a story gives its own).
local now = UiClock.Now
-- The clock put aside while a stage has the faces.
local keptNow: (() -> number)? = nil

local function newLook(): Draw.TLook
	return {
		Mood = "",
		Gaze = 0,
		Blink = 0,
		Open = 0,
		Lift = 0,
		Phase = 0,
		Shine = Draw.NONE,
		Visor = Draw.NONE,
		FaceDy = 0,
		Breath = 0,
	}
end

local troopers: { TTrooper } = {}
for index, data in Data.TROOPERS do
	troopers[index] = {
		State = Clock.New(index * 1.7, data.HasGlasses),
		Kept = nil,
		Look = newLook(),
		Drawn = newLook(),
		Grid = table.create(Draw.N * Draw.N, 0),
		Version = 0,
		Head = nil,
		HeadPixels = nil,
		HeadVersion = -1,
		HasHeadFailed = false,
	}
end
local hasWarned = false

local function editable(size: Vector2): EditableImage?
	local ok, image = pcall(function()
		local made = AssetService:CreateEditableImage({ Size = size })
		-- Where an experience may not use them one is still made, and only a write to it throws.
		if made then made:WritePixelsBuffer(Vector2.zero, Vector2.one, buffer.create(4)) end
		return made
	end)
	if ok and image then return image end
	if not hasWarned then warn(`[bravoFace] no EditableImage ({image}): the still faces show`) end
	hasWarned = true
	return nil
end

-- Trooper `index` at `at`: their Look sampled, their Grid drawn again only if the face itself changed (the portrait's
-- own fields, the visor, the breath and the face's lag, change nothing in it).
local function sample(index: number, at: number)
	local trooper = troopers[index]
	local look, drawn = trooper.Look, trooper.Drawn
	Clock.Sample(trooper.State, at, look)
	if
		look.Mood == drawn.Mood
		and look.Gaze == drawn.Gaze
		and look.Blink == drawn.Blink
		and look.Open == drawn.Open
		and look.Lift == drawn.Lift
		and look.Phase == drawn.Phase
		and look.Shine == drawn.Shine
	then
		return
	end
	drawn.Mood, drawn.Gaze, drawn.Blink, drawn.Open = look.Mood, look.Gaze, look.Blink, look.Open
	drawn.Lift, drawn.Phase, drawn.Shine = look.Lift, look.Phase, look.Shine
	Draw.Face(index, look, trooper.Grid)
	trooper.Version += 1
end

-- The trooper (1 Reyes to 4 Doc) by their name as the game writes it (Data's TROOPERS, TutorialCore.BRAVO).
function bravoFace.Index(name: string): number?
	for index, trooper in Data.TROOPERS do
		if trooper.Name == string.upper(name) then return index end
	end
	return nil
end

-- Their face in `mood` (face.py's MOODS, or their own look: Smirk, Grin, Aim, Reassure); a change blinks through.
function bravoFace.SetMood(index: number, mood: string)
	if not Data.MOODS[mood] then return end
	Clock.SetMood(troopers[index].State, mood, now())
end

-- They say `text` (rich text), in `mood` if given: the mouth moves at the voice's pace.
function bravoFace.Say(index: number, text: string, mood: string?)
	if mood then bravoFace.SetMood(index, mood) end
	Clock.Say(troopers[index].State, text, now())
end

-- Their voice cut off mid-word: the mouth stays open, the portrait tears into static and goes dark.
function bravoFace.Cut(index: number)
	Clock.Cut(troopers[index].State, now())
end

-- Held still (shut in the crystal) or let live again.
function bravoFace.SetStill(index: number, isStill: boolean)
	Clock.SetStill(troopers[index].State, isStill)
end

-- The four's faces taken onto a stage of their own (the squad's photo): each in `moods`, drawn at `clock`, their blinks
-- and glances counted on it, nothing of the radio's (a voice cut off holds its mouth open) with them, so a stage run
-- twice shows the same faces. Nil gives them back as they were.
function bravoFace.Stage(clock: (() -> number)?, moods: { string }?)
	for index, trooper in troopers do
		local own = trooper.Kept or trooper.State
		if not clock then
			trooper.State, trooper.Kept = own, nil
			continue
		end
		local state = Clock.New(index * 1.7, own.HasGlasses)
		state.IsActing = true
		local mood = if moods then moods[index] else nil
		if mood then
			state.Mood, state.Was = mood, mood
		end
		trooper.State, trooper.Kept = state, own
	end
	if clock then
		keptNow = keptNow or now
		now = clock
	elseif keptNow then
		now, keptNow = keptNow, nil
	end
end

-- The part their face is worn on: the head's own shape a hair bigger and clear, carried by the head. The engine draws no
-- EditableImage on a Humanoid's own Head (Studio 0.752, 2026-12-21: four blank heads, though the same Decal shows on any
-- other part and a head shows an uploaded one), so the head's own Decal goes.
local function faceOf(head: BasePart): Decal
	local worn = head:FindFirstChild(FACE)
	local kept = if worn then worn:FindFirstChildWhichIsA("Decal") else nil
	if kept then return kept :: Decal end

	local shell = head:Clone()
	for _, item in head:GetChildren() do
		if item:IsA("Decal") then item:Destroy() end
	end
	for _, item in shell:GetChildren() do
		if item:IsA("DataModelMesh") then
			item.Scale *= OVER
		else
			item:Destroy()
		end
	end
	shell.Name = FACE
	if shell:IsA("MeshPart") then
		shell.TextureID = ""
		shell.Size *= OVER
	end
	shell.Transparency = 1
	shell.Anchored, shell.Massless, shell.CastShadow = false, true, false
	shell.CanCollide, shell.CanQuery, shell.CanTouch = false, false, false
	local weld = Instance.new("Weld")
	weld.Part0, weld.Part1 = head, shell
	weld.Parent = shell
	local face = Instance.new("Decal")
	face.Name = "face"
	face.Face = Enum.NormalId.Front
	face.Parent = shell
	shell.Parent = head
	return face
end

-- Their face on `head` (a body's Head), on a part of its own over it. Every head of theirs shows the one picture.
function bravoFace.Wear(index: number, head: BasePart)
	local face = faceOf(head)
	local trooper = troopers[index]
	if not trooper.Head and not trooper.HasHeadFailed then
		trooper.Head = editable(Vector2.new(Draw.N, Draw.N) * SCALE)
		trooper.HasHeadFailed = trooper.Head == nil
		if trooper.Head then trooper.HeadPixels = buffer.create(Draw.N * Draw.N * SCALE * SCALE * 4) end
	end
	local image = trooper.Head
	if image then
		face.ColorMapContent = Content.fromObject(image)
		bravoFace.Step()
	else
		-- A recruit (BotsCore) has no still of theirs uploaded: a bare head, never another's face.
		local still = STILLS.Heads[index]
		face.ColorMapContent = if still then Content.fromUri(still) else Content.none
	end
end

-- Repaints every head whose face changed (once a frame from whoever shows heads; a second call that frame is free).
function bravoFace.Step()
	local at = now()
	for index, trooper in troopers do
		local image, pixels = trooper.Head, trooper.HeadPixels
		if not image or not pixels then continue end
		sample(index, at)
		if trooper.Version == trooper.HeadVersion then continue end
		trooper.HeadVersion = trooper.Version
		Draw.Blit(trooper.Grid, Draw.N, Draw.N, SCALE, pixels)
		image:WritePixelsBuffer(Vector2.zero, Vector2.new(Draw.N, Draw.N) * SCALE, pixels)
	end
end

-- Trooper `index`'s portrait: the helmeted head on nothing, alive on its own Step. `isOutlined`: with the lettered
-- look's dark ring round it (on a card); without, a cut voice tears it into static (the radio).
function bravoFace.Portrait(index: number, isOutlined: boolean?): TPortrait
	local size = if isOutlined then OUTLINED else CANVAS
	local label = Instance.new("ImageLabel")
	label.Name = `Bravo{index}`
	label.BackgroundTransparency = 1
	label.ScaleType = Enum.ScaleType.Stretch
	local image = editable(size * SCALE)
	if not image then
		-- The sheet's cell for this trooper.
		label.Image = if isOutlined then STILLS.Outlined else STILLS.Portraits
		label.ImageRectSize = size * STILLS.SCALE
		label.ImageRectOffset = Vector2.new((index - 1) * size.X * STILLS.SCALE, 0)
		return {
			Index = index,
			Label = label,
			Step = function() end,
			Destroy = function()
				label:Destroy()
			end,
		}
	end
	label.ImageContent = Content.fromObject(image)

	local trooper = troopers[index]
	local head = table.create(Draw.W * Draw.H, 0)
	local canvas = table.create(CANVAS.X * CANVAS.Y, 0)
	local outlined = if isOutlined then table.create(OUTLINED.X * OUTLINED.Y, 0) else nil
	local pixels = buffer.create(size.X * size.Y * SCALE * SCALE * 4)
	-- What the picture shows: the face's Version, the head's own fields, its move, the cut's frame (-1 none).
	local shown = { -1, 0, 0, 0, 0, 0, 0 }

	local function step(at: number)
		sample(index, at)
		local look = trooper.Look
		local dx, dy = Clock.Move(trooper.State, at)
		local cutSince = if isOutlined then nil else Clock.CutSince(trooper.State, at)
		-- Once dark it stays dark: no frame of it changes.
		local cut = if not cutSince
			then -1
			elseif cutSince >= Draw.CUT_SECONDS then math.huge
			else math.floor(cutSince * CUT_FRAMES)
		if
			shown[1] == trooper.Version
			and shown[2] == look.Visor
			and shown[3] == look.FaceDy
			and shown[4] == look.Breath
			and shown[5] == dx
			and shown[6] == dy
			and shown[7] == cut
		then
			return
		end
		shown[1], shown[2], shown[3], shown[4] = trooper.Version, look.Visor, look.FaceDy, look.Breath
		shown[5], shown[6], shown[7] = dx, dy, cut

		Draw.Portrait(trooper.Grid, look, head, 0)
		for i = 1, CANVAS.X * CANVAS.Y do
			canvas[i] = 0
		end
		local x0, y0 = MOVE + dx, MOVE + dy
		for y = 0, Draw.H - 1 do
			table.move(head, y * Draw.W + 1, (y + 1) * Draw.W, (y0 + y) * CANVAS.X + x0 + 1, canvas)
		end
		if cutSince then Draw.Cut(canvas, CANVAS.X, CANVAS.Y, cutSince, index * 1000 + math.min(cut, 99)) end
		local final = canvas
		if outlined then
			Draw.Outline(canvas, CANVAS.X, CANVAS.Y, outlined)
			final = outlined
		end
		Draw.Blit(final, size.X, size.Y, SCALE, pixels)
		image:WritePixelsBuffer(Vector2.zero, size * SCALE, pixels)
	end
	step(now())

	return {
		Index = index,
		Label = label,
		Step = step,
		Destroy = function()
			label:Destroy()
			image:Destroy()
		end,
	}
end

-- A story's own clock (its Step's times), in place of UiClock's.
function bravoFace.SetClock(clock: () -> number)
	now = clock
end

bravoFace.CANVAS = CANVAS
bravoFace.OUTLINED = OUTLINED

return bravoFace

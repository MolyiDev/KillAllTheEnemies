-- The Eye Book's eye alive in every copy of it that is not in a hand: on the weapons screen's stage, a back, in the black
-- market, over a weapon pad (a held one is EyeBookController's, which steps these too). Whoever stands such a copy hands
-- it over once (Track) while its eye lies as built. A copy is anchored and moved whole by its pivot, or welded to its
-- Handle, which stands on the model's pivot (Lobby's backGunModel): either way a piece of the eye is written only as the
-- eye moves, and keeps its place in the book between.
-- Required by the PlayerScripts path: a copy of this module of its own would never be stepped.
local Workspace = game:GetService("Workspace")
local bookEye = require(script.Parent.bookEye)

-- An eye further than this from the camera, studs, times the player's graphics, waits as it is: a few pixels.
local REACH = 45

-- `Rest`: where it lies off the model's pivot, at the model's scale when handed over.
type TPiece = { Name: string, Part: BasePart, Weld: Weld?, Rest: CFrame, Offset: Vector3 }
type TShown = { Eye: bookEye.TState, Scale: number, Heart: BasePart, Pieces: { TPiece } }

local shownBooks = {}

local shown: { [Model]: TShown } = {}
local random = Random.new()

-- A copy's eye lives for as long as the copy stands; a model with no such eye is let be.
function shownBooks.Track(model: Model)
	if shown[model] then return end
	local pivot = model:GetPivot()
	local pieces: { TPiece } = {}
	for _, part in model:GetDescendants() do
		if not part:IsA("BasePart") or not table.find(bookEye.PIECES, part.Name) then continue end
		table.insert(pieces, {
			Name = part.Name,
			Part = part,
			Weld = part:FindFirstChildOfClass("Weld"),
			Rest = pivot:ToObjectSpace(part.CFrame),
			Offset = Vector3.zero,
		})
	end
	if #pieces == 0 then return end
	shown[model] = {
		Eye = bookEye.New(random:NextInteger(1, 1e6)),
		Scale = model:GetScale(),
		Heart = pieces[1].Part,
		Pieces = pieces,
	}
end

-- One frame. `scale`: GraphicsQualityController's.
function shownBooks.Step(dt: number, scale: number)
	if next(shown) == nil then return end
	local from = Workspace.CurrentCamera.CFrame.Position
	for model, book in shown do
		if not model.Parent then
			shown[model] = nil
			continue
		end
		if (book.Heart.Position - from).Magnitude > REACH * scale then continue end

		local eye = book.Eye
		bookEye.Stir(eye)
		bookEye.Step(eye, dt)
		for _, piece in book.Pieces do
			local offset = bookEye.Offset(eye, piece.Name)
			if offset == piece.Offset then continue end
			piece.Offset = offset
			local grown = model:GetScale() / book.Scale
			local at = CFrame.new((offset + piece.Rest.Position) * grown) * piece.Rest.Rotation
			local weld = piece.Weld
			if weld then
				weld.C0 = at
			else
				piece.Part.CFrame = model:GetPivot() * at
			end
		end
	end
end

return shownBooks

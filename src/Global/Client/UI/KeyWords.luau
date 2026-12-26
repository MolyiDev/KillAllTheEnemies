-- A sentence with its key drawn where it is said: HOLD [SPACE] TO SKIP, LET GO OF [B] TO DAP. A key standing before the
-- words reads as one more word of them ("space hold to skip", a player's, 2026-12-25), so a prompt whose words are about
-- a key is written with {key} in it; one whose words say nothing of it ("POINT WITH THE MOUSE") draws none. A key that
-- only names what it does ([F] BUY) is a badge beside it (Components.KeyBadge).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local vide = require(ReplicatedStorage.Packages.vide)
local Components = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Components)
local Pad = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Pad)
local Theme = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Theme)

local create = vide.create
local derive = vide.derive

export type TSpec = {
	-- The sentence, and what stands for it with no key to name (a touch screen, an unbound key), both already in the
	-- player's language (UI/Translate). No Plain: its owner says {key} only with a key to name.
	Text: () -> string,
	Plain: (() -> string)?,
	-- An Enum.KeyCode or a source of one or nil.
	Key: any,
	PadKey: any,
	-- Draws the words on one side of the key, as wide as they are, at `order` in the row (Labels, or its owner's letters);
	-- hidden while they are "", or the key would stand off the middle.
	Draw: (text: () -> string, order: number) -> GuiObject,
	-- The rest (Name, Position, Size, Visible, children) goes on the row, whose middle the sentence is centred on.
	Row: { [any]: any },
}

export type TLabels = {
	Size: number,
	Color: Color3 | () -> Color3,
	-- The outline's.
	Ink: Color3,
	Thickness: number,
	Transparency: number?,
}

-- What is drawn now: the words before the key and after it ("" where there are none), and the key.
export type TSaid = {
	Before: () -> string,
	After: () -> string,
	Key: () -> Enum.KeyCode?,
}

local KeyWords = {}

-- Px at 1080: a pad's button among the words, and the room each side of a key.
KeyWords.PAD_KEY = 38
KeyWords.GAP = 12

-- A sentence cut at its key: the words before it and after it.
local SENTENCE = "^%s*(.-)%s*{key}%s*(.-)%s*$"

-- A Draw of plain outlined words.
function KeyWords.Labels(look: TLabels): (text: () -> string, order: number) -> TextLabel
	return function(text: () -> string, order: number): TextLabel
		return create("TextLabel")({
			Name = "Words",
			LayoutOrder = order,
			AutomaticSize = Enum.AutomaticSize.X,
			Size = UDim2.fromOffset(0, look.Size),
			BackgroundTransparency = 1,
			FontFace = Theme.Font.Display,
			TextSize = look.Size,
			TextColor3 = look.Color,
			-- Translated whole by its owner: half a sentence is none.
			AutoLocalize = false,
			Text = text,
			Visible = function(): boolean
				return text() ~= ""
			end,
			create("UIStroke")({
				Color = look.Ink,
				Thickness = look.Thickness,
				Transparency = look.Transparency or 0,
				LineJoinMode = Enum.LineJoinMode.Round,
			}),
		}) :: TextLabel
	end
end

function KeyWords.Row(spec: TSpec): (Frame, TSaid)
	local key = derive(function(): Enum.KeyCode?
		if Pad.IsTouch() or not string.find(spec.Text(), SENTENCE) then return nil end
		local bound = if Pad.IsActive() then spec.PadKey else spec.Key
		return if type(bound) == "function" then bound() else bound
	end)
	local function split(): (string, string)
		local text = spec.Text()
		local first, second = string.match(text, SENTENCE)
		if not first or not second then return "", text end
		if key() then return first, second end
		-- With no Plain, a key put away under its words leaves them without it until its owner says others.
		return "", if spec.Plain then spec.Plain() else `{first} {second}`
	end
	local before = derive(function(): string
		return (split())
	end)
	local after = derive(function(): string
		local _, second = split()
		return second
	end)

	local row = create("Frame")({
		Name = "KeyWords",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		create("UIListLayout")({
			FillDirection = Enum.FillDirection.Horizontal,
			HorizontalAlignment = Enum.HorizontalAlignment.Center,
			VerticalAlignment = Enum.VerticalAlignment.Center,
			Padding = UDim.new(0, KeyWords.GAP),
			SortOrder = Enum.SortOrder.LayoutOrder,
		}),
		spec.Draw(before, 1),
		-- One of the two shows: the cap on a keyboard, the glyph on a pad.
		Components.WordKey(key, { LayoutOrder = 2, ZIndex = spec.Row.ZIndex }),
		Components.PadGlyph(key, KeyWords.PAD_KEY, { LayoutOrder = 2, ZIndex = spec.Row.ZIndex }),
		spec.Draw(after, 3),
		spec.Row,
	}) :: Frame

	return row, { Before = before, After = after, Key = key }
end

return KeyWords

--!nonstrict
-- The admin panel's right side: the card picked, big, with what it does in a sentence; how much of it; who it is for;
-- and the one button. The button says what it will do, and says why when it cannot; a dangerous one asks to be pressed
-- twice, the time left for the second press draining along it.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local vide = require(ReplicatedStorage.Packages.vide)
local AdminCore = require(ReplicatedStorage.GlobalShared.Core.AdminCore)
local Components = require(script.Parent.Parent.Components)
local DetailParts = require(script.Parent.Parent.DetailParts)
local Hand = require(script.Parent.Parent.Hand)
local Motion = require(script.Parent.Parent.Motion)
local ScreenMotion = require(script.Parent.Parent.ScreenMotion)
local Showcase = require(script.Parent.Parent.Showcase)
local Theme = require(script.Parent.Parent.Theme)
local Options = require(script.Parent.Options)
local Parts = require(script.Parent.Parts)
local Types = require(script.Parent.Types)

local create = vide.create
local derive = vide.derive
local Palette = Theme.Palette
local Font = Theme.Font
local Progress = Motion.Progress
local Label = Parts.Label

local WIDTH = Parts.Layout.DETAILS_WIDTH

-- In px from the details' left, and up from the panel's bottom for what stands on it.
local Layout = table.freeze({
	MIDDLE = WIDTH / 2,
	TOP = 104,
	PICTURE = 168,
	PICTURE_LEAST = 96,
	NAME_GAP = 12,
	NAME = 38,
	ABOUT_GAP = 10,
	ABOUT = Vector2.new(WIDTH, 88),
	ABOUT_TEXT = 22,
	RUN_UP = 68,
	RUN_SIZE = Vector2.new(WIDTH - 12, 80),
	LINE_UP = 140,
	LINE_SIZE = Vector2.new(WIDTH, 52),
	LINE_TEXT = 22,
	PICKS_UP = 204,
	PICK_SIZE = Vector2.new(116, 50),
	PICK_STEP = 138,
	FIELD_UP = 272,
	FIELD_SIZE = Vector2.new(228, 58),
	FIELD_TEXT = 34,
	FIELD_LETTERS = 9,
	STEP_SIZE = 58,
	STEP_X = 163,
	CAPTION_UP = 318,
	-- The number's controls in a box of their own, which grows from its middle.
	AMOUNT_UP = 254,
	AMOUNT_HEIGHT = 180,
	-- A choice's row under its caption, and something to type under its own, each in a box as the number's.
	CHOICE_HEIGHT = 84,
	CHOICE_SIZE_Y = 48,
	CHOICE_GAP = 10,
	-- The least left beside a button's word, and a capital's width as a share of its size.
	CHOICE_AIR = 8,
	CHOICE_LETTER = 0.73,
	SWATCH = 46,
	TEXT_HEIGHT = 96,
	TEXT_SIZE = Vector2.new(WIDTH - 12, 62),
	TEXT_TEXT = 22,
	-- The picture, name and sentence are centred over what stands under them: the button and its line, then the room of
	-- each box that is up, the number's lowest.
	STACK_BARE = 180,
	AMOUNT_ROOM = 170,
	CHOICE_ROOM = 92,
	TEXT_ROOM = 104,
})

local Timing = table.freeze({
	-- Another card picked: the new picture grows in with a little past, its words behind it.
	SWAP = 0.34,
	SWAP_FROM = 0.7,
	WORDS_DELAY = 0.05,
	WORDS = 0.28,
	-- Asked, the picture draws in; answered, it lets go.
	ASK_PERIOD = 0.14,
	ASK_DIP = 0.14,
	RELEASE_PERIOD = 0.34,
	RELEASE_DAMPING = 0.42,
	RELEASE = 0.26,
	GULP = 0.14,
	RING = 0.5,
	RING_FROM = 120,
	RING_REACH = 62,
	FLASH = 0.5,
	SHAKE = 0.42,
	SHAKE_PX = 9,
	-- The number punches as it changes.
	PUNCH = 0.22,
	PUNCH_SCALE = 0.1,
	STACK_PERIOD = 0.32,
	STACK_DAMPING = 0.86,
	-- The line's words giving way to the answer's.
	ANSWER_SLIDE = 18,
	LINE_IN = 0.26,
})

-- Where what stands `up` from the panel's bottom is in the number's box.
local function inBox(up: number): number
	return Layout.AMOUNT_HEIGHT / 2 + Layout.AMOUNT_UP - up
end

local Details = {}

-- The picture's middle on the page, where a throw sets off from.
function Details.PictureAt(state: Types.TAdminState): Vector2
	return Vector2.new(Parts.Layout.MAIN_X + Parts.Layout.DETAILS_X + Layout.MIDDLE, state.Top() + state.PictureY())
end

-- The number, typed over on a press; Enter, or leaving it, sets it.
local function field(state: Types.TAdminState, actions: Types.TAdminActions): Frame
	local punch = derive(function(): number
		return Motion.Bump(Progress(state.Now(), state.AmountAt(), Timing.PUNCH))
	end)

	return Parts.Field({
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.new(1, -12, 1, 0),
		TextSize = Layout.FIELD_TEXT,
		TextXAlignment = Enum.TextXAlignment.Center,
		AutoLocalize = false,
		-- The number only changes under the hand once it has left the field.
		Text = function(): string
			return Parts.Number(state.Amount())
		end,
		create("UIScale")({
			Scale = function()
				return 1 + Timing.PUNCH_SCALE * punch()
			end,
		}),
		vide.action(function(instance: Instance)
			local box = instance :: TextBox
			box:GetPropertyChangedSignal("Text"):Connect(function()
				if not box:IsFocused() then return end
				-- Digits and a point, a few of them: anything else is refused as it is typed.
				local kept = string.sub(string.gsub(box.Text, "[^%d%.]", ""), 1, Layout.FIELD_LETTERS)
				if kept ~= box.Text then box.Text = kept end
			end)
			box.Focused:Connect(function()
				-- The bare number, picked whole to be typed over.
				box.Text = string.gsub(box.Text, ",", "")
				box.CursorPosition = #box.Text + 1
				box.SelectionStart = 1
			end)
			box.FocusLost:Connect(function()
				local typed = tonumber(box.Text)
				if typed then actions.SetAmount(typed) end
				-- Written as a number is, whether or not it changed.
				box.Text = Parts.Number(state.Amount())
			end)
		end),
	}, {
		Name = "Number",
		Position = UDim2.fromOffset(Layout.MIDDLE, inBox(Layout.FIELD_UP)),
		Size = UDim2.fromOffset(Layout.FIELD_SIZE.X, Layout.FIELD_SIZE.Y),
	})
end

-- A step each side of the number.
local function stepButton(state: Types.TAdminState, actions: Types.TAdminActions, direction: number): TextButton
	local hand = Hand.React("Operate", function(): boolean
		local amount = Parts.Amount(state)
		if not amount then return false end
		return if direction > 0 then state.Amount() < amount.Max else state.Amount() > amount.Min
	end)

	-- The bars of a + or a -, drawn: the face's own dash is thin.
	local function bar(size: UDim2): Frame
		return create("Frame")({
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = size,
			BackgroundColor3 = Palette.White,
			BorderSizePixel = 0,
			ZIndex = 5,
			create("UICorner")({ CornerRadius = UDim.new(0, 2) }),
		})
	end

	return Components.Button({
		Name = if direction > 0 then "More" else "Less",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromOffset(Layout.MIDDLE + direction * Layout.STEP_X, inBox(Layout.FIELD_UP)),
		Size = UDim2.fromOffset(Layout.STEP_SIZE, Layout.STEP_SIZE),
		BackgroundTransparency = 1,
		ZIndex = 4,
		Activated = function()
			hand.Commit()
			actions.StepAmount(direction)
		end,
		hand.Events,
		create("UIScale")({ Scale = hand.Scale }),
		Components.DarkPlate({
			Brackets = hand.Rise,
			BracketLength = 12,
			BracketTransparency = function()
				return 0.65 - 0.35 * hand.Light()
			end,
		}, {
			Name = "Plate",
			Size = UDim2.fromScale(1, 1),
			Hand.WashLayer(hand, 3, 3),
			bar(UDim2.fromOffset(22, 5)),
			if direction > 0 then bar(UDim2.fromOffset(5, 22)) else nil,
		}),
	}) :: TextButton
end

-- The three numbers offered. Taking, the last is everything there is.
local function picks(state: Types.TAdminState, actions: Types.TAdminActions): { any }
	local function valueOf(index: number): number?
		local amount = Parts.Amount(state)
		return if amount then amount.Picks[index] else nil
	end

	return Options.Words({
		Name = "Pick",
		Count = 3,
		Middle = Vector2.new(Layout.MIDDLE, inBox(Layout.PICKS_UP)),
		Size = Layout.PICK_SIZE,
		Step = Layout.PICK_STEP,
		Picked = derive(function(): number
			for index = 1, 3 do
				if valueOf(index) == state.Amount() then return index end
			end
			return 0
		end),
		Pick = function(index: number)
			local value = valueOf(index)
			if value then actions.SetAmount(value) end
		end,
	}, function(index: number): string
		local value = valueOf(index)
		if not value then return "" end
		return if Parts.IsAll(state, value) then "ALL" else Parts.Short(value)
	end, "Pink", 25)
end

-- The button: green to give, red for what is careful, grey and saying why while it cannot be pressed.
local function runButton(state: Types.TAdminState, actions: Types.TAdminActions, gone: () -> number): TextButton
	local blocked = derive(function(): string?
		return Parts.Blocked(state)
	end)
	local hand = Hand.React("Take", function(): boolean
		return blocked() == nil
	end)
	-- 1 falling to 0 over the wait for the second press; 0 with nothing armed.
	local armed = derive(function(): number
		return Motion.Fade(state.Now(), state.ArmedAt(), Parts.ARM_SECONDS)
	end)
	local isArmed = derive(function(): boolean
		return armed() > 0
	end)
	local shake = derive(function(): number
		local at = state.RefusedAt()
		return math.round(Timing.SHAKE_PX * Motion.Shake(Progress(state.Now(), at, Timing.SHAKE), at))
	end)
	local flash = derive(function(): number
		if not state.IsAnswerGood() then return 0 end
		return Motion.Fade(state.Now(), state.AnsweredAt(), Timing.FLASH) ^ 2
	end)
	local swell = Hand.Spring(function(): number
		return if isArmed() then 1 else 0
	end, 0.2, 0.5)
	local word = derive(function(): string
		local reason = blocked()
		if reason then return reason end
		local form = Parts.Form(state) :: AdminCore.TForm
		if isArmed() then return "SURE? PRESS AGAIN" end
		if not form.Amount then return form.Verb end
		local value = state.Amount()
		if Parts.IsAll(state, value) then return `{form.Verb} ALL` end
		if form.Amount.Caption == "SECONDS" then return `{form.Verb} FOR {Parts.Number(value)} SEC` end
		if form.Amount.Caption == "PERCENT" then return `{form.Verb} +{Parts.Number(value)}%` end
		return `{form.Verb} {Parts.Number(value)}`
	end)
	local kind = derive(function(): string
		if blocked() then return "Off" end
		return if Parts.IsDangerous(state) or Parts.IsTaking(state) then "Red" else "Go"
	end)

	return Components.Button({
		Name = "Run",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = function()
			return UDim2.fromOffset(Layout.MIDDLE + shake(), Parts.Height(state) - Layout.RUN_UP)
		end,
		Size = UDim2.fromOffset(Layout.RUN_SIZE.X, Layout.RUN_SIZE.Y),
		BackgroundTransparency = 1,
		ZIndex = 4,
		Activated = function()
			if not blocked() then hand.Commit() end
			actions.Run()
		end,
		hand.Events,
		create("UIScale")({
			Scale = function()
				return (1 - gone()) * (hand.Scale() + 0.03 * swell())
			end,
		}),
		Components.Slab({
			Kind = kind,
			Brackets = hand.Rise,
			GlowTransparency = function()
				return 0.6 - 0.3 * hand.Light() - 0.25 * math.max(flash(), swell())
			end,
		}, {
			Name = "Slab",
			Size = UDim2.fromScale(1, 1),
			Hand.WashLayer(hand, 3, 6),
			Components.Sheen(hand.Glint, 3, Layout.RUN_SIZE.X / Layout.RUN_SIZE.Y),
			-- What is left of the wait, draining into the middle along the slab's foot.
			create("Frame")({
				Name = "Wait",
				AnchorPoint = Vector2.new(0.5, 1),
				Position = UDim2.new(0.5, 0, 1, -9),
				Size = function()
					return UDim2.fromOffset(math.round((Layout.RUN_SIZE.X - 40) * armed()), 5)
				end,
				BackgroundColor3 = Palette.White,
				BorderSizePixel = 0,
				Visible = isArmed,
				ZIndex = 5,
				create("UICorner")({ CornerRadius = UDim.new(0, 2) }),
			}),
			create("Frame")({
				Name = "Flash",
				Size = UDim2.fromScale(1, 1),
				BackgroundColor3 = Palette.White,
				BorderSizePixel = 0,
				ZIndex = 6,
				Visible = function()
					return flash() > 0.01
				end,
				BackgroundTransparency = function()
					return 1 - 0.8 * flash()
				end,
				create("UICorner")({ CornerRadius = UDim.new(0, 6) }),
			}),
			DetailParts.SlabWords({
				Word = word,
				Kind = kind,
				Transparency = function(): number
					return if blocked() then 0.25 else 0
				end,
			}),
		}),
	}) :: TextButton
end

-- Who it is for, giving way to the server's answer for a while after each press.
local function line(state: Types.TAdminState, came: () -> number): { Instance }
	local isAnswer = derive(function(): boolean
		return state.Answer() ~= "" and state.Now() < state.AnsweredAt() + Parts.ANSWER_SECONDS
	end)
	local answer = Hand.Spring(function(): number
		return if isAnswer() then 1 else 0
	end, Timing.LINE_IN)
	local function said(name: string, text: () -> string, color: () -> Color3, share: () -> number, side: number)
		return Label({
			Name = name,
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = function()
				return UDim2.fromOffset(
					Layout.MIDDLE,
					Parts.Height(state) - Layout.LINE_UP + math.round(side * Timing.ANSWER_SLIDE * (1 - share()))
				)
			end,
			Size = UDim2.fromOffset(Layout.LINE_SIZE.X, Layout.LINE_SIZE.Y),
			FontFace = Font.DisplayBold,
			TextSize = Layout.LINE_TEXT,
			TextWrapped = true,
			TextTruncate = Enum.TextTruncate.AtEnd,
			TextXAlignment = Enum.TextXAlignment.Center,
			TextYAlignment = Enum.TextYAlignment.Center,
			TextColor3 = color,
			TextTransparency = function()
				-- Over the second half of its way, so the one going is gone before the one coming shows.
				return 1 - math.clamp(2 * share() - 1, 0, 1) * came()
			end,
			Text = text,
		})
	end

	return {
		said("ForWhom", function(): string
			return Parts.ForWhom(state)
		end, function(): Color3
			return Palette.Gold
		end, function(): number
			return 1 - answer()
		end, 1),
		said("Answer", state.Answer, function(): Color3
			return if state.IsAnswerGood()
				then Palette.Green
				else Theme.Rarities.Mythic.Accent:Lerp(Palette.White, 0.25)
		end, answer, -1),
	}
end

-- The number and everything that sets it, in a box that grows in from its middle (`grown`) for an action that has one.
local function amountBox(state: Types.TAdminState, actions: Types.TAdminActions, grown: () -> number): Frame
	return create("Frame")({
		Name = "Amount",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = function()
			return UDim2.fromOffset(Layout.MIDDLE, Parts.Height(state) - Layout.AMOUNT_UP)
		end,
		Size = UDim2.fromOffset(WIDTH, Layout.AMOUNT_HEIGHT),
		BackgroundTransparency = 1,
		Visible = function()
			return grown() > ScreenMotion.SHOWN_FROM
		end,
		ZIndex = 4,
		create("UIScale")({ Scale = grown }),
		Label({
			Name = "Caption",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromOffset(Layout.MIDDLE, inBox(Layout.CAPTION_UP)),
			Size = UDim2.fromOffset(WIDTH, 20),
			FontFace = Font.DisplayBold,
			TextSize = 20,
			TextXAlignment = Enum.TextXAlignment.Center,
			TextColor3 = Palette.Lavender,
			Text = function()
				local amount = Parts.Amount(state)
				return if amount then amount.Caption else ""
			end,
		}),
		field(state, actions),
		stepButton(state, actions, -1),
		stepButton(state, actions, 1),
		picks(state, actions),
	})
end

-- One of the boxes over the number's: `up` is how far its foot stands over the panel's, `grown` its way in.
local function box(
	state: Types.TAdminState,
	name: string,
	height: number,
	up: () -> number,
	grown: () -> number,
	content: { any }
): Frame
	return create("Frame")({
		Name = name,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = function()
			return UDim2.fromOffset(Layout.MIDDLE, math.round(Parts.Height(state) - up() - height / 2))
		end,
		Size = UDim2.fromOffset(WIDTH, height),
		BackgroundTransparency = 1,
		Visible = function()
			return grown() > ScreenMotion.SHOWN_FROM
		end,
		ZIndex = 4,
		create("UIScale")({ Scale = grown }),
		content,
	})
end

local function caption(text: () -> string, color: (() -> Color3)?): TextLabel
	return Label({
		Name = "Caption",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.fromOffset(Layout.MIDDLE, 0),
		Size = UDim2.fromOffset(WIDTH, 20),
		FontFace = Font.DisplayBold,
		TextSize = 20,
		TextXAlignment = Enum.TextXAlignment.Center,
		TextColor3 = color or Palette.Lavender,
		Text = text,
	})
end

-- The size a choice's words are written at on buttons `width` wide: the longest fits with air at its sides.
local function wordSize(choice: AdminCore.TChoice, width: number): number
	local letters = 1
	for _, option in choice.Options do
		letters = math.max(letters, #(option.Short or option.Word))
	end
	local most = if #choice.Options > 2 then 22 else 20
	return math.min((width - Layout.CHOICE_AIR) // (letters * Layout.CHOICE_LETTER), most)
end

-- The choice's row: words on buttons, or the rarities as colours. One is made for each action that has a choice as it is
-- picked, and stays through its shrinking away.
local function choiceBox(
	state: Types.TAdminState,
	actions: Types.TAdminActions,
	up: () -> number,
	grown: () -> number
): Frame
	local last: AdminCore.TChoice? = nil
	local choice = derive(function(): AdminCore.TChoice?
		local form = Parts.Form(state)
		if form and form.Choice then last = form.Choice end
		return last
	end)

	return box(state, "Choice", Layout.CHOICE_HEIGHT, up, grown, {
		caption(function(): string
			local option = Parts.Option(state)
			local current = choice()
			return if option and current then `{current.Caption}: {option.Word}` else ""
		end, function(): Color3
			return Palette.Lavender:Lerp(Parts.PickedAccent(state), 0.6)
		end),
		derive(function()
			local current = choice()
			return vide.untrack(function()
				if not current then return nil end
				local count = #current.Options
				local isColors = current.Caption == "RARITY"
				local width = if isColors
					then Layout.SWATCH
					else (WIDTH - 12 - Layout.CHOICE_GAP * (count - 1)) // count
				local row = {
					Name = "Choice",
					Count = count,
					Middle = Vector2.new(Layout.MIDDLE, Layout.CHOICE_HEIGHT - Layout.CHOICE_SIZE_Y / 2 - 2),
					Size = Vector2.new(width, if isColors then Layout.SWATCH else Layout.CHOICE_SIZE_Y),
					Step = if isColors then (WIDTH - 12) / count else width + Layout.CHOICE_GAP,
					Picked = state.Choice,
					Pick = actions.SetChoice,
				}

				return create("Frame")({
					Name = "Row",
					Size = UDim2.fromScale(1, 1),
					BackgroundTransparency = 1,
					ZIndex = 4,
					if isColors
						then Options.Swatches(row, function(index: number): Color3?
							return Parts.RarityColor(current.Options[index].Word)
						end)
						else Options.Words(row, function(index: number): string
							local option = current.Options[index]
							return option.Short or option.Word
						end, "Pink", wordSize(current, width)),
				})
			end)
		end),
	})
end

-- What is typed for the action, emptied as another is picked.
local function textBox(
	state: Types.TAdminState,
	actions: Types.TAdminActions,
	up: () -> number,
	grown: () -> number
): Frame
	local last: AdminCore.TText? = nil
	local text = derive(function(): AdminCore.TText?
		local form = Parts.Form(state)
		if form and form.Text then last = form.Text end
		return last
	end)

	return box(state, "Text", Layout.TEXT_HEIGHT, up, grown, {
		caption(function(): string
			local current = text()
			if not current then return "" end
			local typed = utf8.len(state.Text()) or 0
			local left = current.Max - typed
			-- Said once the end is near, never over an empty field that is short to begin with.
			return if left <= 20 and typed > left then `{current.Caption}: {left} LETTERS LEFT` else current.Caption
		end),
		Parts.Field({
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.new(1, -24, 1, -8),
			TextSize = Layout.TEXT_TEXT,
			TextWrapped = true,
			ClipsDescendants = true,
			TextXAlignment = Enum.TextXAlignment.Center,
			PlaceholderColor3 = Parts.PLACEHOLDER,
			PlaceholderText = function()
				local current = text()
				return if current then current.Hint else ""
			end,
			vide.action(function(instance: Instance)
				local typing = instance :: TextBox
				typing:GetPropertyChangedSignal("Text"):Connect(function()
					local current = vide.untrack(text)
					local length = utf8.len(typing.Text)
					if current and length and length > current.Max then
						typing.Text = string.sub(typing.Text, 1, utf8.offset(typing.Text, current.Max + 1) - 1)
						return
					end
					actions.SetText(typing.Text)
				end)
				vide.effect(function()
					local typed = state.Text()
					if typed == "" and typing.Text ~= "" then typing.Text = "" end
				end)
			end),
		}, {
			Name = "Field",
			Position = UDim2.fromOffset(Layout.MIDDLE, Layout.TEXT_HEIGHT - Layout.TEXT_SIZE.Y / 2 - 2),
			Size = UDim2.fromOffset(Layout.TEXT_SIZE.X, Layout.TEXT_SIZE.Y),
		}),
	})
end

-- The picked card's picture in its light. It draws in while the server is asked, and lets go with a ring on its yes.
-- `came` is its way in as the screen opens; `middle` and `side` are where it stands and how big.
local function picture(
	state: Types.TAdminState,
	came: () -> number,
	middle: () -> UDim2,
	side: () -> number
): { Instance? }
	local accent = derive(function(): Color3
		return Parts.PickedAccent(state)
	end)
	-- When the server last said yes; -math.huge for never, or once it has said no since.
	local cheeredAt = derive(function(): number
		return if state.IsAnswerGood() then state.AnsweredAt() else -math.huge
	end)
	local ring = derive(function(): number
		return Progress(state.Now(), cheeredAt(), Timing.RING)
	end)
	local swapped = derive(function(): number
		return Progress(state.Now(), state.PickedAt(), Timing.SWAP)
	end)
	local ask = Hand.Spring(function(): number
		return if state.IsAsking() then 1 else 0
	end, Timing.ASK_PERIOD)
	local release, strike = Hand.Kick(Timing.RELEASE_PERIOD, Timing.RELEASE_DAMPING)
	vide.effect(function()
		local at = cheeredAt()
		vide.untrack(function()
			if at > -math.huge then strike(Timing.RELEASE) end
		end)
	end)
	-- What is taken comes home into it, a gulp a piece.
	vide.effect(function()
		local caught = state.Caught()
		vide.untrack(function()
			if caught > 0 then strike(Timing.GULP) end
		end)
	end)

	local art, motes = Showcase.Build({
		Look = "Rays",
		Diameter = 250,
		Floor = 0,
		Accent = accent,
		Shown = came,
		CheeredAt = cheeredAt,
		IsActive = state.IsOpen,
	}, { Position = middle, ZIndex = 2 }, { Position = middle, ZIndex = 5 })

	return {
		art,
		motes,
		create("Frame")({
			Name = "Ring",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = middle,
			Size = function()
				local size = Timing.RING_FROM + math.round(2 * Timing.RING_REACH * Motion.Out(ring()))
				return UDim2.fromOffset(size, size)
			end,
			BackgroundTransparency = 1,
			Visible = function()
				return ring() < 1
			end,
			ZIndex = 3,
			create("UICorner")({ CornerRadius = UDim.new(0.5, 0) }),
			create("UIStroke")({ Color = accent, Thickness = 4, Transparency = ring }),
		}),
		Components.Picture(function(): string?
			local action = state.Picked()
			local order = if action then Parts.Order(state, action) else nil
			return if order then order.Picture elseif action then action.Icon else nil
		end, {
			Name = "Picture",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = middle,
			Size = function()
				return Components.PictureBox(side())
			end,
			ZIndex = 4,
			create("UIScale")({
				Scale = function()
					local grown = Motion.Lerp(Timing.SWAP_FROM, 1, Motion.OutBack(swapped()))
					return came() * (grown - Timing.ASK_DIP * ask() + release())
				end,
			}),
		}),
	}
end

-- What the card is called, sliding in from the left as it is picked, and what it does. `top` is the name's top.
local function words(state: Types.TAdminState, came: () -> number, top: () -> number): { Instance }
	local worded = derive(function(): number
		return Motion.Out(Progress(state.Now(), state.PickedAt(), Timing.WORDS, Timing.WORDS_DELAY))
	end)
	local faded = function(): number
		return 1 - worded() * came()
	end

	return {
		Label({
			Name = "Name",
			AnchorPoint = Vector2.new(0.5, 0),
			Position = function()
				local slide = math.round(ScreenMotion.Timing.TITLE_SLIDE * (1 - worded()))
				return UDim2.fromOffset(Layout.MIDDLE - slide, top())
			end,
			Size = UDim2.fromOffset(WIDTH, Layout.NAME),
			TextScaled = true,
			TextXAlignment = Enum.TextXAlignment.Center,
			TextTransparency = faded,
			Text = function()
				local action = state.Picked()
				local order = if action then Parts.Order(state, action) else nil
				return if order then order.Title elseif action then action.Name else ""
			end,
			ZIndex = 5,
			create("UITextSizeConstraint")({ MaxTextSize = Layout.NAME, MinTextSize = 20 }),
		}),
		Label({
			Name = "About",
			AnchorPoint = Vector2.new(0.5, 0),
			Position = function()
				return UDim2.fromOffset(Layout.MIDDLE, top() + Layout.NAME + Layout.ABOUT_GAP)
			end,
			Size = UDim2.fromOffset(Layout.ABOUT.X, Layout.ABOUT.Y),
			FontFace = Font.DisplayBold,
			TextSize = Layout.ABOUT_TEXT,
			TextWrapped = true,
			TextXAlignment = Enum.TextXAlignment.Center,
			TextYAlignment = Enum.TextYAlignment.Top,
			TextColor3 = Palette.Lavender,
			TextTransparency = faded,
			Text = function()
				local action, form = state.Picked(), Parts.Form(state)
				if not action or not form then return "" end
				local order = Parts.Order(state, action)
				return if order then `{order.Description}. {form.About}` else form.About
			end,
		}),
	}
end

function Details.Build(state: Types.TAdminState, actions: Types.TAdminActions, elapsed: () -> number): Frame
	local came = derive(function(): number
		return ScreenMotion.Piece(state.IsOpen(), elapsed(), ScreenMotion.PanelDelay(3) + 0.1)
	end)
	local runGone = derive(function(): number
		return 1 - ScreenMotion.Piece(state.IsOpen(), elapsed(), ScreenMotion.PanelDelay(3) + 0.2)
	end)
	-- Each box's way in, as the action picked has one: what stands over it makes room with it.
	local function shownWhile(has: (form: AdminCore.TForm) -> boolean): () -> number
		local grown = Hand.Spring(function(): number
			local form = Parts.Form(state)
			return if form and has(form) then 1 else 0
		end, Timing.STACK_PERIOD, Timing.STACK_DAMPING)
		return function(): number
			return math.clamp(grown(), 0, 1)
		end
	end
	local amountShown = shownWhile(function(form)
		return form.Amount ~= nil
	end)
	local choiceShown = shownWhile(function(form)
		return form.Choice ~= nil
	end)
	local textShown = shownWhile(function(form)
		return form.Text ~= nil
	end)
	local choiceUp = derive(function(): number
		return Layout.STACK_BARE - 8 + Layout.AMOUNT_ROOM * amountShown()
	end)
	local textUp = derive(function(): number
		return choiceUp() + Layout.CHOICE_ROOM * choiceShown()
	end)

	-- The picture, the name and the sentence stand as one, centred in the room the rest leaves them.
	local spoken = Layout.NAME_GAP + Layout.NAME + Layout.ABOUT_GAP + Layout.ABOUT.Y
	local room = derive(function(): number
		local under = textUp() + 8 + Layout.TEXT_ROOM * textShown()
		return Parts.Height(state) - Layout.TOP - under - spoken
	end)
	local side = derive(function(): number
		return math.round(math.clamp(room() - Layout.NAME_GAP, Layout.PICTURE_LEAST, Layout.PICTURE))
	end)
	local top = derive(function(): number
		return Layout.TOP + math.round(math.max((room() - side()) / 2, 0))
	end)
	local middle = derive(function(): UDim2
		return UDim2.fromOffset(Layout.MIDDLE, top() + side() / 2)
	end)
	vide.effect(function()
		state.PictureY(middle().Y.Offset)
	end)

	return create("Frame")({
		Name = "Details",
		Position = UDim2.fromOffset(Parts.Layout.DETAILS_X, 0),
		Size = UDim2.new(0, WIDTH, 1, 0),
		BackgroundTransparency = 1,
		ZIndex = 3,
		picture(state, came, middle, side),
		words(state, came, function(): number
			return top() + side() + Layout.NAME_GAP
		end),
		amountBox(state, actions, function(): number
			return amountShown() * came()
		end),
		choiceBox(state, actions, choiceUp, function(): number
			return choiceShown() * came()
		end),
		textBox(state, actions, textUp, function(): number
			return textShown() * came()
		end),
		line(state, came),
		runButton(state, actions, runGone),
	})
end

return Details

-- The conch command console's window: a log, an input line with autocomplete, opened by the key bind_to binds.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TextService = game:GetService("TextService")
local UserInputService = game:GetService("UserInputService")

local Conch = require(ReplicatedStorage.Packages.conch)
local Vide = require(ReplicatedStorage.Packages.vide)
local Theme = require(script.Parent.Theme)
local CommandTypes = require(ReplicatedStorage.Types.CommandTypes)

local create = Vide.create
local source = Vide.source
local derive = Vide.derive
local effect = Vide.effect
local cleanup = Vide.cleanup
local changed = Vide.changed
local root = Vide.root

local BACKGROUND = Color3.fromRGB(20, 20, 20)
local TEXT = Color3.fromHex("#eeeeee")
local TEXT_ERROR = Color3.fromHex("#f76b6e")
local TEXT_INFO = Color3.fromHex("#56a6e4")
local TEXT_WARN = Color3.fromHex("#e8b736")
local FONT = Theme.Font.Mono
-- The most suggestions drawn at once: the rest scroll by as the selection moves past the last.
local SHOWN_SUGGESTIONS = 12

local function textColor(style: string): Color3
	if style == "warn" then return TEXT_WARN end
	if style == "error" then return TEXT_ERROR end
	if style == "info" then return TEXT_INFO end
	return TEXT
end

-- Module-level state shared across bind_to calls
local opened = source(false)
local focused = source(false)
local logs = source({})

local historyN = 0
local history = {}

local function output(values: { kind: string, text: string })
	local current = logs()
	for _, line in string.split(values.text, "\n") do
		table.insert(current, 1, { kind = values.kind, text = line })
		if #current > 99 then table.remove(current) end
	end
	logs(current)
end

Conch.console.output = output
output({ kind = "warn", text = "If you got here accidentally, run the `exit` command to close this UI." })

Conch.register("clear", {
	description = "Clears the console.",
	permissions = {},
	arguments = function() end,
	callback = function()
		logs({})
	end,
})

Conch.register("exit", {
	description = "Close the CLI",
	permissions = {},
	arguments = function() end,
	callback = function()
		opened(false)
		focused(false)
	end,
})

-- The quote `text` opens and never closes, nil when every one is closed.
local function openQuote(text: string): string?
	local open: string? = nil
	local isEscaped = false
	for character in string.gmatch(text, ".") do
		if isEscaped then
			isEscaped = false
		elseif character == "\\" then
			isEscaped = true
		elseif open == character then
			open = nil
		elseif not open and (character == '"' or character == "'") then
			open = character
		end
	end

	return open
end

-- What conch makes of the line with the cursor after character `cursor`. Conch 0.3.1 gives up on a line whose string is
-- not finished, so one still being typed (`switch off Weapons "Eye`) is read as if its quote were closed.
local function analyze(text: string, cursor: number)
	local quote = openQuote(text)

	return Conch.analyze(if quote then text .. quote else text, cursor)
end

local function app()
	local rawText = source("")
	local working = source(false)
	local cursorPosition = source(0)
	local absolutePosition = source(Vector2.zero)
	local analysis = source(Conch.analyze("", 0))
	local selectedSuggestion = source(1)

	local beforeText = derive(function()
		return string.sub(rawText(), 1, cursorPosition() - 1)
	end)

	local isDeferred = false
	effect(function()
		rawText()
		cursorPosition()
		if isDeferred then return end
		isDeferred = true
		task.defer(function()
			isDeferred = false
			CommandTypes.SetTyped(beforeText())
			analysis(analyze(rawText(), cursorPosition() - 1))
		end)
	end)

	local suggestionPosition = source(vector.zero)
	local bounds = Instance.new("GetTextBoundsParams")
	bounds.Font = FONT
	bounds.RichText = false
	bounds.Size = 20
	bounds.Width = 100000

	effect(function()
		local t = beforeText()
		bounds.Text = t
		task.spawn(function()
			local s = TextService:GetTextBoundsAsync(bounds)
			if t ~= beforeText() then return end
			suggestionPosition(s)
		end)
	end)

	-- The suggestions that hold what is typed of the argument, in any capitals: those that start with it first, each half
	-- in the order its type lists them (the commands themselves come in no order, so by name).
	local filteredSuggestions = derive(function()
		local result = analysis()
		if not result or not result.suggestions then return {} end

		local input = string.sub(beforeText(), result.replace.x + 1)
		input = string.lower(string.match(input, `^%s*["']?(.-)["']?$`) or "")
		local isCommand = result.replace.x == 0

		local starting, holding = {}, {}
		for _, suggestion in result.suggestions do
			local at = string.find(string.lower(suggestion.display), input, 1, true)
			-- A player's name is found without its @ too.
			if at == 1 or (at == 2 and string.sub(suggestion.display, 1, 1) == "@") then
				table.insert(starting, suggestion)
			elseif at then
				table.insert(holding, suggestion)
			end
		end
		if isCommand then
			for _, list in { starting, holding } do
				table.sort(list, function(a, b)
					return a.display < b.display
				end)
			end
		end

		return table.move(holding, 1, #holding, #starting + 1, starting)
	end)

	-- Where the selection is in the list as it now stands: the list shrinks under it as a word is typed.
	local selectedIndex = derive(function()
		return math.clamp(selectedSuggestion(), 1, math.max(1, #filteredSuggestions()))
	end)

	local shownSuggestions = derive(function()
		local list = filteredSuggestions()
		local last = math.min(math.max(selectedIndex(), SHOWN_SUGGESTIONS), #list)
		return table.move(list, math.max(last - SHOWN_SUGGESTIONS + 1, 1), last, 1, {})
	end)

	effect(function()
		rawText()
		selectedSuggestion(1)
	end)

	-- Up (1) and Down (-1): through the history with nothing to pick from or while the line is still one of its own, else
	-- through the suggestions, whose first is the top one.
	local function step(by: number)
		local count = #filteredSuggestions()
		if count > 0 and (historyN == 0 or rawText() ~= history[historyN]) then
			selectedSuggestion(math.clamp(selectedIndex() - by, 1, count))
			return
		end

		if historyN == 0 then history[historyN] = rawText() end
		historyN = math.clamp(historyN + by, 0, #history)
		rawText(history[historyN] or "")
		cursorPosition(#rawText() + 1)
	end

	local function autofill(text: string, span: vector, with: string): string
		local before = string.sub(text, 1, span.x)
		local after = string.sub(text, span.y + 1, -1)
		-- Conch quotes whatever is not a plain word, a number with it.
		with = string.match(with, '^"(%d+%.?%d*)"$') or with
		task.defer(cursorPosition, span.x + #with + 2)
		return before .. with .. " " .. after
	end

	local inputConnection = UserInputService.InputBegan:Connect(function(input)
		if not opened() then return end
		if input.KeyCode == Enum.KeyCode.Escape then
			opened(false)
			focused(false)
		elseif input.KeyCode == Enum.KeyCode.Up then
			step(1)
		elseif input.KeyCode == Enum.KeyCode.Down then
			step(-1)
		end
	end)
	cleanup(function()
		inputConnection:Disconnect()
	end)

	local nextCursorPosition: false | number = false

	-- Seconds since the console was built, ticked only while a command runs: the spinner is shown only then, and a
	-- clock ticking every frame for nothing rewrote its label every other frame (performance/optimization-2026-11-26).
	local loadingDt = source(0)
	local loadingSteps = { "-", "/", "|", "\\" }
	local builtAt = os.clock()
	local loadingThread: thread? = nil
	effect(function()
		if not working() then return end
		if loadingThread then task.cancel(loadingThread) end
		loadingThread = task.defer(function()
			while working() do
				loadingDt(os.clock() - builtAt)
				task.wait()
			end
			loadingThread = nil
		end)
	end)
	cleanup(function()
		if loadingThread then task.cancel(loadingThread) end
	end)

	local inputText = source("")
	local textbox = create("TextBox")({
		AutomaticSize = Enum.AutomaticSize.XY,
		Text = rawText,
		PlaceholderText = "Enter your command",
		TextSize = 18,
		TextColor3 = TEXT,
		TextXAlignment = Enum.TextXAlignment.Left,
		FontFace = FONT,
		BackgroundTransparency = 1,
		Visible = function()
			return not working()
		end,

		changed("Text", function(text)
			local position = nextCursorPosition or cursorPosition()
			local at = string.sub(text, position - 1, position - 1)
			local sel = filteredSuggestions()[selectedIndex()]

			if at == "\t" then text = if sel then autofill(rawText(), analysis().replace, sel.text) else rawText() end

			rawText(text)
			inputText(text)
		end),

		Focused = function()
			focused(true)
		end,

		FocusLost = function(enter)
			focused(false)
			if not enter then return end
			local value = inputText()
			historyN = 0
			table.insert(history, 1, value)
			rawText("")
			focused(true)
			working(true)
			Conch.execute(value)
			working(false)
		end,

		CursorPosition = cursorPosition,
		changed("CursorPosition", function(new)
			if nextCursorPosition then
				nextCursorPosition = new
				return
			end
			nextCursorPosition = new
			task.defer(function()
				cursorPosition(nextCursorPosition)
				nextCursorPosition = false
			end)
		end),
	})

	effect(function()
		local value = focused()
		if textbox:IsFocused() == value then return end
		task.defer(function()
			-- As it stands by now: `exit` closes the console in the step that asked for the focus back, and a hidden box
			-- holding it would swallow every key.
			if focused() then
				textbox:CaptureFocus()
			else
				textbox:ReleaseFocus(false)
			end
		end)
	end)

	return create("ScreenGui")({
		Name = "Command Executor",
		-- Staff only: never translated, so none of its words go to the cloud table (off here is off under it).
		AutoLocalize = false,
		Enabled = opened,
		DisplayOrder = 100_000,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,

		-- Suggestion popup - direct child of ScreenGui so it positions absolutely on screen
		create("Frame")({
			Name = "SuggestionPopup",
			Size = UDim2.fromOffset(300, 0),
			AutomaticSize = Enum.AutomaticSize.Y,
			AnchorPoint = Vector2.new(0, 1),
			BackgroundTransparency = 1,
			ZIndex = 10000,
			Position = function()
				local parts = string.split(beforeText(), "\n")
				local x = 10 * #parts[#parts] + 10
				local y = suggestionPosition().Y + absolutePosition().Y - 20
				return UDim2.fromOffset(x, y)
			end,
			Visible = function()
				local result = analysis()
				return #filteredSuggestions() > 0 or result.additional_info ~= nil
			end,

			create("UIListLayout")({
				SortOrder = Enum.SortOrder.LayoutOrder,
				VerticalAlignment = Enum.VerticalAlignment.Bottom,
			}),

			-- Suggestion list
			create("Frame")({
				LayoutOrder = 0,
				Size = UDim2.fromOffset(300, 0),
				AutomaticSize = Enum.AutomaticSize.XY,
				BackgroundColor3 = BACKGROUND,
				BackgroundTransparency = 0,
				Visible = function()
					return #filteredSuggestions() > 0
				end,

				create("UIListLayout")({
					SortOrder = Enum.SortOrder.LayoutOrder,
					VerticalAlignment = Enum.VerticalAlignment.Bottom,
				}),

				Vide.values(shownSuggestions, function(suggestion, key)
					return create("TextLabel")({
						Size = UDim2.fromOffset(300, 20),
						AutomaticSize = Enum.AutomaticSize.X,
						LayoutOrder = key,
						Text = suggestion.display,
						TextSize = 16,
						TextColor3 = function()
							return if filteredSuggestions()[selectedIndex()] == suggestion then TEXT_INFO else TEXT
						end,
						FontFace = FONT,
						TextXAlignment = Enum.TextXAlignment.Left,
						BackgroundTransparency = 1,

						create("UIPadding")({ PaddingLeft = UDim.new(0, 4), PaddingRight = UDim.new(0, 4) }),
					})
				end),
				create("TextLabel")({
					Size = UDim2.fromOffset(300, 20),
					LayoutOrder = SHOWN_SUGGESTIONS + 1,
					Visible = function()
						return #filteredSuggestions() > SHOWN_SUGGESTIONS
					end,
					Text = function()
						return `{selectedIndex()} of {#filteredSuggestions()}`
					end,
					TextSize = 14,
					TextColor3 = TEXT_WARN,
					FontFace = FONT,
					TextXAlignment = Enum.TextXAlignment.Left,
					BackgroundTransparency = 1,

					create("UIPadding")({ PaddingLeft = UDim.new(0, 4) }),
				}),
			}),

			-- Additional info panel
			create("Frame")({
				LayoutOrder = 10,
				Size = UDim2.fromOffset(300, 0),
				AutomaticSize = Enum.AutomaticSize.Y,
				BackgroundColor3 = BACKGROUND,
				BackgroundTransparency = 0,
				Visible = function()
					return analysis().additional_info ~= nil
				end,

				create("UIListLayout")({ SortOrder = Enum.SortOrder.LayoutOrder }),

				create("Frame")({
					LayoutOrder = 0,
					Size = UDim2.fromOffset(300, 24),
					BackgroundColor3 = BACKGROUND,
					BackgroundTransparency = 0,

					create("UIListLayout")({
						FillDirection = Enum.FillDirection.Horizontal,
						HorizontalFlex = Enum.UIFlexAlignment.SpaceBetween,
						VerticalAlignment = Enum.VerticalAlignment.Center,
					}),
					create("UIPadding")({
						PaddingLeft = UDim.new(0, 4),
						PaddingRight = UDim.new(0, 4),
					}),

					create("TextLabel")({
						AutomaticSize = Enum.AutomaticSize.X,
						Size = UDim2.fromOffset(0, 24),
						Text = function()
							local info = analysis().additional_info
							return if info then info.name or "" else ""
						end,
						TextSize = 20,
						TextColor3 = TEXT,
						FontFace = Font.new(FONT.Family, Enum.FontWeight.Bold),
						BackgroundTransparency = 1,
					}),
					create("TextLabel")({
						AutomaticSize = Enum.AutomaticSize.X,
						Size = UDim2.fromOffset(0, 24),
						Text = function()
							local info = analysis().additional_info
							if not info then return "" end
							return `{info.type or ""}{if info.optional then "?" else ""}`
						end,
						TextSize = 18,
						TextColor3 = TEXT,
						FontFace = Font.new(FONT.Family, Enum.FontWeight.Light),
						BackgroundTransparency = 1,
					}),
				}),

				create("TextLabel")({
					LayoutOrder = 1,
					Size = UDim2.fromOffset(300, 0),
					AutomaticSize = Enum.AutomaticSize.Y,
					Text = function()
						local info = analysis().additional_info
						return if info then info.description or "" else ""
					end,
					TextSize = 16,
					TextColor3 = TEXT,
					FontFace = FONT,
					TextXAlignment = Enum.TextXAlignment.Left,
					TextWrapped = true,
					BackgroundTransparency = 1,

					create("UIPadding")({
						PaddingLeft = UDim.new(0, 4),
						PaddingRight = UDim.new(0, 4),
						PaddingTop = UDim.new(0, 4),
						PaddingBottom = UDim.new(0, 4),
					}),
				}),
			}),
		}),

		-- Main layout frame
		create("Frame")({
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,

			create("UIListLayout")({
				HorizontalFlex = Enum.UIFlexAlignment.Fill,
				VerticalAlignment = Enum.VerticalAlignment.Bottom,
				SortOrder = Enum.SortOrder.LayoutOrder,
			}),
			create("UIPadding")({
				PaddingBottom = UDim.new(0.02, 0),
				PaddingLeft = UDim.new(0.005, 0),
				PaddingRight = UDim.new(0.005, 0),
				PaddingTop = UDim.new(0.02, 0),
			}),

			-- Logs + issues panel
			create("Frame")({
				LayoutOrder = 1,
				Size = UDim2.fromScale(1, 0),
				AutomaticSize = Enum.AutomaticSize.Y,
				BackgroundColor3 = BACKGROUND,
				BackgroundTransparency = 0,

				create("UIListLayout")({ SortOrder = Enum.SortOrder.LayoutOrder }),
				create("UICorner")({ CornerRadius = UDim.new(0, 4) }),
				create("UIPadding")({
					PaddingTop = UDim.new(0, 4),
					PaddingBottom = UDim.new(0, 4),
				}),

				Vide.values(function()
					return analysis().issues
				end, function(issue, key)
					return create("TextLabel")({
						Size = UDim2.fromOffset(0, 20),
						AutomaticSize = Enum.AutomaticSize.X,
						LayoutOrder = function()
							return 100 - key()
						end,
						Text = `{issue.why} at {issue.span.x}:{issue.span.y}:{issue.span.z}`,
						TextSize = 16,
						TextColor3 = TEXT_ERROR,
						FontFace = FONT,
						TextXAlignment = Enum.TextXAlignment.Left,
						BackgroundTransparency = 1,

						create("UIPadding")({
							PaddingLeft = UDim.new(0, 8),
							PaddingRight = UDim.new(0, 8),
						}),
					})
				end),

				Vide.values(logs, function(log, key)
					return create("TextLabel")({
						Size = UDim2.fromOffset(0, 20),
						AutomaticSize = Enum.AutomaticSize.X,
						LayoutOrder = function()
							return -key() - 1
						end,
						Text = log.text,
						TextSize = 16,
						TextColor3 = textColor(log.kind),
						FontFace = FONT,
						TextXAlignment = Enum.TextXAlignment.Left,
						BackgroundTransparency = 1,

						create("UIPadding")({
							PaddingLeft = UDim.new(0, 8),
							PaddingRight = UDim.new(0, 8),
						}),
					})
				end),
			}),

			-- Gap
			create("Frame")({
				LayoutOrder = 2,
				Size = UDim2.fromScale(1, 0.005),
				BackgroundTransparency = 1,
			}),

			-- Input panel
			create("Frame")({
				LayoutOrder = 3,
				Size = UDim2.fromScale(1, 0),
				AutomaticSize = Enum.AutomaticSize.Y,
				BackgroundColor3 = BACKGROUND,
				BackgroundTransparency = 0,

				create("UICorner")({ CornerRadius = UDim.new(0, 4) }),
				create("UIListLayout")({
					HorizontalFlex = Enum.UIFlexAlignment.Fill,
					VerticalAlignment = Enum.VerticalAlignment.Center,
					HorizontalAlignment = Enum.HorizontalAlignment.Left,
				}),
				create("UIPadding")({
					PaddingLeft = UDim.new(0, 8),
					PaddingRight = UDim.new(0, 8),
					PaddingTop = UDim.new(0, 8),
					PaddingBottom = UDim.new(0, 8),
				}),

				changed("AbsolutePosition", function(pos)
					absolutePosition(pos)
				end),

				-- Loading spinner
				create("TextLabel")({
					Size = UDim2.fromOffset(0, 18),
					AutomaticSize = Enum.AutomaticSize.X,
					Visible = working,
					Text = function()
						return `{loadingSteps[(loadingDt() * 6 // 1) % 4 + 1]} - {loadingDt() * 100 // 1 / 100}\ts`
					end,
					TextSize = 18,
					TextColor3 = TEXT,
					FontFace = FONT,
					TextXAlignment = Enum.TextXAlignment.Left,
					BackgroundTransparency = 1,
				}),

				textbox,
			}),
		}),
	})
end

local ConsoleUI = {}
local isMounted = false

local function mountApp()
	if isMounted then return end
	isMounted = true
	root(function()
		app().Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	end)
end

function ConsoleUI.bind_to(input: Enum.KeyCode | Enum.UserInputType)
	mountApp()
	UserInputService.InputBegan:Connect(function(inputObject)
		if inputObject.KeyCode ~= input and inputObject.UserInputType ~= input then return end
		opened(not opened())
		focused(opened())
	end)
end

ConsoleUI.opened = opened

return ConsoleUI

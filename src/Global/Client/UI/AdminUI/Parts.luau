--!nonstrict
-- What the admin panel's pieces share: where its two panels stand, its words, an action's colour, who a press is for
-- and what stops it.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local vide = require(ReplicatedStorage.Packages.vide)
local AchievementsCore = require(ReplicatedStorage.GlobalShared.Core.AchievementsCore)
local AdminCore = require(ReplicatedStorage.GlobalShared.Core.AdminCore)
local QuestsCore = require(ReplicatedStorage.GlobalShared.Core.QuestsCore)
local Components = require(script.Parent.Parent.Components)
local Hand = require(script.Parent.Parent.Hand)
local Theme = require(script.Parent.Parent.Theme)
local Types = require(script.Parent.Types)

local create = vide.create
local source = vide.source
local Palette = Theme.Palette

local Parts = {}

-- On the 1920 x 1080, in px: the two panels' left edges and widths and the bottom they share (as every lobby screen's),
-- and the room round a panel inside the group that fades it.
Parts.Layout = table.freeze({
	PLAYERS_X = 70,
	PLAYERS_WIDTH = 400,
	MAIN_X = 494,
	MAIN_WIDTH = 1356,
	BOTTOM = 940,
	-- The highest the panels' top ever stands, and the least they are ever tall: on a client still joining the screen is
	-- a pixel or so, and what is laid out from a height under nothing throws.
	TOP = 118,
	LEAST_HEIGHT = 560,
	MARGIN = 48,
	-- The main panel: the cards' area, the line after it and the details.
	CARDS_WIDTH = 906,
	DETAILS_X = 936,
	DETAILS_WIDTH = 392,
	HEADER = 97,
})

-- A press waits this long for its second, and takes none sooner than ARM_GUARD after the first (a double click is
-- one press).
Parts.ARM_SECONDS = 3
Parts.ARM_GUARD = 0.35
-- The words in an empty field.
Parts.PLACEHOLDER = Color3.fromRGB(120, 106, 158)
-- The server's answer stands on the details' line for this long.
Parts.ANSWER_SECONDS = 5

function Parts.Label(props: { [any]: any }): TextLabel
	return create("TextLabel")({
		BackgroundTransparency = 1,
		FontFace = Theme.Font.Display,
		TextColor3 = Palette.White,
		TextXAlignment = Enum.TextXAlignment.Left,
		ZIndex = 4,
		props,
	})
end

-- A rarity's colour by its word in capitals; nil for a word that is none.
function Parts.RarityColor(word: string): Color3?
	for name, rarity in Theme.Rarities :: any do
		if string.upper(name) == word then return rarity.Accent end
	end

	return nil
end

-- The colour a press on the picked action is drawn in: the choice's where it has one (a rarity), else the card's.
function Parts.PickedAccent(state: Types.TAdminState): Color3
	local option = Parts.Option(state)
	local own = if option then Parts.RarityColor(option.Word) else nil
	return own or Parts.Accent(state.Picked())
end

-- The colour its picture takes: a white one (a potion) takes the rarity picked.
function Parts.PickedTint(state: Types.TAdminState): Color3
	local action = state.Picked()
	if not action or not action.Tint then return Palette.White end
	local option = Parts.Option(state)
	return (if option then Parts.RarityColor(option.Word) else nil) or action.Tint
end

-- A field to type in: a sunk face whose pink edge lights under the hand, and more while it is typed in. `box` is the
-- TextBox's own props, `props` places and sizes the field.
function Parts.Field(box: { [any]: any }, props: { [any]: any }): Frame
	local isFocused = source(false)
	local isHovered = source(false)
	local lit = Hand.Spring(function(): number
		return if isFocused() then 1 elseif isHovered() then 0.5 else 0
	end, 0.12)

	return create("Frame")({
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundTransparency = 1,
		ZIndex = 4,
		Components.Well({}, { Name = "Face", Size = UDim2.fromScale(1, 1) }),
		create("Frame")({
			Name = "Edge",
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			ZIndex = 5,
			Components.Border(Components.WELL_CORNER, {
				{
					Name = "Line",
					Px = 2,
					Color = Palette.Pink,
					Transparency = function(): number
						return 1 - 0.85 * lit()
					end,
				},
			}, 5),
		}),
		create("TextBox")({
			Name = "Box",
			BackgroundTransparency = 1,
			ClearTextOnFocus = false,
			MultiLine = false,
			FontFace = Theme.Font.Display,
			TextColor3 = Palette.White,
			ZIndex = 6,
			MouseEnter = function()
				isHovered(true)
			end,
			MouseLeave = function()
				isHovered(false)
			end,
			vide.action(function(instance: Instance)
				local current = instance :: TextBox
				current.Focused:Connect(function()
					isFocused(true)
				end)
				current.FocusLost:Connect(function()
					isFocused(false)
				end)
			end),
			box,
		}),
		props,
	})
end

-- A player's head, from Roblox.
function Parts.HeadOf(userId: number): string
	return `rbxthumb://type=AvatarHeadShot&id={userId}&w=150&h=150`
end

-- The panels' height.
function Parts.Height(state: Types.TAdminState): number
	return Parts.Layout.BOTTOM - state.Top()
end

function Parts.Accent(action: AdminCore.TAction?): Color3
	local accent = if action then action.Accent else nil
	if typeof(accent) == "Color3" then return accent end
	local rarity = if accent then (Theme.Rarities :: any)[accent] else nil
	if rarity then return rarity.Accent end
	return (Palette :: any)[accent or "Steel"] or Palette.Steel
end

-- Whether a press on the picked action takes: the switch is on TAKE and it is one that can be taken.
function Parts.IsTaking(state: Types.TAdminState): boolean
	local action = state.Picked()
	return action ~= nil and action.Take ~= nil and state.IsTaking()
end

-- The picked action as the switch stands.
function Parts.Form(state: Types.TAdminState): AdminCore.TForm?
	local action = state.Picked()
	return if action then AdminCore.FormOf(action, state.IsTaking()) else nil
end

-- What its number may be; nil for one with no number.
function Parts.Amount(state: Types.TAdminState): AdminCore.TAmount?
	local form = Parts.Form(state)
	return if form then form.Amount else nil
end

-- Whether `value` is everything there is to take.
function Parts.IsAll(state: Types.TAdminState, value: number): boolean
	local amount = Parts.Amount(state)
	return amount ~= nil and Parts.IsTaking(state) and value >= amount.Max
end

-- The choice picked of those it has; nil for one with none.
function Parts.Option(state: Types.TAdminState): AdminCore.TOption?
	local form = Parts.Form(state)
	return if form and form.Choice then form.Choice.Options[state.Choice()] else nil
end

-- Whether it is pressed twice: as it is, or for the choice picked.
function Parts.IsDangerous(state: Types.TAdminState): boolean
	local action = state.Picked()
	local option = Parts.Option(state)
	return (action ~= nil and action.IsDangerous == true) or (option ~= nil and option.IsDangerous == true)
end

-- The one player picked, whose things the cards show; nil for none, or several.
function Parts.Looked(state: Types.TAdminState): Types.TPlayer?
	local chosen = state.Chosen()
	local looked: Types.TPlayer? = nil
	for _, player in state.Players() do
		if not chosen[player.UserId] then continue end
		if looked then return nil end
		looked = player
	end

	return looked
end

-- The mission standing in `action`'s place for the player looked at.
function Parts.Quest(state: Types.TAdminState, action: AdminCore.TAction): QuestsCore.TQuest?
	local place = action.Mission
	local held = state.Held()
	if not place or not held then return nil end
	return QuestsCore.ById[held[`Quest:{place.Board}:{place.Slot}`] or 0]
end

-- How much of `action`'s thing the player looked at has; nil when that is not known.
function Parts.HeldOf(state: Types.TAdminState, action: AdminCore.TAction): number?
	local held = state.Held()
	if not held or not action.Held then return nil end
	return held[action.Held] or 0
end

-- The same in a card's few letters: "19.2K", "LV 5", "OWNED", "3/10", "DONE", "+50%", "PLAYING", "ON"; "" for none, or
-- not known.
function Parts.HeldWords(state: Types.TAdminState, action: AdminCore.TAction): string
	local count = Parts.HeldOf(state, action)
	if not count then return "" end
	local kind = action.HeldKind
	if kind == "Mission" then
		local quest = Parts.Quest(state, action)
		if not quest then return "" end
		return if count >= quest.Goal then "DONE" else `{Parts.Brief(count)}/{Parts.Brief(quest.Goal)}`
	end
	if count <= 0 then return "" end
	if kind == "Level" then return `LV {count}` end
	if kind == "Missions" then return `{count}/{#QuestsCore.BOARDS * QuestsCore.BOARD_SIZE}` end
	if kind == "Achievements" then return `{count}/{AchievementsCore.COUNT}` end
	if kind == "Owned" then return "OWNED" end
	if kind == "Done" then return "DONE" end
	if kind == "Playing" then return "PLAYING" end
	if kind == "On" then return "ON" end
	if kind == "Share" then return `+{Parts.Brief(math.round(count * 1000) / 10)}%` end

	return Parts.Brief(count)
end

-- Who a press would be for: the players picked, less oneself where the action is never one's own.
function Parts.Targets(state: Types.TAdminState): { Types.TPlayer }
	local action = state.Picked()
	if not action or action.Target == "Server" then return {} end
	local chosen = state.Chosen()
	local targets = {}
	for _, player in state.Players() do
		if not chosen[player.UserId] or (action.IsNeverSelf and player.IsSelf) then continue end
		table.insert(targets, player)
	end

	return targets
end

-- Why the button cannot be pressed, in the button's own words; nil when it can.
function Parts.Blocked(state: Types.TAdminState): string?
	local action = state.Picked()
	local form = Parts.Form(state)
	if not action or not form then return "PICK A CARD" end
	if form.Text and form.Text.IsNeeded and not string.find(state.Text(), "%S") then return "TYPE IT FIRST" end
	if action.Target == "Server" then return nil end
	local count = #Parts.Targets(state)
	if count == 0 then
		if not action.IsNeverSelf then return "PICK A PLAYER" end
		return if #state.Players() > 1 then "PICK SOMEBODY" else "NOBODY ELSE"
	end
	if action.Target == "One" and count > 1 then return "PICK ONE ONLY" end
	if Parts.IsTaking(state) and Parts.HeldOf(state, action) == 0 then return "NOTHING TO TAKE" end

	return nil
end

-- Who it is for, as the panel says it under the number.
function Parts.ForWhom(state: Types.TAdminState): string
	local action = state.Picked()
	if not action then return "" end
	if action.Target == "Server" then
		local option = Parts.Option(state)
		if action.Id == "Unban" then return "" end
		return if option and option.IsDangerous then "FOR EVERY SERVER OF THE GAME" else "FOR THIS WHOLE SERVER"
	end
	local toward = if Parts.IsTaking(state) then "FROM " elseif action.Verb == "GIVE" then "TO " else ""
	local targets = Parts.Targets(state)
	local count = #targets
	if count == 0 then return "NOBODY PICKED" end
	if count > 2 and count == #state.Players() then return `{toward}ALL {count} PLAYERS` end

	local function nameOf(player: Types.TPlayer): string
		return if player.IsSelf then "YOU" else string.upper(player.DisplayName)
	end
	if count == 1 then return `{toward}{nameOf(targets[1])}` end
	if count == 2 then return `{toward}{nameOf(targets[1])} AND {nameOf(targets[2])}` end
	return `{toward}{nameOf(targets[1])} AND {count - 1} MORE`
end

-- 1250.5 -> "1,250.5", with no more decimals than it has.
function Parts.Number(value: number): string
	local whole = math.floor(value)
	local decimals = string.gsub(string.format("%.2f", value - whole), "%.?0+$", "")

	return Components.Commas(whole) .. string.sub(decimals, 2)
end

-- 19240 -> "19.2K", for a card's corner: never more than five letters.
function Parts.Brief(value: number): string
	local function cut(size: number, letter: string): string
		local share = value / size
		local text = if share >= 100
			then tostring(math.floor(share))
			else string.format("%.1f", math.floor(share * 10) / 10)
		return string.gsub(text, "%.0$", "") .. letter
	end
	if value >= 1000000000 then return cut(1000000000, "B") end
	if value >= 1000000 then return cut(1000000, "M") end
	if value >= 10000 then return cut(1000, "K") end
	return Parts.Number(value)
end

-- 10000 -> "10K", for a small button.
function Parts.Short(value: number): string
	if value >= 1000000 and value % 1000000 == 0 then return `{value // 1000000}M` end
	if value >= 1000 and value % 1000 == 0 then return `{value // 1000}K` end
	return Parts.Number(value)
end

return Parts

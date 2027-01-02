-- What stands over a place of the party's bay on the screen (PartyBotsController): ADD BOT over a free one, REMOVE over a bot,
-- for the host, and what a bot is (BOT, its class) for everybody. In viewport px, each by its foot, at the queue
-- screen's own scale; a press asks and the server's word changes the plate.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local vide = require(ReplicatedStorage.Packages.vide)
local Components = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Components)
local Hand = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Hand)
local Lettered = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Lettered)
local Theme = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Theme)
local Translate = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Translate)
local BotsCore = require(ReplicatedStorage.GlobalShared.Core.BotsCore)

local create = vide.create
local derive = vide.derive
local source = vide.source
local Palette = Theme.Palette
local RED = Color3.fromRGB(230, 60, 72)

-- Px at 1080.
local Layout = table.freeze({
	SIZE = Vector2.new(330, 130),
	ADD = Vector2.new(214, 62),
	ADD_TEXT = 28,
	REMOVE = Vector2.new(160, 48),
	REMOVE_TEXT = 21,
	TAG = 32,
	TAG_TEXT = 20,
	-- A plate is placed anew once it is this far off (px): the bay's shot breathes.
	STEP = 2,
	PERIOD = 0.28,
})

-- None: nothing. Add, Remove: the host's; Tag: a bot, to a guest.
export type TKind = "None" | "Add" | "Remove" | "Tag"
export type TPlate = {
	Kind: (TKind?) -> TKind,
	At: (Vector2?) -> Vector2,
	Foot: (number?) -> number,
	Class: (string?) -> string,
}

local Plates = {}

-- One of the two buttons, up while `IsUp`, its foot `Drop` px under the plate's own.
local function button(spec: {
	Name: string,
	Kind: string,
	Color: Color3,
	Text: string,
	TextSize: number,
	Size: Vector2,
	Drop: () -> number,
	IsUp: () -> boolean,
	Press: () -> (),
}): Instance
	local hand = Hand.React("Operate", spec.IsUp)
	local up = Hand.Spring(function(): number
		return if spec.IsUp() then 1 else 0
	end, Layout.PERIOD)
	local size = spec.Size

	return Components.Button({
		Name = spec.Name,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = function()
			return UDim2.new(0.5, 0, 1, spec.Drop() - size.Y / 2)
		end,
		Size = UDim2.fromOffset(size.X, size.Y),
		BackgroundTransparency = 1,
		Visible = function()
			return up() > 0.02
		end,
		Interactable = spec.IsUp,
		Selectable = spec.IsUp,
		ZIndex = 4,
		Activated = function()
			hand.Commit()
			spec.Press()
		end,
		hand.Events,
		create("UIScale")({
			Scale = function()
				return math.max(up(), 0) * hand.Scale()
			end,
		}),
		Components.Slab({ Kind = spec.Kind, Brackets = true }, {
			Size = UDim2.fromScale(1, 1),
			ZIndex = 4,
			Hand.WashLayer(hand, 3, 3),
			Lettered.Words({
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(0.5, 0.5),
				Text = spec.Text,
				Size = spec.TextSize,
				Color = spec.Color,
				MaxWidth = size.X - 28,
				ZIndex = 5,
			}),
		}),
	})
end

local function build(
	spot: number,
	scale: () -> number,
	press: (spot: number, isAdding: boolean) -> ()
): (TPlate, Instance)
	local kind = source("None" :: TKind)
	local at = source(Vector2.zero)
	local foot = source(0)
	local class = source("")
	local isBot = derive(function(): boolean
		return kind() == "Remove" or kind() == "Tag"
	end)
	local tagged = Hand.Spring(function(): number
		return if isBot() then 1 else 0
	end, Layout.PERIOD)

	local root = create("Frame")({
		Name = `Place{spot}`,
		AnchorPoint = Vector2.new(0.5, 1),
		Position = function()
			return UDim2.fromOffset(at().X, at().Y)
		end,
		Size = UDim2.fromOffset(Layout.SIZE.X, Layout.SIZE.Y),
		BackgroundTransparency = 1,
		create("UIScale")({ Scale = scale }),
		button({
			Name = "AddBot",
			Kind = "Go",
			Color = Palette.Green,
			Text = "ADD BOT",
			TextSize = Layout.ADD_TEXT,
			Size = Layout.ADD,
			Drop = function()
				return 0
			end,
			IsUp = derive(function(): boolean
				return kind() == "Add"
			end),
			Press = function()
				press(spot, true)
			end,
		}),
		button({
			Name = "RemoveBot",
			Kind = "Red",
			Color = RED,
			Text = "REMOVE",
			TextSize = Layout.REMOVE_TEXT,
			Size = Layout.REMOVE,
			-- At the pod's foot: over the bot's head it covered the pod's name.
			Drop = function()
				return math.round((foot() - at().Y) / scale())
			end,
			IsUp = derive(function(): boolean
				return kind() == "Remove"
			end),
			Press = function()
				press(spot, false)
			end,
		}),
		create("Frame")({
			Name = "Tag",
			AnchorPoint = Vector2.new(0.5, 1),
			Position = UDim2.fromScale(0.5, 1),
			Size = UDim2.fromOffset(Layout.SIZE.X, Layout.TAG),
			BackgroundTransparency = 1,
			Visible = function()
				return tagged() > 0.02
			end,
			create("UIScale")({
				Scale = function()
					return math.max(tagged(), 0)
				end,
			}),
			Components.TagPair({
				Accent = Palette.Violet,
				Text = BotsCore.TAG,
				Kind = function()
					return Translate.T(string.upper(class()))
				end,
				Height = Layout.TAG,
				TextSize = Layout.TAG_TEXT,
			}, {
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(0.5, 0.5),
			}),
		}),
	})

	return { Kind = kind :: any, At = at :: any, Foot = foot :: any, Class = class :: any }, root
end

-- The plates' screen, a plate a place, `count` of them, at `scale` (the queue screen's). Inside a vide root. `press`: (place,
-- whether a bot is asked for).
function Plates.Make(
	scale: () -> number,
	count: number,
	press: (spot: number, isAdding: boolean) -> ()
): (ScreenGui, { TPlate })
	local made: { TPlate }, roots = table.create(count), table.create(count)
	for spot = 1, count do
		made[spot], roots[spot] = build(spot, scale, press)
	end
	local gui = create("ScreenGui")({
		Name = "PartyBots",
		ResetOnSpawn = false,
		-- As the camera projects its places: from beside a phone's notch.
		IgnoreGuiInset = true,
		ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		-- Over the black bodies' own buttons, under the queue.
		DisplayOrder = 4,
		roots,
	})
	return gui, made
end

function Plates.Build(scale: () -> number, count: number, press: (spot: number, isAdding: boolean) -> ()): { TPlate }
	local made: { TPlate } = {}
	vide.mount(function()
		local gui, plates = Plates.Make(scale, count, press)
		made = plates
		return gui
	end, Players.LocalPlayer:WaitForChild("PlayerGui"))
	return made
end

-- The place whose plate a pad's selection is on (nil: on none).
function Plates.SpotOf(selected: GuiObject?): number?
	local place = if selected then selected.Parent else nil
	local gui = if place then place:FindFirstAncestorWhichIsA("ScreenGui") else nil
	if not place or not gui or gui.Name ~= "PartyBots" then return nil end
	return tonumber(string.match(place.Name, "^Place(%d+)$"))
end

-- `plate` shows `kind` with its foot at `at` (viewport px; nil: where it was), its REMOVE's at `foot` down the screen, over a bot
-- of class `class`.
function Plates.Show(plate: TPlate, kind: TKind, at: Vector2?, foot: number, class: string)
	if at and (at - plate.At()).Magnitude >= Layout.STEP then
		plate.At(Vector2.new(math.round(at.X), math.round(at.Y)))
	end
	if at and math.abs(foot - plate.Foot()) >= Layout.STEP then plate.Foot(math.round(foot)) end
	if kind == "Remove" or kind == "Tag" then
		if plate.Class() ~= class then plate.Class(class) end
	end
	if plate.Kind() ~= kind then plate.Kind(kind) end
end

return Plates

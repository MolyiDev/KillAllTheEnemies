-- The extraction shot's card (PodController's card: EXTRACTED, the Gems counted up beside a gem heap, the rows) for
-- rur, over the black it stands on, its count finished (1,240 = 800 run Gems, +30% 240, a mission's 200). A copy of the
-- controller's card as this tree has it (the controller cannot be required offline):
--   ./render.sh <tree> ExtractCard game 1920x1080 4 '' <out.png>
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local vide = require(ReplicatedStorage.Packages.vide)
local BakedLooks = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.BakedLooks)
local Components = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Components)
local Icons = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Icons)
local Motion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Motion)
local Theme = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Theme)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local Lettered = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Lettered)

local create = vide.create
local source = vide.source
local Palette = Theme.Palette
local Font = Theme.Font

local Tune = table.freeze({
	-- Between a row's captions and numbers on the extraction card.
	ROW_GAP = 14,
	CARD_IN = 0.6,
	COUNT_AFTER = 0.7,
	COUNT_SECONDS = 1.4,
})
local isCardUp = source(true)
local cardAt = source(-math.huge)
local cardRunGems = source(800)
local cardBonus = source(240)
local cardShare = source(0.3)
local cardMission = source(200)
local now = source(0)

-- Group-owned pictures and gloss pages 403 offline: each from its file.
local ASSETS = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/ui/"
local PAGE_IDS = {
	"121967489305929",
	"96140807370315",
	"120452785674769",
	"97937910191948",
	"136796484204697",
	"84093583395783",
	"124492245905449",
	"110939464584434",
	"123382832179720",
	"106001678436389",
	"94213135048917",
	"73715466579800",
	"80030088780804",
	"72418632004776",
	"94728833857317",
	"121447225157294",
	"122625634773757",
	"73951815601084",
	"134861248750456",
	"87763500382864",
	"108850650796149",
	"74542517321175",
	"70483376711172",
	"114028088743584",
	"90769743281169",
	"77396872679025",
	"87894777857842",
	"109484001618429",
	"81971047642332",
	"131435511215708",
	"74353764744934",
}
local SWAPS = { [Icons.IMAGE] = ASSETS .. "hud/Icons.png" }
-- Every rendered picture page by its number (the lettered pictures' baked under-layers are on the late ones).
for index, image in Icons.PICTURE_PAGES do
	SWAPS[image] = `file:///home/molyi/Projects/KillAllTheMonsters/Assets/ui/rendered/Pictures{index}.png`
end
for index, id in PAGE_IDS do
	SWAPS["rbxassetid://" .. id] = `{ASSETS}rendered/Pictures{index}.png`
end
for page, image in BakedLooks.Pages do
	SWAPS[image] = `{ASSETS}baked/BakedPage{page}.png`
end

local function swapOne(instance: Instance)
	if not instance:IsA("ImageLabel") then return end
	local function fix()
		local to = SWAPS[instance.Image]
		if to then instance.Image = to end
	end
	fix()
	instance:GetPropertyChangedSignal("Image"):Connect(fix)
end

local function swapAll(root: Instance)
	for _, instance in root:GetDescendants() do
		swapOne(instance)
	end
	root.DescendantAdded:Connect(swapOne)
end

local function label(props: { [any]: any }): TextLabel
	return create("TextLabel")({
		BackgroundTransparency = 1,
		FontFace = Font.Display,
		TextColor3 = Palette.White,
		props,
	})
end

-- EXTRACTED: the title punching down, then the run's Gems and the bonus counting up into what was paid.
local function card()
	local age = function(): number
		return now() - cardAt()
	end
	local titleIn = function(): number
		return Motion.Progress(now(), cardAt(), Tune.CARD_IN)
	end
	local counted = function(): number
		return Motion.Out(Motion.Progress(now(), cardAt() + Tune.COUNT_AFTER, Tune.COUNT_SECONDS))
	end

	-- A row of pieces (a caption, a number), all lettered in the row's colour, fading in `delay` after the card.
	local function row(order: number, color: Color3, size: number, delay: number, pieces: { string | () -> string })
		local fade = function(): number
			return 1 - Motion.Progress(now(), cardAt() + delay, 0.35)
		end
		local children = table.create(#pieces)
		for index, text in pieces do
			children[index] = Lettered.Words({
				LayoutOrder = index,
				Text = text,
				Size = size,
				Color = color,
				TextTransparency = fade,
			})
		end

		return create("Frame")({
			Name = `Row{order}`,
			LayoutOrder = order,
			Size = UDim2.fromOffset(900, size + 8),
			BackgroundTransparency = 1,
			create("UIListLayout")({
				FillDirection = Enum.FillDirection.Horizontal,
				HorizontalAlignment = Enum.HorizontalAlignment.Center,
				VerticalAlignment = Enum.VerticalAlignment.Center,
				Padding = UDim.new(0, Tune.ROW_GAP),
				SortOrder = Enum.SortOrder.LayoutOrder,
			}),
			children,
		})
	end

	return create("Frame")({
		Name = "Card",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(900, 420),
		BackgroundTransparency = 1,
		ZIndex = 11,
		Visible = isCardUp,
		create("UIListLayout")({
			FillDirection = Enum.FillDirection.Vertical,
			HorizontalAlignment = Enum.HorizontalAlignment.Center,
			VerticalAlignment = Enum.VerticalAlignment.Center,
			Padding = UDim.new(0, 10),
			SortOrder = Enum.SortOrder.LayoutOrder,
		}),
		label({
			Name = "Title",
			LayoutOrder = 1,
			Size = UDim2.fromOffset(900, 120),
			TextSize = 104,
			Text = "EXTRACTED",
			TextTransparency = function()
				return 1 - titleIn()
			end,
			create("UIScale")({
				Scale = function()
					return 1.35 - 0.35 * Motion.Out(titleIn())
				end,
			}),
			create("UIStroke")({ Color = Palette.GoBottom, Thickness = 4 }),
			create("UIGradient")({
				Color = ColorSequence.new({
					ColorSequenceKeypoint.new(0, Palette.Green),
					ColorSequenceKeypoint.new(0.5, Palette.Green:Lerp(Palette.White, 0.85)),
					ColorSequenceKeypoint.new(1, Palette.Green),
				}),
				Offset = function()
					return Vector2.new(-1 + 2 * Motion.Out(math.clamp(age() / 2.2, 0, 1)), 0)
				end,
			}),
		}),
		create("Frame")({
			Name = "Total",
			LayoutOrder = 2,
			Size = UDim2.fromOffset(900, 80),
			BackgroundTransparency = 1,
			create("UIListLayout")({
				FillDirection = Enum.FillDirection.Horizontal,
				HorizontalAlignment = Enum.HorizontalAlignment.Center,
				VerticalAlignment = Enum.VerticalAlignment.Center,
				Padding = UDim.new(0, 12),
				SortOrder = Enum.SortOrder.LayoutOrder,
			}),
			Lettered.Picture({
				Picture = EIcons.GemHeap,
				Longest = 76,
				LetterSize = 72,
				Color = Theme.Color.Gem,
				IsLeaning = true,
				LayoutOrder = 1,
				ImageTransparency = function()
					return 1 - Motion.Progress(now(), cardAt() + Tune.COUNT_AFTER, 0.3)
				end,
			}),
			Lettered.Words({
				LayoutOrder = 2,
				Size = 72,
				Color = Theme.Color.Gem,
				IsLeaning = true,
				Text = function()
					local total = cardRunGems() + cardBonus() + cardMission()
					return `+{Components.Commas(math.floor(total * counted() + 0.5))}`
				end,
				TextTransparency = function()
					return 1 - Motion.Progress(now(), cardAt() + Tune.COUNT_AFTER, 0.3)
				end,
			}),
		}),
		row(3, Palette.White, 30, Tune.COUNT_AFTER + 0.2, {
			"RUN GEMS",
			function()
				return Components.Commas(cardRunGems())
			end,
		}),
		row(4, Palette.Gold, 30, Tune.COUNT_AFTER + 0.45, {
			"EXTRACTION BONUS",
			function()
				return `+{math.floor(cardShare() * 100 + 0.5)}%`
			end,
			function()
				return `+{Components.Commas(cardBonus())}`
			end,
		}),
		row(5, Palette.Green, 30, Tune.COUNT_AFTER + 0.7, {
			function()
				return if cardMission() > 0 then "MISSION DONE" else ""
			end,
			function()
				return if cardMission() > 0 then `+{Components.Commas(cardMission())}` else ""
			end,
		}),
	})
end

return {
	vide = vide,
	story = function()
		local stage = create("Frame")({
			Name = "Stage",
			Size = UDim2.fromScale(1, 1),
			BackgroundColor3 = Color3.new(0, 0, 0),
		})
		swapAll(stage)
		local at = os.clock()
		cardAt(at)
		now(at)
		task.spawn(function()
			while stage.Parent ~= nil or os.clock() - at < 10 do
				now(os.clock())
				task.wait()
			end
		end)
		vide.mount(card, stage)
		return stage
	end,
}

--!nonstrict
-- The ACHIEVEMENTS tab's page on the missions screen: the picked one's card where DAILY's first card stands
-- (Feature) and the wall of medals right of it (Wall), all grown in together as the tab comes up and shrunk away as
-- another tab is picked.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local vide = require(ReplicatedStorage.Packages.vide)
local Motion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Motion)
local ScreenMotion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.ScreenMotion)
local TabBar = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.TabBar)
local QuestParts = require(script.Parent.Parent.QuestsController.Parts)
local Feature = require(script.Parent.Feature)
local Parts = require(script.Parent.Parts)
local Types = require(script.Parent.Types)
local Wall = require(script.Parent.Wall)

local create = vide.create
local derive = vide.derive
local Progress = Motion.Progress

-- The old page's way out, as the boards' (QuestsController/Screen).
local SWEEP = 0.12
local CARD = QuestParts.Card.SIZE

local Page = {}

export type TPlace = {
	-- The panel's top left and size (QuestsController/Screen), how far it is raised, and the cards' corner in it.
	Panel: Vector2,
	PanelSize: Vector2,
	Lift: () -> number,
	Cards: Vector2,
}

-- `present` is vide.switch's: false once another tab was picked. Returns the page and how long it takes to go.
function Page.Build(
	state: Types.TAchievementsState,
	actions: Types.TAchievementsActions,
	place: TPlace,
	present: () -> boolean
): (Frame, number)
	local Timing = ScreenMotion.Timing
	-- When the page's cards start growing in: the later of the screen's open and the tab's pick.
	local base = derive(function(): number
		return math.max(state.OpenedAt(), state.ShownAt() + SWEEP - Timing.DEAL_DELAY)
	end)
	local away = derive(function(): number
		if present() then return 0 end
		return Progress(state.Now(), state.LeftAt(), SWEEP)
	end)
	-- Every card grows in at once, as the index's: dealt in a wave over the wall's eight rows, most medals were still
	-- dots while the first had grown. Held at 1 as the screen shuts: they leave with everything else
	-- (QuestsController/Screen's Content).
	local dealt = derive(function(): number
		return if state.IsOpen() then Progress(state.Now(), base() + Timing.DEAL_DELAY, Timing.DEAL) else 1
	end)
	-- The first row level with the card beside it, and both with the boards' cards: in the middle of the room under the
	-- header.
	local drop = derive(function(): number
		return math.round(place.Lift() / 2)
	end)
	local corner = place.Cards - place.Panel

	return create("Frame")({
		Name = "Achievements",
		Position = function()
			return UDim2.fromOffset(place.Panel.X, place.Panel.Y - place.Lift())
		end,
		Size = function()
			return UDim2.fromOffset(place.PanelSize.X, place.PanelSize.Y + place.Lift())
		end,
		BackgroundTransparency = 1,
		ZIndex = 3,
		Feature.Build(state, actions, function(): number
			return Motion.Decelerate(dealt()) * (1 - Motion.Accelerate(away()))
		end, {
			Position = function()
				return UDim2.fromOffset(corner.X + CARD.X / 2, corner.Y + drop() + CARD.Y / 2)
			end,
		}),
		create("Frame")({
			Name = "WallPlace",
			Position = UDim2.fromOffset(corner.X + Parts.Wall.LEFT, 0),
			Size = UDim2.new(0, Parts.Wall.WIDTH, 1, 0),
			BackgroundTransparency = 1,
			ZIndex = 3,
			Wall.Build(
				state,
				actions,
				TabBar.Layout.RULE_Y,
				function(): number
					return place.PanelSize.Y + place.Lift()
				end,
				drop,
				{
					From = base,
					Dealt = dealt,
					Away = away,
				}
			),
		}),
	}),
		SWEEP + 0.02
end

return Page

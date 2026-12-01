--!nonstrict
-- What the quests screen's pieces share: his colours for a quest's group, its bar and a claimed card, the label, and the
-- clock every piece's entrance reads.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local vide = require(ReplicatedStorage.Packages.vide)
local Components = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Components)
local ScreenMotion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.ScreenMotion)
local Theme = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Theme)
local QuestLook = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.QuestLook)
local QuestsCore = require(ReplicatedStorage.GlobalShared.Core.QuestsCore)
local panelTop = require(script.Parent.Parent.Parent.Utils.panelTop)
local Types = require(script.Parent.Types)

local create = vide.create
local derive = vide.derive
local Palette = Theme.Palette
local Font = Theme.Font

local Parts = {}

-- His panel's top in px at 1080, and how far it is raised to just under the top bar, its bottom staying put: the
-- header and the quests ride up with its top, the cards grow into the room (Card), and CLAIM ALL keeps its place.
Parts.PANEL_TOP = 169
Parts.Lift = panelTop.Lift(Parts.PANEL_TOP)

-- The screen's open and shut is every screen's (ScreenMotion).
Parts.Timing = ScreenMotion.Timing

-- A card's accent by its quest's group. A card's edge is its accent a little darker; the glow is the accent itself.
Parts.ACCENTS = QuestLook.ACCENTS
Parts.EdgeOf = QuestLook.EdgeOf
-- His claimed card: the accent gone to a grey violet.
Parts.CLAIMED = Color3.fromRGB(100, 88, 116)
Parts.BAR_FILLING = QuestLook.BAR_FILLING
Parts.BAR_FULL = QuestLook.BAR_FULL
Parts.BAR_CLAIMED = QuestLook.BAR_CLAIMED
Parts.BAR_TRACK = QuestLook.BAR_TRACK
Parts.REWARD_COLORS = QuestLook.REWARD_COLORS
Parts.TILE_FACE = QuestLook.TILE_FACE
-- His dark plaque (IN PROGRESS, CLAIMED, the tab not on show).
Parts.PLAQUE_EDGE = QuestLook.PLAQUE_EDGE
Parts.PLAQUE_FACE = QuestLook.PLAQUE_FACE

function Parts.Label(props: { [any]: any }): TextLabel
	return create("TextLabel")({
		BackgroundTransparency = 1,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Top,
		FontFace = Font.Display,
		TextColor3 = Palette.White,
		ZIndex = 4,
		props,
	})
end

-- His dark plaque, `props` sized to his drawn rect.
-- His dark plaque: an unpicked button's plate (Components.DarkPlate), `props` sized to his drawn rect.
function Parts.Plaque(props: { [any]: any }): Frame
	return Components.DarkPlate({}, props)
end

-- Seconds since the screen opened or shut, held once every gesture is over, so the clock ticking for a later
-- gesture works none of the open out again.
function Parts.Elapsed(state: Types.TQuestsState): () -> number
	return derive(function(): number
		return math.min(state.Now() - state.ToggledAt(), ScreenMotion.Timing.SETTLED)
	end)
end

-- How far from its place a piece is, as a share of its travel, decelerating in after `delay`; 0 while the screen
-- shuts, when it leaves with everything else.
function Parts.Away(state: Types.TQuestsState, elapsed: () -> number, delay: number): () -> number
	return derive(function(): number
		return 1 - ScreenMotion.Arrived(state.IsOpen(), elapsed(), delay)
	end)
end

-- How transparent a piece is: its fade in after `delay` (away at once, gentle onto the mark), an even fade out.
function Parts.Faded(state: Types.TQuestsState, elapsed: () -> number, delay: number): () -> number
	return derive(function(): number
		return 1 - ScreenMotion.Shown(state.IsOpen(), elapsed(), delay)
	end)
end

-- How many quests on a board are finished and not claimed.
function Parts.ReadyCount(view: Types.TBoardView?): number
	if not view then return 0 end
	local count = 0
	for slot, id in view.Ids do
		local quest = QuestsCore.ById[id]
		if quest and not view.Claimed[slot] and (view.Progress[slot] or 0) >= quest.Goal then
			count += 1
		end
	end

	return count
end

return Parts

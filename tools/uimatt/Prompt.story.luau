-- The world prompt's plate (UI/WorldPrompt), the game's own code, over a render of the lobby's plaza, its timeline set
-- by a script as the prompt's events would set it. For rur:
--   rur-native sequence --headless --offline --rojo <lobby.project.json without its comments> \
--     --story tools/uimatt/Prompt.story.luau --viewport 1920x1080 --scale 1 --from 0 --duration 5.2 --fps 60 \
--     --controls '{"Moment": "Story"}' --dir <out>
-- Moment: Story (the whole life: in at 0.2, held at 1.4 and let go half full, held again at 2.5 to full at 3.3, gone
-- at 4.5), Rest, Enter (in at 0.2), Hold (held from 0.2), LetGo (held from 0.2, let go at 0.6), Done (full at 0.2),
-- Leave (gone at 0.2), Alone (at rest with no words under its title: GET OUT, the title in the middle), Extract (at
-- rest, the drop pod's EXTRACT over the Gems it pays), NoBonus (the same, paying none), Chest and Reroll (at rest, over their
-- Gold), Pad (at rest, the weapon pad's BUY over its Robux, with
-- Gun, a weapon's name). The plate is drawn
-- at the 1080 design size; the pictures swap to their local PNGs. Touch: drawn as on a touch screen (Pad.IsTouch), the hand where the key stands.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterPlayer = game:GetService("StarterPlayer")
local vide = require(ReplicatedStorage.Packages.vide)
local BakedLooks = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.BakedLooks)
local Icons = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Icons)
local Pad = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Pad)
local WorldPrompt = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.WorldPrompt)
local LoadoutCore = require(ReplicatedStorage.GlobalShared.Core.LoadoutCore)
local RunProductsCore = require(ReplicatedStorage.GlobalShared.Core.RunProductsCore)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)

local create = vide.create
local source = vide.source

local ROOT = "file:///home/molyi/Projects/KillAllTheMonsters/"
local BACKDROP = ROOT .. "Assets/models/Lobby/AfkWorld/preview/current_plaza.png"
local SWAPS = { [Icons.IMAGE] = `{ROOT}Assets/ui/hud/Icons.png` }
-- The icons and the baked gloss faces are group-owned and 403 offline: each page from its file.
for page, image in Icons.PICTURE_PAGES do
	SWAPS[image] = `{ROOT}Assets/ui/rendered/Pictures{page}.png`
end
for page, image in BakedLooks.Pages do
	SWAPS[image] = `{ROOT}Assets/ui/baked/BakedPage{page}.png`
end
local TITLE = "AFK WORLD"
local SUB = "EARN GEMS AND XP JUST BY BEING THERE"
local HOLD_SECONDS = 0.8
local PAD_PRICE = tostring(RunProductsCore.ROBUX.RunWeapon)

-- Each moment's script: { seconds from the start, what happens }.
local SCRIPTS = table.freeze({
	Story = { { 0.2, "Arrive" }, { 1.4, "Hold" }, { 1.8, "Release" }, { 2.5, "Hold" }, { 4.5, "Leave" } },
	Rest = { { -5, "Arrive" } },
	Enter = { { 0.2, "Arrive" } },
	Hold = { { -5, "Arrive" }, { 0.2, "Hold" } },
	LetGo = { { -5, "Arrive" }, { 0.2, "Hold" }, { 0.6, "Release" } },
	Done = { { -5, "Arrive" }, { 0.2 - HOLD_SECONDS, "Hold" } },
	Leave = { { -5, "Arrive" }, { 0.2, "Leave" } },
	Alone = { { -5, "Arrive" } },
	Extract = { { -5, "Arrive" } },
	Escape = { { -5, "Arrive" } },
	NoBonus = { { -5, "Arrive" } },
	Chest = { { -5, "Arrive" } },
	Reroll = { { -5, "Arrive" } },
	Pad = { { -5, "Arrive" } },
})
-- Each moment's words where they are not the AFK world's: { title, the line under it, its
-- picture, the picture before that line }.
local WORDS = table.freeze({
	Alone = { "GET OUT", "" },
	Extract = { "EXTRACT", "+500  +40%", EIcons.GemChest, EIcons.Gem },
	Escape = { "ESCAPE", "+500  +40%", EIcons.GemChest, EIcons.Gem },
	NoBonus = { "EXTRACT", "NO BONUS GEMS", EIcons.GemChest },
	Chest = { "OPEN", "250", EIcons.TreasureChest, EIcons.GoldCoin },
	Reroll = { "REROLL", "150", EIcons.Dice, EIcons.GoldCoin },
	Pad = { "BUY", PAD_PRICE, nil, "Robux" },
})

local function swapImages(root: Instance)
	for _, instance in root:GetDescendants() do
		if instance:IsA("ImageLabel") and SWAPS[instance.Image] then instance.Image = SWAPS[instance.Image] end
	end
end

return {
	vide = vide,
	controls = {
		Moment = {
			"Story",
			"Rest",
			"Enter",
			"Hold",
			"LetGo",
			"Done",
			"Leave",
			"Alone",
			"Extract",
			"Escape",
			"NoBonus",
			"Chest",
			"Reroll",
			"Pad",
		},
		Touch = false,
		Gun = "Minigun",
	},
	story = function(props)
		local moment = props.controls.Moment()
		Pad.IsTouch(props.controls.Touch())
		local start = os.clock()
		local now = source(start)
		local tl = WorldPrompt.Timeline(now)
		local steps = SCRIPTS[moment]
		local nextStep = 1

		-- Plays the script's steps at their own times, and goes through when the hold fills, as Triggered does.
		local function advance(t: number)
			while steps[nextStep] and start + steps[nextStep][1] <= t do
				local at, step = start + steps[nextStep][1], steps[nextStep][2]
				if step == "Hold" then
					tl.Hold(at, HOLD_SECONDS)
				else
					tl[step](at)
				end
				nextStep += 1
			end
			local heldAt = tl.HeldAt()
			if heldAt < math.huge and tl.DoneAt() == math.huge and t >= heldAt + HOLD_SECONDS then
				tl.Trigger(heldAt + HOLD_SECONDS)
			end
		end
		advance(start)

		local words = WORDS[moment]
		local title = if words then words[1] else TITLE
		local sub = if words then words[2] else SUB
		local subLead = if words then words[4] else nil
		local plate = WorldPrompt.Plate({
			Title = title,
			Sub = sub,
			SubLead = subLead,
			Key = Enum.KeyCode.F,
			PadKey = Enum.KeyCode.ButtonL3,
			Picture = if moment == "Alone" or moment == "Pad"
				then nil
				else (if words then words[3] else nil) or EIcons.Gem,
			Gun = if moment == "Pad" then source(LoadoutCore.ByName[props.controls.Gun()]) else nil,
			WordsWidth = WorldPrompt.Measure(title, sub, subLead ~= nil),
			Hold = function() end,
		}, tl)
		plate.Position = UDim2.fromScale(0.5, 0.5)

		RunService.Heartbeat:Connect(function()
			local t = os.clock()
			advance(t)
			now(t)
		end)

		local root = create("Frame")({
			Name = "Stage",
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			create("ImageLabel")({
				Name = "Backdrop",
				Size = UDim2.fromScale(1, 1),
				BackgroundTransparency = 1,
				Image = BACKDROP,
				ScaleType = Enum.ScaleType.Crop,
			}),
			create("Frame")({
				Name = "Spot",
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromOffset(960, 600),
				Size = UDim2.fromOffset(1, 1),
				BackgroundTransparency = 1,
				plate,
			}),
		})
		swapImages(root)
		return root
	end,
}

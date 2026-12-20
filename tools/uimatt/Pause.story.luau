-- The PAUSED card (PauseController's Card) over a stand-in arena.
--   rur-native render --headless --offline --rojo <game.project.json without its comments> \
--     --story tools/uimatt/Pause.story.luau --viewport 1920x1080 --scale 1 --background 40,40,60 --time 1 --dir <out>
-- Moment: Arrive (landing, its flash and ring), Sheen (the light across it), Held (settled, as a teammate sees it),
-- Host (settled, as the host sees it behind Roblox's menu), Leave (going).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local vide = require(ReplicatedStorage.Packages.vide)
local Card = require(StarterPlayer.StarterPlayerScripts.Client.Controllers.PauseController.Card)
local BakedLooks = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.BakedLooks)
local Icons = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Icons)
local Translate = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Translate)

local create = vide.create
local source = vide.source

-- Group-owned pictures 403 offline: the pause mark's atlas page and the panel's baked face from their files.
local SWAPS = {
	[Icons.Pictures.Pause.Image] = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/ui/rendered/Pictures18.png",
	[Icons.Pictures.Shard.Image] = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/ui/rendered/Pictures19.png",
	[Icons.Pictures.ShoppingBagWhite.Image] = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/ui/rendered/Pictures24.png",
	[Icons.Pictures.GearWhite.Image] = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/ui/rendered/Pictures25.png",
	[BakedLooks.Pages[1]] = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/ui/baked/BakedPage1.png",
}

local function swap(root: Instance)
	for _, instance in root:GetDescendants() do
		if instance:IsA("ImageLabel") and SWAPS[instance.Image] then instance.Image = SWAPS[instance.Image] end
	end
end

-- Seconds into the hold (or after it ended, for Leave) each moment is drawn at.
local AGES = table.freeze({
	Arrive = 0.1,
	Sheen = 0.6,
	Held = 5,
	Host = 5,
	Leave = 0.12,
})

return {
	vide = vide,
	controls = {
		Moment = { "Arrive", "Sheen", "Held", "Host", "Leave" },
	},
	story = function(props)
		local moment = props.controls.Moment()
		local t = os.clock()
		local age = AGES[moment] or 5
		local isLeaving = moment == "Leave"
		-- As the controller words it (PauseController's lineFor).
		local line = if moment == "Host"
			then Translate.T("Close the menu to play on")
			else Translate.F("{name} has the menu open", { name = "NightRaider42" })
		local isMeasured, measured = pcall(Card.Measure, line)
		if not isMeasured then warn(`[Pause.story] measure failed: {measured}`) end
		local state: Card.TState = {
			Now = source(t),
			IsHeld = source(not isLeaving),
			HeldAt = source(if isLeaving then t - 10 else t - age),
			ReleasedAt = source(if isLeaving then t - age else -math.huge),
			Line = source(line),
			TextWidth = source(if isMeasured then measured else Card.USUAL_TEXT_WIDTH),
		}
		local scale = create("UIScale")({ Scale = 1 })
		local bench = create("Frame")({
			Name = "Bench",
			Size = UDim2.fromOffset(1920, 1080),
			BackgroundColor3 = Color3.fromRGB(96, 96, 104),
			Card.Build(state, scale),
		})
		swap(bench)
		return bench
	end,
}

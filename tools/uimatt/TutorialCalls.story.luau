-- The tutorial's calls on the screen, for rur: the goal under the top bar (TutorialController/Screens.Goal: GOAL
-- over FIND BRAVO, slammed in at 0.2 s; GoalWave a wave counted and won, GoalStand the charge's last seconds, GoalHint how to shoot with its key drawn: F, or R2 on a Pad) and its three prompts (UI/Spotlight, as Utils/tutorialPrompt lights them), each
-- on the real HUD's own card (the Hud story's, mounted beside it): Decoy (THE DECOY, scene 7), Barrel (the weapon card,
-- the first wave's buy) and Cannon (the ULT card, scene 9), lit at 0.6 s, urgent from 2.2 s and taken at 3 s. Input:
-- Keyboard, Pad, Touch, or Switch (keyboard, then the pad at 1.4 s, then touch at 1.9 s). A screen's pieces are moved
-- into the story's own tree:
--   Assets/ui/tutorial_prompt/render.sh [Moment ...]
-- The waves counted (TutorialCore.COUNTS_WAVES) on the HUD's own plate with the goal under it: CountLanding (the title
-- in its letterbox, WAVE 1 under the bar, then the hand back at 4 s), CountThree (the second won, WAVE 3), CountStand (4
-- to 20 on the stand's own times, 18 s) and CountBoss (WAVE 20).
-- Before: the spotlight as it was (frozen beside the renders, mounted as ReplicatedStorage/SpotlightBefore).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local vide = require(ReplicatedStorage.Packages.vide)
local BakedLooks = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.BakedLooks)
local Icons = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Icons)
local Spotlight = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Spotlight)
local GameTitle = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.GameTitle)
local UiFade = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.UiFade)
local TutorialCore = require(ReplicatedStorage.Shared.Core.TutorialCore)
local Screens = require(StarterPlayer.StarterPlayerScripts.Client.Controllers.TutorialController.Screens)
local Pad = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Pad)
local Translate = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Translate)
local UiClock = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.UiClock)
local hudLocks = require(StarterPlayer.StarterPlayerScripts.GlobalClient.Utils.hudLocks)
local storyRun = require(StarterPlayer.StarterPlayerScripts.Client.Utils.storyRun)
local KeyImages = require(ReplicatedStorage.GlobalShared.Utils.KeyImages)
local Stories = ReplicatedStorage:WaitForChild("UiStories")
local Hud = require(Stories:WaitForChild("Hud.story")) :: any

local create = vide.create

-- As their callers light them (StationController, TutorialController).
local CALLS = {
	Decoy = {
		Card = "Ability1",
		Open = { "Ability1" },
		Accent = Color3.fromRGB(255, 120, 196),
		Word = "THROW THE DECOY",
		Key = Enum.KeyCode.Q,
		PadKey = Enum.KeyCode.ButtonX,
		IsScene = true,
	},
	Barrel = {
		Card = "Weapon",
		Open = { "Ability1", "Ability2", "Weapon" },
		Accent = Color3.fromRGB(96, 226, 120),
		Word = "BUY THE DOUBLE BARREL",
		Key = Enum.KeyCode.V,
		PadKey = Enum.KeyCode.DPadDown,
	},
	Cannon = {
		Card = "Ultimate",
		Open = { "Ability1", "Ability2", "Weapon", "Ultimate" },
		Accent = Color3.fromRGB(255, 70, 70),
		Word = "CALL THE ORBITAL CANNON",
		Key = Enum.KeyCode.G,
		PadKey = Enum.KeyCode.ButtonY,
		Clear = 78,
		IsScene = true,
	},
}
-- The Cannon's with no scene to be had: over the HUD, GOOBER's line over the Gold.
CALLS.CannonOpen = table.clone(CALLS.Cannon) :: any
CALLS.CannonOpen.IsScene = false

-- The goal through a beat, as TutorialController drives it: a wave counted, won and the next goal; the stand's charge
-- filling to its last seconds, held.
local GOALS: { [string]: { any } } = {
	Goal = {
		{
			0.2,
			function(goal)
				goal.Set("FIND BRAVO")
			end,
		},
	},
	GoalWave = {
		{
			0.2,
			function(goal)
				goal.Set("CLEAR THE WAVE 3/6")
				goal.Fill(3, 6)
			end,
		},
	},
	GoalHint = {
		{
			0.2,
			function(goal)
				goal.Set("CLEAR THE WAVE 0/6")
				goal.Fill(0, 6)
				goal.Note(Translate.T("HOLD {key} TO SHOOT"))
			end,
		},
	},
	GoalStand = {
		{
			0.2,
			function(goal)
				goal.Set("HOLD THEM OFF")
				goal.Fill(14.2, 18)
				goal.Note(Translate.F("ORBITAL CANNON CHARGING  {time}", { time = "0:04" }))
			end,
		},
	},
}
for dead = 4, 5 do
	table.insert(GOALS.GoalWave, {
		0.4 + (dead - 3) * 0.4,
		function(goal)
			goal.Set(`CLEAR THE WAVE {dead}/6`, true)
			goal.Fill(dead, 6)
		end,
	})
end
table.insert(GOALS.GoalWave, {
	1.6,
	function(goal)
		goal.Done("WAVE CLEARED", 0.95, true)
		goal.Set("BUY THE DOUBLE BARREL")
	end,
})
for tenth = 1, 34 do
	table.insert(GOALS.GoalStand, {
		0.2 + tenth / 10,
		function(goal)
			goal.Fill(math.min(14.4 + tenth / 10, 18), 18)
			local left = math.ceil(3.6 - tenth / 10)
			goal.Note(Translate.F("ORBITAL CANNON CHARGING  {time}", { time = `0:0{left}` }), left <= 3)
		end,
	})
end

-- The count's beats: { at, what happens }, `goal` as above.
local COUNTS: { [string]: { any } } = {
	CountLanding = {},
	CountThree = {
		{
			0.1,
			function(goal)
				storyRun.SetWave(2)
				goal.Set("CLEAR THE WAVE 2/3")
				goal.Fill(2, 3)
			end,
		},
		{
			0.9,
			function(goal)
				goal.Done("WAVE CLEARED", 0.95, true)
				goal.Set("CLEAR THE WAVE 0/6")
				goal.Fill(0, 6)
			end,
		},
		{
			1.85,
			function()
				storyRun.SetWave(3)
			end,
		},
	},
	CountStand = {
		{
			0,
			function(goal)
				goal.Set("HOLD THEM OFF")
				goal.Fill(0, 18)
			end,
		},
	},
	CountBoss = {
		{
			0.1,
			function(goal)
				storyRun.SetWave(19)
				goal.Set("HOLD THEM OFF")
				goal.Fill(16.4, 18)
				goal.Note(Translate.F("ORBITAL CANNON CHARGING  {time}", { time = "0:02" }), true)
			end,
		},
		{
			0.8,
			function()
				storyRun.SetWave(20)
			end,
		},
	},
}
for wave, at in TutorialCore.StandWaves do
	table.insert(COUNTS.CountStand, {
		at,
		function()
			storyRun.SetWave(wave)
		end,
	})
end
for tenth = 1, 180 do
	table.insert(COUNTS.CountStand, {
		tenth / 10,
		function(goal)
			goal.Fill(tenth / 10, 18)
			local left = math.ceil(18 - tenth / 10)
			local time = `0:{string.format("%02d", left)}`
			goal.Note(Translate.F("ORBITAL CANNON CHARGING  {time}", { time = time }), left <= 3)
		end,
	})
end
local BACKDROP = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/ui/game_title/backdrops/Dusk.png"

-- This run fetches no sounds: a cue's failed load would stop the call that plays it.
for _, root in { StarterPlayer.StarterPlayerScripts, Players.LocalPlayer:FindFirstChild("PlayerScripts") } do
	local found = root:FindFirstChild("GlobalClient")
	local utils = if found then found:FindFirstChild("Utils") else nil
	local module = if utils then utils:FindFirstChild("uiSounds") else nil
	if module then
		local uiSounds = require(module) :: any
		uiSounds.Play = function() end
		uiSounds.Reward = function() end
		uiSounds.Count = function() end
	end
end
Players.LocalPlayer:WaitForChild("PlayerGui")

-- Group-owned pictures and gloss pages 403 offline: each from its file.
local ASSETS = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/ui/"
local PAGE_IDS = {
	"85673167496481",
	"96140807370315",
	"81313763264652",
	"97937910191948",
	"136796484204697",
	"84093583395783",
	"124492245905449",
	"110939464584434",
	"71967892150721",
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
for index, id in PAGE_IDS do
	SWAPS["rbxassetid://" .. id] = `{ASSETS}rendered/Pictures{index}.png`
end
for page, image in BakedLooks.Pages do
	SWAPS[image] = `{ASSETS}baked/BakedPage{page}.png`
end

local PAD_ART = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/ui/keys/art/"
-- The pad's glyphs, as the Hud story swaps them.
for _, keyCode in { Enum.KeyCode.ButtonX, Enum.KeyCode.ButtonY, Enum.KeyCode.ButtonR2, Enum.KeyCode.DPadDown } do
	SWAPS[KeyImages.GetForPad(keyCode)] = `{PAD_ART}{keyCode.Name}.png`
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

-- A ScreenGui's pieces laid over the stage, in its px (rur draws the story's own tree only).
local function moveOver(stage: Frame, name: string)
	local gui = Players.LocalPlayer:WaitForChild("PlayerGui"):WaitForChild(name) :: ScreenGui
	local overlay = Instance.new("Frame")
	overlay.Name = name
	overlay.Size = UDim2.fromScale(1, 1)
	overlay.BackgroundTransparency = 1
	overlay.ZIndex = 50
	overlay.Parent = stage
	for _, child in gui:GetChildren() do
		child.Parent = overlay
	end
	gui.ChildAdded:Connect(function(child)
		child.Parent = overlay
	end)
end

return {
	vide = vide,
	controls = {
		Flat = { "None", "Black", "White" },
		Moment = {
			"Goal",
			"GoalWave",
			"GoalStand",
			"GoalHint",
			"Decoy",
			"Barrel",
			"Cannon",
			"CannonOpen",
			"CountLanding",
			"CountThree",
			"CountStand",
			"CountBoss",
		},
		Input = { "Keyboard", "Pad", "Touch", "Switch" },
		Before = false,
	},
	story = function(props)
		local moment = props.controls.Moment()
		local stage = create("Frame")({
			Name = "Stage",
			Size = UDim2.fromScale(1, 1),
			BackgroundColor3 = Color3.fromRGB(46, 58, 74),
			create("Frame")({
				Name = "Floor",
				Position = UDim2.fromScale(0, 0.55),
				Size = UDim2.fromScale(1, 0.45),
				BackgroundColor3 = Color3.fromRGB(92, 84, 70),
				BorderSizePixel = 0,
			}),
		})
		swapAll(stage)

		if string.sub(moment, 1, 4) == "Goal" then
			local isBefore = props.controls.Before()
			local screens = if isBefore
				then require(ReplicatedStorage:WaitForChild("ScreensBefore")) :: any
				else Screens
			Pad.IsActive(props.controls.Input() == "Pad")
			Pad.IsTouch(props.controls.Input() == "Touch")
			local goal = screens.Goal(vide.source(Enum.KeyCode.F), vide.source(Enum.KeyCode.ButtonR2))
			if isBefore then
				-- The goal as it was: a slam on every count, no bar, and what came next written over a goal done at once.
				local plain = goal
				goal = table.clone(plain)
				goal.Set = function(text: string?)
					plain.Set(text)
				end
				goal.Fill = function() end
				goal.Done = plain.Set
			end
			moveOver(stage, "TutorialGoal")
			for _, beat in GOALS[moment] do
				task.delay(beat[1], function()
					beat[2](goal)
				end)
			end
			return stage
		end

		local count = COUNTS[moment]
		local call = if count
			then { Card = "", Open = if moment == "CountLanding" then {} else { "Ability1", "Ability2" } }
			else CALLS[moment]
		local input = props.controls.Input()
		local controls = table.clone(props.controls)
		for name, value in
			{ Moment = "", Phase = "Fighting", Touch = input == "Touch", Pad = input == "Pad", Goober = true }
		do
			controls[name] = function()
				return value
			end
		end
		for _, name in { "FirstPerson", "Debug", "Downed" } do
			controls[name] = function()
				return false
			end
		end
		-- As the story has the HUD then: no waves, only what it has taught.
		storyRun.IsOn(true)
		hudLocks.LockAll()
		for _, name in call.Open do
			hudLocks.Open(name, UiClock.Now() - 10)
		end
		local hud = Hud.story({ controls = controls })
		hud.Parent = stage
		if input == "Switch" then
			task.delay(1.4, Pad.IsActive, true)
			task.delay(1.9, function()
				Pad.IsActive(false)
				Pad.IsTouch(true)
			end)
		end

		if count then
			-- What a story's HUD has none of, and what no scene here shows.
			-- (His health bar is over his head in a match, in the UI's own fade, so out in the landing: UI/Overhead.)
			for _, name in { "Floor", "Dialogue", "Boss", "Hotbar", "Items", "Health", "PlayerBar" } do
				for _, item in stage:GetDescendants() do
					if item.Name == name and item:IsA("GuiObject") then item.Visible = false end
				end
			end
			-- Over black and over white, for a film to lay it over a scene (Assets/ui/tutorial_waves/film.sh).
			local flat = props.controls.Flat()
			create(if flat == "None" then "ImageLabel" else "Frame")({
				Size = UDim2.fromScale(1, 1),
				BackgroundColor3 = if flat == "White" then Color3.new(1, 1, 1) else Color3.new(),
				BorderSizePixel = 0,
				[if flat == "None" then "Image" else "Name"] = if flat == "None" then BACKDROP else "Flat",
				ZIndex = 0,
				Parent = stage,
			})
			local goal = Screens.Goal(vide.source(Enum.KeyCode.F), vide.source(Enum.KeyCode.ButtonR2))
			moveOver(stage, "TutorialGoal")
			for _, beat in count do
				task.delay(beat[1], beat[2], goal)
			end
			if moment ~= "CountLanding" then return stage end
			-- As StationController has it: the scene's bars and title over the HUD, its plate alone kept up.
			UiFade.SetHidden(true)
			UiFade.SetKept(true)
			local bars = {}
			for _, foot in { 0, 1 } do
				bars[foot] = create("Frame")({
					AnchorPoint = Vector2.new(0, foot),
					Position = UDim2.fromScale(0, foot),
					Size = UDim2.fromScale(1, 0.1),
					BackgroundColor3 = Color3.new(),
					BorderSizePixel = 0,
					ZIndex = 45,
					Parent = stage,
				})
			end
			local title = GameTitle.new(46, nil, TutorialCore.WAVES)
			title.Root.Parent = stage
			local start = UiClock.Now()
			local isCalled = false
			UiClock.Wake(function(now: number): boolean
				local age = now - start - 0.3
				title.Step(age, if age > 1.77 then age - 1.77 else nil)
				if age >= 2.07 and not isCalled then
					isCalled = true
					storyRun.SetWave(1)
				end
				local out = math.clamp((age - 3.7) / 0.8, 0, 1)
				if out > 0 then UiFade.SetHidden(false) end
				bars[0].Position = UDim2.fromScale(0, -0.1 * out)
				bars[1].Position = UDim2.fromScale(0, 1 + 0.1 * out)
				return out < 1
			end)
			return stage
		end

		local card
		for _, item in hud:GetDescendants() do
			if item:IsA("GuiButton") and item.Name == call.Card then card = item end
		end
		local before = if props.controls.Before() then ReplicatedStorage:WaitForChild("SpotlightBefore") else nil
		if call.IsScene then
			-- A scene has the HUD down but the abilities column's kept pieces, its line in the letterbox's foot.
			local line = hud:FindFirstChild("Dialogue") :: Frame
			line.Position = UDim2.fromOffset(0, 282)
			line.ZIndex = 60
			line.Parent = stage
			local node: Instance = card
			while node ~= hud do
				for _, piece in (node.Parent :: Instance):GetChildren() do
					local isKept = piece == node
						or string.find("Title Ability1 Ability2 Ultimate Charge", piece.Name, 1, true)
					if piece:IsA("GuiObject") and not isKept then piece.Visible = false end
				end
				node = node.Parent :: Instance
			end
			for _, foot in { 0, 1 } do
				create("Frame")({
					AnchorPoint = Vector2.new(0, foot),
					Position = UDim2.fromScale(0, foot),
					Size = UDim2.fromScale(1, 0.1),
					BackgroundColor3 = Color3.new(),
					BorderSizePixel = 0,
					ZIndex = 45,
					Parent = stage,
				})
			end
		end
		local spotlight = if before then (require(before) :: any).New(52) else Spotlight.New(52)
		moveOver(stage, "Spotlight")
		task.delay(0.6, function()
			if before then
				spotlight.Focus(card, call.Accent, call.Word)
			else
				spotlight.Focus(card, call.Accent, {
					Word = call.Word,
					Key = function()
						return call.Key
					end,
					PadKey = function()
						return call.PadKey
					end,
					Clear = call.Clear,
					Press = function() end,
				})
			end
			for _, item in stage:GetDescendants() do
				if item:IsA("GuiObject") and item.Name == "GooberPortrait" then spotlight.SetLineFrom(item) end
			end
		end)
		task.delay(2.2, spotlight.SetUrgent, true)
		task.delay(3, spotlight.Clear)
		return stage
	end,
}

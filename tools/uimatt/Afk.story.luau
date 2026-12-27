-- The AFK world's panel (AfkController/Panel) and the keeper's prompt plate (UI/WorldPrompt) with a fixed state,
-- for rur:
--   rur-native render --headless --offline --rojo <lobby.project.json without its comments> \
--     --story tools/uimatt/Afk.story.luau --viewport 1920x1080 --scale 1 --background 40,40,60 --time 2 \
--     --controls '{"Moment": "Rest"}' --dir <out>
-- Moment: Rest (12 minutes in, 24 Gems and 6% paid), Enter (the HUD sliding in at 0.2 s), Payout (an interval paying
-- at 0.2 s: the bar's flash, the sweep, the ring, the lifted figures, the Gems flying to a stand-in of the HUD's
-- counter, each landing ticking the chip), Idle (the line under the panel: the move coming), Failed (a move refused),
-- Covered (a lobby screen opening at 0.2 s: the panel steps aside), Prompt (the keeper's plate growing in at 0.2 s),
-- Hold (the plate held from 0.2 s, full 0.8 s later).
-- For `rur-native sequence`. The rendered pictures swap to their local PNGs.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterPlayer = game:GetService("StarterPlayer")
local vide = require(ReplicatedStorage.Packages.vide)
local Icons = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Icons)
local Motion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Motion)
local GemPayout = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.GemPayout)
local Panel = require(StarterPlayer.StarterPlayerScripts.Client.Controllers.AfkController.Panel)
local WorldPrompt = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.WorldPrompt)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)

local source = vide.source
local create = vide.create

local ROOT = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/ui/"
local SWAPS = {
	[Icons.Pictures.Gem.Image] = ROOT .. "rendered/Pictures1.png",
	[Icons.Pictures.Potion.Image] = ROOT .. "rendered/Pictures2.png",
	[Icons.Pictures.Pointer.Image] = ROOT .. "rendered/Pictures3.png",
	[Icons.Pictures.UpArrow.Image] = ROOT .. "rendered/Pictures4.png",
	[Icons.Pictures.SurvivorVest.Image] = ROOT .. "rendered/Pictures5.png",
	[Icons.Pictures.BossSigil.Image] = ROOT .. "rendered/Pictures6.png",
	[Icons.Pictures.PassiveDoom.Image] = ROOT .. "rendered/Pictures7.png",
	[Icons.Pictures.AuraLichWhite.Image] = ROOT .. "rendered/Pictures8.png",
	[Icons.Pictures.WaveTally.Image] = ROOT .. "rendered/Pictures9.png",
	[Icons.Pictures.MeteorCrystal.Image] = ROOT .. "rendered/Pictures10.png",
	[Icons.Pictures.RelicGolemPebble.Image] = ROOT .. "rendered/Pictures11.png",
	[Icons.Pictures.RelicHuntersTally.Image] = ROOT .. "rendered/Pictures12.png",
	[Icons.Pictures.WeaponBoombox.Image] = ROOT .. "rendered/Pictures13.png",
	[Icons.Pictures.WeaponLaserCannon.Image] = ROOT .. "rendered/Pictures14.png",
	[Icons.Pictures.WeaponUmp45.Image] = ROOT .. "rendered/Pictures15.png",
	[Icons.Pictures.PassiveSceneStoneHeart.Image] = ROOT .. "rendered/Pictures16.png",
	[Icons.Pictures.EnemySlammerSilhouette.Image] = ROOT .. "rendered/Pictures17.png",
	[Icons.Pictures.LookWitchHat.Image] = ROOT .. "rendered/Pictures18.png",
	[Icons.Pictures.Shard.Image] = ROOT .. "rendered/Pictures19.png",
	[Icons.Pictures.ShoppingBagWhite.Image] = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/ui/rendered/Pictures24.png",
	[Icons.Pictures.GearWhite.Image] = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/ui/rendered/Pictures25.png",
	[Icons.IMAGE] = ROOT .. "hud/Icons.png",
	[Icons.PANEL_TEXTURE] = ROOT .. "hud/PanelTexture.png",
}
-- Every rendered picture page by its number (the lettered pictures' baked under-layers are on the late ones).
for index, image in Icons.PICTURE_PAGES do
	SWAPS[image] = `file:///home/molyi/Projects/KillAllTheMonsters/Assets/ui/rendered/Pictures{index}.png`
end
local MOMENT_AT = 0.2
local TOP_INSET = 58
-- Where the HUD's top row ends (Hud.TOP_ROW_BOTTOM), and its Gems counter's glyph, in the 1080 design.
local TOP_ROW_BOTTOM = 90
local GEMS_GLYPH = Vector2.new(1060, 50)

local function swapImages(root: Instance)
	local function swap(instance: Instance)
		if not (instance:IsA("ImageLabel") or instance:IsA("ImageButton")) then return end
		local image = instance :: ImageLabel
		local function apply()
			local path = SWAPS[image.Image]
			if path then image.Image = path end
		end
		apply()
		image:GetPropertyChangedSignal("Image"):Connect(apply)
	end

	for _, instance in root:GetDescendants() do
		swap(instance)
	end
	root.DescendantAdded:Connect(swap)
end

return {
	vide = vide,
	controls = {
		Moment = { "Rest", "Enter", "Payout", "Idle", "Failed", "Covered", "Prompt", "Hold" },
	},
	story = function(props)
		local moment = props.controls.Moment()
		local start = os.clock()
		local at = start + MOMENT_AT
		local clock = source(start)
		local enteredAt = if moment == "Enter" then at else start - 5
		local isCovered = source(false)
		local coveredAt = source(-math.huge)
		local heldGems = source(0)

		local state = {
			Now = clock,
			Scale = source(1),
			IsLive = source(true),
			Clock = clock,
			Seconds = source(12 * 60 + 41),
			SecondsAt = source(start),
			Gems = source(24),
			Xp = source(6),
			Snacks = source(1),
			SnackAt = source(-math.huge),
			NextAt = source(start + (if moment == "Payout" then MOMENT_AT else 23)),
			Interval = source(60),
			GemsPer = source(2),
			XpPer = source(0.5),
			Fill = source(0),
			PaidAt = source(-math.huge),
			PaidGems = source(0),
			PaidXp = source(0),
			LandedAt = source(-math.huge),
			Status = source(""),
			StatusKind = source("Warn"),
			StatusAt = source(-math.huge),
		}
		local host = {
			IsCovered = isCovered,
			Away = function(delay)
				return function()
					local now = clock()
					local away = 1 - Motion.Decelerate(Motion.Progress(now, enteredAt, 0.5, delay))
					if isCovered() then
						away = math.max(away, Motion.Accelerate(Motion.Progress(now, coveredAt(), 0.24, delay * 0.3)))
					end
					return away
				end
			end,
			Landing = function(delay)
				return function()
					return Motion.Progress(clock(), enteredAt, 0.6, delay + 0.5 - 0.12)
				end
			end,
			TopRowBottom = TOP_ROW_BOTTOM,
		}
		local held = {
			Gems = heldGems,
			Xp = function()
				return 0
			end,
		}

		local root = create("Frame")({
			Name = "Stage",
			BackgroundTransparency = 1,
			Size = UDim2.fromScale(1, 1),
			create("Frame")({
				Name = "TopBar",
				Size = UDim2.new(1, 0, 0, TOP_INSET),
				BackgroundColor3 = Color3.fromRGB(30, 30, 44),
				BorderSizePixel = 0,
			}),
			-- A stand-in for the HUD's Gems counter, where the pieces land.
			create("Frame")({
				Name = "Counter",
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromOffset(GEMS_GLYPH.X + 110, GEMS_GLYPH.Y),
				Size = UDim2.fromOffset(300, 80),
				BackgroundColor3 = Color3.fromRGB(255, 180, 40),
				BorderSizePixel = 0,
			}),
		})

		local gui, gemsGlyph = Panel.Build(state :: any, host, held, { Leave = function() end })
		local panelRoot = gui:FindFirstChild("Root") :: Frame
		panelRoot.Parent = root
		local payout = GemPayout.Build(state.Scale, function()
			return GEMS_GLYPH
		end)
		payout.Layer.Parent = root

		-- The keeper's plate, on a timeline of its own: in at the moment (Prompt), long up (Rest), or held from the
		-- moment to full 0.8 s later (Hold).
		local promptTimeline = WorldPrompt.Timeline(clock)
		promptTimeline.Arrive(if moment == "Prompt" then at else start - 5)
		if moment == "Prompt" or moment == "Rest" or moment == "Hold" then
			local plate = WorldPrompt.Plate({
				Title = "AFK WORLD",
				Sub = "EARN GEMS AND XP JUST BY BEING THERE",
				Key = Enum.KeyCode.E,
				PadKey = Enum.KeyCode.ButtonX,
				Picture = EIcons.Gem,
				WordsWidth = WorldPrompt.Measure("AFK WORLD", "EARN GEMS AND XP JUST BY BEING THERE"),
				Hold = function() end,
			}, promptTimeline)
			plate.Position = UDim2.fromOffset(960, 620)
			plate.Parent = root
		end

		local isStepped = moment == "Rest" or moment == "Enter" or moment == "Prompt"
		local burstAt = math.huge
		if moment == "Idle" then
			state.Status("IDLE: MOVING YOU TO A NEW SERVER IN 0:42")
			state.StatusAt(start - 5)
		elseif moment == "Failed" then
			state.Status("COULDN'T MOVE YOU, TRYING AGAIN SOON")
			state.StatusKind("Bad")
			state.StatusAt(start - 5)
		end

		RunService.Heartbeat:Connect(function()
			local now = os.clock()
			clock(now)
			local share = 1 - math.clamp((state.NextAt() - now) / state.Interval(), 0, 1)
			local fill = math.round(Panel.BAR_WIDTH * share)
			if fill ~= state.Fill() then state.Fill(fill) end
			if not isStepped and now >= at then
				isStepped = true
				if moment == "Hold" then
					promptTimeline.Hold(now, 0.8)
				elseif moment == "Payout" then
					state.PaidAt(now)
					state.PaidGems(2)
					state.PaidXp(0.5)
					state.Gems(26)
					state.Xp(6.5)
					state.NextAt(now + 60)
					heldGems(2)
					burstAt = now + 0.18
				elseif moment == "Covered" then
					isCovered(true)
					coveredAt(now)
				end
			end
			if
				promptTimeline.HeldAt() < math.huge
				and promptTimeline.DoneAt() == math.huge
				and now >= promptTimeline.HeldAt() + 0.8
			then
				promptTimeline.Trigger(promptTimeline.HeldAt() + 0.8)
			end
			if now >= burstAt then
				burstAt = math.huge
				payout.Burst(gemsGlyph.AbsolutePosition + gemsGlyph.AbsoluteSize / 2, heldGems(), now, function(owed)
					heldGems(owed)
					state.LandedAt(os.clock())
				end)
			end
			payout.Step(now)
		end)

		swapImages(root)
		return root
	end,
}

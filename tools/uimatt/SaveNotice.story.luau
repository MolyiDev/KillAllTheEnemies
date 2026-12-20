-- The notice that a player's save was repaired (SaveNoticeController/SaveNoticeUI), for rur:
--   rur-native render --headless --offline --rojo <lobby.project.json without its comments> \
--     --story tools/uimatt/SaveNotice.story.luau --viewport 1920x1080 --scale 1 --background 14,14,34 --time 2 \
--     --controls '{"Moment":"Rest"}' --dir <out>
-- Moment: Rest (open, settled by --time 1.5), Held (held from 0.8 s: half full at 1.4 s, through at 2 s, gone by 2.6 s),
-- Let (held from 0.8 s, let go at 1.3 s: it drains back), for `rur-native sequence` too.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterPlayer = game:GetService("StarterPlayer")
local vide = require(ReplicatedStorage.Packages.vide)
local BakedLooks = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.BakedLooks)
local HoldButton = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.HoldButton)
local Icons = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Icons)
local SaveNoticeUI =
	require(StarterPlayer.StarterPlayerScripts.GlobalClient.Controllers.SaveNoticeController.SaveNoticeUI)

local source, create = vide.source, vide.create
local ROOT = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/ui/"
local SWAPS = {}
local PAGES = { Gem = 1, Potion = 2, Warning = 3, UpArrow = 4, SurvivorVest = 5 }
for name, page in PAGES do
	SWAPS[Icons.Pictures[name].Image] = `{ROOT}rendered/Pictures{page}.png`
end
for page, image in BakedLooks.Pages do
	SWAPS[image] = `{ROOT}baked/BakedPage{page}.png`
end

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
		Moment = { "Rest", "Held", "Let" },
	},
	story = function(props)
		local moment = props.controls.Moment()
		local start = os.clock()
		local isOpen = source(true)
		local toggledAt = source(start)
		local holdAt = if moment == "Rest" then math.huge else start + 0.8
		local letAt = if moment == "Let" then start + 1.3 else math.huge
		local state
		state = {
			Scale = source(1),
			Now = source(start),
			IsOpen = isOpen,
			ToggledAt = toggledAt,
			Hold = HoldButton.Clock({
				Seconds = 1.2,
				DrainSeconds = 0.35,
				Ticks = 6,
				CanHold = function(): boolean
					return isOpen()
				end,
				OnDone = function()
					task.delay(0.3, function()
						isOpen(false)
						toggledAt(os.clock())
					end)
				end,
			}),
		}
		local root = create("Frame")({
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			SaveNoticeUI.Build(state),
		})
		swapImages(root)
		local last = start
		local connection = RunService.Heartbeat:Connect(function()
			local clock = os.clock()
			if clock >= holdAt and clock < letAt then state.Hold.Hold(true) end
			if clock >= letAt then state.Hold.Hold(false) end
			state.Now(clock)
			state.Hold.Step(clock, clock - last)
			last = clock
		end)
		vide.cleanup(function()
			connection:Disconnect()
		end)
		return root
	end,
}

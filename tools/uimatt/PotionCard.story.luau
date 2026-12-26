-- The card that tells the potions taken (Game MutationController/PotionCard), told as MutationController tells it, for rur:
--   python3 Assets/ui/potions_taken/mock.py card at|film <Moment> [screen=phone] <seconds ...>
-- Moments: Three, Two, One (as a match starts), Stall (the trader's, drunk in the world already), Mythic (its two matches' worth of
-- light), Every (each potion there is, one after another, for its opened pictures and its longest words) and Cut (a weapon bought
-- 1.2 s in: it leaves at once). What it plays is printed as CUE lines, which mock.py lays on the film.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
if not ReplicatedStorage:FindFirstChild("JABBY_REMOTES") then
	local folder = Instance.new("Folder")
	folder.Name = "JABBY_REMOTES"
	for _, name in
		{
			"server_registered",
			"ping",
			"client_registered",
			"update_server_data",
			"send_mouse_pointer",
			"send_mouse_entity",
			"validate_query",
			"validate_result",
			"replicate_query",
			"disconnect_query",
			"advance_query_page",
			"pause_query",
			"refresh_query",
			"update_query_result",
			"count_total_entities",
			"initiate_replicate_scheduler",
			"disconnect_replicate_scheduler",
			"scheduler_system_update_static",
			"append_frame_system",
			"scheduler_pause",
			"validate_entity_component",
			"validate_entity_component_result",
			"inspect_entity",
			"delete_entity",
			"stop_inspect_entity",
			"update_entity",
			"inspect_entity_settings_update",
			"inspect_entity_update",
			"create_watch",
			"remove_watch",
			"request_watch_data",
			"update_watch_data",
			"start_record_watch",
			"stop_watch",
			"clear_watch",
			"connect_to_watch",
			"disconnect_watch",
			"update_watch_overview",
		}
	do
		local remote = Instance.new("RemoteEvent")
		remote.Name = name
		local actor = Instance.new("BindableEvent")
		actor.Name = "actor"
		actor.Parent = remote
		local peer = Instance.new("RemoteEvent")
		peer.Name = "peer"
		peer.Parent = remote
		remote.Parent = folder
	end
	folder.Parent = ReplicatedStorage
end
local vide = require(ReplicatedStorage.Packages.vide)
local UI = StarterPlayer.StarterPlayerScripts.GlobalClient.UI
local PotionCard = require(StarterPlayer.StarterPlayerScripts.Client.Controllers.MutationController.PotionCard)
local BakedLooks = require(UI.BakedLooks)
local Icons = require(UI.Icons)
local UiClock = require(UI.UiClock)
local uiSounds = require(StarterPlayer.StarterPlayerScripts.GlobalClient.Utils.uiSounds)
local DataCore = require(ReplicatedStorage.GlobalShared.Core.DataCore)
local SoundsCore = require(ReplicatedStorage.GlobalShared.Core.SoundsCore) :: any
local EPotionsIds = require(ReplicatedStorage.Types.Enums.Data.EPotionsIds)
local ERarities = require(ReplicatedStorage.Types.Enums.ERarities)

local source, create, derive = vide.source, vide.create, vide.derive
local ASSETS = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/ui/"
local swaps = {
	[Icons.IMAGE] = ASSETS .. "hud/Icons.png",
	[Icons.PANEL_TEXTURE] = ASSETS .. "hud/PanelTexture.png",
	[Icons.SHOWCASE] = ASSETS .. "hud/Showcase.png",
}
for page, image in BakedLooks.Pages do
	swaps[image] = `{ASSETS}baked/BakedPage{page}.png`
end
for page, image in Icons.PICTURE_PAGES do
	swaps[image] = `{ASSETS}rendered/Pictures{page}.png`
end
local function swapImages(root: Instance)
	local function swap(instance: Instance)
		if not (instance:IsA("ImageLabel") or instance:IsA("ImageButton")) then return end
		local function fix()
			local path = swaps[instance.Image]
			if path then instance.Image = path end
		end
		fix()
		instance:GetPropertyChangedSignal("Image"):Connect(fix)
	end
	for _, instance in root:GetDescendants() do
		swap(instance)
	end
	root.DescendantAdded:Connect(swap)
end

local GOLD = { Recipe = EPotionsIds.GoldenPulse, Rarity = ERarities.Rare }
local IRON = { Recipe = EPotionsIds.IronHide, Rarity = ERarities.Epic }
local BITE = { Recipe = EPotionsIds.VampiresKiss, Rarity = ERarities.Legendary }
local EVERY = {}
for index, potion in DataCore.Potions.All do
	EVERY[index] = { Recipe = potion.Id, Rarity = (index - 1) % 6 + 1 }
end
local LISTS = {
	Three = { IRON, BITE, GOLD },
	Two = { GOLD, IRON },
	One = { { Recipe = EPotionsIds.Juggernaut, Rarity = ERarities.Epic } },
	Stall = { { Recipe = EPotionsIds.Juggernaut, Rarity = ERarities.Common } },
	Mythic = { { Recipe = EPotionsIds.VaultGuard, Rarity = ERarities.Mythic } },
	Every = EVERY,
	Cut = { GOLD },
}
local CARD_AT = 0.35
local CUT_AT = CARD_AT + 1.2

return {
	vide = vide,
	controls = { Moment = { "Three", "Two", "One", "Stall", "Mythic", "Every", "Cut" }, Phone = false },
	story = function(props)
		local moment = props.controls.Moment()
		local isStall = moment == "Stall"
		local raw = source(0)
		local start = UiClock.Now()
		UiClock.Motion(raw)(start + 80)
		local clock = derive(function(): number
			return math.max(raw() - start, 0)
		end)
		SoundsCore.PlayUINamed = function(group: string, name: string, speed: number?, scale: number?)
			local path = if group == "Stall"
				then `Stall/{name}/Stall_{name}_1`
				else `{string.gsub(group, "%.", "/")}/{name}`
			local db = if scale then 20 * math.log10(scale) else 0
			print(`CUE|{string.format("%.4f", clock())}|{path}|{speed or 1}|{db}`)
		end

		local plan = PotionCard.Plan({
			List = LISTS[moment],
			Lasts = if isStall then "UNTIL GOOBER COMES BACK" else "ALL MATCH",
			IsFromHand = isStall,
		}, 1)
		local powers = {}
		for index, step in plan.Steps do
			powers[index] = string.format("%.2f", step.Power + CARD_AT)
		end
		print(`PLAN {moment} leaves {plan.LeaveAt}, struck at {table.concat(powers, " ")}`)
		local score = uiSounds.NewScore()
		PotionCard.AddSounds(score, plan, CARD_AT)
		local leaveAt = source(plan.LeaveAt)
		vide.effect(function()
			local now = clock()
			vide.untrack(function()
				if moment == "Cut" and now >= CUT_AT and leaveAt() == plan.LeaveAt then
					leaveAt(now - CARD_AT)
					score.Clear()
				end
				score.Step(now)
			end)
		end)
		local stage = create("Frame")({
			Name = "Stage",
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			create("ImageLabel")({
				Name = "Backdrop",
				Size = UDim2.fromScale(1, 1),
				Image = `{ASSETS}potions_taken/backdrop/{if isStall
					then "stall"
					elseif props.controls.Phone() then "phone"
					else "pc"}.png`,
				ZIndex = 0,
			}),
			PotionCard.Build({
				Clock = clock,
				At = function()
					return CARD_AT
				end,
				Plan = function()
					return plan
				end,
				LeaveAt = leaveAt,
				-- Where MutationController puts it: over the Gold counter.
				Bottom = function()
					return 280 + 18 + 18
				end,
			}),
		})
		swapImages(stage)
		return stage
	end,
}

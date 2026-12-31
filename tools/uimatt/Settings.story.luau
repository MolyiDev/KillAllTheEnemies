-- The settings screen with a fixed state, for rur to render beside the designer's Settings renders
-- (Assets/ui/UIMatt/renders/07_Settings.png and 08_Settings_Reset_Confirm.png, the same renderer and background):
--   rur-native render --headless --offline --rojo <game.project.json without its comments> \
--     --story tools/uimatt/Settings.story.luau --viewport 1920x1080 --scale 1 --background 40,40,60 --time 1.5 \
--     --controls '{"Moment": "Rest"}' --dir <out>
-- Moment: Rest (everything landed, his values), Confirm (his reset confirm over it), Defaults (nothing changed, so
-- nothing to reset), Scrolled (the scroll at its end), Open (the screen going up, 0.2 s in), Ask (the confirm coming
-- forward), ResetAll (the confirm accepted: every row going home), Toggle (a switch turned on), Scroll (the scroll
-- running from its top to its end from 0.2 s), Controls (scrolled to the key bindings, two changed from their default and
-- one slot emptied), Listen (the same, a slot waiting for a key), Pad (the controller's list, scrolled further, ABILITY 2
-- waiting for a button), Staff (scrolled to INTERFACE, the staff's MEGA DEBUG on), for `rur-native sequence`. Reach:
-- the px at the top kept free, the lobby's Gems row at 1080 (73) or a bare Roblox top bar (58).
-- rur reads the project file as plain JSON, so strip its comments into a copy first. The group-owned images 403
-- offline, so they are swapped for the local PNGs they were made from.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterPlayer = game:GetService("StarterPlayer")
local vide = require(ReplicatedStorage.Packages.vide)
local BakedLooks = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.BakedLooks)
local Icons = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Icons)
local KeybindsCore = require(ReplicatedStorage.GlobalShared.Core.KeybindsCore)
local SettingsCore = require(ReplicatedStorage.GlobalShared.Core.SettingsCore)
local ESettings = require(ReplicatedStorage.Types.Enums.ESettings)
local KeyImages = require(ReplicatedStorage.GlobalShared.Utils.KeyImages)
local SettingsUI = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.SettingsUI)

local source = vide.source
local create = vide.create

local ROOT = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/ui/hud/"
local SWAPS = {
	[Icons.Pictures.Gem.Image] = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/ui/rendered/Pictures1.png",
	[Icons.Pictures.Potion.Image] = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/ui/rendered/Pictures2.png",
	[Icons.Pictures.Pointer.Image] = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/ui/rendered/Pictures3.png",
	[Icons.Pictures.UpArrow.Image] = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/ui/rendered/Pictures4.png",
	[Icons.Pictures.SurvivorVest.Image] = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/ui/rendered/Pictures5.png",
	[Icons.Pictures.BossSigil.Image] = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/ui/rendered/Pictures6.png",
	[Icons.Pictures.PassiveDoom.Image] = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/ui/rendered/Pictures7.png",
	[Icons.Pictures.AuraLichWhite.Image] = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/ui/rendered/Pictures8.png",
	[Icons.Pictures.WaveTally.Image] = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/ui/rendered/Pictures9.png",
	[Icons.Pictures.MeteorCrystal.Image] = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/ui/rendered/Pictures10.png",
	[Icons.Pictures.RelicGolemPebble.Image] = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/ui/rendered/Pictures11.png",
	[Icons.Pictures.RelicHuntersTally.Image] = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/ui/rendered/Pictures12.png",
	[Icons.Pictures.WeaponBoombox.Image] = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/ui/rendered/Pictures13.png",
	[Icons.Pictures.WeaponLaserCannon.Image] = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/ui/rendered/Pictures14.png",
	[Icons.Pictures.WeaponUmp45.Image] = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/ui/rendered/Pictures15.png",
	[Icons.Pictures.PassiveSceneStoneHeart.Image] = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/ui/rendered/Pictures16.png",
	[Icons.Pictures.EnemySlammerSilhouette.Image] = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/ui/rendered/Pictures17.png",
	[Icons.Pictures.LookWitchHat.Image] = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/ui/rendered/Pictures18.png",
	[Icons.Pictures.Shard.Image] = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/ui/rendered/Pictures19.png",
	[Icons.Pictures.ShoppingBagWhite.Image] = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/ui/rendered/Pictures24.png",
	[Icons.Pictures.GearWhite.Image] = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/ui/rendered/Pictures25.png",
	[Icons.IMAGE] = ROOT .. "Icons.png",
	[Icons.PANEL_TEXTURE] = ROOT .. "PanelTexture.png",
}
-- The baked gloss faces' page, or every baked card draws as its glow alone (UI.md, "Baked faces").
SWAPS[BakedLooks.Pages[1]] = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/ui/baked/BakedPage1.png"
-- The pad's buttons' pictures, from the art they were uploaded from (a keyboard's key is drawn as a cap, no picture).
local PAD_ART = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/ui/keys/art/"
for _, keyCode in Enum.KeyCode:GetEnumItems() do
	local pad = KeyImages.GetForPad(keyCode)
	if pad ~= "" and not SWAPS[pad] then SWAPS[pad] = PAD_ART .. keyCode.Name .. ".png" end
end
local MOMENT_AT = 0.2

local function swapImages(root: Instance)
	local function swap(instance: Instance)
		if instance:IsA("ImageLabel") or instance:IsA("ImageButton") then
			local path = SWAPS[instance.Image]
			if path then instance.Image = path end
		end
	end

	for _, instance in root:GetDescendants() do
		swap(instance)
	end
	root.DescendantAdded:Connect(swap)
end

local function noop() end

return {
	vide = vide,
	controls = {
		Moment = {
			"Rest",
			"Confirm",
			"Defaults",
			"Scrolled",
			"Open",
			"Ask",
			"ResetAll",
			"Toggle",
			"Scroll",
			"Controls",
			"Listen",
			"Pad",
			"Staff",
		},
		Reach = 73,
	},
	story = function(props)
		local moment = props.controls.Moment()
		local at = os.clock() + MOMENT_AT
		local isDefault = moment == "Defaults"
		local isMoving = moment == "Open"
			or moment == "Listen"
			or moment == "Pad"
			or moment == "Ask"
			or moment == "ResetAll"
			or moment == "Toggle"
			or moment == "Scroll"

		local function volume(id: number, text: string, value: number)
			return {
				Id = id,
				Label = text,
				Section = 1,
				Default = 100,
				Min = 0,
				Max = 100,
				Value = source(if isDefault then 100 else value),
				IsDragging = source(false),
				ResetAt = source(-math.huge),
			}
		end
		local view = SettingsCore.Sliders[ESettings.FieldOfView]
		local fieldOfView = {
			Id = view.Id,
			Label = "FIELD OF VIEW",
			Description = "Higher shows more around you",
			Section = 2,
			Default = view.Default,
			Min = view.Min,
			Max = view.Max,
			Value = source(if isDefault then view.Default else 85),
			IsDragging = source(false),
			ResetAt = source(-math.huge),
		}
		local function toggle(
			id: number,
			section: number,
			text: string,
			description: string,
			isOn: boolean,
			default: boolean?
		)
			return {
				Id = id,
				Section = section,
				Label = text,
				Description = description,
				Default = default == true,
				IsOn = source(if isDefault then default == true else isOn),
				ChangedAt = source(-math.huge),
				ResetAt = source(-math.huge),
			}
		end

		-- The keyboard's defaults, but ABILITY 1 moved to F with R as its second key and the ultimate on the wheel.
		local CHANGED = {
			AbilityOne = { Enum.KeyCode.F.Value, Enum.KeyCode.R.Value },
			Ultimate = { KeybindsCore.WHEEL_UP, KeybindsCore.NONE },
		}
		local platform = if moment == "Pad" then 1 else 0
		local function keybind(action: string, text: string, description: string?)
			local default = KeybindsCore.GetDefault(platform, action)
			local changed = if isDefault or platform == 1 then nil else CHANGED[action]
			return {
				Action = action,
				Label = text,
				Description = description,
				Keys = {
					source(if changed then changed[1] else default.Primary),
					source(if changed then changed[2] else default.Alt),
				},
				IsDefault = source(changed == nil),
				LandedAt = { source(-math.huge), source(-math.huge) },
				ResetAt = source(-math.huge),
			}
		end
		local isListening = moment == "Listen" or moment == "Pad"
		-- The staff row (SettingsController's megaDebugRow), as a console holder sees it.
		local megaDebug = toggle(10, 3, "MEGA DEBUG", "Kills FPS: only for testing", moment == "Staff")
		megaDebug.IsDanger = true

		-- His values: music 100, sound effects 75, menu sounds 0, a wider view than the default, shake as it is, drag
		-- fire on, a typed name.
		local state = {
			Scale = source(1),
			Height = source(SettingsUI.HeightFor(1080, props.controls.Reach())),
			Now = source(if isMoving then os.clock() else math.huge),
			IsOpen = source(true),
			ToggledAt = source(if moment == "Open" then at else -math.huge),
			IsConfirmOpen = source(moment == "Confirm" or moment == "ResetAll"),
			ConfirmToggledAt = source(-math.huge),
			Sliders = {
				volume(1, "MUSIC", 100),
				volume(2, "SOUND EFFECTS", 75),
				volume(3, "MENU SOUNDS", 0),
				fieldOfView,
			},
			Toggles = {
				toggle(4, 2, "REDUCE CAMERA SHAKE", "No camera shake; weapon kick stays", false),
				toggle(5, 2, "DRAG FIRE TO AIM", "Drag the fire button to look around", true),
				toggle(6, 3, "DAMAGE NUMBERS", "Show the damage each hit deals", true, true),
				toggle(7, 3, "DEBUG INFO", "FPS, ping, enemies and more in the corner", true),
				megaDebug,
				toggle(9, 3, "REWARD FLIGHTS", "Coins and Gems flying to you; you get them anyway", false, true),
				toggle(8, 3, "HEAD TAGS", "Names and levels over players in the lobby", true, true),
			},
			Keybinds = {
				keybind("Fire", "SHOOT"),
				keybind("Aim", "AIM", "Hold to steady your aim"),
				keybind("Jump", "JUMP"),
				keybind("AbilityOne", "ABILITY 1", "Your class's first ability"),
				keybind("AbilityTwo", "ABILITY 2", "Your class's second ability"),
				keybind("Ultimate", "ULTIMATE", "Your class's ultimate, once charged"),
				keybind("UpgradeWeapon", "UPGRADE WEAPON", "Step up to your next gun"),
				keybind("AutoSkip", "AUTO-SKIP", "Turn auto-skip on or off"),
				keybind("ShoulderLock", "SHOULDER LOCK", "Lock the camera over your shoulder"),
				keybind("GunOne", "GUN 1", "Pick a gun at the shooting range"),
			},
			Platform = source(platform),
			ListeningRow = source(if moment == "Pad" then 5 elseif isListening then 4 else 0),
			ListeningSlot = source(if isListening then 1 else 0),
			ListeningAt = source(if isListening then os.clock() else -math.huge),
			PickedRow = source(0),
			PickedSlot = source(1),
			SavedAt = source(-math.huge),
		}

		if moment == "Ask" then
			task.delay(MOMENT_AT, function()
				state.IsConfirmOpen(true)
				state.ConfirmToggledAt(os.clock())
			end)
		elseif moment == "ResetAll" then
			task.delay(MOMENT_AT, function()
				local now = os.clock()
				for index, row in state.Sliders do
					row.Value(row.Default)
					row.ResetAt(now + 0.05 * index)
				end
				state.Toggles[2].IsOn(false)
				state.Toggles[2].ResetAt(now + 0.2)
				state.IsConfirmOpen(false)
				state.ConfirmToggledAt(now)
				state.SavedAt(now)
			end)
		elseif moment == "Toggle" then
			task.delay(MOMENT_AT, function()
				state.Toggles[1].IsOn(true)
				state.Toggles[1].ChangedAt(os.clock())
				state.SavedAt(os.clock())
			end)
		end

		if isMoving then RunService.Heartbeat:Connect(function()
			state.Now(os.clock())
		end) end

		local root = create("Frame")({
			Name = "Root",
			BackgroundTransparency = 1,
			Size = UDim2.fromScale(1, 1),
			SettingsUI.Build(state, {
				Close = noop,
				DragSlider = noop,
				ReleaseSlider = noop,
				ResetSlider = noop,
				SetToggle = noop,
				ResetToggle = noop,
				AskResetAll = noop,
				CancelResetAll = noop,
				ConfirmResetAll = noop,
				Listen = noop,
				ClearKey = noop,
				ResetKeybind = noop,
			}),
		})
		swapImages(root)
		local list = root:FindFirstChild("List", true) :: ScrollingFrame
		if moment == "Controls" or moment == "Listen" then
			list.CanvasPosition = Vector2.new(0, 560)
		elseif moment == "Pad" then
			list.CanvasPosition = Vector2.new(0, 800)
		elseif moment == "Staff" then
			list.CanvasPosition = Vector2.new(0, 330)
		elseif moment == "Scrolled" then
			list.CanvasPosition = Vector2.new(0, 10_000)
		elseif moment == "Scroll" then
			local from = os.clock() + MOMENT_AT
			RunService.Heartbeat:Connect(function()
				local t = math.clamp((os.clock() - from) / 0.6, 0, 1)
				list.CanvasPosition = Vector2.new(0, 400 * (1 - (1 - t) ^ 3))
			end)
		end
		return root
	end,
}

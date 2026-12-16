-- The touch fire button (TouchFireController's FireButton) with a fixed state, on a phone's screen, for rur:
--   rur-native render --headless --offline --rojo <game.project.json without its comments> \
--     --story tools/uimatt/TouchFire.story.luau --viewport 2338x1080 --scale 0.5 --background 40,40,60 --time 1.5 \
--     --controls '{"Moment": "Rest"}' --dir <out>
-- 2338 x 1080 is an 844 x 390 phone drawn at 1080 tall, as the HUD is laid out there; the button stands where the
-- controller puts it off Roblox's jump button on that phone (TouchJump's small-screen numbers), so a render lays over
-- the HUD story's at the same size.
-- Moment: Rest, Held, Offered (held long enough: the lock up), Over (the finger on the lock), Locked (auto-fire on),
-- Lock (the whole gesture from 0.2 s: pressed, the lock rises, the finger slides onto it, lets go, the lock drops onto
-- the button), Unlock (a press while locked, from 0.2 s), for `rur-native sequence`.
-- rur reads the project file as plain JSON, so strip its comments into a copy first. The group-owned images 403
-- offline, so they are swapped for the local PNGs they were made from.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterPlayer = game:GetService("StarterPlayer")
local vide = require(ReplicatedStorage.Packages.vide)
local Icons = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Icons)
local FireButton = require(StarterPlayer.StarterPlayerScripts.GlobalClient.Controllers.TouchFireController.FireButton)

local create = vide.create

local RENDERED = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/ui/rendered/"
local SWAPS = {
	[Icons.Pictures.Gem.Image] = RENDERED .. "Pictures1.png",
	[Icons.Pictures.Potion.Image] = RENDERED .. "Pictures2.png",
	[Icons.Pictures.Pointer.Image] = RENDERED .. "Pictures3.png",
	[Icons.Pictures.UpArrow.Image] = RENDERED .. "Pictures4.png",
	[Icons.Pictures.SurvivorVest.Image] = RENDERED .. "Pictures5.png",
	[Icons.Pictures.BossSigil.Image] = RENDERED .. "Pictures6.png",
	[Icons.Pictures.PassiveDoom.Image] = RENDERED .. "Pictures7.png",
	[Icons.Pictures.AuraLichWhite.Image] = RENDERED .. "Pictures8.png",
	[Icons.Pictures.WaveTally.Image] = RENDERED .. "Pictures9.png",
	[Icons.Pictures.MeteorCrystal.Image] = RENDERED .. "Pictures10.png",
	[Icons.Pictures.RelicGolemPebble.Image] = RENDERED .. "Pictures11.png",
	[Icons.Pictures.RelicHuntersTally.Image] = RENDERED .. "Pictures12.png",
	[Icons.Pictures.WeaponBoombox.Image] = RENDERED .. "Pictures13.png",
	[Icons.Pictures.WeaponLaserCannon.Image] = RENDERED .. "Pictures14.png",
	[Icons.Pictures.WeaponUmp45.Image] = RENDERED .. "Pictures15.png",
	[Icons.Pictures.PassiveSceneStoneHeart.Image] = RENDERED .. "Pictures16.png",
	[Icons.Pictures.EnemySlammerSilhouette.Image] = RENDERED .. "Pictures17.png",
	[Icons.Pictures.LookWitchHat.Image] = RENDERED .. "Pictures18.png",
	[Icons.Pictures.Shard.Image] = RENDERED .. "Pictures19.png",
	[Icons.Pictures.ShoppingBagWhite.Image] = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/ui/rendered/Pictures24.png",
	[Icons.Pictures.GearWhite.Image] = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/ui/rendered/Pictures25.png",
}
local MOMENT_AT = 0.2
-- The phone the story stands for, in its own px, and its jump button (TouchJump, a short side of 500 or less).
local PHONE = Vector2.new(844, 390)
local JUMP = 70
local JUMP_FROM_CORNER = Vector2.new(JUMP * 1.5 - 10, JUMP + 20)
-- The controller's numbers (TouchFireController's Tune).
local SIZE = 1.2
local OFFSET = Vector2.new(-1.25, -1.15)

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

return {
	vide = vide,
	controls = {
		Moment = { "Rest", "Held", "Offered", "Over", "Locked", "Lock", "Unlock" },
	},
	story = function(props)
		local moment = props.controls.Moment()
		local state = FireButton.State()
		local now = os.clock()
		local at = now + MOMENT_AT

		local root = create("Frame")({
			Name = "Root",
			BackgroundTransparency = 1,
			Size = UDim2.fromScale(1, 1),
		})
		-- Laid out once the root has a size: px of the phone times the render's px a phone px.
		local function layout()
			local size = root.AbsoluteSize
			local pixel = size.Y / PHONE.Y
			local jump = JUMP * pixel
			local jumpCenter = size - JUMP_FROM_CORNER * pixel + Vector2.new(jump, jump) * 0.5
			state.Center(jumpCenter + OFFSET * jump)
			state.Size(math.round(jump * SIZE))
		end
		root:GetPropertyChangedSignal("AbsoluteSize"):Connect(layout)

		state.IsShown(true)
		state.ShownAt(-math.huge)
		local function hold(t: number)
			state.IsHeld(true)
			state.HeldAt(t)
		end
		local function offer(t: number)
			state.IsOffered(true)
			state.OfferedAt(t)
		end
		local function over(t: number)
			state.IsOverLock(true)
			state.OverAt(t)
		end
		local function lock(t: number)
			state.IsHeld(false)
			state.HeldAt(t)
			state.IsOffered(false)
			state.OfferedAt(t)
			state.IsOverLock(false)
			state.OverAt(t)
			state.IsLocked(true)
			state.LockedAt(t)
		end

		if moment == "Held" or moment == "Offered" or moment == "Over" then
			hold(now - 1)
			if moment ~= "Held" then offer(now - 0.8) end
			if moment == "Over" then over(now - 0.5) end
		elseif moment == "Locked" then
			lock(now - 2)
		elseif moment == "Lock" then
			task.delay(MOMENT_AT, function()
				hold(os.clock())
			end)
			task.delay(MOMENT_AT + 0.15, function()
				offer(os.clock())
			end)
			task.delay(MOMENT_AT + 0.55, function()
				over(os.clock())
			end)
			task.delay(MOMENT_AT + 0.85, function()
				lock(os.clock())
			end)
		elseif moment == "Unlock" then
			lock(now - 2)
			task.delay(MOMENT_AT, function()
				state.IsLocked(false)
				state.LockedAt(os.clock())
				hold(os.clock())
			end)
		end

		RunService.Heartbeat:Connect(function()
			local clock = os.clock()
			state.Now(clock)
			state.Breath(clock)
		end)
		state.Now(at - MOMENT_AT)

		create("Frame")({
			Parent = root,
			Name = "Layers",
			BackgroundTransparency = 1,
			Size = UDim2.fromScale(1, 1),
			FireButton.Build(state, {}),
		})
		swapImages(root)
		task.defer(layout)
		return root
	end,
}

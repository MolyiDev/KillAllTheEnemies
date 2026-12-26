-- The match's Gold counter (HudController/Gold) on a state of its own, stepped through Gold.Step as HudController steps
-- it, from a scripted wallet: what the server credits and what is still flying in as coins. Moment: Rest, Coins (three
-- kills a second for two seconds), CoinsBig (seven a second for three: a big streak), GoldPack (a bought pack's 24
-- coins), WavePay (Gold with no coins), Spend, Broke (a purchase refused). It plays from MOMENT_AT and again every LOOP
-- seconds.
--
-- A generic story (render + subscribe), as UI Labs reads its controls as UILabs.Choose / Boolean objects.
--
-- Offline with rur, where the group-owned images 403, Offline swaps them for the local PNGs they were made from:
--   rur-native render --headless --offline --rojo .game.plain.project.json \
--     --story src/Game/Client/Stories/GoldCounter.story.luau --viewport 480x300 --scale 1 --background 40,40,60 \
--     --time 2 --controls '{"Moment": "Coins", "Offline": true}' --dir <out>
-- and `rur-native sequence` the same way for the motion.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterPlayer = game:GetService("StarterPlayer")
local vide = require(ReplicatedStorage.Packages.vide)
local UILabs = require(ReplicatedStorage.Packages.UILabs)
local Icons = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Icons)
local Gold = require(StarterPlayer.StarterPlayerScripts.Client.Controllers.HudController.Gold)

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
	[Icons.IMAGE] = ROOT .. "hud/Icons.png",
	[Icons.PANEL_TEXTURE] = ROOT .. "hud/PanelTexture.png",
}
local MOMENTS = { "Rest", "Coins", "CoinsBig", "GoldPack", "WavePay", "Spend", "Broke" }
local MOMENT_AT = 0.5
local LOOP = 7
local BACKGROUND = Color3.fromRGB(40, 40, 60)
-- The counter's screen, the counter at its bottom middle as in a match; its bottom BELOW px are past the story's edge,
-- so the counter sits near the story's bottom.
local SCREEN = Vector2.new(480, 480)
local BELOW = 4
local START_GOLD = 60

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

-- The part of the HUD's state the counter reads.
local function counterState(): any
	return {
		Phase = source("Fighting"),
		GoldShown = source(START_GOLD),
		GoldDeniedAt = source(-math.huge),
		GoldPack = { Amount = source(0), At = source(-math.huge) },
		Wallet = Gold.NewWallet(),
		-- No bought ability held: the counter at its full size.
		Now = source(0),
		Charges = { Abilities = source({}) },
	}
end

-- What `moment` changes, as (seconds from its start, change to Gold, change to what flies), in order.
local function eventsOf(moment: string): { { number } }
	local events = {}
	local function event(seconds: number, gold: number, pending: number)
		table.insert(events, { seconds, gold, pending })
	end
	-- A kill's Gold credited with its four coins, which land on CoinsController's hangs: gaps closing over 0.22 s from
	-- 0.3 s after the kill.
	local function kill(seconds: number, amount: number)
		event(seconds, amount, amount)
		for coin = 1, 4 do
			event(seconds + 0.3 + 0.22 * ((coin - 1) / 3) ^ 0.8, 0, -amount / 4)
		end
	end

	if moment == "Coins" then
		for index = 0, 5 do
			kill(index / 3, 8)
		end
	elseif moment == "CoinsBig" then
		for index = 0, 20 do
			kill(index / 7, 8)
		end
	elseif moment == "GoldPack" then
		-- Its 24 coins land on gaps that close, from FIRST to LAST (CoinFlight.Shower).
		local amount = 1000
		local each = amount // 24
		event(0, amount, amount)
		for coin = 1, 24 do
			local share = ((coin - 1) / 23) ^ 0.8
			event(0.62 + (1.5 - 0.62) * share, 0, -(if coin == 24 then amount - each * 23 else each))
		end
	elseif moment == "WavePay" then
		event(0, 250, 0)
	elseif moment == "Spend" then
		event(0, -40, 0)
	end
	table.sort(events, function(a, b)
		return a[1] < b[1]
	end)

	return events
end

-- The counter, and the moment played on it from `startedAt`.
local function counter(moment: string, startedAt: number): Frame
	local state = counterState()
	local memory = Gold.NewMemory()
	memory.Shown = START_GOLD
	memory.Target = START_GOLD
	local gold = START_GOLD
	local pending = 0
	local events = eventsOf(moment)
	local cursor = 1
	local last = os.clock()
	if moment == "GoldPack" then
		state.GoldPack.Amount(1000)
		state.GoldPack.At(startedAt + MOMENT_AT)
	elseif moment == "Broke" then
		state.GoldDeniedAt(startedAt + MOMENT_AT)
	end

	local ticker = RunService.Heartbeat:Connect(function()
		local now = os.clock()
		local dt = now - last
		last = now
		local t = now - startedAt - MOMENT_AT
		while events[cursor] and events[cursor][1] <= t do
			gold += events[cursor][2]
			pending += events[cursor][3]
			cursor += 1
		end
		Gold.Step(state, memory, gold, pending, now, dt)
		state.Wallet.Clock(now)
	end)
	vide.cleanup(function()
		ticker:Disconnect()
	end)

	return create("Frame")({
		Name = "Screen",
		Size = UDim2.fromOffset(SCREEN.X, SCREEN.Y),
		BackgroundTransparency = 1,
		Gold.Build(state),
	})
end

local function bench(moment: string, isOffline: boolean): Frame
	local root = create("Frame")({
		Name = "Bench",
		Size = UDim2.fromOffset(SCREEN.X, SCREEN.Y - BELOW),
		BackgroundColor3 = BACKGROUND,
		ClipsDescendants = true,
		counter(moment, os.clock()),
	})
	if isOffline then swapImages(root) end

	return root
end

local CONTROLS = {
	Moment = UILabs.Ordered(UILabs.Choose(MOMENTS, 2), 1),
	Offline = UILabs.Ordered(UILabs.Boolean(false), 2),
}

return {
	summary = "The match's Gold counter, playing a moment of its life.",
	controls = CONTROLS,

	render = function(props)
		local values: { [string]: any } = table.clone(props.controls)
		local unmount: (() -> ())? = nil
		local generation = 0

		local frame = Instance.new("Frame")
		frame.Name = "GoldCounterBench"
		frame.BackgroundColor3 = BACKGROUND
		frame.ClipsDescendants = true
		frame.Size = UDim2.fromScale(1, 1)
		frame.Parent = props.target

		-- Built again every LOOP seconds, so the moment plays over and over from the same Gold.
		local function build()
			generation += 1
			local built = generation
			if unmount then unmount() end
			-- The mount frees the state, not the instances.
			frame:ClearAllChildren()
			unmount = vide.mount(function()
				return bench(values.Moment, values.Offline)
			end, frame)
			task.delay(LOOP, function()
				if built == generation then build() end
			end)
		end
		build()

		local unsubscribe = props.subscribe(function(nextValues)
			values = table.clone(nextValues)
			build()
		end)

		return function()
			generation += 1
			unsubscribe()
			if unmount then unmount() end
			frame:Destroy()
		end
	end,
}

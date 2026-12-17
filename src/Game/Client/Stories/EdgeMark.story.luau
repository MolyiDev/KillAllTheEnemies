-- The edge marks (EdgeMarkController/Mark) on a 1920 x 1080 screen, driven as the controller drives them: one standing
-- over its thing on screen, three pinned to the edges (off the left, behind the camera at the bottom, off the top
-- right). Moment: Arrive, Calls, Hit, Hurry (its last seconds, then going), Done, Lost, Orbit (a thing circling
-- outside the screen, its mark sliding round the edges; another walking off the right side and back).
--
-- A generic story (render + subscribe), as UI Labs reads its controls as UILabs.Choose / Boolean objects. Offline:
--   Assets/ui/edge_mark/render.sh [Moment ...]
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterPlayer = game:GetService("StarterPlayer")
local vide = require(ReplicatedStorage.Packages.vide)
local UILabs = require(ReplicatedStorage.Packages.UILabs)
local Icons = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Icons)
local Mark = require(StarterPlayer.StarterPlayerScripts.Client.Controllers.EdgeMarkController.Mark)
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
}
local MOMENTS = { "Arrive", "Calls", "Hit", "Hurry", "Done", "Lost", "Orbit" }
local MOMENT_AT = 0.4
local LOOP = 6
local SCREEN = Vector2.new(1920, 1080)
local BACKGROUND = Color3.fromRGB(232, 212, 158)
local GOLD = Color3.fromRGB(255, 190, 40)
local GEM = Color3.fromRGB(80, 205, 255)
local NEVER = -math.huge
-- The controller's box (EdgeMarkController's Tune), at a 1080 screen's scale of 1.
local LEFT_CLEAR, RIGHT_CLEAR, TOP, BOTTOM = 300, 370, 0.2, 0.25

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

-- A screen point pinned as the controller pins it: over the thing on screen, on the box's edge off it. Returns where
-- the mark stands, the way it points and whether it is pinned.
local function pin(spot: Vector2): (Vector2, number, boolean)
	local reach = Mark.Layout.REACH
	local left, right = LEFT_CLEAR + reach, SCREEN.X - RIGHT_CLEAR - reach
	local top, bottom = SCREEN.Y * TOP + reach, SCREEN.Y * (1 - BOTTOM) - reach
	local middle = Vector2.new(left + right, top + bottom) / 2
	local half = Vector2.new(right - left, bottom - top) / 2
	local wanted = spot - Vector2.new(0, Mark.Layout.LIFT)
	local fromMiddle = wanted - middle
	local over = math.max(math.abs(fromMiddle.X) / half.X, math.abs(fromMiddle.Y) / half.Y)
	if over > 1 then wanted = middle + fromMiddle / over end
	local toward = spot - wanted

	return wanted, math.atan2(toward.Y, toward.X), over > 1
end

local function newView(now: () -> number, picture: string, accent: Color3, addedAt: number): any
	return {
		Picture = picture,
		Accent = accent,
		Now = now,
		Breath = now,
		Scale = function()
			return 1
		end,
		Position = source(Vector2.zero),
		Angle = source(math.pi / 2),
		IsPinned = source(false),
		Presence = source(1),
		Alarm = source(-1),
		AddedAt = source(addedAt),
		HitAt = source(NEVER),
		TickAt = source(NEVER),
		EndedAt = source(NEVER),
		Outcome = source("Gone"),
	}
end

local function place(view: any, spot: Vector2)
	local at, angle, isPinned = pin(spot)
	view.Position(at)
	view.Angle(angle)
	view.IsPinned(isPinned)
end

local function bench(moment: string, isOffline: boolean): Frame
	local startedAt = os.clock()
	local now = source(startedAt)
	local addedAt = if moment == "Arrive" then startedAt + MOMENT_AT else startedAt - 3
	local spots = {
		Vector2.new(1080, 640),
		Vector2.new(-400, 520),
		Vector2.new(760, 1600),
		Vector2.new(2300, -500),
	}
	local views = {
		newView(now, EIcons.GoldZombie, GOLD, addedAt),
		newView(now, EIcons.GemZombie, GEM, addedAt),
		newView(now, EIcons.GoldZombie, GOLD, addedAt),
		newView(now, EIcons.GemZombie, GEM, addedAt),
	}
	for index, view in views do
		place(view, spots[index])
	end

	local nextHit = startedAt + MOMENT_AT
	local lastWhole = -1
	local hasEnded = false
	local ticker = RunService.Heartbeat:Connect(function()
		local clock = os.clock()
		local t = clock - startedAt - MOMENT_AT
		vide.batch(function()
			now(clock)
			if moment == "Hit" and clock >= nextHit then
				nextHit += 0.7
				for _, view in views do
					view.HitAt(clock)
				end
			elseif moment == "Hurry" then
				-- 3 s left at MOMENT_AT, going from 3 s on.
				local left = 3 - t
				local whole = if left <= 0 then 0 elseif left <= 5 then math.ceil(left) else -1
				if whole > 0 and whole ~= lastWhole then
					for _, view in views do
						view.TickAt(clock)
					end
				end
				lastWhole = whole
				for _, view in views do
					view.Alarm(whole)
				end
			elseif (moment == "Done" or moment == "Lost") and t >= 0.8 and not hasEnded then
				hasEnded = true
				for _, view in views do
					view.Outcome(moment)
					view.EndedAt(clock)
				end
			elseif moment == "Lost" and t < 0.8 then
				for _, view in views do
					view.Alarm(0)
				end
			elseif moment == "Orbit" then
				local turn = t * 0.9
				place(views[2], SCREEN / 2 + Vector2.new(math.cos(turn) * 1400, math.sin(turn) * 900))
				place(views[1], Vector2.new(1300 + 620 * math.sin(t * 1.3), 560))
			end
		end)
	end)
	vide.cleanup(function()
		ticker:Disconnect()
	end)

	local marks = table.create(#views)
	for index, view in views do
		if moment ~= "Orbit" or index <= 2 then marks[#marks + 1] = Mark.Build(view) end
	end
	local root = create("Frame")({
		Name = "Bench",
		Size = UDim2.fromOffset(SCREEN.X, SCREEN.Y),
		BackgroundColor3 = BACKGROUND,
		-- The thing the first mark stands over, so its pointer can be judged against it.
		create("Frame")({
			Name = "Thing",
			AnchorPoint = Vector2.new(0.5, 0),
			Position = function()
				local at = views[1].Position()
				return UDim2.fromOffset(at.X, at.Y + Mark.Layout.LIFT)
			end,
			Size = UDim2.fromOffset(40, 90),
			BackgroundColor3 = Color3.fromRGB(120, 96, 40),
			BorderSizePixel = 0,
		}),
		marks,
	})
	if isOffline then swapImages(root) end

	return root
end

local CONTROLS = {
	Moment = UILabs.Ordered(UILabs.Choose(MOMENTS, 1), 1),
	Offline = UILabs.Ordered(UILabs.Boolean(false), 2),
}

return {
	summary = "The edge marks, playing a moment of their life.",
	controls = CONTROLS,

	render = function(props)
		local values: { [string]: any } = table.clone(props.controls)
		local unmount: (() -> ())? = nil
		local generation = 0

		local frame = Instance.new("Frame")
		frame.Name = "EdgeMarkBench"
		frame.BackgroundColor3 = BACKGROUND
		frame.Size = UDim2.fromScale(1, 1)
		frame.Parent = props.target

		local function build()
			generation += 1
			local built = generation
			if unmount then unmount() end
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

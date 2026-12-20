-- The game's title slammed over the tutorial's landing (UI/GameTitle), for rur, over a frame of the landing in its
-- letterbox, with the scene's white flash on the first hit as the landing throws it: it starts falling at 0.3 s and
-- goes 2.2 s after its first hit, as the landing has it.
--   rur-native sequence --headless --offline --rojo <game.project.json without its comments> \
--     --story tools/uimatt/GameTitle.story.luau --viewport 1920x1080 --scale 1 --from 0 --to 3.2 --fps 60 \
--     --controls '{"Version": "New", "Scene": "Day"}' --dir <out>
-- Version: New (UI/GameTitle), Shipped (the title as it was before, copied from StationController/Overlay). Scene: Day
-- (the game's landing, the old title painted out), Dusk (the old intro film's).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterPlayer = game:GetService("StarterPlayer")
local vide = require(ReplicatedStorage.Packages.vide)
local GameTitle = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.GameTitle)
local Theme = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Theme)
local UiClock = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.UiClock)

local create = vide.create
local source = vide.source

local START = 0.3
local HOLD = 2.2
local BARS = 0.1
local BACKDROPS = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/ui/game_title/backdrops/"

-- The title as it shipped before (StationController/Overlay's rows), started at the hit as the landing started it.
local SHIPPED = table.freeze({
	GAP = 0.28,
	IN = 0.12,
	HIT = 0.55,
	HIT_RATE = 16,
	SETTLE = 2.4,
	SWELL = 0.06,
	OUT = 0.3,
})
local SHIPPED_ROWS = {
	{ Text = "KILL ALL", Y = 0.25, Color = Color3.new(1, 1, 1) },
	{ Text = "THE MONSTERS", Y = 0.72, Color = Color3.fromRGB(255, 84, 70) },
}

local function shipped(age: () -> number, out: () -> number)
	local function rowIn(index: number): number
		local share = math.clamp((age() - (index - 1) * SHIPPED.GAP) / SHIPPED.IN, 0, 1)
		if out() >= 0 then
			share *= 1 - math.clamp(out() / SHIPPED.OUT, 0, 1)
		end
		return share
	end
	local function row(index: number)
		local spec = SHIPPED_ROWS[index]
		return create("TextLabel")({
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, spec.Y),
			Size = UDim2.fromScale(1, 0.46),
			BackgroundTransparency = 1,
			FontFace = Theme.Font.Display,
			TextScaled = true,
			Text = spec.Text,
			TextColor3 = spec.Color,
			TextTransparency = function()
				return 1 - rowIn(index)
			end,
			create("UIScale")({
				Scale = function()
					local a = age() - (index - 1) * SHIPPED.GAP
					if a < 0 then return 1 + SHIPPED.HIT end
					return 1 + SHIPPED.HIT * math.exp(-a * SHIPPED.HIT_RATE)
				end,
			}),
			create("UIStroke")({
				Color = Color3.fromRGB(12, 10, 16),
				Thickness = 5,
				Transparency = function()
					return 1 - rowIn(index)
				end,
			}),
		})
	end
	return create("Frame")({
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.6),
		Size = UDim2.fromScale(0.92, 0.5),
		BackgroundTransparency = 1,
		Visible = function()
			return age() >= 0
		end,
		ZIndex = 5,
		create("UIScale")({
			Scale = function()
				return 1 + SHIPPED.SWELL * math.clamp(age() / SHIPPED.SETTLE, 0, 1)
			end,
		}),
		row(1),
		row(2),
	})
end

return {
	vide = vide,
	controls = {
		Version = { "New", "Shipped" },
		Scene = { "Day", "Dusk" },
	},
	story = function(props)
		local version = props.controls.Version()
		local scene = props.controls.Scene()
		local start = UiClock.Now()
		local flash = source(0)
		local shippedAge = source(-1)
		local shippedOut = source(-1)

		local root = create("Frame")({
			Name = "Stage",
			BackgroundColor3 = Color3.new(0, 0, 0),
			Size = UDim2.fromScale(1, 1),
			create("ImageLabel")({
				Name = "Scene",
				BackgroundTransparency = 1,
				Size = UDim2.fromScale(1, 1),
				Image = BACKDROPS .. scene .. ".png",
				ScaleType = Enum.ScaleType.Crop,
				ZIndex = 0,
			}),
			create("Frame")({
				Name = "Flash",
				BackgroundColor3 = Color3.new(1, 1, 1),
				BackgroundTransparency = function()
					return 1 - flash()
				end,
				BorderSizePixel = 0,
				Size = UDim2.fromScale(1, 1),
				ZIndex = 60,
			}),
			create("Frame")({
				Name = "Top",
				BackgroundColor3 = Color3.new(0, 0, 0),
				BorderSizePixel = 0,
				Size = UDim2.fromScale(1, BARS),
				ZIndex = 70,
			}),
			create("Frame")({
				Name = "Bottom",
				AnchorPoint = Vector2.new(0, 1),
				Position = UDim2.fromScale(0, 1),
				BackgroundColor3 = Color3.new(0, 0, 0),
				BorderSizePixel = 0,
				Size = UDim2.fromScale(1, BARS),
				ZIndex = 70,
			}),
		})

		local title = nil
		if version == "Shipped" then
			shipped(shippedAge, shippedOut).Parent = root
		else
			title = GameTitle.new(5, 0.5)
			title.Root.Parent = root
		end

		local hit = START + GameTitle.FALL
		local connection = RunService.Heartbeat:Connect(function()
			local elapsed = UiClock.Now() - start
			local sinceHit = elapsed - hit
			-- The landing's flash on the title's first hit: 0.6, gone at 4 a second.
			flash(if sinceHit >= 0 then math.max(0, 0.6 - 4 * sinceHit) else 0)
			local out = if sinceHit >= HOLD then sinceHit - HOLD else nil
			if title then
				title.Step(elapsed - START, out)
			else
				shippedAge(sinceHit)
				shippedOut(out or -1)
			end
		end)
		root.Destroying:Connect(function()
			connection:Disconnect()
		end)
		return root
	end,
}

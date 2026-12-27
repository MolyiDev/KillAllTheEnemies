-- The players' health bar's bench (HudController/PlayerBar): first person's, the one over your head and a squadmate's,
-- all under one fight (FIGHT), stepped as HudController steps them.
--   rur-native sequence --headless --offline --rojo <the game's project as plain JSON> --story tools/uimatt/Health.story.luau \
--     --viewport 1920x1080 --scale 1 --background 214,190,140 --duration 12.8 --fps 60 --dir <out>
-- Kind: All, or one of them alone in the middle. Zoom scales them. Bought: -1 for the fight, or how many HEALTH are
-- bought, standing still; Worn: health worn pieces add; Share: how full it stands then.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterPlayer = game:GetService("StarterPlayer")
local vide = require(ReplicatedStorage.Packages.vide)
local hud = StarterPlayer.StarterPlayerScripts.Client.Controllers.HudController
local BarJuice = require(hud.BarJuice)
local Hotbar = require(hud.Hotbar)
local Overhead = require(hud.Overhead)
local PlayerBar = require(hud.PlayerBar)
local Teammates = require(hud.Teammates)
local HealthUpgrade = require(hud.HealthUpgrade)
local healthUpgrades = require(ReplicatedStorage.Shared.Utils.healthUpgrades)

local create = vide.create
local source = vide.source

-- { at, health after, max after }
local FIGHT = {
	{ 0.6, 94, 100 },
	{ 0.9, 89, 100 },
	{ 1.2, 82, 100 },
	{ 2.1, 47, 100 },
	{ 3.5, 22, 100 },
	{ 5.0, 100, 100 },
	{ 6.6, 120, 120 },
	{ 8.2, 140, 140 },
	{ 9.8, 160, 160 },
	{ 11.3, 100, 160 },
}

return {
	vide = vide,
	controls = {
		Kind = { "All", "First", "Own", "Mate" },
		Zoom = 1.6,
		Bought = -1,
		Worn = 0,
		Share = 1,
		-- Out of sight, as the bar of the other view is: nothing may be written.
		Hidden = false,
	},
	story = function(props)
		local kind, zoom, bought = props.controls.Kind(), props.controls.Zoom(), props.controls.Bought()
		local startedAt = os.clock()
		local max = healthUpgrades.BASE + props.controls.Worn() + healthUpgrades.GAIN * math.max(bought, 0)
		local health = max * (if bought >= 0 then props.controls.Share() else 1)
		local from, landAt = max, -math.huge
		local now, breath = source(0), source(0)
		local track, chase = BarJuice.NewTrack(), BarJuice.NewChase(health)
		local barMax, maxHealth = source(max), source(max)
		local vital = { Clock = source(0), LandAt = source(-math.huge) }
		local state: any =
			{ Now = now, Breath = breath, HealthTrack = track, BarMax = barMax, MaxHealth = maxHealth, Vital = vital }
		track.Fill(health)
		track.Ghost(health)
		local function isShown(): boolean
			return not props.controls.Hidden()
		end

		local function bar(which: string, at: UDim2): Frame
			local place = { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5) }
			local made = if which == "First"
				then PlayerBar.Own(state, Hotbar.HEALTH_SIZE.X, Hotbar.HEALTH_SIZE.Y, isShown, place)
				elseif which == "Own" then PlayerBar.Own(state, Overhead.WIDTH, Overhead.HEIGHT, isShown, place)
				else Teammates.Bar(
					state,
					{
						Track = track,
						Max = barMax,
						MaxHealth = maxHealth,
						LandAt = vital.LandAt,
						IsInView = source(isShown()),
					} :: any,
					place
				)
			-- What is written on it, never what the engine works out from that (Absolute...).
			local writes, byProperty = 0, {}
			for _, piece in made:GetDescendants() do
				piece.Changed:Connect(function(property: string)
					if string.sub(property, 1, 8) == "Absolute" or property == "BackgroundColor" then return end
					writes += 1
					local key = `{piece.Name}.{property}`
					byProperty[key] = (byProperty[key] or 0) + 1
				end)
			end
			print(`[COUNT] {which} {#made:GetDescendants() + 1} objects`)
			-- Before the first HEALTH is bought, which is rare in a run: the hits and a heal alone.
			task.delay(6.5, function()
				print(`[COUNT] {which} {writes} writes in five hits and a heal`)
			end)
			task.delay(12, function()
				local keys = {}
				for key in byProperty do
					table.insert(keys, key)
				end
				table.sort(keys, function(a: string, b: string): boolean
					return byProperty[a] > byProperty[b]
				end)
				local most = {}
				for index = 1, math.min(#keys, 12) do
					most[index] = `{keys[index]} {byProperty[keys[index]]}`
				end
				print(`[COUNT] {which} {writes} writes in the fight: {table.concat(most, ", ")}`)
			end)
			return create("Frame")({
				Name = which,
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = at,
				Size = UDim2.fromOffset(1, 1),
				BackgroundTransparency = 1,
				create("UIScale")({ Scale = zoom }),
				made,
			})
		end

		local nextIndex, last = 1, 0
		RunService.Heartbeat:Connect(function()
			local t = os.clock() - startedAt
			local dt = math.min(t - last, 0.1)
			last = t
			local step = FIGHT[nextIndex]
			if bought < 0 and step and t >= step[1] then
				nextIndex += 1
				if step[3] > max then
					from, landAt = max, t
				end
				health, max = step[2], step[3]
			end
			local grown = math.clamp((t - landAt) / HealthUpgrade.Timing.GROW, 0, 1)
			local shownMax = from + (max - from) * grown
			local shownHealth = health - (max - shownMax)
			vide.batch(function()
				local bite, given = BarJuice.Step(chase, shownHealth, shownMax, dt, t, shownMax ~= barMax())
				barMax(shownMax)
				maxHealth(max)
				vital.LandAt(landAt)
				vital.Clock(t)
				now(t)
				breath(t)
				BarJuice.Write(track, chase, bite, shownHealth / shownMax, t, given)
			end)
		end)

		return create("Frame")({
			Name = "Root",
			BackgroundTransparency = 1,
			Size = UDim2.fromScale(1, 1),
			if kind == "All"
				then {
					bar("First", UDim2.fromScale(0.25, 0.5)),
					bar("Own", UDim2.fromScale(0.62, 0.5)),
					bar("Mate", UDim2.fromScale(0.86, 0.5)),
				}
				else bar(kind, UDim2.fromScale(0.5, 0.5)),
		})
	end,
}

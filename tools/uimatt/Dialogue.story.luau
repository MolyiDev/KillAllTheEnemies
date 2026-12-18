-- The radio line in a scene's bottom bar (DialogueController/Radio) over a stand-in picture, for rur:
--   rur-native sequence --headless --offline --rojo <game.project.json without its comments> \
--     --story tools/uimatt/Dialogue.story.luau --viewport 1920x1080 --scale 1 \
--     --controls '{"Moment": "Pods"}' --from 0 --duration 6 --fps 30 --dir <out>
-- Moment: Pods (the arrival's two lines, a highlighted word in each), Loss (the station's: a voice cut off mid-word,
-- the next one, the last one held), Long (a line that wraps to two rows), Leave (a short hold falling out), Echo (the
-- station's AI with its face in the meter's place: worried, sad, determined), Shop (ECHO at its stall).
-- The outlined box on the bar's right is where HOLD TO SKIP rides (CutsceneController), for the line to clear.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterPlayer = game:GetService("StarterPlayer")
local vide = require(ReplicatedStorage.Packages.vide)
local EchoFace = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.EchoFace)
local Radio = require(StarterPlayer.StarterPlayerScripts.Client.Controllers.DialogueController.Radio)
local Theme = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Theme)
local TypedLine = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.TypedLine)

local create = vide.create

local BARS = 0.11
local GOLD = "<font color='#FFC13B'>"
local END = "</font>"
local PILOT = Color3.fromRGB(196, 204, 222)
local ECHO = Color3.fromRGB(95, 232, 255)
local CYAN = "<font color='#5FE8FF'>"
-- The face's sheets, not uploaded yet.
local FACE = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/models/TraderRobot/face/"
local SQUAD = table.freeze({
	Reyes = Color3.fromRGB(255, 200, 60),
	Kane = Color3.fromRGB(255, 110, 70),
	Mira = Color3.fromRGB(90, 230, 255),
	Doc = Color3.fromRGB(240, 240, 240),
})

-- Each moment's beats: at a second, say a line (text, speaker, colour, hold) or cut the voice.
local MOMENTS: { [string]: { { any } } } = {
	Pods = {
		{ 0.3, "Say", `Pods away. Brace for the {GOLD}ground{END}!`, "RADIO", Theme.Palette.Steel },
		{ 3.2, "Say", `Doors open. {GOLD}Good hunting{END}, squad!`, "RADIO", Theme.Palette.Steel },
	},
	Loss = {
		{ 0.3, "Say", "It's out of the pit! Fall back! Fall ba--", "KANE", SQUAD.Kane, 9 },
		{ 1.4, "Cut" },
		{ 2.05, "Say", "Kane's down! I can't reach hi--", "DOC", SQUAD.Doc, 9 },
		{ 2.85, "Cut" },
		{ 3.5, "Say", "Commander... anyone...", "REYES", SQUAD.Reyes, 2 },
	},
	Long = {
		{
			0.3,
			"Say",
			`Find them, Commander. {GOLD}Bring them home.{END} Every one of them, whatever it takes down there.`,
			"PILOT",
			PILOT,
		},
	},
	Leave = {
		{ 0.3, "Say", `Clean lift. Next stop: {GOLD}orbit{END}.`, "RADIO", Theme.Palette.Steel, 0.8 },
	},
	-- ECHO's beats: a mood, or a line with its face (the face's own pace for the mouth, the radio's for the letters).
	Echo = {
		{ 0, "On" },
		{ 0.4, "Mood", "Worried" },
		{ 1.2, "Say", "Commander? There's nobody left to send.", "ECHO", ECHO, 2.4 },
		{ 5.4, "Mood", "Sad" },
		{ 6.0, "Say", `...I'll have {CYAN}five pods{END} ready to bring you all home.`, "ECHO", ECHO, 2.2 },
		{ 10.6, "Mood", "Determined" },
		{ 11.2, "Say", `Find them, Commander. {GOLD}Bring them home.{END}`, "ECHO", ECHO, 2.6 },
		{ 15.4, "Off" },
	},
	Shop = {
		{ 0, "On" },
		{ 0.5, "Mood", "Wink" },
		{ 0.8, "Say", "Welcome, squad! Have a look.", "ECHO", ECHO, 1.4 },
		{ 3.6, "Mood", "Sold" },
		{ 3.8, "Say", "Sold! Pleasure doing business.", "ECHO", ECHO, 1.4 },
		{ 7.0, "Mood", "Sad" },
		{ 7.3, "Say", "Selling it? Fine... half price.", "ECHO", ECHO, 1.2 },
		{ 10.2, "Mood", "Wow" },
		{ 10.4, "Say", `A {GOLD}Mythic{END} chest?!`, "ECHO", ECHO, 2 },
		{ 13.4, "Off" },
	},
}

local function bar(isTop: boolean): Frame
	return create("Frame")({
		Name = if isTop then "Top" else "Bottom",
		AnchorPoint = Vector2.new(0, if isTop then 0 else 1),
		Position = UDim2.fromScale(0, if isTop then 0 else 1),
		Size = UDim2.fromScale(1, BARS),
		BackgroundColor3 = Color3.new(0, 0, 0),
		BorderSizePixel = 0,
		ZIndex = 0,
	})
end

return {
	vide = vide,
	controls = {
		Moment = { "Pods", "Loss", "Long", "Leave", "Echo", "Shop" },
	},
	story = function(props)
		local moment = props.controls.Moment()
		TypedLine.Warm(Theme.Font.Bold)
		TypedLine.Warm(Theme.Font.Display)

		local area = create("Frame")({
			Name = "Area",
			BackgroundTransparency = 1,
			Size = UDim2.fromScale(1, 1),
			ZIndex = 1,
		})
		local root = create("Frame")({
			Name = "Root",
			Size = UDim2.fromScale(1, 1),
			BackgroundColor3 = Color3.new(1, 1, 1),
			create("UIGradient")({
				Rotation = 90,
				Color = ColorSequence.new({
					ColorSequenceKeypoint.new(0, Color3.fromRGB(96, 120, 160)),
					ColorSequenceKeypoint.new(0.55, Color3.fromRGB(196, 170, 130)),
					ColorSequenceKeypoint.new(1, Color3.fromRGB(120, 92, 66)),
				}),
			}),
			bar(true),
			bar(false),
			create("Frame")({
				Name = "SkipStandIn",
				AnchorPoint = Vector2.new(1, 0.5),
				Position = UDim2.new(1, -28, 1 - BARS / 2, 0),
				Size = UDim2.fromOffset(356, 66),
				BackgroundTransparency = 1,
				create("UIStroke")({ Color = Color3.fromRGB(255, 46, 139), Thickness = 1, Transparency = 0.4 }),
			}),
			area,
		})

		local startedAt = os.clock()
		local function clock(): number
			return os.clock() - startedAt
		end
		local radio = Radio.New(area, clock)
		radio.SetBar(function(): number
			return BARS
		end)

		local holder = create("Frame")({ Name = "EchoPortrait", BackgroundTransparency = 1 })
		local face = EchoFace.New(holder, {
			Sheet = `{FACE}echo_face.png`,
			Glow = `{FACE}echo_face_glow.png`,
			Bezel = `{FACE}echo_bezel.png`,
			IsPortrait = true,
			Clock = clock,
		})

		local beats = MOMENTS[moment] or MOMENTS.Pods
		local done = 0
		RunService.Heartbeat:Connect(function()
			local now = clock()
			while done < #beats and now >= beats[done + 1][1] do
				done += 1
				local beat = beats[done]
				local kind = beat[2]
				if kind == "Cut" then
					radio.Cut()
				elseif kind == "On" then
					face.PowerOn()
				elseif kind == "Off" then
					face.PowerOff()
				elseif kind == "Mood" then
					face.SetMood(beat[3])
				elseif beat[4] == "ECHO" then
					face.Say(beat[3])
					radio.Say(beat[3], beat[4], beat[5], beat[6], holder)
				else
					radio.Say(beat[3], beat[4], beat[5], beat[6])
				end
			end
			face.Step(now)
			radio.Step(now)
		end)

		return root
	end,
}

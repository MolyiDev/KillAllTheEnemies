-- The radio line in a scene's bottom bar (UI/Radio) over a stand-in picture, for rur:
--   rur-native sequence --headless --offline --rojo <game.project.json without its comments> \
--     --story tools/uimatt/Dialogue.story.luau --viewport 1920x1080 --scale 1 \
--     --controls '{"Moment": "Pods"}' --from 0 --duration 6 --fps 30 --dir <out>
-- Moment: Pods (the arrival's two lines, GOOBER's), Loss (the station's troopers with their faces: a voice cut off
-- mid-word, the next one, the last one held), Dig (Reyes on the radio at the dig), Long (a line that wraps to two
-- rows), Longest (the game's longest), German, Russian and Japanese (it in longer languages, by their letters and with
-- no spaces), Leave (a short hold falling out and the face switching off), Goober (the station's lines: worried, sad,
-- determined), Field (the crystal field's lines and the signs beside the face, a voice cut off), Shop (GOOBER at its
-- stall).
-- The outlined box on the bar's right is where HOLD TO SKIP rides (CutsceneController), for the line to clear.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterPlayer = game:GetService("StarterPlayer")
local Workspace = game:GetService("Workspace")
local vide = require(ReplicatedStorage.Packages.vide)
local Bravo = require(StarterPlayer.StarterPlayerScripts.Client.Controllers.DialogueController.Bravo)
local Goober = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Radio.Goober)
local bravoFace = require(StarterPlayer.StarterPlayerScripts.GlobalClient.Utils.bravoFace)
local Radio = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Radio)
local sceneBar = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Radio.sceneBar)
local Theme = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Theme)
local TypedLine = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.TypedLine)

local create = vide.create

-- The station's; the pods' is 0.11.
local BARS = 0.1
local GOLD = "<font color='#FFC13B'>"
local END = "</font>"
-- The face's sheets as local files: rur cannot fetch the group's images.
local FACE = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/models/TraderRobot/face/"
local SQUAD = table.freeze({
	Reyes = Color3.fromRGB(255, 200, 60),
	Kane = Color3.fromRGB(255, 110, 70),
	Mira = Color3.fromRGB(90, 230, 255),
	Doc = Color3.fromRGB(110, 230, 120),
})

-- Each moment's beats: at a second, GOOBER says a line (text, mood, hold), a Bravo trooper says one with their face
-- (text, index, mood, hold), another voice says one (text, speaker, colour, hold), or the voice is cut.
local MOMENTS: { [string]: { { any } } } = {
	Pods = {
		{ 0.3, "Goober", `Pods away. Brace for the {GOLD}ground{END}!`, "Determined" },
		{ 3.2, "Goober", `Doors open. {GOLD}Good hunting{END}, squad!`, "Glad" },
	},
	Loss = {
		{ 0.3, "Bravo", "It's out of the pit! Fall back! Fall ba--", 2, "Shout", 9 },
		{ 1.4, "Cut" },
		{ 2.05, "Bravo", "Kane's down! I can't reach hi--", 4, "Effort", 9 },
		{ 2.85, "Cut" },
		{ 3.5, "Bravo", "No. No, no, NO--", 3, "Scared", 9 },
		{ 4.5, "Cut" },
		{ 5.2, "Bravo", "Commander... anyone...", 1, "Worried", 2 },
	},
	-- The dig: Reyes on the radio at ease, then calling it in.
	Dig = {
		{ 0.3, "Bravo", "Command, Bravo. All quiet down here.", 1, "Bored", 1.2 },
		{ 3.2, "Bravo", "...Command?", 1, "Alarmed", 0.8 },
		{ 5.0, "Bravo", "Command, Bravo! Contact, all sides!", 1, "Shout", 1.5 },
	},
	Long = {
		{
			0.3,
			"Goober",
			`Find them, Commander. {GOLD}Bring them home.{END} Every one of them, whatever it takes down there.`,
			"Determined",
		},
	},
	-- The longest line in the game, and it as long as a German one.
	Longest = {
		{
			0.3,
			"Goober",
			`Your guns are loaded with {GOLD}crystal rounds.{END} Break every crystal that falls.`,
			"Determined",
		},
	},
	German = {
		{
			0.3,
			"Goober",
			`Your guns are loaded with brand new {GOLD}crystal rounds.{END} Break every single crystal that falls down from the sky.`,
			"Determined",
		},
	},
	-- Letters measured only once the line is up, and a language with no spaces to wrap at.
	Russian = {
		{
			0.3,
			"Goober",
			`Ваше оружие заряжено {GOLD}кристальными патронами.{END} Разбейте каждый падающий кристалл.`,
			"Determined",
		},
	},
	Japanese = {
		{
			0.3,
			"Goober",
			`武器にはクリスタル弾が装填されています。{GOLD}落ちてくるクリスタル{END}をすべて破壊してください。頼みましたよ、司令官。`,
			"Determined",
		},
	},
	Leave = {
		{ 0.3, "Goober", `Clean lift. Next stop: {GOLD}orbit{END}.`, "Wink", 0.8 },
	},
	Goober = {
		{ 0.4, "Goober", "Commander? There's nobody left to send.", "Worried", 1.4 },
		{ 3.6, "Goober", "...Opening the bay.", "Sad", 1.1 },
		{ 7.0, "Goober", `Find them, Commander. {GOLD}Bring them home.{END}`, "Determined", 1.4 },
	},
	-- The crystal field (PlanTutorial.md section 3): the scan, the four found, alive, and a "?" and a "!" beside it.
	Field = {
		{ 0.3, "Goober", `Commander, I'm getting something from the crystals. {GOLD}Scanning.{END}`, "Scanning", 2 },
		{ 4.6, "Goober", `There! Four of them... {GOLD}inside?{END}`, "Surprised", 2.2 },
		{ 8.4, "Goober", `They're {GOLD}alive!{END} That's why we lost them.`, "Glad", 2 },
		{ 11.6, "Goober", "Nothing gets through that.", "Worried", 1.8 },
		{ 14.2, "Goober", `Not the Cannon! {GOLD}It'd take them with it.{END}`, "Alarmed", 9 },
		{ 15.3, "Cut" },
	},
	Shop = {
		{ 0.5, "Goober", "Welcome, squad! Have a look.", "Wink", 1.4 },
		{ 3.6, "Goober", "Sold! Pleasure doing business.", "Sold", 1.4 },
		{ 7.0, "Goober", "Selling it? Fine... half price.", "Sad", 1.2 },
		{ 10.2, "Goober", `A {GOLD}Mythic{END} chest?!`, "Wow", 2 },
	},
}
local function bar(isTop: boolean): Frame
	return create("Frame")({
		Name = if isTop then "Top" else "Bottom",
		AnchorPoint = Vector2.new(0, if isTop then 0 else 1),
		Position = UDim2.fromScale(0, if isTop then 0 else 1),
		Size = function()
			return UDim2.fromScale(1, sceneBar.Share(BARS))
		end,
		BackgroundColor3 = Color3.new(0, 0, 0),
		BorderSizePixel = 0,
		ZIndex = 0,
	})
end

return {
	vide = vide,
	controls = {
		Moment = {
			"Pods",
			"Loss",
			"Dig",
			"Long",
			"Longest",
			"German",
			"Russian",
			"Japanese",
			"Leave",
			"Goober",
			"Field",
			"Shop",
		},
	},
	story = function(props)
		local moment = props.controls.Moment()
		TypedLine.Warm(Theme.Font.Bold)
		TypedLine.Warm(Theme.Font.Display)

		local skipScale = Theme.HudScale(Workspace.CurrentCamera.ViewportSize.Y)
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
				Position = UDim2.new(1, math.round(-28 * skipScale), 1 - sceneBar.Share(BARS) / 2, 0),
				Size = UDim2.fromOffset(356, 66),
				BackgroundTransparency = 1,
				create("UIScale")({ Scale = skipScale }),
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
			return sceneBar.Share(BARS)
		end)

		local goober = Goober.New(clock, {
			Sheet = `{FACE}echo_face.png`,
			Glow = `{FACE}echo_face_glow.png`,
			Bezel = `{FACE}echo_bezel.png`,
			Voxel = `{FACE}echo_voxel.png`,
			Clock = clock,
		})

		bravoFace.SetClock(clock)
		local squad = {}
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
				elseif kind == "Goober" then
					radio.Say(beat[3], Goober.NAME, Goober.COLOR, beat[5], goober, beat[4])
				elseif kind == "Bravo" then
					local index = beat[4]
					squad[index] = squad[index] or Bravo.New(index)
					local name = ({ "REYES", "KANE", "MIRA", "DOC" })[index]
					local color = SQUAD[({ "Reyes", "Kane", "Mira", "Doc" })[index]]
					radio.Say(beat[3], name, color, beat[6], squad[index], beat[5])
				else
					radio.Say(beat[3], beat[4], beat[5], beat[6])
				end
			end
			radio.Step(now)
		end)

		return root
	end,
}

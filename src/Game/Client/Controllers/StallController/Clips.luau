-- The trader robot's and the Mythic Chest's clips (Animations.md sections 65 and 66): each one's uploaded id, its
-- length, whether it loops, its events (seconds into it) and the moods its face takes on the way.
-- `RobotCave` is the cave map's way in and way out, for the robot with a drill: no code plays them yet. Written by
-- Assets/models/TraderRobot/anim/game_clips.py from the clips' clips.json and ids.json: never edited by hand.
export type TClip = {
	Id: number,
	Seconds: number,
	IsLooped: boolean,
	Events: { [string]: number },
	-- (seconds, mood) in order.
	Faces: { { any } },
}

local function clip(
	id: number,
	seconds: number,
	isLooped: boolean,
	events: { [string]: number },
	faces: { { any } }
): TClip
	return table.freeze({
		Id = id,
		Seconds = seconds,
		IsLooped = isLooped,
		Events = table.freeze(events),
		Faces = table.freeze(faces),
	})
end

return table.freeze({
	Robot = table.freeze({
		Cheese = clip(97522029385493, 2.8, false, { Jump = 0.3 }, { { 0.05, "Wow" } }),
		SixSeven = clip(
			74412241993712,
			2.8,
			false,
			{ Weigh = 0.45 },
			{ { 0.2, "Thinking" }, { 2.05, "Wink" }, { 2.55, "Content" } }
		),
		Idle = clip(100238110489737, 7.2, true, {}, { { 0.45, "Content" } }),
		Arrive = clip(
			109645179097646,
			4.6,
			false,
			{ Brake = 0.9, Stop = 1.45, Bow = 3, Cap = 3.1, Rise = 3.5 },
			{ { 0, "Scared" }, { 1.55, "Surprised" }, { 2.3, "Glad" }, { 3.1, "Wink" }, { 3.9, "Glad" } }
		),
		Setup = clip(
			102115040409636,
			3.7,
			false,
			{ Counter = 0.7833, Cards = 1.5667, Abilities = 1.9667, Shredder = 2.6667 },
			{ { 0.15, "Determined" }, { 0.8833, "Glad" }, { 2.3667, "Determined" }, { 2.8667, "Glad" } }
		),
		Stock = clip(96789732605906, 8.1, false, {
			Take7 = 0.45,
			Set7 = 0.75,
			Take6 = 1.15,
			Set6 = 1.45,
			Take5 = 1.85,
			Take3 = 2,
			Set5 = 2.15,
			Set3 = 2.3,
			TakeDice = 2.5,
			Take2 = 2.7,
			Dice = 2.7833,
			Set2 = 3,
			Set4 = 3.3,
			Take1 = 3.4,
			Set1 = 3.7,
			TakeCards = 3.8,
			Cards = 4.2,
			TakeAbilities = 4.3,
			Abilities = 4.7,
			TakePotion3 = 5.1,
			TakePotion2 = 5.4,
			Potion3 = 5.4667,
			Potion2 = 5.7667,
			TakePotion4 = 5.8667,
			TakePotion1 = 6.1667,
			Potion4 = 6.2167,
			Potion1 = 6.5167,
		}, {
			{ 0.2, "Thinking" },
			{ 0.75, "Glad" },
			{ 2.5, "Wink" },
			{ 3.4, "Glad" },
			{ 3.7, "Determined" },
			{ 5.4, "Glad" },
			{ 7.8, "Content" },
		}),
		Reroll = clip(117826908706615, 6.3, false, {
			Sweep = 0.5,
			Take7 = 1.5,
			Set7 = 1.8,
			Take6 = 2.2,
			Set6 = 2.5,
			Take5 = 2.9,
			Take3 = 3.05,
			Set5 = 3.2,
			Set3 = 3.35,
			Take2 = 3.75,
			Set2 = 4.05,
			Take1 = 4.45,
			Set1 = 4.75,
			Voila = 5.3,
		}, { { 0.2, "Determined" }, { 1.4, "Thinking" }, { 1.8, "Glad" }, { 5.3, "Wink" }, { 6, "Content" } }),
		SnapLeft = clip(
			94202103639420,
			1.6,
			false,
			{ Snap = 0.4167, Point = 0.65 },
			{ { 0.2, "Determined" }, { 0.4167, "Wink" }, { 1.35, "Content" } }
		),
		SnapRight = clip(
			94488379538591,
			1.6,
			false,
			{ Snap = 0.4167, Point = 0.65 },
			{ { 0.2, "Determined" }, { 0.4167, "Wink" }, { 1.35, "Content" } }
		),
		Sold = clip(
			108975928253272,
			1.5,
			false,
			{ Tip = 0.4 },
			{ { 0.15, "Surprised" }, { 0.4, "Sold" }, { 1.3, "Glad" } }
		),
		Thanks = clip(
			77822253466654,
			1.9,
			false,
			{ Bow = 0.6167 },
			{ { 0.15, "Glad" }, { 0.6167, "Tender" }, { 1.65, "Glad" } }
		),
		Shrug = clip(104165303798983, 1.8, false, { Shrug = 0.4167 }, { { 0.1167, "Confused" }, { 1.55, "Content" } }),
		Sad = clip(
			112103019890147,
			2.3,
			false,
			{ Bite = 0.9 },
			{ { 0.2, "Worried" }, { 0.9, "Scared" }, { 1.25, "Sad" }, { 2.05, "Content" } }
		),
		Wow = clip(
			104224661831923,
			2.8,
			false,
			{ Jump = 0.3, Land = 0.9667, Clap1 = 1.4167, Clap2 = 1.6667 },
			{ { 0.1167, "Surprised" }, { 0.3, "Wow" }, { 2.5, "Glad" } }
		),
		Welcome = clip(
			133664083829732,
			2.6,
			false,
			{ Present = 0.7167 },
			{ { 0.2, "Glad" }, { 0.7167, "Wink" }, { 1.6167, "Glad" }, { 2.4, "Content" } }
		),
		Leave = clip(
			137854615170255,
			3.5,
			false,
			{ Wave = 0.5, Crouch = 1.95, Launch = 2.3 },
			{ { 0.2, "Glad" }, { 0.5, "Wink" }, { 1.5, "Glad" }, { 1.95, "Determined" } }
		),
	}),
	RobotCave = table.freeze({
		CaveArrive = clip(131563981748403, 5.7, false, {
			Crack = 0.1,
			BreakThrough = 0.5,
			Clear = 2.2,
			Brake = 2.6,
			Stop = 2.95,
			Dust1 = 4.0333,
			Bow = 4.1,
			Dust2 = 4.3667,
			Rise = 4.6,
			Cap = 4.75,
		}, {
			{ 0, "Determined" },
			{ 1.5333, "Worried" },
			{ 1.9, "Determined" },
			{ 2.3167, "Surprised" },
			{ 3.3667, "Glad" },
			{ 4.7167, "Wink" },
			{ 5.35, "Glad" },
		}),
		CaveLeave = clip(
			104902046990280,
			4.8,
			false,
			{ Wave = 0.5, Crouch = 1.95, Launch = 2.3, Bite = 2.5, Under = 4.6 },
			{
				{ 0.2, "Glad" },
				{ 0.5, "Wink" },
				{ 1.4, "Glad" },
				{ 1.75, "Determined" },
				{ 2.5333, "Surprised" },
				{ 2.85, "Determined" },
				{ 3.1, "Glad" },
			}
		),
	}),
	Chest = table.freeze({
		Hover = clip(137587289772633, 5, true, {
			Flap1 = 0.6167,
			Gust1 = 0.85,
			Flap2 = 1.45,
			Gust2 = 1.6833,
			Flap3 = 2.2833,
			Gust3 = 2.5333,
			Flap4 = 3.1167,
			Gust4 = 3.3667,
			Flap5 = 3.95,
			Gust5 = 4.2,
			Flap6 = 4.7833,
		}, {}),
		Fly = clip(
			78829453297327,
			2,
			true,
			{ Flap1 = 0.5, Gust1 = 0.6833, Flap2 = 1.1667, Gust2 = 1.3667, Flap3 = 1.8333 },
			{}
		),
		OpenHover = clip(96976009319779, 5, true, {
			Flap1 = 0.6167,
			Gust1 = 0.85,
			Flap2 = 1.4333,
			Gust2 = 1.6833,
			Flap3 = 2.2833,
			Gust3 = 2.5333,
			Flap4 = 3.1333,
			Gust4 = 3.3667,
			Flap5 = 3.95,
			Gust5 = 4.2,
			Flap6 = 4.7833,
		}, {}),
		Rise = clip(100045803119448, 3.3, false, {
			Launch = 0.2667,
			Burst = 0.6167,
			Roar = 0.9,
			Flap1 = 0.9333,
			Gust1 = 1.0667,
			Snap = 1.5,
			Flap2 = 1.7,
			Gust2 = 1.8833,
			Shake = 1.9667,
			Flap3 = 2.3833,
			Gust3 = 2.5833,
			Flap4 = 3.1,
		}, {}),
		Peek = clip(106923720085615, 2.5, false, {
			Peek = 0.3,
			Flap1 = 0.6167,
			Gust1 = 0.8667,
			Snap = 1.0667,
			Clack1 = 1.3667,
			Flap2 = 1.4333,
			Clack2 = 1.5667,
			Gust2 = 1.7,
			Flap3 = 2.2833,
		}, {}),
		Take = clip(92985364912023, 0.9667, false, { Flip = 0.1667, Over = 0.45, Go = 0.6667, Flap1 = 0.7667 }, {}),
		Brake = clip(110283414209713, 0.9, false, { Flare = 0.1333, Flap1 = 0.6 }, {}),
		Open = clip(110009447301717, 3.3, false, {
			Knock1 = 0.0167,
			Knock2 = 0.1833,
			Knock3 = 0.3333,
			Knock4 = 0.4833,
			Flap1 = 0.5833,
			Knock5 = 0.6167,
			Knock6 = 0.7333,
			Gust1 = 0.7833,
			Knock7 = 0.8667,
			Tease = 0.9667,
			Knock8 = 0.9833,
			Knock9 = 1.1,
			Flap2 = 1.1833,
			Knock10 = 1.2167,
			Knock11 = 1.3333,
			Gust2 = 1.3333,
			Knock12 = 1.45,
			Knock13 = 1.55,
			Flap3 = 1.6,
			Knock14 = 1.65,
			Hush = 1.75,
			Gust3 = 1.9167,
			Pop = 2,
			Flap4 = 2.3333,
			Gust4 = 2.6167,
			Flap5 = 3.1167,
		}, {}),
		Spit = clip(109335687291592, 0.8333, false, { Spit = 0.1, Flap1 = 0.6 }, {}),
		Close = clip(
			91482221566468,
			1.6667,
			false,
			{ Snap = 0.3, Shimmy = 0.5333, Flap1 = 0.6167, Gust1 = 0.8667, Flap2 = 1.45 },
			{}
		),
		Dive = clip(
			105534728362322,
			1.6,
			false,
			{ Rear = 0.1333, Clack = 0.3, Flap1 = 0.5333, Tuck = 0.7, Gust1 = 0.7167 },
			{}
		),
	}),
})

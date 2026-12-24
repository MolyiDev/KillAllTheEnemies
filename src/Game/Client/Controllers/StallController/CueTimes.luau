-- When each of the stall's clips plays each of its cues (Sounds.Stall): seconds into the clip the sound starts (`At`,
-- its lead before the clip's event: negative where the event comes sooner, and the game starts the sound that far in),
-- its level against its bank line (`Db`), its speed (`Speed`, a run's climb) and a climb a step of a run the caller counts
-- (`Climb`). Written by Assets/sounds/Review/Stall/ship.py from the picks and the clips' events: never edited by hand.
export type TCue = { At: number, Cue: string, Db: number?, Speed: number?, Climb: number? }

local robot: { [string]: { TCue } } = {
	Arrive = {
		{ At = 0.000, Cue = "ArmsArrive" },
		{ At = 0.000, Cue = "Fall" },
		{ At = 0.665, Cue = "Brake" },
		{ At = 2.586, Cue = "Cap" },
	},
	Cheese = {
		{ At = 0.000, Cue = "ArmsCheese" },
		{ At = 0.186, Cue = "Cap", Db = 2 },
		{ At = 0.251, Cue = "Jump" },
	},
	Leave = {
		{ At = 0.000, Cue = "ArmsLeave" },
		{ At = 1.810, Cue = "Charge" },
		{ At = 2.116, Cue = "Launch" },
	},
	Reroll = {
		{ At = 0.000, Cue = "ArmsReroll" },
		{ At = 0.365, Cue = "Sweep" },
		{ At = 1.243, Cue = "Draw" },
		{ At = 1.723, Cue = "Set" },
		{ At = 1.943, Cue = "Draw" },
		{ At = 2.423, Cue = "Set", Speed = 1.0300 },
		{ At = 2.643, Cue = "Draw" },
		{ At = 2.793, Cue = "Draw" },
		{ At = 3.123, Cue = "Set", Speed = 1.0609 },
		{ At = 3.273, Cue = "Set", Speed = 1.0927 },
		{ At = 3.493, Cue = "Draw" },
		{ At = 3.973, Cue = "Set", Speed = 1.1255 },
		{ At = 4.193, Cue = "Draw" },
		{ At = 4.673, Cue = "Set", Speed = 1.1593 },
	},
	Sad = {
		{ At = 0.000, Cue = "ArmsSad" },
	},
	Setup = {
		{ At = 0.000, Cue = "ArmsSetup" },
		{ At = 0.756, Cue = "Stands", Db = 2 },
		{ At = 1.540, Cue = "Stands" },
		{ At = 1.940, Cue = "Stands" },
		{ At = 2.640, Cue = "Stands", Db = 1 },
	},
	Shrug = {
		{ At = 0.000, Cue = "ArmsShrug" },
	},
	SixSeven = {
		{ At = 0.000, Cue = "ArmsSixSeven" },
	},
	SnapLeft = {
		{ At = 0.000, Cue = "ArmsSnapLeft" },
		{ At = 0.326, Cue = "Snap" },
	},
	SnapRight = {
		{ At = 0.000, Cue = "ArmsSnapRight" },
		{ At = 0.326, Cue = "Snap" },
	},
	Sold = {
		{ At = 0.000, Cue = "ArmsSold" },
		{ At = 0.056, Cue = "Cap" },
	},
	Stock = {
		{ At = 0.000, Cue = "ArmsStock" },
		{ At = 0.193, Cue = "Draw" },
		{ At = 0.673, Cue = "Set" },
		{ At = 0.893, Cue = "Draw" },
		{ At = 1.373, Cue = "Set", Speed = 1.0300 },
		{ At = 1.593, Cue = "Draw" },
		{ At = 1.743, Cue = "Draw" },
		{ At = 2.073, Cue = "Set", Speed = 1.0609 },
		{ At = 2.223, Cue = "Set", Speed = 1.0927 },
		{ At = 2.443, Cue = "Draw" },
		{ At = 2.589, Cue = "Dice" },
		{ At = 2.923, Cue = "Set", Speed = 1.1255 },
		{ At = 3.143, Cue = "Draw" },
		{ At = 3.223, Cue = "Set", Speed = 1.1593 },
		{ At = 3.543, Cue = "Draw" },
		{ At = 3.623, Cue = "Set", Speed = 1.1941 },
		{ At = 4.043, Cue = "Draw" },
		{ At = 4.180, Cue = "Vases" },
		{ At = 4.680, Cue = "Vases" },
		{ At = 4.843, Cue = "Draw" },
		{ At = 5.143, Cue = "Draw" },
		{ At = 5.610, Cue = "Draw" },
		{ At = 5.910, Cue = "Draw" },
	},
	Thanks = {
		{ At = 0.000, Cue = "ArmsThanks" },
	},
	Welcome = {
		{ At = 0.000, Cue = "ArmsWelcome" },
	},
	Wow = {
		{ At = 0.000, Cue = "ArmsWow" },
		{ At = 0.186, Cue = "Cap", Db = 2 },
		{ At = 0.251, Cue = "Jump" },
		{ At = 1.340, Cue = "Clap" },
	},
}

local chest: { [string]: { TCue } } = {
	Brake = {
		{ At = -0.218, Cue = "ChestBrake" },
		{ At = 0.338, Cue = "Wings", Db = 1 },
	},
	Close = {
		{ At = 0.130, Cue = "Slam" },
		{ At = 0.355, Cue = "Wings" },
		{ At = 0.452, Cue = "Shimmy" },
		{ At = 1.188, Cue = "Wings" },
	},
	Dive = {
		{ At = -0.029, Cue = "Dive" },
		{ At = 0.180, Cue = "Clack" },
		{ At = 0.271, Cue = "Wings", Db = 1 },
	},
	Fly = {
		{ At = 0.238, Cue = "Wings", Db = 1 },
		{ At = 0.905, Cue = "Wings", Db = 1 },
		{ At = 1.571, Cue = "Wings", Db = 1 },
	},
	Hover = {
		{ At = 0.355, Cue = "Wings", Db = -2 },
		{ At = 1.188, Cue = "Wings", Db = -2 },
		{ At = 2.021, Cue = "Wings", Db = -2 },
		{ At = 2.855, Cue = "Wings", Db = -2 },
		{ At = 3.688, Cue = "Wings", Db = -2 },
		{ At = 4.521, Cue = "Wings", Db = -2 },
	},
	Open = {
		{ At = -0.083, Cue = "Rattle", Db = -4 },
		{ At = 0.083, Cue = "Rattle", Db = -3.69, Speed = 1.0060 },
		{ At = 0.233, Cue = "Rattle", Db = -3.38, Speed = 1.0120 },
		{ At = 0.321, Cue = "Wings" },
		{ At = 0.383, Cue = "Rattle", Db = -3.08, Speed = 1.0181 },
		{ At = 0.517, Cue = "Rattle", Db = -2.77, Speed = 1.0242 },
		{ At = 0.633, Cue = "Rattle", Db = -2.46, Speed = 1.0304 },
		{ At = 0.767, Cue = "Rattle", Db = -2.15, Speed = 1.0365 },
		{ At = 0.883, Cue = "Rattle", Db = -1.85, Speed = 1.0428 },
		{ At = 0.921, Cue = "Wings" },
		{ At = 1.000, Cue = "Rattle", Db = -1.54, Speed = 1.0490 },
		{ At = 1.117, Cue = "Rattle", Db = -1.23, Speed = 1.0553 },
		{ At = 1.233, Cue = "Rattle", Db = -0.92, Speed = 1.0616 },
		{ At = 1.338, Cue = "Wings" },
		{ At = 1.350, Cue = "Rattle", Db = -0.62, Speed = 1.0680 },
		{ At = 1.450, Cue = "Rattle", Db = -0.31, Speed = 1.0744 },
		{ At = 1.550, Cue = "Rattle", Speed = 1.0809 },
		{ At = 1.706, Cue = "Pop" },
		{ At = 2.071, Cue = "Wings" },
		{ At = 2.855, Cue = "Wings" },
	},
	OpenHover = {
		{ At = 0.355, Cue = "Wings", Db = -2 },
		{ At = 1.171, Cue = "Wings", Db = -2 },
		{ At = 2.021, Cue = "Wings", Db = -2 },
		{ At = 2.871, Cue = "Wings", Db = -2 },
		{ At = 3.688, Cue = "Wings", Db = -2 },
		{ At = 4.521, Cue = "Wings", Db = -2 },
	},
	Peek = {
		{ At = 0.139, Cue = "Peek" },
		{ At = 0.355, Cue = "Wings", Db = -1 },
		{ At = 0.897, Cue = "Slam" },
		{ At = 1.171, Cue = "Wings", Db = -1 },
		{ At = 1.247, Cue = "Clack" },
		{ At = 1.447, Cue = "Clack" },
		{ At = 2.021, Cue = "Wings", Db = -1 },
	},
	Rise = {
		{ At = 0.000, Cue = "Hole" },
		{ At = 0.671, Cue = "Wings" },
		{ At = 0.730, Cue = "Roar" },
		{ At = 1.330, Cue = "Slam" },
		{ At = 1.438, Cue = "Wings" },
		{ At = 1.847, Cue = "Shake" },
		{ At = 2.121, Cue = "Wings" },
		{ At = 2.838, Cue = "Wings" },
	},
	Spit = {
		{ At = -0.020, Cue = "Spit", Climb = 0.07 },
		{ At = 0.338, Cue = "Wings", Db = 1 },
	},
	Take = {
		{ At = 0.047, Cue = "Flip" },
		{ At = 0.505, Cue = "Wings", Db = 1 },
	},
}

-- On a map with a rock roof: his way in and out (Assets/sounds/Review/CaveDrills/goober/ship.py).
local robotCave: { [string]: { TCue } } = {
	CaveArrive = {
		{ At = 0.000, Cue = "ArmsCaveArrive" },
		{ At = 0.000, Cue = "CaveIn" },
		{ At = 2.500, Cue = "CaveBrake" },
		{ At = 2.600, Cue = "CaveSettle" },
		{ At = 3.998, Cue = "CaveDust" },
		{ At = 4.332, Cue = "CaveDust" },
		{ At = 4.486, Cue = "CaveCap" },
	},
	CaveLeave = {
		{ At = 0.000, Cue = "ArmsCaveLeave" },
		{ At = 1.450, Cue = "CaveDown" },
	},
}

for _, clips in { robot, robotCave, chest } do
	for _, cues in clips do
		for _, cue in cues do
			table.freeze(cue)
		end
		table.freeze(cues)
	end
	table.freeze(clips)
end

return table.freeze({
	Robot = robot,
	RobotCave = robotCave,
	Chest = chest,
	-- What the game plays on its own beat (a buy, a refusal, a relic landing in the shredder): how far into the take
	-- that beat comes.
	Leads = table.freeze({ Bought = 0.076, Refused = 0.097, Shredder = 0.197, Set = 0.077 }),
})

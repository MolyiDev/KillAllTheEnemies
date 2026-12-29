-- Its pictures, drawn by Assets/effects/core/lava/textures.py and rim/layout.py; written by images.py from their ids (ids.json), never by hand.
local Images = {
	Low = "rbxassetid://139427080565300",
	Mid = "rbxassetid://123007221154787",
	High = "rbxassetid://126774548272137",
	-- The skin as it sets on fresh lava, thinnest first.
	Grow1 = "rbxassetid://86967463772724",
	Grow2 = "rbxassetid://85213730042612",
	Grow3 = "rbxassetid://123771785514272",
	Fall = "rbxassetid://117650036014791",
	-- What a river carries down (8 studs wide, 16 long).
	Flow = "rbxassetid://111619952990223",
	-- The great lava of a giant's fight: the old crust that drifts over its skin (128 studs).
	Raft = "rbxassetid://108233295766184",
	-- And the light in the joints of the floor while it is told of (64 studs), and what runs down a flight of steps (32).
	Joints = "rbxassetid://100994863852019",
	Run = "rbxassetid://77874228192814",
	-- Light in the air.
	Veil = "rbxassetid://92187267922965",
	-- The violet lightning, a bolt a picture.
	Bolts = { "rbxassetid://105791063769093", "rbxassetid://86713781550340", "rbxassetid://124944933397952" },
	-- By map, and by map and stage (_2) for the later ones: the great pool's cooled shore, the other lava's in as many pictures as it takes, the same with the
	-- skin in it (for what lies still), and the scorched floor with the lava's light on it.
	Pool = { FossilDig = "rbxassetid://79813400499213", SpiderCave = "rbxassetid://132656560938014" } :: { [string]: string },
	Arms = {
		FossilDig = { "rbxassetid://119534116007193", "rbxassetid://73579467438669", "rbxassetid://93699530714390" },
		FossilDig_2 = {
			"rbxassetid://110926419888377",
			"rbxassetid://85868706212849",
			"rbxassetid://72023531845672",
			"rbxassetid://126974684612109",
		},
		FossilDig_3 = {
			"rbxassetid://118187832659578",
			"rbxassetid://96166101176628",
			"rbxassetid://111567820358385",
			"rbxassetid://124921347358086",
			"rbxassetid://114036894714105",
		},
		FossilDig_4 = {
			"rbxassetid://91560669942010",
			"rbxassetid://134507231333267",
			"rbxassetid://89161488584515",
			"rbxassetid://87662485653267",
			"rbxassetid://138933713078403",
		},
		SpiderCave = { "rbxassetid://86463143331018", "rbxassetid://129779194572574", "rbxassetid://102174396847388" },
		SpiderCave_2 = {
			"rbxassetid://138159070215419",
			"rbxassetid://92200509188741",
			"rbxassetid://123970906704243",
			"rbxassetid://108356029868511",
		},
		SpiderCave_3 = {
			"rbxassetid://81606581179323",
			"rbxassetid://103619103880588",
			"rbxassetid://127243701562084",
			"rbxassetid://76918086545680",
		},
		SpiderCave_4 = {
			"rbxassetid://93205855866644",
			"rbxassetid://112906641715798",
			"rbxassetid://117795783010954",
			"rbxassetid://129358929810122",
		},
	} :: { [string]: { string } },
	Still = {
		FossilDig = { "rbxassetid://90155963222858", "rbxassetid://122862128614125", "rbxassetid://136774315070571" },
		FossilDig_2 = {
			"rbxassetid://81337438157495",
			"rbxassetid://133021976876768",
			"rbxassetid://109689769650455",
			"rbxassetid://131325724719433",
		},
		FossilDig_3 = {
			"rbxassetid://76791250704517",
			"rbxassetid://130275438257721",
			"rbxassetid://116092641224224",
			"rbxassetid://117667304872041",
			"rbxassetid://126360998767272",
		},
		FossilDig_4 = {
			"rbxassetid://127236459645088",
			"rbxassetid://78058828423891",
			"rbxassetid://102259387547542",
			"rbxassetid://94173940061013",
			"rbxassetid://133705390038481",
		},
		SpiderCave = { "rbxassetid://140267553466061", "rbxassetid://119305986578058", "rbxassetid://125413898248169" },
		SpiderCave_2 = {
			"rbxassetid://136377722619080",
			"rbxassetid://105971161197931",
			"rbxassetid://115653303845462",
			"rbxassetid://136948450298904",
		},
		SpiderCave_3 = {
			"rbxassetid://92146731126206",
			"rbxassetid://88268187775842",
			"rbxassetid://118074104352125",
			"rbxassetid://87712085041396",
		},
		SpiderCave_4 = {
			"rbxassetid://75380288478235",
			"rbxassetid://96283250923171",
			"rbxassetid://100566952558005",
			"rbxassetid://131990008930897",
		},
	} :: { [string]: { string } },
	-- A Neon's side is as bright as its top: the cooled rock's colour over those that are seen.
	Side = { FossilDig = "rbxassetid://119790714856820", SpiderCave = "rbxassetid://128507280976986" } :: { [string]: string },
	Ground = {
		FossilDig = "rbxassetid://101450095855816",
		FossilDig_2 = "rbxassetid://115756575750023",
		FossilDig_3 = "rbxassetid://95752530630124",
		FossilDig_4 = "rbxassetid://77416250916872",
		SpiderCave = "rbxassetid://115503728467057",
		SpiderCave_2 = "rbxassetid://89327024969113",
		SpiderCave_3 = "rbxassetid://92602994325588",
		SpiderCave_4 = "rbxassetid://102538671997443",
	} :: { [string]: string },
}

return Images

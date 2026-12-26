-- The emote wheel (UI/EmoteWheel) over a match, its hand worked by a script, for rur:
--   rur-native sequence --headless --offline --rojo <game.project.json without its comments> \
--     --story tools/uimatt/EmoteWheel.story.luau --viewport 1920x1080 --scale 1 --background 40,40,60 \
--     --from 0 --duration 3.2 --fps 60 --controls '{"Moment": "Film", "Device": "PC"}' --dir <out>
-- Moment: Film (it opens, points round and is let go on one), FilmEight (the same with eight slots), Middle (let go in
-- the middle: nothing plays), Refused (let go on a locked one); at rest Four to Eight (every slot full), Locked (three
-- pointed at that are not owned), New, NewLocked, NewEight (HUSS, AURA, FLOSS and COPY ME), Empty (five slots, one empty), EmptyPicked, Nothing (no emote on it), Open (nothing pointed at), Latched (a tap opened
-- it); BareFour and BareEight (no words, as the locker draws it, at its size).
-- Device: PC (the mouse), Pad (the right stick), Phone (the hand button, a tap). Long: every word 40% longer.
-- Dark: false leaves the dark out, to lay it over a picture. rur reads the project file as plain JSON.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterPlayer = game:GetService("StarterPlayer")
local vide = require(ReplicatedStorage.Packages.vide)
local GlobalClient = StarterPlayer.StarterPlayerScripts.GlobalClient
local BakedLooks = require(GlobalClient.UI.BakedLooks)
local EmoteButton = require(GlobalClient.UI.EmoteButton)
local EmoteWheel = require(GlobalClient.UI.EmoteWheel)
local EmoteWheelArt = require(GlobalClient.UI.EmoteWheelArt)
local Icons = require(GlobalClient.UI.Icons)
local Pad = require(GlobalClient.UI.Pad)
local Translate = require(GlobalClient.UI.Translate)
local DataCore = require(ReplicatedStorage.GlobalShared.Core.DataCore)
local KeyImages = require(ReplicatedStorage.GlobalShared.Utils.KeyImages)
local EEmotesIds = require(ReplicatedStorage.Types.Enums.Data.EEmotesIds)

local create = vide.create
local source = vide.source

local ROOT = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/ui/"
-- The size the locker draws the wheel at.
local LOCKER = 0.55
local D, S, W, G, R =
	EEmotesIds.Dap, EEmotesIds.SixSeven, EEmotesIds.Wave, EEmotesIds.Gangnam, EEmotesIds.RockPaperScissors
local H, A, F, C = EEmotesIds.Huss, EEmotesIds.Aura, EEmotesIds.Floss, EEmotesIds.CopyMe
-- The hands' pictures before they are on an atlas page: each emote's from its file.
local FILES = {
	[D] = "emote_dap",
	[S] = "emote_six_seven",
	[W] = "emote_wave",
	[G] = "emote_gangnam",
	[R] = "emote_rps",
	[H] = "emote_huss",
	[A] = "emote_aura",
	[F] = "emote_floss",
	[C] = "emote_copy_me",
}
local FOUR = { D, S, W, G }
local EIGHT = { D, S, W, G, R, D, S, W }

type TScene = {
	Slots: { number },
	-- The ids not owned.
	Locked: { [number]: boolean }?,
	-- (seconds, the slot pointed at from then).
	Points: { { number } }?,
	-- When it opens and is let go (nil: it stands open).
	Open: number?,
	Go: number?,
	IsBare: boolean?,
	IsLatched: boolean?,
}
local MOMENTS: { [string]: TScene } = {
	Film = {
		Slots = FOUR,
		Open = 0.3,
		Points = { { 0, 0 }, { 0.78, 2 }, { 1.16, 3 }, { 1.5, 4 }, { 1.86, 1 } },
		Go = 2.45,
	},
	FilmEight = {
		Slots = EIGHT,
		Open = 0.3,
		Points = {
			{ 0, 0 },
			{ 0.8, 2 },
			{ 0.95, 3 },
			{ 1.1, 4 },
			{ 1.25, 5 },
			{ 1.4, 6 },
			{ 1.55, 7 },
			{ 1.7, 8 },
			{ 1.85, 1 },
		},
		Go = 2.45,
	},
	Middle = { Slots = FOUR, Open = 0.3, Points = { { 0, 0 }, { 0.8, 2 }, { 1.3, 0 } }, Go = 1.8 },
	Refused = { Slots = FOUR, Locked = { [D] = true }, Open = 0.3, Points = { { 0, 0 }, { 0.8, 1 } }, Go = 1.5 },
	Four = { Slots = FOUR, Points = { { 0, 1 } } },
	Five = { Slots = { D, S, W, G, R }, Points = { { 0, 2 } } },
	Six = { Slots = { D, S, W, G, R, W }, Points = { { 0, 3 } } },
	Seven = { Slots = { D, S, W, G, R, W, S }, Points = { { 0, 5 } } },
	Eight = { Slots = EIGHT, Points = { { 0, 8 } } },
	Locked = { Slots = FOUR, Locked = { [D] = true, [S] = true, [G] = true }, Points = { { 0, 1 } } },
	Empty = { Slots = { D, S, W, G, 0 }, Locked = { [D] = true }, Points = { { 0, 3 } } },
	EmptyPicked = { Slots = { D, 0, W, R, 0, S }, Points = { { 0, 2 } } },
	New = { Slots = { H, A, F, C }, Points = { { 0, 1 } } },
	NewLocked = {
		Slots = { H, A, F, C },
		Locked = { [H] = true, [A] = true, [F] = true, [C] = true },
		Points = { { 0, 1 } },
	},
	NewEight = {
		Slots = { H, D, A, S, F, G, C, R },
		Locked = { [H] = true, [A] = true, [F] = true, [C] = true },
		Points = { { 0, 3 } },
	},
	Nothing = { Slots = { 0, 0, 0, 0 } },
	Open = { Slots = FOUR },
	Latched = { Slots = FOUR, Points = { { 0, 1 } }, IsLatched = true },
	BareFour = { Slots = FOUR, Locked = { [D] = true }, Points = { { 0, 2 } }, IsBare = true },
	BareEight = { Slots = { D, S, W, R, 0, D, R, 0 }, Locked = { [R] = true }, Points = { { 0, 5 } }, IsBare = true },
}

return {
	vide = vide,
	controls = {
		Moment = {
			"Film",
			"FilmEight",
			"Middle",
			"Refused",
			"Four",
			"Five",
			"Six",
			"Seven",
			"Eight",
			"Locked",
			"Empty",
			"EmptyPicked",
			"New",
			"NewLocked",
			"NewEight",
			"Nothing",
			"Open",
			"Latched",
			"BareFour",
			"BareEight",
		},
		Device = { "PC", "Pad", "Phone" },
		Long = false,
		Dark = true,
	},
	story = function(props)
		local moment = MOMENTS[props.controls.Moment()]
		local device = props.controls.Device()
		local isPhone = device == "Phone"
		Pad.IsTouch(isPhone)
		Pad.IsActive(device == "Pad")
		if props.controls.Long() then Translate.SetPseudo(true) end

		local slots: { EmoteWheel.TSlot } = {}
		for index, id in moment.Slots do
			local emote = DataCore.Emotes.ById[id]
			slots[index] = { Emote = emote, IsOwned = emote ~= nil and not (moment.Locked and moment.Locked[id]) }
		end
		local now = source(0)
		local picked = source(0)
		local played = source(0)
		local letGoAt = source(math.huge)
		local button = source(nil :: GuiObject?)
		local height = source(1080)
		local spec: EmoteWheel.TScreen = {
			Slots = source(slots),
			Picked = picked,
			Now = now,
			OpenedAt = source(moment.Open or -math.huge),
			LetGoAt = letGoAt,
			Played = played,
			Hub = function()
				if moment.IsBare then return "None" end
				return if isPhone then "Close" elseif device == "Pad" then "Stick" else "Dot"
			end,
			Pressed = function() end,
			LightsAll = moment.IsBare,
			HasWords = not moment.IsBare,
			Height = height,
			Key = source(Enum.KeyCode.B :: Enum.KeyCode?),
			PadKey = source(Enum.KeyCode.DPadLeft :: Enum.KeyCode?),
			IsLatched = source(moment.IsLatched == true),
			Button = button,
		}
		if moment.Points then picked((moment.Points :: any)[1][2]) end

		local root
		root = create("Frame")({
			Name = "Stage",
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			if moment.IsBare
				then create("Frame")({
					Name = "Locker",
					AnchorPoint = Vector2.new(0.5, 0.5),
					Position = UDim2.fromScale(0.5, 0.5),
					Size = UDim2.fromOffset(EmoteWheel.SIDE, EmoteWheel.SIDE),
					BackgroundTransparency = 1,
					create("UIScale")({ Scale = LOCKER }),
					EmoteWheel.Build(spec),
				})
				else EmoteWheel.Screen(spec),
		})
		-- The hand button that opened it, where the match's HUD has it on this phone.
		if isPhone and not moment.IsBare then
			local hand = EmoteButton.Build({
				Position = function()
					return UDim2.fromOffset(1756, 52)
				end,
				IsShown = function()
					return true
				end,
			})
			hand.ZIndex = 0
			hand.Parent = root
			button(hand)
		end
		if not props.controls.Dark() then
			local dark = root:FindFirstChild("Dark", true)
			if dark then dark.Visible = false end
		end

		-- The group's images 403 offline: each from the file it was made from.
		local swaps = {}
		for page, image in Icons.PICTURE_PAGES do
			swaps[image] = `{ROOT}rendered/Pictures{page}.png`
		end
		for page, image in BakedLooks.Pages do
			swaps[image] = `{ROOT}baked/BakedPage{page}.png`
		end
		for _, key in { Enum.KeyCode.DPadLeft, Enum.KeyCode.Thumbstick2 } do
			swaps[KeyImages.GetForPad(key)] = `{ROOT}keys/art/{key.Name}.png`
		end
		local count = #slots
		local art = EmoteWheelArt[count]
		local pieces: { [string]: string } = {}
		for _, slice in art.Slices do
			for _, cell in { slice.Rest, slice.Hot, slice.Flash, slice.Glow } do
				pieces[`{cell.Offset}{cell.Size}`] = `{ROOT}emotes/sheets/EmoteWheel{count}_{cell.Page}.png`
			end
		end
		for _, cell in { art.Hub, art.Needle, art.Ring, art.Halo } do
			pieces[`{cell.Offset}{cell.Size}`] = `{ROOT}emotes/sheets/EmoteWheel{count}_{cell.Page}.png`
		end
		for _, item in root:GetDescendants() do
			if not item:IsA("ImageLabel") then continue end
			local index = tonumber(string.match(if item.Parent then item.Parent.Name else "", "^Slice(%d)$"))
			if item.Name == "Picture" and index then
				local id = moment.Slots[index]
				if id ~= 0 then
					item.Image, item.ImageRectOffset, item.ImageRectSize =
						`{ROOT}rendered/{FILES[id]}.png`, Vector2.zero, Vector2.zero
				end
				continue
			end
			local sheet = pieces[`{item.ImageRectOffset}{item.ImageRectSize}`]
			local isWheel = item:FindFirstAncestor("Wheel") ~= nil
			item.Image = if sheet and isWheel then sheet else swaps[item.Image] or item.Image
		end

		local start = os.clock()
		RunService.Heartbeat:Connect(function()
			local t = os.clock() - start
			if root.AbsoluteSize.Y > 0 and root.AbsoluteSize.Y ~= height() then height(root.AbsoluteSize.Y) end
			vide.batch(function()
				now(t)
				local slot = 0
				for _, point in moment.Points or {} do
					if t >= point[1] then slot = point[2] end
				end
				if letGoAt() == math.huge and slot ~= picked() then picked(slot) end
				if moment.Go and t >= moment.Go and letGoAt() == math.huge then
					letGoAt(t)
					local held = slots[picked()]
					played(if held and held.IsOwned then picked() else 0)
				end
			end)
		end)

		return root
	end,
}

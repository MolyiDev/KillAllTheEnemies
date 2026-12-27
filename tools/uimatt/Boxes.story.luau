-- The cosmetic box's real screen (BoxesController/Screen) with a fixed state and nothing behind it.
-- At: seconds since FEED IT (under 0: at rest). Prizes: what came out, by place in the box, commas between; below 0 one
-- owned already ("1", "-12", "10,11,-5"). Snacks, Gems, Count, Restricted, Menu, Skipped (AUTO SKIP on), Cut.
-- Moment: Rest, Menu, All (one of each rarity at once, new and owned), Best (one shown), Broken or Mythic: those set for it.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterPlayer = game:GetService("StarterPlayer")
if not ReplicatedStorage:FindFirstChild("Effects") then
	local effects = Instance.new("Folder")
	effects.Name = "Effects"
	effects.Parent = ReplicatedStorage
end
local vide = require(ReplicatedStorage.Packages.vide)
local BakedLooks = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.BakedLooks)
local Icons = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Icons)
local BoxesCore = require(ReplicatedStorage.GlobalShared.Core.BoxesCore)
local DataCore = require(ReplicatedStorage.GlobalShared.Core.DataCore)
local Folder = StarterPlayer.StarterPlayerScripts.Client.Controllers.BoxesController
local Items = require(Folder.Items)
local Plan = require(Folder.Plan)
local Screen = require(Folder.Screen)

local source = vide.source
local ROOT = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/ui/"
local SWAPS = {
	[Icons.IMAGE] = ROOT .. "hud/Icons.png",
	[Icons.PANEL_TEXTURE] = ROOT .. "hud/PanelTexture.png",
}
for index, image in Icons.PICTURE_PAGES do
	SWAPS[image] = `{ROOT}rendered/Pictures{index}.png`
end
for page, image in BakedLooks.Pages do
	SWAPS[image] = `{ROOT}baked/BakedPage{page}.png`
end

local function swap(instance: Instance)
	if not instance:IsA("ImageLabel") and not instance:IsA("ImageButton") then return end
	local function set()
		local file = SWAPS[instance.Image]
		if file then instance.Image = file end
	end
	set()
	instance:GetPropertyChangedSignal("Image"):Connect(set)
end

local MOMENTS: { [string]: { [string]: any } } = {
	-- Without AUTO SKIP, its first snack in hand.
	New = { Snacks = 1 },
	-- Somebody random items are restricted for, with no snack left.
	Restricted = { Restricted = true },
	Menu = { Menu = true, Count = 5 },
	All = { At = 2.2, Prizes = "1,2,-3,4,-5,6,-7,10,-11,12", Skipped = true },
	Best = { At = 9.5, Prizes = "2,-10,-11,12,-13,10,-6,7,-5,11", Count = 10 },
	Broken = { At = 6.2, Prizes = "-7" },
	Mythic = { At = 14, Prizes = "1" },
}
local controls = {
	Moment = { "Rest", "New", "Restricted", "Menu", "All", "Best", "Broken", "Mythic" },
	At = -1,
	Prizes = "8",
	Snacks = 0,
	Gems = 24500,
	Count = 1,
	Restricted = false,
	Menu = false,
	Skipped = false,
	Cut = -1,
}

return {
	vide = vide,
	controls = controls,
	story = function(props: any)
		local function given(name: string): any
			local function read(key: string): any
				local value = props.controls[key]
				return if type(value) == "function" then value() else value
			end
			local moment = MOMENTS[read("Moment")]
			return if moment and moment[name] ~= nil then moment[name] else read(name)
		end
		local at = tonumber(given("At")) :: number
		local box = DataCore.Boxes.Every[1]
		local view = Items.View(box)
		local looks = BoxesCore.LooksOf(box)
		local owned, whole = {}, {}
		for _, place in { 6, 10, 11, 13 } do
			whole[place] = true
			for _, look in box.Prizes[place].Looks do
				owned[look] = true
			end
		end
		local before = { Openings = 162, Fill = 62, Stars = 2 }
		local opening = nil
		local after = before
		if at >= 0 then
			local draws = {}
			for text in string.gmatch(given("Prizes"), "[^,]+") do
				local place = tonumber(text) :: number
				local prize = box.Prizes[math.abs(place)]
				table.insert(draws, {
					Place = math.abs(place),
					Item = Items.Of(prize, if prize.IsOneLook then prize.Looks[1] else nil),
					IsNew = place > 0,
					Back = if place > 0 then 0 else BoxesCore.BACK[prize.Rarity],
					Looks = if place > 0 then { 1 } else {},
				})
			end
			Plan.Order(draws)
			after = { Openings = 162 + #draws, Fill = 62 + #draws, Stars = 2 }
			local best = draws[#draws].Item.Rarity
			if best == "Mythic" then
				after = { Openings = 163, Fill = 0, Stars = 0 }
			elseif best == "Legendary" then
				after = { Openings = 163, Fill = 0, Stars = 3 }
			end
			opening = {
				PressedAt = 0,
				Draws = draws,
				Snacks = given("Snacks"),
				Gems = if given("Snacks") > 0 then 0 else 1000 * #draws,
				GemsBefore = given("Gems"),
				SnacksBefore = given("Snacks"),
				Before = before,
				After = after,
				IsSkipped = given("Skipped"),
				CutAt = if given("Cut") >= 0 then given("Cut") else nil,
			} :: any
			Plan.Fill(opening, given("Snacks"))
			print("TIMES", opening.Beats.OutAt, opening.HomeAt, opening.DoneAt, opening.BackAt)
			if at >= opening.DoneAt then
				for _, draw in draws do
					if draw.IsNew then whole[draw.Place] = true end
				end
			end
		end
		local isDone = opening ~= nil and at >= opening.DoneAt
		local state = {
			Scale = source(1),
			Now = source(at),
			IsOpen = source(true),
			ToggledAt = source(-10),
			IsIn = source(true),
			InAt = source(-9),
			Gems = source(given("Gems")),
			Snacks = source(given("Snacks")),
			Owned = source(whole),
			Save = source(if isDone then after else before),
			Chances = source(BoxesCore.Chances(box, looks, before, owned)),
			IsComplete = source(false),
			IsRestricted = source(given("Restricted")),
			Count = source(given("Count")),
			IsMenuOpen = source(given("Menu")),
			MenuAt = source(-5),
			Opening = source(opening),
			IsAsking = source(false),
			RefusedAt = source(-20),
			HasSkip = source(given("Moment") ~= "New"),
			SkipPrice = function(): number
				return 99
			end,
			IsSkipSold = function(): boolean
				return not given("Restricted")
			end,
			IsSnackSold = function(): boolean
				return not given("Restricted")
			end,
			IsSkipOn = source(given("Skipped")),
			WornAt = source(-20),
		}
		-- The clock all but stands still, yet moves each frame: an opening's pieces are built one a frame (Soon).
		local ticks = 0
		vide.cleanup(RunService.Heartbeat:Connect(function()
			ticks += 1
			state.Now(at + ticks * 1e-5)
		end))
		local none = function() end
		local actions = {
			Feed = none,
			Skip = none,
			TurnSkip = none,
			SetMenu = none,
			Pick = none,
			Wear = none,
			Shop = none,
			Close = none,
		}
		local page = Screen.Build(state :: any, actions, view)
		swap(page)
		for _, child in page:GetDescendants() do
			swap(child)
		end
		page.DescendantAdded:Connect(swap)
		return page
	end,
}

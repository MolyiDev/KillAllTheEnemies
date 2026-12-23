-- The WELCOME BACK screen (ComebackController's own Screen) over a stand-in for the lobby, driven as its controller does.
--   python3 Assets/ui/welcome_back/render.py stills
-- Moment: Rest (all said, the button waiting), Open (0.2 s in), Hurry (pressed 1 s in: it all lands at once), Thanks
-- (the button pressed 0.4 s in), Closed (back in the lobby), Film (the whole of it, thanked 5.2 s in), FirstWeek (no
-- streak to have kept, the Revolver next), FirstWeekOpen, Level (no weapon close: their next level), Restricted (its
-- spins and brew paid as Gems), Full (the gift pays for the weapon), FullThanks, Guns (every weapon on both
-- cards; render.py guns). Pressing works in the storybook.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterPlayer = game:GetService("StarterPlayer")
local vide = require(ReplicatedStorage.Packages.vide)
local Lobby = require(ReplicatedStorage:WaitForChild("UiStories").ComebackLobby)
local UI = StarterPlayer.StarterPlayerScripts.GlobalClient.UI
local GemPayout = require(UI.GemPayout)
local TypedLine = require(UI.TypedLine)
local Theme = require(UI.Theme)
local DataCore = require(ReplicatedStorage.GlobalShared.Core.DataCore)
local LoadoutCore = require(ReplicatedStorage.GlobalShared.Core.LoadoutCore)
local Comeback = StarterPlayer.StarterPlayerScripts.Client.Controllers.ComebackController
local Goal = require(Comeback.Goal)
local Prizes = require(Comeback.Prizes)
local Screen = require(Comeback.Screen)
local Timing = require(Comeback.Timing)

local source = vide.source
local create = vide.create
local Open = Timing.Open
local Taken = Timing.Taken
local FACE = `{Lobby.ASSETS}models/TraderRobot/face/echo_`

local GUN = LoadoutCore.ByName["AK-47"]
local STREAK = { Prizes = Prizes.Of(500, 2, 1), Slipped = 16, Day = 9, Gun = GUN, Gems = 5240, Level = 14, Xp = 62 }
local NEW = {
	Prizes = Prizes.Of(500, 2, 1),
	Slipped = 0,
	Day = 0,
	Gun = LoadoutCore.ByName.Revolver,
	Gems = 310,
	Level = 3,
	Xp = 62,
}
local function with(view: any, changes: any): any
	local copy = table.clone(view)
	for key, value in changes do
		copy[key] = value
	end
	return copy
end
-- An absent Gun is written so: a nil changes nothing in a table.
local function noGun(view: any): any
	local copy = table.clone(view)
	copy.Gun = nil
	return copy
end
local VIEWS = {
	FirstWeek = NEW,
	FirstWeekOpen = NEW,
	Level = noGun(STREAK),
	Restricted = with(STREAK, { Prizes = Prizes.Of(2000, 0, 0) }),
	Full = with(STREAK, { Gems = 5700 }),
	FullThanks = with(STREAK, { Gems = 5700 }),
}

-- Every weapon in the wide card and the tall one, each card with its edges, to see none leaves it.
local function guns(): Frame
	local cards = {}
	local index = 0
	for _, gun in DataCore.Weapons.Every do
		local view = with(NEW, { Gun = gun, Gems = math.max(gun.Price - 700, 0) })
		local column, row = index % 2, index // 2
		index += 1
		local never = function(): number
			return -math.huge
		end
		local settled = function(): number
			return 60
		end
		table.insert(
			cards,
			create("Frame")({
				Name = gun.Name,
				Position = UDim2.fromOffset(20 + column * 1620, 30 + row * 262),
				Size = UDim2.fromOffset(1600, 240),
				BackgroundTransparency = 1,
				Goal.Build(view, settled, never, Vector2.new(245, 118), Vector2.new(490, 236), true),
				Goal.Build(view, settled, never, Vector2.new(1050, 118), Vector2.new(1050, 160), false),
			})
		)
	end
	return create("Frame")({
		Name = "Root",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Color3.fromRGB(24, 20, 40),
		cards,
	})
end

return {
	vide = vide,
	controls = {
		Moment = {
			"Rest",
			"Open",
			"Hurry",
			"Thanks",
			"Closed",
			"Film",
			"FirstWeek",
			"FirstWeekOpen",
			"Level",
			"Restricted",
			"Full",
			"FullThanks",
			"Guns",
		},
	},
	story = function(props)
		local moment = props.controls.Moment()
		if moment == "Guns" then
			local sheet = guns()
			Lobby.SwapImages(sheet)
			return sheet
		end
		TypedLine.Warm(Theme.Font.Display)
		local now = os.clock()
		local isOpening = moment == "Open" or moment == "Hurry" or moment == "Film" or moment == "FirstWeekOpen"
		local thankedAt = if moment == "Closed"
			then now - 30
			elseif moment == "Thanks" or moment == "FullThanks" then now + 0.4
			elseif moment == "Film" then now + 5.4
			else math.huge
		local view = VIEWS[moment] or STREAK
		local state = {
			Scale = source(1),
			Screen = source(Vector2.new(1920, 1080)),
			Now = source(now),
			IsOpen = source(true),
			OpenedAt = source(if isOpening then now + 0.2 else now - 60),
			TakenAt = source(math.huge),
			PressedAt = source(math.huge),
			HurriedAt = source(math.huge),
		}
		local gems = source(view.Gems)
		local fedAt = source(-math.huge)
		local gemsGlyph: GuiObject? = nil
		local taken = function(): number
			return state.Now() - state.TakenAt()
		end
		-- The controller's press; the server answers at once.
		local function press()
			local at = os.clock()
			local since = at - state.OpenedAt()
			if state.PressedAt() < math.huge then return end
			if since < Open.BUTTON then
				local landing = Timing.PrizeLands(1) - 0.04
				if since >= landing then return end
				state.OpenedAt(at - landing)
				state.HurriedAt(at)
				return
			end
			state.PressedAt(at)
			state.TakenAt(at)
		end

		local screen = Screen.Build(
			state :: any,
			view,
			{
				Press = press,
				KeptAt = function(kind: string): Vector2
					local size = state.Screen()
					local at = if kind == "Spins" then Lobby.Places.Daily(size) else Lobby.Places.Lab(size)
					return at + (Vector2.new(1920, 1080) - size) / 2
				end,
			},
			{
				Sheet = `{FACE}face.png`,
				Glow = `{FACE}face_glow.png`,
				Bezel = `{FACE}bezel.png`,
				Voxel = `{FACE}voxel.png`,
				Seed = 4,
			} :: any
		)
		local payout = GemPayout.Build(state.Scale, function(): Vector2?
			return if gemsGlyph then gemsGlyph.AbsolutePosition + gemsGlyph.AbsoluteSize / 2 else nil
		end)
		local function layer(name: string, zIndex: number, content: any): Frame
			return create("Frame")({
				Name = name,
				Size = UDim2.fromScale(1, 1),
				BackgroundTransparency = 1,
				ZIndex = zIndex,
				content,
			})
		end
		local root = create("Frame")({
			Name = "Root",
			Size = UDim2.fromScale(1, 1),
			BackgroundColor3 = Color3.new(),
			BorderSizePixel = 0,
			ClipsDescendants = true,
			create("ImageLabel")({
				Name = "Lobby",
				Size = UDim2.fromScale(1, 1),
				BackgroundTransparency = 1,
				ScaleType = Enum.ScaleType.Crop,
				Image = Lobby.ASSETS .. "ui/missions/mockup/lobby_blur.png",
			}),
			create("Frame")({
				Name = "Hud",
				Size = function()
					return UDim2.fromOffset(state.Screen().X, state.Screen().Y)
				end,
				BackgroundTransparency = 1,
				ZIndex = 2,
				create("UIScale")({ Scale = state.Scale }), -- corner: laid out by the screen
				Lobby.LobbyHud(taken, state.Screen, {
					Hud = Taken.LEAVE + 0.18,
					Wheel = Taken.WHEEL + Taken.GO,
					Flask = Taken.FLASK + Taken.GO,
				}),
			}),
			layer("Screen", 3, screen.Pieces),
			create("Frame")({
				Name = "Counter",
				AnchorPoint = Vector2.new(0.5, 0),
				Position = UDim2.fromScale(0.5, 0),
				Size = UDim2.fromOffset(1920, 1080),
				BackgroundTransparency = 1,
				ZIndex = 4,
				create("UIScale")({ Scale = state.Scale }),
				Lobby.Pill({ Now = state.Now, Gems = gems, FedAt = fedAt }, function(): number
					return if state.Screen().X / state.Screen().Y > 2 then Lobby.PILL_SHIFT else 0
				end, function(glyph: GuiObject)
					gemsGlyph = glyph
				end),
			}),
			layer("Flights", 5, payout.Layer),
		})

		local hasBurst = false
		local isHurried = moment ~= "Hurry"
		RunService.Heartbeat:Connect(function()
			local at = os.clock()
			local size = root.AbsoluteSize
			if size.X > 0 then
				local scale = math.min(size.X / 1920, size.Y / 1080)
				state.Scale(scale)
				state.Screen(size / scale)
			end
			state.Now(at)
			if not isHurried and at - state.OpenedAt() >= 1 then
				isHurried = true
				press()
			end
			if at >= thankedAt and state.TakenAt() == math.huge then
				state.PressedAt(thankedAt)
				state.TakenAt(thankedAt)
			end
			screen.Step(at)
			local since = taken()
			if not hasBurst and since >= Taken.GEMS then
				hasBurst = true
				local picture = screen.Gems()
				local all = view.Gems + view.Prizes[1].Amount
				if picture and since < 1 then
					payout.Burst(
						picture.AbsolutePosition + picture.AbsoluteSize / 2,
						view.Prizes[1].Amount,
						at,
						function(rest: number)
							gems(all - rest)
							fedAt(at)
						end
					)
				else
					gems(all)
				end
			end
			payout.Step(at)
		end)
		Lobby.SwapImages(root)
		return root
	end,
}

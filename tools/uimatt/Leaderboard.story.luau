-- The lobby's two leaderboards (LeaderboardController's Board and Sign) with made-up rows, for rur, each board at its
-- canvas's size side by side and its sign under it:
--   rur-native render --headless --offline --rojo <lobby.project.json without its comments> \
--     --story tools/uimatt/Leaderboard.story.luau --viewport 2160x1060 --scale 1 --background 20,20,28 --time 2 \
--     --controls '{"Moment": "Rest"}' --dir <out>
-- Moment: Rest (both dealt and settled, the player 7th on MOST KILLS and past the rows on HIGHEST WAVE), Wake (a
-- player walking up 0.2 s in: the tabs come in and the rows deal in), Change (rows 2 and 3 of MOST KILLS trading places
-- and row 5's number rising 0.2 s in), Weekly (WEEKLY picked 0.2 s in), Find (the pinned row pressed 0.2 s in), Empty
-- (no rows yet this period), Loading (nothing read yet), for `rur-native sequence`. Headshots draw nothing offline.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterPlayer = game:GetService("StarterPlayer")
local vide = require(ReplicatedStorage.Packages.vide)
local Icons = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Icons)
local LeaderboardsCore = require(ReplicatedStorage.GlobalShared.Core.LeaderboardsCore)
local Board = require(StarterPlayer.StarterPlayerScripts.Client.Controllers.LeaderboardController.Board)
local Sign = require(StarterPlayer.StarterPlayerScripts.Client.Controllers.LeaderboardController.Sign)

local source = vide.source
local create = vide.create

local ROOT = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/ui/"
local ATLASES = {
	"rbxassetid://121967489305929",
	"rbxassetid://103977304531430",
	"rbxassetid://120452785674769",
	"rbxassetid://97937910191948",
	"rbxassetid://91545896495335",
	"rbxassetid://84093583395783",
	"rbxassetid://130789545658548",
}
local SWAPS = {
	[Icons.IMAGE] = ROOT .. "hud/Icons.png",
	[Icons.PANEL_TEXTURE] = ROOT .. "hud/PanelTexture.png",
}
for index, image in ATLASES do
	SWAPS[image] = `{ROOT}rendered/Pictures{index}.png`
end
local MOMENT_AT = 0.2
local NAMES = {
	"TowerHearts",
	"ForgiveMyParanoia",
	"YouChaseClout",
	"Advance6660",
	"errorknown001",
	"90_2I",
	"KillerQueen99",
	"BerZuf",
	"ApparentlyTobii",
	"imanicedad11",
	"iRE_fuse",
	"s_znx0",
	"Fvlso",
	"GhostHuntingDie1",
	"dinosaurJe123",
}

local function swapImages(root: Instance)
	local function swap(instance: Instance)
		if instance:IsA("ImageLabel") or instance:IsA("ImageButton") then
			local path = SWAPS[instance.Image]
			if path then instance.Image = path end
		end
	end
	for _, instance in root:GetDescendants() do
		swap(instance)
	end
	root.DescendantAdded:Connect(swap)
end

local function rowsOf(top: number, falloff: number, count: number, ownAt: number?): { any }
	local rows = {}
	for index = 1, count do
		local isOwn = index == ownAt
		rows[index] = {
			UserId = if isOwn then Players.LocalPlayer.UserId else 1000 + index,
			Name = if isOwn then Players.LocalPlayer.Name else (NAMES[index] or `player_{index * 37}`),
			Value = math.floor(top * falloff ^ (index - 1)),
		}
	end
	return rows
end

local function newBoard(stat: string, accent: Color3): any
	local rows, own = {}, {}
	for index = 1, 3 do
		rows[index] = source(nil)
		own[index] = source(nil)
	end
	local slots = {}
	for index = 1, LeaderboardsCore.ROWS do
		slots[index] = { Row = source(nil), ChangedAt = source(-math.huge), From = source(0) }
	end
	return {
		Stat = stat,
		Accent = accent,
		Now = source(os.clock()),
		Period = source(1),
		PickedAt = source(-math.huge),
		IsAwake = source(true),
		WokeAt = source(-math.huge),
		DealtAt = source(-math.huge),
		Rows = rows,
		Own = own,
		Slots = slots,
		FoundAt = source(-math.huge),
		SecondsLeft = source(13 * 3600 + 24 * 60),
	}
end

local function fill(board: any, isFresh: boolean, now: number)
	local rows = board.Rows[board.Period()]()
	for index, slot in board.Slots do
		local new = if rows then rows[index] else nil
		local old = slot.Row()
		if not isFresh and old and new and (old.UserId ~= new.UserId or old.Value ~= new.Value) then
			slot.From(if old.UserId == new.UserId then old.Value else 0)
			slot.ChangedAt(now)
		end
		slot.Row(new)
	end
end

return {
	vide = vide,
	controls = {
		Moment = { "Rest", "Wake", "Change", "Weekly", "Find", "Empty", "Loading" },
	},
	story = function(props)
		local moment = props.controls.Moment()
		local start = os.clock()
		local at = start + MOMENT_AT

		local kills = newBoard("Kills", Color3.fromRGB(255, 59, 85))
		local wave = newBoard("Wave", Color3.fromRGB(56, 216, 255))
		local boards = { kills, wave }
		if moment ~= "Loading" then
			local isEmpty = moment == "Empty"
			kills.Rows[1](if isEmpty then {} else rowsOf(17889514, 0.93, 50, 7))
			kills.Rows[2](rowsOf(812345, 0.9, 50, 3))
			kills.Rows[3](rowsOf(45210, 0.88, 32))
			wave.Rows[1](if isEmpty then {} else rowsOf(530, 0.985, 50))
			wave.Rows[2](rowsOf(212, 0.97, 50))
			wave.Rows[3](rowsOf(61, 0.95, 18))
			kills.Own[1]({ Rank = 7, Value = rowsOf(17889514, 0.93, 7)[7].Value })
			kills.Own[2]({ Rank = 3, Value = 663000 })
			wave.Own[1]({ Rank = 0, Value = 44 })
		end
		for _, board in boards do
			board.DealtAt(if moment == "Wake" then at else start - 10)
			board.WokeAt(if moment == "Wake" then at else start - 10)
			fill(board, true, start)
		end

		local windows = {}
		local actions = {
			Pick = function(board: any, period: number)
				local now = os.clock()
				board.Period(period)
				board.PickedAt(now)
				board.DealtAt(now)
				fill(board, true, now)
			end,
			FindMe = function(board: any)
				board.FoundAt(os.clock())
				local rows = board.Rows[board.Period()]()
				for index, row in rows or {} do
					if row.UserId == Players.LocalPlayer.UserId then
						local window = windows[board.Stat]
						local top, bottom = Board.RowSpan(index)
						if window then window.CanvasPosition = Vector2.new(0, math.max(0, bottom - 300)) end
						return top
					end
				end
				return nil
			end,
		}

		local signs = {}
		local pieces = {}
		for index, board in boards do
			local root, window = Board.Build(board, actions)
			windows[board.Stat] = window
			local sign = Sign.New()
			signs[index] = sign
			local face = Instance.new("Part")
			local gui = Sign.Build(board, sign, face)
			-- Drawn flat in the story: the sign's frame laid out at its canvas, shrunk to the board's width.
			local flat = create("Frame")({
				Name = `Sign{board.Stat}`,
				Position = UDim2.fromOffset(40 + (index - 1) * 1080, 790),
				Size = UDim2.fromOffset(Sign.CANVAS.X, Sign.CANVAS.Y),
				BackgroundColor3 = Color3.fromRGB(16, 16, 20),
				ClipsDescendants = true,
				create("UIScale")({ Scale = Board.CANVAS.X / Sign.CANVAS.X }),
			})
			for _, child in gui:GetChildren() do
				child.Parent = flat
			end
			table.insert(pieces, flat)
			table.insert(
				pieces,
				create("Frame")({
					Name = `Board{board.Stat}`,
					Position = UDim2.fromOffset(40 + (index - 1) * 1080, 30),
					Size = UDim2.fromOffset(Board.CANVAS.X, Board.CANVAS.Y),
					BackgroundColor3 = Color3.fromRGB(10, 10, 14),
					root,
				})
			)
		end

		local isDone = false
		RunService.Heartbeat:Connect(function()
			local now = os.clock()
			for index, board in boards do
				board.Now(now)
				Sign.Step(signs[index], now)
			end
			if isDone or now < at then return end
			isDone = true
			if moment == "Change" then
				local rows = table.clone(kills.Rows[1]())
				rows[2], rows[3] = rows[3], rows[2]
				rows[2] = table.clone(rows[2])
				rows[2].Value = rows[3].Value + 120000
				rows[5] = table.clone(rows[5])
				rows[5].Value += 250000
				kills.Rows[1](rows)
				fill(kills, false, now)
			elseif moment == "Weekly" then
				actions.Pick(kills, 2)
				actions.Pick(wave, 2)
			elseif moment == "Find" then
				actions.FindMe(kills)
			end
		end)

		local root = create("Frame")({
			Name = "Root",
			BackgroundTransparency = 1,
			Size = UDim2.fromOffset(2160, 1060),
			pieces,
		})
		swapImages(root)
		return root
	end,
}

-- The chat of a player watching somebody open the cosmetic box in the lobby (Assets/effects/cosmeticbox/lobby.luau's "crowd" film,
-- on its clock), drawn with nothing behind it and laid over that film by Assets/ui/cosmetic_boxes/feed.py. Roblox's own window
-- as near as it can be drawn; what is ours is the two lines that say what was won. A mock-up: nothing of it is in the game.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local vide = require(ReplicatedStorage.Packages.vide)
local boxTimes = require(ReplicatedStorage:WaitForChild("BoxTimes"))
local create = vide.create

local FONT = Font.new("rbxasset://fonts/families/BuilderSans.json", Enum.FontWeight.Medium)
local ROW = 34
-- lobby.luau's: the other one's boot is out, and the best of the ten is held up.
local TEN = { "Common", "Common", "Common", "Common", "Common", "Rare", "Rare", "Rare", "Epic", "Legendary" }
local BOOT = 1.5 + boxTimes.Of("Common").OutAt
local SHOW = 2.4 + boxTimes.OfMany(TEN).OutAt + 0.9
-- When, and what.
local LINES = {
	{ -1, '<font color="#8FD0FF">Luna:</font> who wants to do hell' },
	{ -1, '<font color="#FFB27A">BananaLord:</font> after this one' },
	{ BOOT + 1.1, '<font color="#FFB27A">BananaLord:</font> i only get boots' },
	{ SHOW + 0.15, '<font color="#FF4FB4"><b>Molyi got CRAB BACKPACK (EPIC)</b></font>' },
	{ SHOW + 0.4, '<font color="#FFC13B"><b>★ Molyi GOT A LEGENDARY: HUNGRY CHEST! ★</b></font>' },
	{ SHOW + 1.55, '<font color="#9BE07A">Fartshot:</font> NO WAY' },
	{ SHOW + 2.25, '<font color="#8FD0FF">Luna:</font> W' },
	{ SHOW + 3.25, '<font color="#FFB27A">BananaLord:</font> bro how' },
}

return {
	vide = vide,
	controls = { Moment = { "Film" }, Prize = { "Crowd" } },
	story = function()
		local started = os.clock()
		local now = vide.source(0)
		RunService.Heartbeat:Connect(function()
			now(os.clock() - started)
		end)
		local rows = table.create(#LINES)
		for index, line in LINES do
			rows[index] = create("TextLabel")({
				Name = `Line{index}`,
				AnchorPoint = Vector2.new(0, 1),
				Position = function()
					-- Every line said since pushes it up one.
					local above = 0
					for later = index + 1, #LINES do
						local at = LINES[later][1] :: number
						above += math.clamp((now() - at) / 0.12, 0, 1)
					end
					return UDim2.new(0, 14, 1, -10 - math.round(ROW * above))
				end,
				Size = UDim2.new(1, -28, 0, ROW),
				BackgroundTransparency = 1,
				FontFace = FONT,
				TextSize = 25,
				RichText = true,
				TextColor3 = Color3.new(1, 1, 1),
				TextXAlignment = Enum.TextXAlignment.Left,
				Text = line[2] :: string,
				Visible = function()
					return now() >= (line[1] :: number)
				end,
				TextTransparency = function()
					return 1 - math.clamp((now() - (line[1] :: number)) / 0.12, 0, 1)
				end,
				create("UIStroke")({ Color = Color3.new(), Transparency = 0.6, Thickness = 1.5 }),
			})
		end
		return create("Frame")({
			Name = "Root",
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			create("Frame")({
				Name = "Chat",
				Position = UDim2.fromOffset(12, 76),
				Size = UDim2.fromOffset(600, 292),
				BackgroundColor3 = Color3.fromRGB(25, 27, 29),
				BackgroundTransparency = 0.35,
				BorderSizePixel = 0,
				ClipsDescendants = true,
				create("UICorner")({ CornerRadius = UDim.new(0, 10) }),
				rows,
			}),
		})
	end,
}

--!nonstrict
-- The stand-in for the lobby that Comeback.story.luau shuts back to: the HUD's rows as pictures, the DAILY icon and the
-- LAB card the wheel and the flask fly to, and the Gems pill. A bench only: nothing in src reads it.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local vide = require(ReplicatedStorage.Packages.vide)
local UI = StarterPlayer.StarterPlayerScripts.GlobalClient.UI
local BakedLooks = require(UI.BakedLooks)
local Components = require(UI.Components)
local Icons = require(UI.Icons)
local Lettered = require(UI.Lettered)
local Motion = require(UI.Motion)
local Theme = require(UI.Theme)
local Timing = require(StarterPlayer.StarterPlayerScripts.Client.Controllers.ComebackController.Timing)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)

local create = vide.create
local derive = vide.derive
local Palette = Theme.Palette
local Progress = Motion.Progress
local CENTRE = Vector2.new(0.5, 0.5)
local ASSETS = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/"
-- ComebackController's Pieces' soft light.
local SOFT = "rbxassetid://131076345923453"
local GEM_BLUE = Color3.fromRGB(89, 191, 255)
-- The HUD's Gems pill at 1080 (LobbyController's Hud).
local PILL = table.freeze({ X = 762, Y = 11, WIDTH = 298, HEIGHT = 78, GEM = Vector2.new(68, 39) })

local ComebackLobby = {}

ComebackLobby.ASSETS = ASSETS
-- How much further right the pill stands on a phone, whose top bar is wider.
ComebackLobby.PILL_SHIFT = 176

-- The Gems the pill shows, and when the last of them landed.
type TPill = { Now: () -> number, Gems: () -> number, FedAt: () -> number }

-- The group-owned pictures 403 offline: each is swapped for the local file it was made from.
function ComebackLobby.SwapImages(root: Instance)
	local swaps = {
		[Icons.IMAGE] = ASSETS .. "ui/hud/Icons.png",
		[Icons.PANEL_TEXTURE] = ASSETS .. "ui/hud/PanelTexture.png",
		[Icons.SHOWCASE] = ASSETS .. "ui/hud/Showcase.png",
		[Icons.SHOWCASE_FLOOR] = ASSETS .. "ui/hud/ShowcaseFloor.png",
		[SOFT] = ASSETS .. "effects/pistol/soft.png",
	}
	for page, image in BakedLooks.Pages do
		swaps[image] = `{ASSETS}ui/baked/BakedPage{page}.png`
	end
	for page, image in Icons.PICTURE_PAGES do
		swaps[image] = `{ASSETS}ui/rendered/Pictures{page}.png`
	end
	local function swap(instance: Instance)
		if not (instance:IsA("ImageLabel") or instance:IsA("ImageButton")) then return end
		local path = swaps[instance.Image]
		if path then instance.Image = path end
	end

	for _, instance in root:GetDescendants() do
		swap(instance)
	end
	root.DescendantAdded:Connect(swap)
end

-- The Gems pill as the HUD draws it, swelling as Gems land in it.
function ComebackLobby.Pill(state: TPill, shift: () -> number, mark: (GuiObject) -> ()): Frame
	local fed = function(): number
		return Timing.Struck(state.Now(), state.FedAt(), 0.3)
	end
	return create("Frame")({
		Name = "Pill",
		AnchorPoint = CENTRE,
		Position = function()
			return UDim2.fromOffset(PILL.X + PILL.WIDTH / 2 + shift(), PILL.Y + PILL.HEIGHT / 2)
		end,
		Size = UDim2.fromOffset(PILL.WIDTH, PILL.HEIGHT),
		BackgroundTransparency = 1,
		ZIndex = 20,
		create("UIScale")({
			Scale = function()
				return 1 + 0.08 * fed()
			end,
		}),
		Components.Slab({
			Kind = "Gold",
			Brackets = true,
			GlowTransparency = function()
				return 0.6 - 0.4 * fed()
			end,
		}, {
			Name = "Slab",
			Size = UDim2.fromScale(1, 1),
			Lettered.Picture({
				AnchorPoint = CENTRE,
				Position = UDim2.fromOffset(PILL.GEM.X, PILL.GEM.Y),
				Picture = EIcons.Gem,
				Longest = 60,
				LetterSize = 40,
				Color = GEM_BLUE,
				ZIndex = 5,
				vide.action(function(instance: Instance)
					mark(instance :: GuiObject)
				end),
			}),
			Lettered.Words({
				AnchorPoint = Vector2.new(0, 0.5),
				Position = UDim2.new(0, 116, 0.5, 0),
				Text = function()
					return Components.Commas(state.Gems())
				end,
				IsVerbatim = true,
				Size = 40,
				Color = GEM_BLUE,
				TextXAlignment = Enum.TextXAlignment.Left,
				ZIndex = 4,
			}),
		}),
	})
end

local function isPhone(size: Vector2): boolean
	return size.X / size.Y > 2
end
-- The two places the wheel and the flask are kept in, on a screen `size` big.
ComebackLobby.Places = {
	Daily = function(size: Vector2): Vector2
		return if isPhone(size) then Vector2.new(size.X - 336, 80) else Vector2.new(size.X - 190, 44)
	end,
	Lab = function(size: Vector2): Vector2
		return Vector2.new(313.5, if isPhone(size) then 473 else 597)
	end,
}

-- The lobby's HUD coming back as the screen shuts (pictures of LobbyHud.story.luau's, `render.py parts`), with the DAILY
-- icon of the top bar and the LAB card, each struck as its prize lands.
-- `at` are its moments from the gift taken: when it comes back, and when each prize lands.
function ComebackLobby.LobbyHud(
	taken: () -> number,
	size: () -> Vector2,
	at: { Hud: number, Wheel: number, Flask: number }
): { Instance }
	local pieces: { Instance } = {}
	local shown = function(): number
		return Motion.Decelerate(Progress(taken(), at.Hud, 0.34))
	end
	local suffix = derive(function(): string
		return if isPhone(size()) then "phone" else "desktop"
	end)
	local isBack = function(): boolean
		return taken() > at.Hud
	end
	-- The top row, the rail and the bottom row, each in from its own edge.
	local bands = {
		{ "top", 0, 110, Vector2.new(0, -80) },
		{ "rail", 110, 930, Vector2.new(-120, 0) },
		{ "bottom", 930, 1080, Vector2.new(0, 110) },
	}
	for index, band in bands do
		pieces[index] = create("ImageLabel")({
			Name = `Hud{index}`,
			Position = function()
				local away = (band[4] :: Vector2) * (1 - shown())
				return UDim2.fromOffset(math.round(away.X), math.round(band[2] + away.Y))
			end,
			Size = function()
				return UDim2.new(1, 0, 0, band[3] - band[2])
			end,
			BackgroundTransparency = 1,
			Image = function()
				return `{ASSETS}ui/welcome_back/parts/{band[1]}_{suffix()}.png`
			end,
			ImageTransparency = function()
				return 1 - shown()
			end,
			Visible = isBack,
		})
	end

	local function struck(moment: number): number
		return Timing.Struck(taken(), moment, 0.4)
	end
	local function ring(name: string, moment: number, middle: () -> Vector2, side: number, color: Color3): Frame
		local grown = function(): number
			return Progress(taken(), moment, 0.45)
		end
		return create("Frame")({
			Name = name,
			AnchorPoint = CENTRE,
			Position = function()
				return UDim2.fromOffset(middle().X, middle().Y)
			end,
			Size = function()
				local px = math.round(side + 60 * Motion.Out(grown()))
				return UDim2.fromOffset(px, px)
			end,
			BackgroundTransparency = 1,
			Visible = function()
				local t = grown()
				return t > 0 and t < 1
			end,
			ZIndex = 5,
			create("UICorner")({ CornerRadius = UDim.new(0, 8) }),
			create("UIStroke")({ Color = color:Lerp(Palette.White, 0.4), Thickness = 4, Transparency = grown }),
		})
	end
	local function labAt(): Vector2
		return ComebackLobby.Places.Lab(size())
	end
	local function dailyAt(): Vector2
		return ComebackLobby.Places.Daily(size())
	end
	local iconSide = function(): number
		return if isPhone(size()) then 92 else 46
	end
	table.insert(
		pieces,
		create("ImageLabel")({
			Name = "Lab",
			AnchorPoint = CENTRE,
			Position = function()
				return UDim2.fromOffset(labAt().X - math.round(120 * (1 - shown())), labAt().Y)
			end,
			Size = UDim2.fromOffset(175, 182),
			BackgroundTransparency = 1,
			Image = function()
				return `{ASSETS}ui/welcome_back/parts/lab_{suffix()}.png`
			end,
			ImageTransparency = function()
				return 1 - shown()
			end,
			Visible = isBack,
			ZIndex = 4,
			create("UIScale")({
				Scale = function()
					return 1 + 0.22 * struck(at.Flask)
				end,
			}),
		})
	)
	table.insert(
		pieces,
		create("Frame")({
			Name = "Daily",
			AnchorPoint = CENTRE,
			Position = function()
				return UDim2.fromOffset(dailyAt().X, dailyAt().Y - math.round(90 * (1 - shown())))
			end,
			Size = function()
				return UDim2.fromOffset(iconSide(), iconSide())
			end,
			BackgroundTransparency = 1,
			Visible = isBack,
			ZIndex = 4,
			create("UIScale")({
				Scale = function()
					return 1 + 0.4 * struck(at.Wheel)
				end,
			}),
			Components.DarkPlate({ Glow = Palette.Pink, GlowTransparency = 0.7 }, { Size = UDim2.fromScale(1, 1) }),
			Components.Picture(EIcons.GiftBox, {
				AnchorPoint = CENTRE,
				Position = UDim2.fromScale(0.5, 0.5),
				Size = UDim2.fromScale(0.72, 0.72),
				ZIndex = 3,
			}),
		})
	)
	table.insert(pieces, ring("LabRing", at.Flask, labAt, 160, Palette.Green))
	table.insert(pieces, ring("DailyRing", at.Wheel, dailyAt, 50, Palette.Pink))
	return pieces
end

return ComebackLobby

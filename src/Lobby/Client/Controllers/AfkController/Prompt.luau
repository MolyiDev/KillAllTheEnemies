--!nonstrict
-- The keeper's prompt (AfkCore.PROMPT, a Custom-style ProximityPrompt, so Roblox draws nothing of its own): his dark
-- plate over the keeper's disc with the key to press and the prompt's own words, ActionText over ObjectText, as each
-- place sets them in Studio (the lobby's AFK WORLD, the AFK world's LOBBY). It grows in as the player comes near and
-- goes as they leave; a tap on a touch screen presses it. Roblox still reads the prompt's key and pad button itself.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local Workspace = game:GetService("Workspace")
local vide = require(ReplicatedStorage.Packages.vide)
local Components = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Components)
local Hand = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Hand)
local Motion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Motion)
local Theme = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Theme)
local UiClock = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.UiClock)

local create = vide.create
local source = vide.source
local Palette = Theme.Palette
local Font = Theme.Font
local Progress = Motion.Progress

local Prompt = {}

-- Design px at 1080, drawn on the HUD's scale: the plate, the key's badge, the words, and how high over the disc.
local Layout = table.freeze({
	SIZE = Vector2.new(500, 104),
	KEY = 56,
	KEY_LEFT = 24,
	WORDS_LEFT = 98,
	TITLE = 34,
	TITLE_Y = 36,
	SUB = 21,
	SUB_Y = 72,
	LIFT_STUDS = 7.5,
})

local Timing = table.freeze({
	IN = 0.22,
	OUT = 0.16,
})

-- The plate: the key to press and the words, growing in by `shown` (0 to 1). `spec` is the prompt's words and keys
-- (Title, Sub, Key, PadKey) and what a press does (Press). Make it inside a vide root.
function Prompt.Plate(
	spec: { Title: string, Sub: string, Key: Enum.KeyCode, PadKey: Enum.KeyCode, Press: () -> () },
	shown: () -> number
): TextButton
	local hand = Hand.React("Operate")

	return Components.Button({
		Name = "Press",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(Layout.SIZE.X, Layout.SIZE.Y),
		BackgroundTransparency = 1,
		Activated = function()
			hand.Commit()
			spec.Press()
		end,
		hand.Events,
		create("UIScale")({
			Scale = function()
				return (0.6 + 0.4 * shown()) * hand.Scale()
			end,
		}),
		Components.DarkPlate({ Brackets = hand.Rise, Glow = Palette.Violet }, {
			Name = "Plate",
			Size = UDim2.fromScale(1, 1),
			Hand.WashLayer(hand, 3, 3),
			Components.Sheen(hand.Glint, 3, Layout.SIZE.X / Layout.SIZE.Y),
			Components.KeyBadge(spec.Key, Layout.KEY, {
				AnchorPoint = Vector2.new(0, 0.5),
				Position = UDim2.fromOffset(Layout.KEY_LEFT, Layout.SIZE.Y / 2),
				ZIndex = 4,
			}, spec.PadKey),
			create("TextLabel")({
				Name = "Title",
				AnchorPoint = Vector2.new(0, 0.5),
				Position = UDim2.fromOffset(Layout.WORDS_LEFT, Layout.TITLE_Y),
				Size = UDim2.fromOffset(Layout.SIZE.X - Layout.WORDS_LEFT - 16, Layout.TITLE),
				BackgroundTransparency = 1,
				FontFace = Font.Display,
				TextSize = Layout.TITLE,
				TextColor3 = Palette.White,
				TextXAlignment = Enum.TextXAlignment.Left,
				TextTransparency = function()
					return 1 - shown()
				end,
				Text = spec.Title,
				ZIndex = 4,
			}),
			create("TextLabel")({
				Name = "Sub",
				AnchorPoint = Vector2.new(0, 0.5),
				Position = UDim2.fromOffset(Layout.WORDS_LEFT, Layout.SUB_Y),
				Size = UDim2.fromOffset(Layout.SIZE.X - Layout.WORDS_LEFT - 16, Layout.SUB),
				BackgroundTransparency = 1,
				FontFace = Font.DisplayBold,
				TextSize = Layout.SUB,
				TextColor3 = Palette.Gold,
				TextXAlignment = Enum.TextXAlignment.Left,
				TextScaled = true,
				TextTransparency = function()
					return 1 - shown()
				end,
				Text = spec.Sub,
				ZIndex = 4,
				create("UITextSizeConstraint")({ MaxTextSize = Layout.SUB }),
			}),
		}),
	}) :: TextButton
end

-- Draws `prompt`'s plate over its part in PlayerGui, growing in. Returns the function that takes it down.
function Prompt.Show(prompt: ProximityPrompt): () -> ()
	local now = source(UiClock.Now())
	local shownAt = UiClock.Now()
	local hiddenAt = math.huge
	local stir = UiClock.Motion(now)
	local scale = source(Theme.HudScale(Workspace.CurrentCamera.ViewportSize.Y))

	local shown = function(): number
		local t = now()
		if t >= hiddenAt then return 1 - Motion.Accelerate(Progress(t, hiddenAt, Timing.OUT)) end
		return Motion.Decelerate(Progress(t, shownAt, Timing.IN))
	end

	local gui: BillboardGui
	local unmount = vide.root(function()
		gui = create("BillboardGui")({
			Name = "AfkPrompt",
			Adornee = prompt.Parent,
			AlwaysOnTop = true,
			LightInfluence = 0,
			ResetOnSpawn = false,
			MaxDistance = prompt.MaxActivationDistance * 3,
			StudsOffsetWorldSpace = Vector3.new(0, Layout.LIFT_STUDS, 0),
			Size = function()
				local at = scale()
				return UDim2.fromOffset(math.round(Layout.SIZE.X * at), math.round(Layout.SIZE.Y * at))
			end,
			Active = true,
			create("Frame")({
				Name = "Root",
				Size = function()
					local at = scale()
					return UDim2.fromScale(1 / at, 1 / at)
				end,
				BackgroundTransparency = 1,
				create("UIScale")({ Scale = scale }),
				Prompt.Plate({
					Title = prompt.ActionText,
					Sub = prompt.ObjectText,
					Key = prompt.KeyboardKeyCode,
					PadKey = prompt.GamepadKeyCode,
					-- A tap on a touch screen, which Roblox's own prompt UI would have taken.
					Press = function()
						prompt:InputHoldBegin()
						prompt:InputHoldEnd()
					end,
				}, shown),
			}),
		})
		gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	end)
	stir(shownAt + Timing.IN)

	local resize = Workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(function()
		scale(Theme.HudScale(Workspace.CurrentCamera.ViewportSize.Y))
	end)

	return function()
		if hiddenAt < math.huge then return end
		hiddenAt = UiClock.Now()
		stir(hiddenAt + Timing.OUT)
		resize:Disconnect()
		task.delay(Timing.OUT + 0.05, function()
			gui:Destroy()
			unmount()
		end)
	end
end

return Prompt

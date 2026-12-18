-- What is drawn over the station's scene: the letterbox, the commander's name card (a boss's, in their name: COMMANDER
-- under it), the game's title slammed in over the landing, a flash and the black. Its radio lines are
-- DialogueController's, in the bottom bar. Driven by the scene's own clock (Step), never by a clock of its own: it
-- shows only while the scene plays.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local vide = require(ReplicatedStorage.Packages.vide)
local Theme = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Theme)

local Overlay = {}

local create = vide.create
local source = vide.source

local Tune = table.freeze({
	-- The bars' share of the screen's height each.
	BARS = 0.1,
	CARD_IN = 0.5,
	CARD_SWEEP = 2.2,
	CARD_SCALE = 1.35,
	-- The title's rows land one after the other, each this much bigger and down to size in a few frames, the whole of it
	-- swelling a little over TITLE_SETTLE; it goes in TITLE_OUT.
	-- The scene hits each row's slam at TITLE_GAP after the one before (Landing's TITLE_GAP): change both.
	TITLE_GAP = 0.28,
	TITLE_IN = 0.12,
	TITLE_HIT = 0.55,
	TITLE_HIT_RATE = 16,
	TITLE_SETTLE = 2.4,
	TITLE_SWELL = 0.06,
	TITLE_OUT = 0.3,
})
local TITLE_ROWS = table.freeze({
	table.freeze({ Text = "KILL ALL", Y = 0.25, Color = Color3.new(1, 1, 1) }),
	table.freeze({ Text = "THE MONSTERS", Y = 0.72, Color = Color3.fromRGB(255, 84, 70) }),
})
local GOLD = Color3.fromRGB(255, 190, 70)

-- The bars' share of the screen's height each, and who speaks a line that names nobody, in their colour.
Overlay.BARS = Tune.BARS
Overlay.PILOT_NAME = "PILOT"
Overlay.PILOT = Color3.fromRGB(196, 204, 222)

export type TOverlay = {
	Destroy: () -> (),
	CardAge: number,
	TitleAge: number,
	TitleOut: number,
	Flash: number,
	FlashRate: number,
	Black: number,
	BlackTarget: number,
	BlackRate: number,
	Set: { [string]: (any) -> () },
}

function Overlay.New(): TOverlay
	local cardName = source("")
	local cardAge = source(-1)
	local flash = source(0)
	local flashColor = source(Color3.new(1, 1, 1))
	local black = source(1)
	local titleAge = source(-1)
	local titleOut = source(-1)

	local function card(): number
		return math.clamp(cardAge() / Tune.CARD_IN, 0, 1)
	end
	local function late(): number
		return math.clamp((cardAge() - 0.25) / Tune.CARD_IN, 0, 1)
	end
	-- A title row's share in, 0 to 1, and how much its landing still swells it.
	local function rowIn(index: number): number
		local age = titleAge() - (index - 1) * Tune.TITLE_GAP
		local share = math.clamp(age / Tune.TITLE_IN, 0, 1)
		local out = titleOut()
		if out >= 0 then
			share *= 1 - math.clamp(out / Tune.TITLE_OUT, 0, 1)
		end
		return share
	end
	local function rowHit(index: number): number
		local age = titleAge() - (index - 1) * Tune.TITLE_GAP
		if age < 0 then return 1 + Tune.TITLE_HIT end
		return 1 + Tune.TITLE_HIT * math.exp(-age * Tune.TITLE_HIT_RATE)
	end
	local function titleRow(index: number)
		local row = TITLE_ROWS[index]
		return create("TextLabel")({
			Name = "Row" .. index,
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, row.Y),
			Size = UDim2.fromScale(1, 0.46),
			BackgroundTransparency = 1,
			FontFace = Theme.Font.Display,
			TextScaled = true,
			Text = row.Text,
			TextColor3 = row.Color,
			TextTransparency = function()
				return 1 - rowIn(index)
			end,
			ZIndex = 9,
			create("UIScale")({
				Scale = function()
					return rowHit(index)
				end,
			}),
			create("UIStroke")({
				Color = Color3.fromRGB(12, 10, 16),
				Thickness = 5,
				Transparency = function()
					return 1 - rowIn(index)
				end,
			}),
		})
	end
	local function bar(isTop: boolean)
		return create("Frame")({
			Name = if isTop then "Top" else "Bottom",
			AnchorPoint = Vector2.new(0, if isTop then 0 else 1),
			Position = UDim2.fromScale(0, if isTop then 0 else 1),
			Size = UDim2.fromScale(1, Tune.BARS),
			BackgroundColor3 = Color3.new(0, 0, 0),
			BorderSizePixel = 0,
			-- Over the flash: a hit lights the picture, never the bars.
			ZIndex = 11,
		})
	end

	local made: ScreenGui
	local unmount = vide.mount(function()
		made = create("ScreenGui")({
			Name = "Station",
			ResetOnSpawn = false,
			-- The bars and the black cross the whole screen, a phone's notch side included.
			ScreenInsets = Enum.ScreenInsets.None,
			DisplayOrder = 50,
			bar(true),
			bar(false),
			create("Frame")({
				Name = "Card",
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(0.5, 0.635),
				Size = UDim2.fromScale(0.7, 0.24),
				BackgroundTransparency = 1,
				Visible = function()
					return cardAge() >= 0
				end,
				ZIndex = 9,
				create("UIScale")({
					Scale = function()
						return Tune.CARD_SCALE + (1 - Tune.CARD_SCALE) * (1 - (1 - card()) ^ 3)
					end,
				}),
				create("TextLabel")({
					Name = "Name",
					AnchorPoint = Vector2.new(0.5, 0),
					Position = UDim2.fromScale(0.5, 0),
					Size = UDim2.fromScale(1, 0.62),
					BackgroundTransparency = 1,
					FontFace = Theme.Font.Display,
					TextScaled = true,
					Text = cardName,
					TextColor3 = Color3.new(1, 1, 1),
					TextTransparency = function()
						return 1 - card()
					end,
					ZIndex = 9,
					create("UIStroke")({
						Color = Color3.fromRGB(46, 28, 4),
						Thickness = 3,
						Transparency = function()
							return 1 - card()
						end,
					}),
					create("UIGradient")({
						Color = ColorSequence.new({
							ColorSequenceKeypoint.new(0, GOLD),
							ColorSequenceKeypoint.new(0.5, Color3.fromRGB(255, 246, 224)),
							ColorSequenceKeypoint.new(1, GOLD),
						}),
						Offset = function()
							local s = math.clamp(cardAge() / Tune.CARD_SWEEP, 0, 1)
							return Vector2.new(-1 + 2 * (s * s * (3 - 2 * s)), 0)
						end,
					}),
				}),
				create("Frame")({
					Name = "Rule",
					AnchorPoint = Vector2.new(0.5, 0.5),
					Position = UDim2.fromScale(0.5, 0.7),
					Size = function()
						return UDim2.new(0.55 * (1 - (1 - late()) ^ 4), 0, 0, 3)
					end,
					BackgroundColor3 = Color3.fromRGB(255, 200, 96),
					BorderSizePixel = 0,
					ZIndex = 9,
				}),
				create("TextLabel")({
					Name = "Role",
					AnchorPoint = Vector2.new(0.5, 0),
					Position = UDim2.fromScale(0.5, 0.78),
					Size = UDim2.fromScale(1, 0.2),
					BackgroundTransparency = 1,
					FontFace = Theme.Font.Bold,
					TextScaled = true,
					Text = "C O M M A N D E R",
					TextColor3 = Color3.fromRGB(240, 226, 204),
					TextTransparency = function()
						return 1 - late()
					end,
					ZIndex = 9,
					create("UIStroke")({
						Color = Color3.fromRGB(26, 18, 8),
						Thickness = 2,
						Transparency = function()
							return 1 - late()
						end,
					}),
				}),
			}),
			create("Frame")({
				Name = "Title",
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(0.5, 0.6),
				Size = UDim2.fromScale(0.92, 0.5),
				BackgroundTransparency = 1,
				Visible = function()
					return titleAge() >= 0
				end,
				ZIndex = 9,
				create("UIScale")({
					Scale = function()
						return 1 + Tune.TITLE_SWELL * math.clamp(titleAge() / Tune.TITLE_SETTLE, 0, 1)
					end,
				}),
				titleRow(1),
				titleRow(2),
			}),
			create("Frame")({
				Name = "Flash",
				Size = UDim2.fromScale(1, 1),
				BackgroundColor3 = flashColor,
				BackgroundTransparency = function()
					return 1 - flash()
				end,
				BorderSizePixel = 0,
				ZIndex = 10,
			}),
			create("Frame")({
				Name = "Black",
				Size = UDim2.fromScale(1, 1),
				BackgroundColor3 = Color3.new(0, 0, 0),
				BackgroundTransparency = function()
					return 1 - black()
				end,
				BorderSizePixel = 0,
				ZIndex = 11,
			}),
		})
		return made
	end, Players.LocalPlayer:WaitForChild("PlayerGui"))
	-- Unmounting a root lets its reactions go, not what it made.
	local function destroy()
		unmount()
		made:Destroy()
	end

	local overlay: TOverlay
	overlay = {
		Destroy = destroy,
		CardAge = -1,
		TitleAge = -1,
		TitleOut = -1,
		Flash = 0,
		FlashRate = 4,
		Black = 1,
		BlackTarget = 1,
		BlackRate = 4,
		Set = {
			CardName = cardName,
			CardAge = cardAge,
			TitleAge = titleAge,
			TitleOut = titleOut,
			Flash = flash,
			FlashColor = flashColor,
			Black = black,
		},
	}
	return overlay
end

function Overlay.Card(overlay: TOverlay, name: string?)
	overlay.CardAge = if name then 0 else -1
	if name then overlay.Set.CardName(string.upper(name)) end
	overlay.Set.CardAge(overlay.CardAge)
end

-- The game's title slammed in (true), or taken off (false).
function Overlay.Title(overlay: TOverlay, isShown: boolean)
	if isShown then
		overlay.TitleAge, overlay.TitleOut = 0, -1
	elseif overlay.TitleAge >= 0 and overlay.TitleOut < 0 then
		overlay.TitleOut = 0
	end
	overlay.Set.TitleAge(overlay.TitleAge)
	overlay.Set.TitleOut(overlay.TitleOut)
end

function Overlay.Flash(overlay: TOverlay, strength: number, rate: number?, color: Color3?)
	overlay.Flash, overlay.FlashRate = strength, rate or 4
	overlay.Set.FlashColor(color or Color3.new(1, 1, 1))
end

-- To `target` (1 all black) at `rate` a second, or at once.
function Overlay.Black(overlay: TOverlay, target: number, rate: number?)
	overlay.BlackTarget = target
	if rate then
		overlay.BlackRate = rate
	else
		overlay.Black = target
	end
end

function Overlay.Step(overlay: TOverlay, dt: number)
	local set = overlay.Set
	if overlay.Black ~= overlay.BlackTarget then
		local step = overlay.BlackRate * dt
		overlay.Black = if overlay.Black < overlay.BlackTarget
			then math.min(overlay.BlackTarget, overlay.Black + step)
			else math.max(overlay.BlackTarget, overlay.Black - step)
	end
	set.Black(overlay.Black)
	if overlay.Flash > 0 then
		overlay.Flash = math.max(0, overlay.Flash - overlay.FlashRate * dt)
		set.Flash(overlay.Flash)
	end
	if overlay.TitleAge >= 0 then
		overlay.TitleAge += dt
		set.TitleAge(overlay.TitleAge)
		if overlay.TitleOut >= 0 then
			overlay.TitleOut += dt
			set.TitleOut(overlay.TitleOut)
			if overlay.TitleOut > Tune.TITLE_OUT then
				overlay.TitleAge, overlay.TitleOut = -1, -1
				set.TitleAge(-1)
				set.TitleOut(-1)
			end
		end
	end
	if overlay.CardAge >= 0 and overlay.CardAge < Tune.CARD_SWEEP + 0.1 then
		overlay.CardAge += dt
		set.CardAge(overlay.CardAge)
	end
end

return Overlay

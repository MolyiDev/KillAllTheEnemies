-- What is drawn over the station's scene: the letterbox, the commander's name card (UI/NameCard, drawn as a boss's
-- intro draws its name: theirs over COMMANDER), the title slammed in over the landing (UI/GameTitle: the game's name, or the run's rule), a flash
-- and the black.
-- Its radio lines are DialogueController's, in the bottom bar. Driven by the scene's own clock (Step) while the scene
-- plays; once it hands back, its bars slide away on UiClock (Leave), as every scene's letterbox does.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local vide = require(ReplicatedStorage.Packages.vide)
local GameTitle = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.GameTitle)
local NameCard = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.NameCard)
local Translate = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Translate)
local UiClock = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.UiClock)
local sceneBar = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Radio.sceneBar)
local TutorialCore = require(ReplicatedStorage.Shared.Core.TutorialCore)

local Overlay = {}

local create = vide.create
local source = vide.source

local Tune = table.freeze({
	-- The bars' share of the screen's height each, taller where a line needs it (Overlay.Bar).
	BARS = 0.1,
	-- The name card's middle, a share of the screen's height: over the commander's chest.
	CARD_Y = 0.58,
	-- After the hand back: the bars slide away and any black lifts off the player's view over this long (the boss
	-- intro's and the pods' letterbox: BossIntroController's FADE_IN).
	LEAVE = 0.8,
})
local GOLD = Color3.fromRGB(255, 190, 70)

-- The bars' share of the screen's height each, on this screen.
function Overlay.Bar(): number
	return sceneBar.Share(Tune.BARS)
end

export type TOverlay = {
	Destroy: () -> (),
	-- Whether its bars are sliding away after the hand back (Leave): it destroys itself once they are gone.
	IsLeaving: boolean,
	-- Seconds since the name card came in (negative: none), and since it began to go (negative: staying).
	CardAge: number,
	CardOut: number,
	Card: NameCard.TCard?,
	-- Seconds since the title started falling (negative: none), and since it began to go (negative: staying).
	TitleAge: number,
	TitleOut: number,
	Title: GameTitle.TTitle?,
	Flash: number,
	FlashRate: number,
	Black: number,
	BlackTarget: number,
	BlackRate: number,
	Set: { [string]: (any) -> () },
}

-- With `isIntro`, the name card and the title too, which nothing after the intro shows: made with every overlay, they
-- were two thirds of the frame a scene starts on (3 ms on a desktop, 2026-12-21).
function Overlay.New(isIntro: boolean?): TOverlay
	local flash = source(0)
	local flashColor = source(Color3.new(1, 1, 1))
	local black = source(1)
	-- The bars in (1) or gone (0), eased out as the boss intro's are.
	local bars = source(1)

	local function bar(isTop: boolean)
		return create("Frame")({
			Name = if isTop then "Top" else "Bottom",
			AnchorPoint = Vector2.new(0, if isTop then 0 else 1),
			Position = UDim2.fromScale(0, if isTop then 0 else 1),
			Size = function()
				return UDim2.fromScale(1, Overlay.Bar() * (1 - (1 - bars()) ^ 3))
			end,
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
			-- The name card's layers are ordered among their own.
			ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
			ResetOnSpawn = false,
			-- The bars and the black cross the whole screen, a phone's notch side included.
			ScreenInsets = Enum.ScreenInsets.None,
			DisplayOrder = 50,
			bar(true),
			bar(false),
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
	-- Under the flash and the black, both of them: the landing's flash lights the title's first hit.
	local card = if isIntro then NameCard.new("Impact", 9, Tune.CARD_Y) else nil
	if card then card.Root.Parent = made end
	local title = if isIntro
		then GameTitle.new(9, nil, if TutorialCore.COUNTS_WAVES then TutorialCore.WAVES else nil)
		else nil
	if title then title.Root.Parent = made end
	-- Unmounting a root lets its reactions go, not what it made. Once: a scene cut short while its bars leave asks again.
	local isDestroyed = false
	local function destroy()
		if isDestroyed then return end
		isDestroyed = true
		unmount()
		made:Destroy()
	end

	local overlay: TOverlay
	overlay = {
		Destroy = destroy,
		IsLeaving = false,
		CardAge = -1,
		CardOut = -1,
		Card = card,
		TitleAge = -1,
		TitleOut = -1,
		Title = title,
		Flash = 0,
		FlashRate = 4,
		Black = 1,
		BlackTarget = 1,
		BlackRate = 4,
		Set = {
			Flash = flash,
			FlashColor = flashColor,
			Black = black,
			Bars = bars,
		},
	}
	return overlay
end

-- The scene has handed back: its bars slide away and its black lifts off the player's own view on UiClock, the title
-- and the name card gone, and then it is destroyed. A cut on the bars as the HUD came back read as a snap.
function Overlay.Leave(overlay: TOverlay)
	if overlay.IsLeaving then return end
	overlay.IsLeaving = true
	local set = overlay.Set
	set.Flash(0)
	if overlay.Title then overlay.Title.Root.Visible = false end
	if overlay.Card then overlay.Card.Root.Visible = false end
	local fromBlack = overlay.Black
	local from = UiClock.Now()
	UiClock.Wake(function(now: number): boolean
		local left = 1 - math.clamp((now - from) / Tune.LEAVE, 0, 1)
		set.Bars(left)
		set.Black(fromBlack * left)
		if left > 0 then return true end
		overlay.Destroy()
		return false
	end)
end

-- The commander's name card brought in for `name`, or sent off (nil).
function Overlay.Card(overlay: TOverlay, name: string?)
	local card = overlay.Card
	if not card then return end
	if name then
		card.Set(name, Translate.Mark("COMMANDER"), GOLD, true)
		overlay.CardAge, overlay.CardOut = 0, -1
	elseif overlay.CardAge >= 0 and overlay.CardOut < 0 then
		overlay.CardOut = 0
	end
end

-- The game's title brought in (true: its first word starts falling, to hit GameTitle.FALL later), or taken off.
function Overlay.Title(overlay: TOverlay, isShown: boolean)
	if not overlay.Title then return end
	if isShown then
		overlay.TitleAge, overlay.TitleOut = 0, -1
	elseif overlay.TitleAge >= 0 and overlay.TitleOut < 0 then
		overlay.TitleOut = 0
	end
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

-- A piece's age and exit clock (negative: not going) `dt` on; both back to -1 once its exit of `outSeconds` is over.
local function advance(age: number, out: number, dt: number, outSeconds: number): (number, number)
	age += dt
	if out >= 0 then
		out += dt
	end
	if out > outSeconds then return -1, -1 end
	return age, out
end

function Overlay.Step(overlay: TOverlay, dt: number)
	if overlay.IsLeaving then return end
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
	local title, card = overlay.Title, overlay.Card
	if title and overlay.TitleAge >= 0 then
		overlay.TitleAge, overlay.TitleOut = advance(overlay.TitleAge, overlay.TitleOut, dt, title.OutSeconds)
		title.Step(overlay.TitleAge, if overlay.TitleOut >= 0 then overlay.TitleOut else nil)
	end
	if card and overlay.CardAge >= 0 then
		overlay.CardAge, overlay.CardOut = advance(overlay.CardAge, overlay.CardOut, dt, card.OutSeconds)
		card.Step(overlay.CardAge, if overlay.CardOut >= 0 then overlay.CardOut else nil)
	end
end

return Overlay

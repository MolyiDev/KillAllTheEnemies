-- Her mist over the whole screen while a body called in from the weapons screen is taken to her (PlanBlackMarket.md
-- section 12): it rolls in from the screen's edges, holds while the server moves the body, and blows apart over her
-- shop's shot, as if the camera came in through her door. A plain module: BlackMarketController covers and clears it;
-- it steps itself on UiClock while it moves and is switched off when clear.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local SoundsCore = require(ReplicatedStorage.GlobalShared.Core.SoundsCore)
local UiClock = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.UiClock)
local houseFire = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.houseFire)

local Veil = {}

local Tune = table.freeze({
	DISPLAY_ORDER = 40,
	-- In: the dark under it over IN_DARK, the puffs rushing in from the edges over IN, each a little after the last.
	-- Out: the dark gone over OUT_DARK, the puffs thrown outward, swelling and thinning, over OUT.
	IN = 0.24,
	IN_DARK = 0.2,
	STAGGER = 0.012,
	OUT = 0.55,
	OUT_DARK = 0.3,
	-- How far out a puff comes from (and is thrown to), in screen heights from its rest, and how much it grows going.
	FROM = 0.55,
	THROWN = 0.45,
	SWELL = 0.8,
	-- The mist's own colours (Mist): the dark behind its fog, the fog's two tones.
	DARK = Color3.fromRGB(16, 11, 20),
	FOG = Color3.fromRGB(92, 78, 112),
	FOG_DEEP = Color3.fromRGB(44, 30, 58),
	-- The puff sprite is a 2x2 sheet of 256 px puffs (houseFire.Sheet).
	CELL = 256,
})
-- Where each puff rests (a share of the screen's width and height) and how big it is (screen heights): over every part
-- of a phone's screen and a desk's.
local PUFFS = table.freeze({
	{ 0.12, 0.18, 0.75 },
	{ 0.5, 0.12, 0.8 },
	{ 0.88, 0.2, 0.75 },
	{ 0.1, 0.52, 0.8 },
	{ 0.9, 0.5, 0.8 },
	{ 0.14, 0.86, 0.75 },
	{ 0.5, 0.9, 0.8 },
	{ 0.86, 0.84, 0.75 },
	{ 0.32, 0.36, 0.85 },
	{ 0.68, 0.34, 0.85 },
	{ 0.34, 0.68, 0.85 },
	{ 0.66, 0.66, 0.85 },
	{ 0.5, 0.5, 0.95 },
})

type TPuff = {
	Label: ImageLabel,
	Rest: Vector2,
	-- Out from the middle of the screen, the way it comes in from and is thrown.
	Away: Vector2,
	Size: number,
	Delay: number,
}
export type TVeil = {
	Gui: ScreenGui?,
	Dark: Frame?,
	Puffs: { TPuff },
	-- Clear, rolling in (and covering once in), or blowing apart; since when on UiClock.
	State: "Clear" | "In" | "Out",
	At: number,
	IsStepping: boolean,
}

function Veil.New(): TVeil
	return { Gui = nil, Dark = nil, Puffs = {}, State = "Clear", At = -math.huge, IsStepping = false }
end

local function build(veil: TVeil)
	local gui = Instance.new("ScreenGui")
	gui.Name = "BlackMarketVeil"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.ScreenInsets = Enum.ScreenInsets.None
	gui.DisplayOrder = Tune.DISPLAY_ORDER
	gui.Enabled = false

	local dark = Instance.new("Frame")
	dark.Name = "Dark"
	dark.BorderSizePixel = 0
	dark.BackgroundColor3 = Tune.DARK
	dark.BackgroundTransparency = 1
	dark.Size = UDim2.fromScale(1, 1)
	dark.Parent = gui

	for index, spot in PUFFS do
		local label = Instance.new("ImageLabel")
		label.Name = `Puff{index}`
		label.BackgroundTransparency = 1
		label.Image = houseFire.Sprites.PUFF
		label.ImageRectSize = Vector2.new(Tune.CELL, Tune.CELL)
		label.ImageRectOffset = Vector2.new((index % 2) * Tune.CELL, (index // 2 % 2) * Tune.CELL)
		label.ImageColor3 = if index % 3 == 0 then Tune.FOG_DEEP else Tune.FOG
		label.ImageTransparency = 1
		-- Grown from its middle, sized by the screen's height on both sides.
		label.AnchorPoint = Vector2.new(0.5, 0.5)
		label.SizeConstraint = Enum.SizeConstraint.RelativeYY
		label.ZIndex = 2
		label.Parent = gui
		local rest = Vector2.new(spot[1], spot[2])
		local away = rest - Vector2.new(0.5, 0.5)
		veil.Puffs[index] = {
			Label = label,
			Rest = rest,
			Away = if away.Magnitude > 0.01 then away.Unit else Vector2.new(0, 1),
			Size = spot[3],
			Delay = (index - 1) * Tune.STAGGER,
		}
	end

	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	veil.Gui, veil.Dark = gui, dark
end

local function place(puff: TPuff, out: number, size: number, transparency: number)
	local at = puff.Rest + puff.Away * out
	puff.Label.Position = UDim2.fromScale(at.X, at.Y)
	puff.Label.Size = UDim2.fromScale(puff.Size * size, puff.Size * size)
	puff.Label.ImageTransparency = transparency
end

-- One step of the veil at `now` (UiClock): whether it still moves.
local function step(veil: TVeil, now: number): boolean
	local gui, dark = veil.Gui, veil.Dark
	if not gui or not dark then return false end
	local t = now - veil.At

	if veil.State == "In" then
		local share = math.clamp(t / Tune.IN_DARK, 0, 1)
		dark.BackgroundTransparency = 1 - (1 - (1 - share) * (1 - share))
		for _, puff in veil.Puffs do
			local u = math.clamp((t - puff.Delay) / Tune.IN, 0, 1)
			local came = 1 - (1 - u) ^ 3
			place(puff, Tune.FROM * (1 - came), 0.55 + 0.45 * came, 1 - 0.92 * came)
		end
		return t < Tune.IN + Tune.STAGGER * #veil.Puffs
	end

	if veil.State == "Out" then
		local gone = math.clamp(t / Tune.OUT_DARK, 0, 1)
		dark.BackgroundTransparency = gone * gone
		local u = math.clamp(t / Tune.OUT, 0, 1)
		local thrown = 1 - (1 - u) * (1 - u)
		for _, puff in veil.Puffs do
			place(puff, Tune.THROWN * thrown, 1 + Tune.SWELL * thrown, 0.08 + 0.92 * u * u)
		end
		if u < 1 then return true end
		veil.State = "Clear"
		gui.Enabled = false
	end

	return false
end

local function wake(veil: TVeil)
	if veil.IsStepping then return end
	veil.IsStepping = true
	UiClock.Wake(function(now: number): boolean
		local isMoving = step(veil, now)
		veil.IsStepping = isMoving
		return isMoving
	end)
end

-- Rolls the mist in over the screen.
function Veil.Cover(veil: TVeil)
	if veil.State == "In" then return end
	if not veil.Gui then build(veil) end
	veil.State, veil.At = "In", UiClock.Now()
	local gui = veil.Gui :: ScreenGui
	gui.Enabled = true
	SoundsCore.PlayUINamed("Bosses.SpiderQueen", "Whoosh")
	wake(veil)
end

-- Whether the screen is all mist: nothing behind it is seen.
function Veil.IsCovered(veil: TVeil): boolean
	return veil.State == "In" and UiClock.Now() - veil.At >= Tune.IN_DARK
end

-- Blows it apart over whatever the camera shows now.
function Veil.Clear(veil: TVeil)
	if veil.State ~= "In" then return end
	veil.State, veil.At = "Out", UiClock.Now()
	wake(veil)
end

return Veil

-- The lobby's free-trial question (TrialsController), once a trial has ended: NO THANKS or its price. Plain: the
-- controller hands its sources and what each answer does; a story hands stand-ins.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local vide = require(ReplicatedStorage.Packages.vide)
local Dialog = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Dialog)
local Motion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Motion)
local Theme = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Theme)
local TrialsCore = require(ReplicatedStorage.GlobalShared.Core.TrialsCore)
local TrialWords = require(script.Parent.Parent.ShopController.TrialWords)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)

local create = vide.create
local Palette = Theme.Palette

export type TView = {
	Offer: () -> string,
	IsUp: () -> boolean,
	ToggledAt: () -> number,
	Now: () -> number,
	-- NO THANKS (and a click on the dim); the price pressed, for offer `name`.
	OnBack: () -> (),
	OnBuy: (name: string) -> (),
	-- Offer `name`'s price slab (ShopController.PriceButton) and its card's picture.
	Price: (name: string, size: Vector2, textSize: number, props: { [any]: any }, call: () -> number) -> TextButton?,
	Picture: (name: string) -> string?,
}

local Layout = table.freeze({
	-- The question's tile: the offer's own picture, big.
	OFFER_TILE = 150,
	OFFER_SHARE = 0.82,
	PRICE_TEXT = 36,
	ANSWER_SIZE = Vector2.new(270, 74),
})

local Question = {}

function Question.Build(view: TView): Frame
	-- The price's light crosses it every Dialog.Timing.CALL_EVERY while the question waits.
	local function call(): number
		if not view.IsUp() then return 1 end
		local since = view.Now() - view.ToggledAt() - Dialog.Timing.CALL_AT
		if since < 0 then return 1 end
		return Motion.Progress(since % Dialog.Timing.CALL_EVERY, 0, Dialog.Timing.CALL)
	end

	return Dialog.Build({
		Name = "TrialEnded",
		IsOpen = view.IsUp,
		ToggledAt = view.ToggledAt,
		Now = view.Now,
		Tile = {
			Picture = function(): string?
				return view.Picture(view.Offer()) or EIcons.Stopwatch
			end,
			Accent = Palette.Gold,
			Edge = Palette.Gold,
			Size = Layout.OFFER_TILE,
			Share = Layout.OFFER_SHARE,
		},
		Title = "DID YOU LIKE IT?",
		Body = function(): string
			return TrialWords.Ended()
		end,
		BodyLines = 4,
		Back = "NO THANKS",
		OnBack = view.OnBack,
		Answer = function(props)
			-- Each offer's own price (Roblox's dialog follows a press, Parts.Price), built while it is the one asked about.
			local branches: { [string]: () -> TextButton? } = {}
			for name in TrialsCore.SECONDS do
				branches[name] = function(): TextButton?
					local price = view.Price(name, Layout.ANSWER_SIZE, Layout.PRICE_TEXT, {
						Position = UDim2.fromScale(0.5, 0.5),
					}, call)
					if not price then return nil end
					price.Activated:Connect(function()
						view.OnBuy(name)
					end)
					return price
				end
			end
			return create("Frame")({
				Name = "PriceHolder",
				AnchorPoint = Vector2.new(0.5, 0.5),
				Size = UDim2.fromOffset(Layout.ANSWER_SIZE.X, Layout.ANSWER_SIZE.Y),
				BackgroundTransparency = 1,
				vide.switch(view.Offer)(branches),
				props,
			})
		end,
	})
end

return Question

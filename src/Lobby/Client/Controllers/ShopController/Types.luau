-- The shop screen's state and actions, shared by the controller and its views.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ShopCore = require(ReplicatedStorage.GlobalShared.Core.ShopCore)

export type Source<T> = (() -> T) & ((value: T) -> T)

-- Somebody the gift list offers. Where: in this server, or for a friend who is not (GiftFriends), where they are.
export type TGiftPlayer = {
	UserId: number,
	Name: string,
	DisplayName: string,
	Where: "Here" | "Lobby" | "Match" | "Online" | "Offline",
}

-- One line of a receipt. `Count` rolls up from 0 between `Prefix` ("+" when nil) and `Suffix`, then `Text` in the
-- accent; a line with no count is `Text` alone, in white. Its icon is `Gun` (the gun's own model) or `Picture`.
export type TReceiptRow = {
	Count: number?,
	Prefix: string?,
	Suffix: string?,
	Text: string,
	Accent: Color3,
	Picture: string?,
	-- Tinted by the accent: a white-plastic mark.
	IsTinted: boolean?,
	Gun: string?,
	-- An equipment look's Id (EquipmentCore.TLook) drawn as its own model in place of the Picture.
	Look: number?,
	-- A gun's Name, drawn as its own model in place of the Picture (a featured weapon's receipt).
	Gun: string?,
	-- A flat tag at the line's right end (a gun's rarity, CLASS).
	Tag: { Text: string, Color: Color3, IsInk: boolean }?,
	-- Its Gems fly on into the HUD's pill once it has rolled up.
	PaysGems: boolean?,
}

-- What a receipt shows: the card that drops (its tab of thanks over its top edge, its name, its picture standing in
-- a Showcase look) and the lines it prints, a ribbon on a pass bought for good, and how hard it lands.
export type TReceipt = {
	-- The offer's Name: its card in the shop cheers once the receipt has left. "" for none (an invite's reward).
	Offer: string,
	-- What its card is painted with and the particles round it (Backdrop's and Motes' themes): its offer's Name and
	-- section, as its shop card is, or a receipt's own (Invite, a crown's).
	Theme: string,
	Section: string,
	Tab: string,
	Name: string,
	Accent: Color3,
	Picture: string?,
	-- An equipment look's Id (EquipmentCore.TLook) drawn as its own model in place of the Picture.
	Look: number?,
	-- A gun's Name, drawn as its own model in place of the Picture (a featured weapon's receipt).
	Gun: string?,
	Art: string,
	ArtAccent: Color3,
	Rows: { TReceiptRow },
	Ribbon: string?,
	RibbonColor: Color3?,
	RibbonIsInk: boolean?,
	-- The landing's weight by the price: "Epic", "Legendary" or "Mythic" (its reveal sound).
	Tier: string,
	-- Its button's word, nil for AWESOME!.
	Button: string?,
	-- What it gave that can be worn, by look Id (EquipmentCore.TLook): EQUIP beside its button puts them all on, and the
	-- line under both says where they are changed (Receipts.WhereOf). Nil for nothing to wear.
	Wears: { number }?,
}

-- A purchase that could not be given, and the Gems paid in its place (Shop.Undelivered).
export type TUndelivered = { ProductId: number, Gems: number }

-- When each beat of a receipt plays, in UiClock time. Replaced whole (never changed in place) when a press hurries it.
export type TReceiptRowPlan = {
	-- It starts sliding out from under the card, lands home (its count starts rolling), and stamps.
	PrintAt: number,
	LandAt: number,
	StampAt: number,
}

export type TReceiptPlan = {
	At: number,
	SlamAt: number,
	TabAt: number,
	NameAt: number,
	Rows: { TReceiptRowPlan },
	RibbonAt: number,
	FinaleAt: number,
	ButtonAt: number,
	-- When a press landed everything at once; math.huge if none did.
	HurriedAt: number,
}

-- One free trial the player has taken (Shop.Trials, TrialsCore): State 0 on, 1 over, 2 bought during it; EndsAt the
-- server's os.time() it ends.
export type TTrialView = {
	State: number,
	EndsAt: number,
	IsAsked: boolean,
}

export type TShopState = {
	-- Screen px per design px.
	Scale: Source<number>,
	-- UiClock time, written only while something moves.
	Now: Source<number>,
	IsOpen: Source<boolean>,
	ToggledAt: Source<number>,
	-- The passes and bundles this player holds, by offer Name (Shop.State).
	Owned: Source<{ [string]: boolean }>,
	-- When the Starter Pack stops being offered (Shop.State), os.time(); 0 while its clock has not started, nil until the
	-- server has said.
	StarterEndsAt: Source<number?>,
	-- Whether it has: written once as it ends, so the shop is built again without it.
	IsStarterOver: Source<boolean>,
	-- The passes this player is trying for the session (a Roblox free trial, ShopCore.TRIALS), by offer Name.
	Trying: Source<{ [string]: boolean }>,
	IsRestricted: Source<boolean>,
	-- The hero card's page (an index in Parts.HERO), the one it turned from and which way (1 on, -1 back), when it
	-- turned (UiClock time), and the seconds it has been on show, which stand still while the hand is on the card
	-- (IsHeroHeld) or anything is over the shop. That count is the shop's idle clock: the calls run off it too.
	Page: Source<number>,
	PagePrev: Source<number>,
	PageStep: Source<number>,
	PageAt: Source<number>,
	PageShown: Source<number>,
	IsHeroHeld: Source<boolean>,
	-- The section the scroll is in: the lit tab.
	Section: Source<ShopCore.TSection>,
	SectionAt: Source<number>,
	-- Per offer Name, UiClock stamps: the price pressed (a prompt is up), the offer granted (the card cheers), a buy
	-- refused (the price shakes).
	PressedAt: Source<{ [string]: number }>,
	GrantedAt: Source<{ [string]: number }>,
	RefusedAt: Source<{ [string]: number }>,
	-- Whether a Robux dialog this screen asked for is up, and when that last changed: the screen dims under it.
	IsPrompting: Source<boolean>,
	PromptToggledAt: Source<number>,
	-- The gift list: the offer it gifts (nil while shut), when it opened or shut, and who it offers: the players here, and
	-- the friends who are not (nil while they are read).
	GiftOffer: Source<string?>,
	GiftToggledAt: Source<number>,
	GiftPlayers: Source<{ TGiftPlayer }>,
	GiftFriends: Source<{ TGiftPlayer }?>,
	-- The player picked, by user id, while the server checks and Roblox's dialog is up (0 none), and what the server
	-- said against each one picked since the list opened (EGiftResult) and when.
	GiftPick: Source<number>,
	GiftAnswers: Source<{ [number]: { Result: number, At: number } }>,
	-- The line under the title (a gift sent, refused or received), its colour and when it changed.
	Message: Source<string>,
	MessageColor: Source<Color3>,
	MessageAt: Source<number>,
	-- The receipt on show (nil while none is), its beats, and its own clock (UiClock time, written only while it moves),
	-- so the shop behind it redraws nothing while it plays. Left: when CONTINUE was pressed, math.huge while it is
	-- up. Called: the last time the light crossed its card while it waits.
	Receipt: Source<TReceipt?>,
	ReceiptPlan: Source<TReceiptPlan?>,
	ReceiptNow: Source<number>,
	ReceiptLeftAt: Source<number>,
	ReceiptCalledAt: Source<number>,
	-- The card over another screen (Popup): what it shows (a TPopup's key, kept while it leaves so its pieces leave with
	-- it, nil once gone), whether it is up, when it opened or shut and when it last opened (UiClock time), and its idle
	-- clock (UiClock time, written every frame while it is up: only what sways on it reads it).
	Popup: Source<string?>,
	IsPopupUp: Source<boolean>,
	PopupAt: Source<number>,
	PopupOpenedAt: Source<number>,
	PopupClock: Source<number>,
	-- The bundles' titles' clock (UiClock time, written while the shop or the offer card is up and the graphics tier
	-- lets the UI move), and whether it runs.
	TitleClock: Source<number>,
	IsTitleMoving: Source<boolean>,
	-- Whether the player is a Roblox Plus member (Shop.Plus).
	IsPlusMember: Source<boolean>,
	-- The free trials taken, by offer Name (Shop.Trials).
	Trials: Source<{ [string]: TTrialView }>,
	-- The offers whose free trial the player may start now (Shop.Trials: TrialsCore.CanStart).
	TrialsOpen: Source<{ [string]: boolean }>,
	-- The offers whose free trial's toast the player turned down (Shop.Trials: TProfile.TrialsDeclined).
	TrialsDeclined: Source<{ [string]: boolean }>,
	-- The offer whose TRY is being confirmed (held while the dialog leaves), whether the dialog is up, when it last
	-- opened or shut.
	TryOffer: Source<string?>,
	IsTryUp: Source<boolean>,
	TryToggledAt: Source<number>,
	-- What this player pays for an offer, by Name, where Roblox told it (regional pricing, Plus): the price slab shows
	-- it, the offer's own Robux where it is missing. Nil on the stories.
	Prices: Source<{ [string]: number }>?,
}

export type TReceiptActions = {
	-- A press during the reveal lands it all at once; once it is over, it continues.
	Press: () -> (),
	Continue: () -> (),
	-- Puts on what the receipt gave (TReceipt.Wears), and continues.
	Equip: () -> (),
}

export type TShopActions = {
	Close: () -> (),
	PickSection: (section: ShopCore.TSection) -> (),
	-- The hero card: a step on or back (its arrows), or straight to a page (its pips).
	TurnPage: (step: number) -> (),
	PickPage: (page: number) -> (),
	Buy: (name: string) -> (),
	OpenGift: (name: string) -> (),
	CloseGift: () -> (),
	SendGift: (userId: number) -> (),
	-- The views hand over what the controller moves: the scroll and each section's top in it.
	-- The scroll, each section's top in it and where it opens, in design px.
	MarkScroll: (frame: ScrollingFrame, tops: { [ShopCore.TSection]: number }, startY: number) -> (),
	Stir: (seconds: number) -> (),
	-- The card over another screen: shut it (one step back: the gift list first), ask Roblox's Plus prompt for its
	-- gun, or claim the gun for a member.
	ClosePopup: () -> (),
	GetPlus: () -> (),
	ClaimPlus: () -> (),
	-- TRY on an offer card: the dialog that says what it lends and for how long; its answer starts it or goes back.
	Try: (name: string) -> (),
	ConfirmTry: () -> (),
	CancelTry: () -> (),
}

return nil

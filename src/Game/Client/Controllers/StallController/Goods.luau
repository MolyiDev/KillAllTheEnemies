-- The goods on the trader robot's stands (StallController): each a model on its pad (a relic's own; an upgrade and an
-- ability each in the stall's vase, ReplicatedStorage.Models.StallGoods, its glass and light tinted by the upgrade's
-- rarity or the ability's class: the upgrade's passive, StallGoods, the ability's scene, Models.AbilityGoods, turning
-- inside it; the dice on the counter's middle pad; a potion's own bottle, facing out from the table), its name on its pad's plate and its price over it, both in the
-- world's lettering (the price a BillboardGui sized in the world by the stall, gone past TAG_FAR and while the BUY
-- plate carries it). The robot brings each one: drawn out of its jacket into its pinch (Held, grown from nothing as it
-- comes out; a potion standing on the open Palm), thrown to its pad along an arc (Fly; a potion's Toss, caught by its
-- pad's light so it never strikes the glass on it) or set down from the hand (Pad), landing with a sparkle of its
-- rarity and a squash, its price slamming in after. A good the robot cannot bring drops onto its pad from over it.
-- Bought, a vase stays and opens for what is in it (Open, Utils/vaseOpen, which draws it from then on); anything else
-- hops off its pad. Swept (the dice), it is knocked off the counter. Plain functions over the goods they make.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local Workspace = game:GetService("Workspace")
local vide = require(ReplicatedStorage.Packages.vide)
local Theme = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Theme)
local WorldWords = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.WorldWords)
local NameFit = require(script.Parent.NameFit)
local relicShow = require(script.Parent.Parent.Parent.Utils.relicShow)
local upgradeCard = require(script.Parent.Parent.Parent.Utils.upgradeCard)
local upgradePodFx = require(script.Parent.Parent.Parent.Utils.upgradePodFx)
local vaseOpen = require(script.Parent.Parent.Parent.Utils.vaseOpen)
local DataCore = require(ReplicatedStorage.GlobalShared.Core.DataCore)
local StallCore = require(ReplicatedStorage.Shared.Core.StallCore)
local EPotionsIds = require(ReplicatedStorage.Types.Enums.Data.EPotionsIds)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local ERarities = require(ReplicatedStorage.Types.Enums.ERarities)
local AbilitiesCore = require(ReplicatedStorage.GlobalShared.Core.AbilitiesCore)
local TData = require(ReplicatedStorage.Types.TData)

local create = vide.create
local source = vide.source
local UP = Vector3.yAxis
local RARITIES = Theme.RaritiesByNumber
-- A potion's bottle in ReplicatedStorage.Models.Potions is named by its id's key.
local BOTTLES: { [number]: string } = {}
for key, id in EPotionsIds :: { [string]: number } do
	BOTTLES[id] = key
end

local Tune = table.freeze({
	-- Dropped (none brought it): from DROP studs over its pad over SET seconds, from START of its size with an
	-- overshoot. Landed: squashed SQUASH more than its size, eased out over SQUASH_SECONDS; its price slamming in
	-- TAG_AFTER later.
	DROP = 1.6,
	SET = 0.42,
	START = 0.3,
	SQUASH = 0.28,
	SQUASH_SECONDS = 0.26,
	TAG_AFTER = 0.12,
	-- Held: grown from HELD_START of its size over GROW seconds as it comes out of the jacket, a fanned one FAN studs
	-- across from the next and FAN_ROLL degrees rolled, hung under the pinch.
	HELD_START = 0.12,
	GROW = 0.16,
	FAN = 0.9,
	FAN_ROLL = 14,
	-- Knocked off the counter: falling at KNOCK_FALL studs a second squared, gone after KNOCK_GONE seconds.
	KNOCK_FALL = 40,
	KNOCK_GONE = 0.9,
	-- While it stands: turning SPIN rad a second (a card faces the camera instead), bobbing BOB studs at BOB_HZ.
	SPIN = 0.6,
	BOB = 0.07,
	BOB_HZ = 0.6,
	-- Gone: hopping HOP studs and shrinking away over GONE seconds.
	HOP = 1.2,
	GONE = 0.3,
	-- Its price: TAG_TEXT px letters in a TAG_BOX their slams draw out of (scaled by the stall to stand a size in the
	-- world, StallController's PRICE_STUDS), its foot TAG_OVER studs over the good's top, gone past TAG_FAR studs.
	TAG_TEXT = 36,
	TAG_BOX = Vector2.new(300, 100),
	TAG_OVER = 0.6,
	TAG_FAR = 60,
	-- Farther than this many screens off its middle its words are not seen, unless the camera is this near.
	SEEN_SCREENS = 0.8,
	SEEN_NEAR = 9,
	-- Its name lettered on its plate's board at NAME_PX px a stud, as big as its face holds (NameFit).
	NAME_PX = 110,
	-- An upgrade card stands this wide (its canvas' shape gives its height), its foot this far over the pad.
	CARD_WIDTH = 2.3,
	CARD_LIFT = 0.1,
	-- The dice: a cube this big, its pips on each face.
	DIE = 1.1,
	-- One its player holds the most of: what it shows is multiplied by DIM_BODY, its glass, light and jewel painted
	-- DIM_GLASS, its name DIM_NAME, its glow out, standing still.
	DIM_BODY = Color3.fromRGB(112, 115, 132),
	DIM_GLASS = Color3.fromRGB(84, 88, 108),
	DIM_NAME = Color3.fromRGB(150, 150, 160),
	-- A good's prompt stands this far over its foot.
	PROMPT_UP = 1.2,
	-- An ability out of a chest with no vase round it: its longest side, as big as the biggest relics.
	BARE = 2.6,
	-- A potion's bottle, grown or shrunk evenly to fit this wide and this tall, its foot this far over its pad (over the
	-- pad's lines of light).
	POTION_FIT = Vector2.new(2.1, 2.4),
	POTION_LIFT = 0.06,
	-- Thrown off the palm: up TOSS_OVER studs over it and down under TOSS_GRAVITY, one tumble on the way, its speed taken
	-- off evenly over its last TOSS_CATCH studs; then it rocks once on its foot, ROCK degrees.
	TOSS_GRAVITY = 62,
	TOSS_OVER = 2.2,
	TOSS_CATCH = 2.2,
	ROCK = 4,
})
local Goods = {}

-- A price's letters' size, px at its own scale.
Goods.PRICE_TEXT = Tune.TAG_TEXT
-- A name's letters, at their tallest.
local NAME_STUDS = NameFit.TALL / Tune.NAME_PX

export type TKind = "Relic" | "Card" | "Ability" | "Dice" | "Potion"

-- Where it is: not brought yet, in the robot's pinch, standing on its palm, thrown, tossed off the palm, on its pad,
-- dropping onto it.
export type TMode = "Hidden" | "Held" | "Palm" | "Fly" | "Toss" | "Pad" | "Drop"

-- A piece of a vase that does not turn with what is in it (its body, glass, light and cap): where it stands over the
-- good's foot, its own size and clearness.
export type TShellPart = vaseOpen.TPart

export type TGood = {
	Stand: number,
	Pad: number,
	Kind: TKind,
	-- What its prompt calls it.
	Name: string,
	-- Its name on its plate (nil with no plate), shown with its price.
	NameWords: WorldWords.TWords?,
	-- Its data's id (0 for the dice), its rarity and colour.
	Id: number,
	Rarity: number,
	Color: Color3,
	Root: BasePart,
	-- Its model's own size, and the share of it last written (it pops in from small and shrinks away).
	BaseSize: Vector3,
	Scale: number,
	-- What else it made, destroyed with it.
	Owned: { Instance },
	-- Its vase (none for a relic or the dice): written only when its foot or size moves, so a vase on its pad stands
	-- still while what is in it turns.
	Shell: { TShellPart },
	ShellWritten: CFrame?,
	ShellScale: number,
	-- Another of what is in its vase (nil: it is in none), its vase from its first buy until it goes, and whether that one
	-- went with its last in its buyer's hands: nothing is left in it.
	Fresh: (() -> BasePart)?,
	Vase: vaseOpen.TVase?,
	IsEmpty: boolean,
	-- Its player holds the most of it already (SetDimmed): since when on the stall's clock it stands still, nil while
	-- it is offered as any other.
	DimmedAt: number?,
	-- The last its player may take went out of its vase, which stays empty: the stock's last, or their most.
	IsSpent: boolean,
	-- Its glass' colour as tinted, and where its turn starts from.
	Tint: Color3,
	Phase: number,
	Unmount: (() -> ())?,
	-- Its frame on its pad (its foot) and its middle's height over it.
	Rest: CFrame,
	Middle: number,
	Mode: TMode,
	-- Held: the pinch it hangs under, the robot's right (its fan's way) and facing, when it came out, its place in the
	-- fan. Fly: from where, when, how long, how high, how many turns. Pad and Drop: when it lands (SetAt).
	Hand: (() -> CFrame?)?,
	Side: Vector3,
	Facing: CFrame,
	BornAt: number,
	Fan: number,
	From: Vector3,
	FlyAt: number,
	FlySeconds: number,
	Arc: number,
	Turns: number,
	SetAt: number,
	-- Tossed: its turn as it left the palm, its speed across and up (studs a second), when it is caught (seconds after
	-- FlyAt), its speed then and how long the catch takes.
	FromTurn: CFrame,
	Across: Vector3,
	Up: number,
	Air: number,
	Fastest: number,
	Caught: number,
	-- Went at (nil while it stands), and knocked off along Knock (nil: it hops off).
	LeftAt: number?,
	Knock: Vector3?,
	HasLanded: boolean,
	-- Whether its model is drawn, as last written.
	IsDrawn: boolean,
	Words: WorldWords.TWords,
	TagGui: BillboardGui,
	-- Its price's foot, the scale it is drawn at (as last written), and whether a nearer price covers it on the screen
	-- (since, the stall's clock): it is put away then (StallController's stepPrices).
	PriceAt: Vector3,
	PriceScale: UIScale,
	PriceScaleWritten: number,
	IsCrowded: boolean,
	CrowdedAt: number,
	-- Its price's box on the screen as last measured (its middle's x, its foot's y, its half width) and its distance
	-- from the camera (StallController's stepPrices).
	ScreenBox: Vector3,
	ScreenDistance: number,
	-- The stall's BUY prompt is up on it: its price is on the prompt's plate then, not over it.
	IsPicked: boolean,
	-- It stands offered: landed, there and near the camera (its plate up, its name on it).
	IsOffered: boolean,
	IsTagShown: boolean,
	Text: string,
	Accent: Color3,
	Written: CFrame?,
}

local function part(name: string, size: Vector3, color: Color3, parent: Instance): Part
	local made = Instance.new("Part")
	made.Name = name
	made.Size = size
	made.Color = color
	made.Material = Enum.Material.SmoothPlastic
	made.Anchored = true
	made.CanCollide = false
	made.CanQuery = false
	made.CanTouch = false
	made.CastShadow = false
	made.Parent = parent
	return made
end

function Goods.ColorOf(rarity: number): Color3
	return (RARITIES[rarity] or RARITIES[ERarities.Common]).Accent
end

-- The dice: a white cube with its pips (each face's count) drawn on it.
local PIPS = table.freeze({
	[Enum.NormalId.Front] = { { 0.5, 0.5 } },
	[Enum.NormalId.Back] = { { 0.25, 0.25 }, { 0.75, 0.75 } },
	[Enum.NormalId.Top] = { { 0.25, 0.25 }, { 0.5, 0.5 }, { 0.75, 0.75 } },
	[Enum.NormalId.Bottom] = { { 0.25, 0.25 }, { 0.75, 0.25 }, { 0.25, 0.75 }, { 0.75, 0.75 } },
	[Enum.NormalId.Left] = { { 0.25, 0.25 }, { 0.75, 0.25 }, { 0.5, 0.5 }, { 0.25, 0.75 }, { 0.75, 0.75 } },
	[Enum.NormalId.Right] = {
		{ 0.25, 0.2 },
		{ 0.75, 0.2 },
		{ 0.25, 0.5 },
		{ 0.75, 0.5 },
		{ 0.25, 0.8 },
		{ 0.75, 0.8 },
	},
})

local function newDie(parent: Instance, owned: { Instance }): BasePart
	local die = part("Dice", Vector3.one * Tune.DIE, Color3.fromRGB(244, 240, 232), parent)
	for face, pips in PIPS do
		local gui = Instance.new("SurfaceGui")
		gui.Face = face
		gui.Adornee = die
		gui.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize
		gui.CanvasSize = Vector2.new(64, 64)
		gui.LightInfluence = 1
		for _, at in pips do
			local pip = Instance.new("Frame")
			pip.AnchorPoint = Vector2.new(0.5, 0.5)
			pip.Position = UDim2.fromScale(at[1], at[2])
			pip.Size = UDim2.fromOffset(12, 12)
			pip.BackgroundColor3 = Color3.fromRGB(30, 26, 40)
			pip.BorderSizePixel = 0
			pip.Parent = gui
		end
		gui.Parent = die
		table.insert(owned, gui)
	end
	return die
end

local function quiet(made: BasePart, parent: Instance): BasePart
	made.Anchored = true
	made.CanCollide = false
	made.CanQuery = false
	made.CanTouch = false
	made.Parent = parent
	return made
end

-- The model `name` of ReplicatedStorage.Models' folder `folder`, nil without it.
local function templateOf(folder: string, name: string): BasePart?
	local models = ReplicatedStorage:FindFirstChild("Models")
	local found = if models then models:FindFirstChild(folder) else nil
	local one = if found then found:FindFirstChild(name) else nil
	return if one and one:IsA("BasePart") then one else nil
end

-- The vase's pieces in its good's colour.
local TINTED: { [string]: boolean } = table.freeze({ Glass = true, Light = true, Jewel = true })

-- A good in the stall's vase: `inside` (a part standing at its middle over the vase's foot) turning in the glass,
-- its glass, light and jewel tinted `tint`. Without the vase's models, what is inside alone; without that, a glass block.
-- Its root (what is inside), its middle's height over its foot, and the vase's pieces.
local function newVase(
	inside: BasePart?,
	tint: Color3,
	parent: Instance,
	owned: { Instance }
): (BasePart, number, { TShellPart })
	local shell: { TShellPart } = {}
	for _, name in { "Vase", "Glass", "Light", "Cap", "Jewel" } do
		local found = templateOf("StallGoods", name)
		if not found then continue end
		local piece = quiet(found:Clone(), parent)
		if TINTED[name] then
			local look = piece:FindFirstChildWhichIsA("SurfaceAppearance")
			if look then look.Color = tint end
		end
		table.insert(owned, piece)
		table.insert(
			shell,
			{ Part = piece, Offset = found.CFrame, Size = found.Size, Transparency = found.Transparency }
		)
	end
	if inside then
		local root = quiet(inside:Clone(), parent)
		return root, inside.CFrame.Y, shell
	end
	local block = quiet(Instance.new("Part"), parent)
	block.Size = Vector3.new(1, 1, 1)
	block.Color = tint
	block.Material = Enum.Material.Glass
	block.CastShadow = false
	return block, 1.6, shell
end

-- Makes another of what stands in a vase (`inside`, its model), for the place of one bought out of it.
local function freshOf(inside: BasePart, parent: Instance): () -> BasePart
	return function(): BasePart
		return quiet(inside:Clone(), parent)
	end
end

-- An upgrade card standing on its pad: its face on the front (as the pod deals it) and its back behind.
local function newCard(
	card: { Id: number, Rarity: number },
	parent: Instance,
	gui: Instance,
	owned: { Instance }
): (BasePart, () -> ())
	local canvas = upgradeCard.CANVAS
	local height = Tune.CARD_WIDTH * canvas.Y / canvas.X
	local carrier = part("Card", Vector3.new(Tune.CARD_WIDTH, height, 0.05), Color3.new(), parent)
	carrier.Transparency = 1
	local sources: upgradeCard.TCardState = {
		Id = source(card.Id),
		Level = source(1),
		Rarity = source(card.Rarity),
		IsRevealed = source(true),
		Hover = source(0),
		GlareAt = source(-2),
		Shade = source(0),
		Flash = source(0),
		IsPadHeld = source(false),
		Heat = source(0),
		HotSeconds = source(1),
	}
	local unmount = vide.mount(function()
		local function side(face: Enum.NormalId, content: Frame): SurfaceGui
			return create("SurfaceGui")({
				Name = "StallCard",
				Adornee = carrier,
				Face = face,
				ResetOnSpawn = false,
				LightInfluence = 0,
				SizingMode = Enum.SurfaceGuiSizingMode.FixedSize,
				CanvasSize = canvas,
				ClipsDescendants = false,
				content,
			})
		end
		-- Kept to be destroyed with the card: unmounting stops their effects but leaves them in the PlayerGui.
		local front = side(Enum.NormalId.Front, upgradeCard.Front(sources))
		local back = side(Enum.NormalId.Back, upgradeCard.Back())
		table.insert(owned, front)
		table.insert(owned, back)
		return { front, back }
	end, gui)
	return carrier, unmount
end

-- What `potion`'s models are named.
function Goods.BottleName(potion: TData.TPotion): string
	return BOTTLES[potion.Id] or ""
end

-- `potion`'s model, nil without it.
function Goods.BottleOf(potion: TData.TPotion): BasePart?
	return templateOf("Potions", Goods.BottleName(potion))
end

-- `potion`'s bottle, grown or shrunk evenly to fit POTION_FIT, and how many times its model's size that is; a glass block of its
-- liquid's colour without its model.
local function newBottle(potion: TData.TPotion, parent: Instance): (BasePart, number)
	local found = Goods.BottleOf(potion)
	if not found then
		local block = quiet(Instance.new("Part"), parent)
		block.Size = Vector3.new(1, 2, 1)
		block.Color = DataCore.Shards.ById[potion.Shards[1]].Color
		block.Material = Enum.Material.Glass
		return block, 1
	end
	local bottle = quiet(found:Clone(), parent)
	local size = found.Size
	local fit = math.min(Tune.POTION_FIT.X / math.max(size.X, size.Z), Tune.POTION_FIT.Y / size.Y)
	bottle.Size = size * fit
	return bottle, fit
end

-- `potion`'s bottle standing at `rest` as its good does, on its own, and how many times its model's size it is: for a drink (Drink).
function Goods.BottleAt(potion: TData.TPotion, rest: CFrame, parent: Instance): (BasePart, number)
	local bottle, scale = newBottle(potion, parent)
	bottle.CFrame = rest * CFrame.new(0, Tune.POTION_LIFT + bottle.Size.Y / 2, 0)
	return bottle, scale
end

-- Its price over its pad, `over` studs over `rest`'s foot, after its `lead` picture, its words in `gui`: a BillboardGui on an anchor of its own
-- (in `folder`), on only while its words are drawn (Goods.Step).
local function newTag(
	rest: CFrame,
	over: number,
	folder: Instance,
	gui: Instance,
	owned: { Instance },
	lead: string?
): (WorldWords.TWords, BillboardGui, UIScale)
	local anchor = Instance.new("Part")
	anchor.Name = "PriceAnchor"
	anchor.Size = Vector3.one * 0.2
	anchor.Transparency = 1
	anchor.Anchored = true
	anchor.CanCollide = false
	anchor.CanQuery = false
	anchor.CanTouch = false
	anchor.CFrame = CFrame.new(rest.Position + UP * over)
	anchor.Parent = folder
	table.insert(owned, anchor)
	local billboard = Instance.new("BillboardGui")
	billboard.Name = "StallPrice"
	billboard.Adornee = anchor
	billboard.ResetOnSpawn = false
	-- In the world, never over it: a price behind GOOBER was drawn through him.
	billboard.AlwaysOnTop = false
	billboard.LightInfluence = 0
	billboard.ClipsDescendants = false
	billboard.Size = UDim2.fromOffset(Tune.TAG_BOX.X, Tune.TAG_BOX.Y)
	-- Its foot on the anchor.
	billboard.SizeOffset = Vector2.new(0, 0.5)
	billboard.Enabled = false
	billboard.Parent = gui
	table.insert(owned, billboard)
	local words = WorldWords.new({ Name = "Price", Size = Tune.TAG_TEXT, Lead = lead })
	words.Root.AnchorPoint = Vector2.new(0.5, 1)
	words.Root.Position = UDim2.fromScale(0.5, 1)
	words.Root.Parent = billboard
	local scale = Instance.new("UIScale")
	scale.Name = "Distance"
	scale.Parent = words.Root
	return words, billboard, scale
end

-- Its name lettered on its plate's `board` (its words in `gui`), in its rarity's colour.
local function newName(
	board: BasePart,
	name: string,
	accent: Color3,
	gui: Instance,
	owned: { Instance }
): WorldWords.TWords
	local surface = Instance.new("SurfaceGui")
	surface.Name = "StallName"
	surface.Adornee = board
	surface.Face = Enum.NormalId.Front
	surface.ResetOnSpawn = false
	surface.LightInfluence = 0
	surface.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize
	local canvas = Vector2.new(board.Size.X, board.Size.Y) * Tune.NAME_PX
	surface.CanvasSize = canvas
	surface.ClipsDescendants = false
	surface.Parent = gui
	table.insert(owned, surface)
	local size, lift = NameFit.Fit(name)
	local words = WorldWords.new({ Name = "Name", Size = size, MaxWidth = canvas.X * NameFit.ROOM })
	words.Root.AnchorPoint = Vector2.new(0.5, 0.5)
	words.Root.Position = UDim2.new(0.5, 0, 0.5, -lift)
	words.Root.Parent = surface
	words.Accent(accent)
	words.Set(name)
	return words
end

-- Where the stall's one BUY prompt stands for it (StallController glides it from good to good): PROMPT_UP over its
-- foot, its plate under it.
function Goods.PromptAt(good: TGood): Vector3
	return good.Rest.Position + UP * Tune.PROMPT_UP
end

export type TSpec = {
	Kind: TKind,
	Stand: number,
	Pad: number,
	-- What it is: a relic, an upgrade card ({ Id, Rarity }), an ability, a potion; nil for the dice.
	Data: any,
	-- Its frame on its pad (its foot, its front toward the players), and its pad's plate's board (nil: none).
	Rest: CFrame,
	Board: BasePart?,
	Folder: Instance,
	Gui: Instance,
}

-- An ability's vase glass: its class's colour.
local function vaseTint(ability: TData.TAbility): Color3
	local owner = AbilitiesCore.OwnerOf(ability)
	local look = if owner then Theme.Rarities[owner.Rarity] else nil
	return if look then look.Accent else Goods.ColorOf(ERarities.Rare)
end

-- `ability`'s scene with no vase round it for a show of its own (the Mythic Chest's, relicShow.PlayBody), in `parent`: its
-- body, its colour and its rarity (its class's).
function Goods.Bare(ability: TData.TAbility, parent: Instance): (BasePart, Color3, number)
	local tint = vaseTint(ability)
	local found = templateOf("AbilityGoods", ability.Kind)
	local body: BasePart
	if found then
		body = quiet(found:Clone(), parent)
	else
		body = part("Ability", Vector3.one, tint, parent)
	end
	local size = body.Size
	body.Size = size * (Tune.BARE / math.max(size.X, size.Y, size.Z))
	local owner = AbilitiesCore.OwnerOf(ability)
	local rarity = if owner then (ERarities :: { [string]: number })[owner.Rarity] else nil
	return body, tint, rarity or ERarities.Rare
end

-- A good for its pad, hidden until it is brought (Hold, Fly, Place) or dropped (Drop).
function Goods.New(spec: TSpec): TGood
	local owned: { Instance } = {}
	local data = spec.Data
	local kind = spec.Kind
	local rarity = ERarities.Common
	local name = "DICE"
	local id = 0
	local root: BasePart
	local unmount: (() -> ())? = nil
	local middle: number? = nil
	local shell: { TShellPart } = {}
	local inside: BasePart? = nil
	local tint: Color3? = nil
	if kind == "Relic" then
		local relic = data :: TData.TRelic
		rarity, name, id = relic.Rarity, relic.Name, relic.Id
		root = relicShow.Body(relic, Goods.ColorOf(rarity), spec.Folder)
	elseif kind == "Card" then
		rarity, id = data.Rarity, data.Id
		local upgrade = DataCore.Upgrades.ById[id] :: TData.TUpgrade?
		name = if upgrade then upgrade.Name else "Card"
		inside = templateOf("StallGoods", (string.gsub(name, " ", "")))
		if inside or not upgrade then
			-- Its passive in the vase, the glass its rarity's.
			root, middle, shell = newVase(inside, Goods.ColorOf(rarity), spec.Folder, owned)
		else
			root, unmount = newCard(data, spec.Folder, spec.Gui, owned)
		end
	elseif kind == "Ability" then
		local ability = data :: TData.TAbility
		rarity, name, id = ERarities.Rare, ability.Name, ability.Id
		-- Its scene in the vase, the glass its class's.
		inside = templateOf("AbilityGoods", ability.Kind)
		tint = vaseTint(ability)
		root, middle, shell = newVase(inside, tint :: Color3, spec.Folder, owned)
	elseif kind == "Potion" then
		local potion = data :: TData.TPotion
		rarity, name, id = StallCore.POTION_RARITY, potion.Name, potion.Id
		root = newBottle(potion, spec.Folder)
	else
		rarity = ERarities.Epic
		root = newDie(spec.Folder, owned)
	end
	table.insert(owned, root)
	root.Transparency = 1
	for _, piece in shell do
		piece.Part.Transparency = 1
	end
	-- Its middle's height over its foot: what is in a vase stands at the glass's middle.
	local lift = if kind == "Card" then Tune.CARD_LIFT elseif kind == "Potion" then Tune.POTION_LIFT else 0.05
	local height = middle or root.Size.Y / 2 + lift
	-- A vase's lid stands about a fifth of its height over its glass' top.
	local top = if middle then height * 2.2 else height * 2
	local priceAt = spec.Rest.Position + UP * (top + Tune.TAG_OVER)
	-- A potion's price is a word: no coin before it.
	local lead = if kind == "Potion" then nil else EIcons.GoldCoin
	local words, billboard, priceScale = newTag(spec.Rest, top + Tune.TAG_OVER, spec.Folder, spec.Gui, owned, lead)
	return {
		Stand = spec.Stand,
		Pad = spec.Pad,
		Kind = kind :: TKind,
		Id = id,
		Rarity = rarity,
		Color = Goods.ColorOf(rarity),
		Root = root,
		BaseSize = root.Size,
		Scale = 1,
		Owned = owned,
		Shell = shell,
		ShellWritten = nil,
		ShellScale = 1,
		Fresh = if inside and #shell > 0 then freshOf(inside, spec.Folder) else nil,
		Vase = nil,
		IsEmpty = false,
		DimmedAt = nil,
		IsSpent = false,
		Tint = tint or Goods.ColorOf(rarity),
		Phase = spec.Pad,
		Unmount = unmount,
		Rest = spec.Rest,
		Middle = height,
		Mode = "Hidden",
		Hand = nil,
		Side = Vector3.xAxis,
		Facing = spec.Rest.Rotation,
		BornAt = 0,
		Fan = 0,
		From = spec.Rest.Position,
		FlyAt = 0,
		FlySeconds = 1,
		Arc = 0,
		Turns = 0,
		SetAt = math.huge,
		FromTurn = CFrame.identity,
		Across = Vector3.zero,
		Up = 0,
		Air = 0,
		Fastest = 0,
		Caught = 1,
		LeftAt = nil,
		Knock = nil,
		HasLanded = false,
		IsDrawn = false,
		Words = words,
		TagGui = billboard,
		PriceAt = priceAt,
		PriceScale = priceScale,
		PriceScaleWritten = 1,
		IsCrowded = false,
		CrowdedAt = -math.huge,
		ScreenBox = Vector3.zero,
		ScreenDistance = 0,
		IsPicked = false,
		IsOffered = false,
		IsTagShown = false,
		Text = "",
		Accent = Theme.Palette.Gold,
		Name = string.upper(name),
		NameWords = if spec.Board
			then newName(spec.Board, string.upper(name), Goods.ColorOf(rarity), spec.Gui, owned)
			else nil,
		Written = nil,
	}
end

-- What its tag says and in what colour (written only on a change). `isBare`: no price, so no coin before it.
function Goods.SetTag(good: TGood, text: string, accent: Color3, isBare: boolean?)
	if good.Text ~= text then
		good.Text = text
		good.Words.SetLead(not isBare)
		good.Words.Set(text)
	end
	if good.Accent ~= accent then
		good.Accent = accent
		good.Words.Accent(accent)
	end
end

-- Its price drawn at `scale` of its size (written only on a change).
function Goods.SetPriceScale(good: TGood, scale: number)
	if good.PriceScaleWritten == scale then return end
	good.PriceScaleWritten = scale
	good.PriceScale.Scale = scale
end

-- Its price's width as lettered, px at its own size (0 before its words are set).
function Goods.PriceWidth(good: TGood): number
	return good.Words.Root.Size.X.Offset
end

local function dim(piece: BasePart, color: Color3)
	local look = piece:FindFirstChildWhichIsA("SurfaceAppearance")
	if not look then
		piece.Color = color
		return
	end
	look.Color = color
	look.EmissiveStrength = 0
end

-- Put out at `clock`, for a player who holds the most of it: grey, its light off, its turn stopped, for good (what is
-- held to the most is never let go of while the stall stands). A vase opened already is drawn by vaseOpen.
function Goods.SetDimmed(good: TGood, clock: number)
	if good.DimmedAt or good.Vase then return end
	good.DimmedAt = clock
	dim(good.Root, Tune.DIM_BODY)
	for _, piece in good.Shell do
		dim(piece.Part, if TINTED[piece.Part.Name] then Tune.DIM_GLASS else Tune.DIM_BODY)
	end
	if good.NameWords then good.NameWords.Accent(Tune.DIM_NAME) end
end

-- Its turn on its pad and where its bob is at `clock` (radians).
local function turnAt(good: TGood, clock: number): number
	return ((good.DimmedAt or clock) * Tune.SPIN + good.Phase) % (2 * math.pi)
end

local function swayAt(good: TGood, clock: number): number
	return (good.DimmedAt or clock) * 2 * math.pi * Tune.BOB_HZ + good.Pad
end

-- Bought at `clock` out of its vase, for `order`: it opens for it, now or once it is shut again. Its vase the first time,
-- for its caller to step from then on.
function Goods.Open(good: TGood, clock: number, order: vaseOpen.TOrder): vaseOpen.TVase?
	local vase = good.Vase
	if vase then
		vaseOpen.Open(vase, order)
		return nil
	end
	local root = good.Root
	root.Size = good.BaseSize
	local made =
		vaseOpen.New(good.Rest, good.Tint, good.Shell, root, good.Middle, turnAt(good, clock), swayAt(good, clock))
	good.Vase = made
	vaseOpen.Open(made, order)
	return made
end

-- Whether its vase is opening: nothing of it is offered until it stands shut (or ajar) again.
function Goods.IsOpening(good: TGood): boolean
	local vase = good.Vase
	return vase ~= nil and vaseOpen.IsOpening(vase)
end

-- Its vase given back as it stands (a cap ajar or in the air keeps its place on it), for it to go as any other good.
local function takeBack(good: TGood, clock: number)
	local vase = good.Vase
	if not vase then return end
	vaseOpen.Release(vase)
	good.Vase = nil
	for _, piece in good.Shell do
		piece.Offset, piece.Size = good.Rest:ToObjectSpace(piece.Part.CFrame), piece.Part.Size
	end
	good.ShellWritten, good.ShellScale = nil, 1
	local inside = vase.Inside
	good.IsEmpty = inside == nil
	if not inside then return end
	good.Root, good.BaseSize, good.Scale, good.Written = inside, vase.InsideSize, 0, inside.CFrame
	good.Phase = vase.Turn - clock * Tune.SPIN
	table.insert(good.Owned, inside)
end

-- It goes from its pad at `clock`: hopping off and shrinking away (knocked along `knock`, studs a second, when given).
function Goods.Leave(good: TGood, clock: number, knock: Vector3?)
	if good.LeftAt then return end
	takeBack(good, clock)
	good.LeftAt = clock
	good.Knock = knock
	good.From = if good.Written then good.Written.Position else good.Rest.Position + UP * good.Middle
end

-- Drawn out of the robot's jacket into the pinch `hand` reads at `clock`: hung under it, `fan` places along `side`
-- (the robot's right) from the middle of a fan, turned as `facing`.
function Goods.Hold(good: TGood, clock: number, hand: () -> CFrame?, fan: number, side: Vector3, facing: CFrame)
	good.Mode = "Held"
	good.Hand, good.BornAt, good.Fan, good.Side, good.Facing = hand, clock, fan, side, facing
end

-- Drawn out of the jacket at `clock` onto the open palm `hand` reads (its middle on the skin, its up out of it, its look
-- down the fingers): standing there and turning with it, never sliding, faced for its pad as the robot (`facing`) looks.
function Goods.Stand(good: TGood, clock: number, hand: () -> CFrame?, facing: CFrame)
	good.Mode = "Palm"
	good.Hand, good.BornAt, good.Facing = hand, clock, facing
end

-- Tossed off the palm at `clock` to its pad.
function Goods.Toss(good: TGood, clock: number)
	local from = good.Written or good.Rest * CFrame.new(0, good.Middle + Tune.DROP, 0)
	local to = good.Rest.Position + UP * good.Middle
	local gravity = Tune.TOSS_GRAVITY
	local rise = math.sqrt(2 * Tune.TOSS_OVER / gravity)
	local drop = math.max(from.Y + Tune.TOSS_OVER - to.Y - Tune.TOSS_CATCH, 0.1)
	local fall = math.sqrt(2 * drop / gravity)
	good.Mode = "Toss"
	good.From, good.FromTurn, good.FlyAt = from.Position, from.Rotation, clock
	good.Air = rise + fall
	good.Up, good.Fastest = gravity * rise, gravity * fall
	good.Caught = 2 * Tune.TOSS_CATCH / good.Fastest
	good.Across = (to - from.Position) * Vector3.new(1, 0, 1) / (good.Air + good.Caught / 2)
	good.FlySeconds = good.Air + good.Caught
	good.SetAt = clock + good.FlySeconds
end

-- Whether its pad's light has it: tossed and coming down onto it, or on it.
function Goods.IsCaught(good: TGood, clock: number): boolean
	return good.HasLanded or (good.Mode == "Toss" and clock - good.FlyAt > good.Air - 0.12)
end

-- Where a tossed bottle's middle is `t` seconds after it left the palm.
local function tossedAt(good: TGood, t: number): Vector3
	if t < good.Air then return good.From + good.Across * t + UP * (good.Up * t - Tune.TOSS_GRAVITY * t * t / 2) end
	-- Braked along the way it was going.
	local left = math.max(good.FlySeconds - t, 0)
	local share = left * left / (2 * good.Caught)
	return good.Rest.Position + UP * (good.Middle + good.Fastest * share) - good.Across * share
end

-- Thrown to its pad from where it is at `clock` (from `from` when given), over `seconds` along an arc `arc` high,
-- turning over `turns` times.
function Goods.Fly(good: TGood, clock: number, seconds: number, arc: number, turns: number, from: Vector3?)
	good.From = from or (if good.Written then good.Written.Position else good.Rest.Position + UP * good.Middle)
	good.Mode = "Fly"
	good.FlyAt, good.FlySeconds, good.Arc, good.Turns = clock, seconds, arc, turns
	good.SetAt = clock + seconds
end

-- Set down on its pad from the hand at `clock`.
function Goods.Place(good: TGood, clock: number)
	good.Mode = "Pad"
	good.SetAt = clock
end

-- Dropped onto its pad from over it, landing a little after `clock` (none brought it).
function Goods.Drop(good: TGood, clock: number)
	good.Mode = "Drop"
	good.SetAt = clock + Tune.SET / 1.4
	good.FlyAt = clock
end

-- Where it is now (its middle).
function Goods.At(good: TGood): Vector3
	return if good.Written then good.Written.Position else good.Rest.Position + UP * good.Middle
end

-- An overshooting ease, 0 to 1.
local function backOut(t: number): number
	t = math.clamp(t, 0, 1)
	local s = 2.2
	local u = t - 1
	return 1 + u * u * ((s + 1) * u + s)
end

-- Its frame on its pad turned as it stands at `clock` (a card to the camera, anything else turning slowly).
local function onPad(good: TGood, clock: number, camera: Vector3): CFrame
	local rest = good.Rest
	if good.Kind == "Card" and #good.Shell == 0 then
		local look = Vector3.new(camera.X, rest.Y, camera.Z)
		-- Its face (the part's front, -Z) to the camera.
		return if (look - rest.Position).Magnitude > 0.1 then CFrame.lookAt(rest.Position, look) else rest
	end
	-- A bottle keeps its face to its side of the table: turning, it would go through the next one.
	if good.Kind == "Potion" then return rest end
	return rest * CFrame.Angles(0, turnAt(good, clock), 0)
end

-- Where its middle stands at `clock`, its size, whether it is drawn, and where its vase's foot stands (on its pad a
-- vase stands still while what is in it turns).
local function poseAt(good: TGood, clock: number, camera: Vector3): (CFrame, number, boolean, CFrame)
	local rest = good.Rest
	local middle = good.Middle
	local left = good.LeftAt
	if left then
		local t = clock - left
		local knock = good.Knock
		if knock then
			if t >= Tune.KNOCK_GONE then return CFrame.new(good.From), 0, false, rest end
			local size = 1 - (t / Tune.KNOCK_GONE) ^ 3
			local at = good.From + knock * t - UP * (Tune.KNOCK_FALL * t * t)
			local frame = CFrame.new(at) * CFrame.Angles(t * 9, t * 7, 0)
			return frame, size, true, frame * CFrame.new(0, -middle * size, 0)
		end
		local u = math.clamp(t / Tune.GONE, 0, 1)
		local size = (1 - u) * (1 - u)
		local hop = Tune.HOP * math.sin(u * math.pi * 0.5)
		return onPad(good, clock, camera) * CFrame.new(0, middle * size + hop, 0), size, u < 1, rest + UP * hop
	end
	local mode = good.Mode
	if mode == "Hidden" then return rest, 0, false, rest end
	if mode == "Held" then
		local hand = good.Hand
		local pinch = if hand then hand() else nil
		if not pinch then return rest, 0, false, rest end
		local grown = math.clamp((clock - good.BornAt) / Tune.GROW, Tune.HELD_START, 1)
		local fan = good.Fan
		local at = pinch.Position
			+ good.Side * (fan * Tune.FAN * grown)
			- UP * ((middle - 0.25 * math.abs(fan)) * grown)
		local frame = CFrame.new(at) * good.Facing * CFrame.Angles(0, 0, math.rad(-Tune.FAN_ROLL * fan))
		return frame, grown, true, frame * CFrame.new(0, -middle * grown, 0)
	end
	if mode == "Palm" then
		local hand = good.Hand
		local palm = if hand then hand() else nil
		if not palm then return rest, 0, false, rest end
		local grown = math.clamp((clock - good.BornAt) / Tune.GROW, Tune.HELD_START, 1)
		local frame = palm
			* CFrame.new(0, (middle - Tune.POTION_LIFT) * grown, 0)
			* good.Facing:ToObjectSpace(rest.Rotation)
		return frame, grown, true, frame
	end
	if mode == "Toss" and clock < good.SetAt then
		local t = math.max(clock - good.FlyAt, 0)
		local u = math.min(t / (good.Air + good.Caught * 0.5), 1)
		local facing = good.Facing
		-- One tumble back over itself, its last of it as it is caught.
		local tumble = -2 * math.pi * (u + 0.12 * math.sin(math.pi * u) ^ 2)
		local turn = facing * CFrame.Angles(tumble, 0, 0) * facing:Inverse() * good.FromTurn:Lerp(rest.Rotation, u)
		local frame = CFrame.new(tossedAt(good, t)) * turn
		return frame, 1, true, frame
	end
	local padAt = rest.Position + UP * middle
	if mode == "Fly" and clock < good.SetAt then
		local u = math.clamp((clock - good.FlyAt) / good.FlySeconds, 0, 1)
		local at = good.From:Lerp(padAt, u) + UP * (good.Arc * 4 * u * (1 - u))
		local spin = u * good.Turns * 2 * math.pi
		local frame = CFrame.new(at) * good.Facing * CFrame.Angles(spin, spin * 0.65, 0)
		return frame, 1, true, frame * CFrame.new(0, -middle, 0)
	end
	if mode == "Drop" and clock < good.SetAt then
		local t = (clock - good.FlyAt) / Tune.SET
		if t < 0 then return rest, 0, false, rest end
		local fall = 1 - math.clamp(t * 1.4, 0, 1)
		local size = Tune.START + (1 - Tune.START) * backOut(t)
		local drop = Tune.DROP * fall * fall
		return onPad(good, clock, camera) * CFrame.new(0, middle * size + drop, 0), size, true, rest + UP * drop
	end
	-- On its pad: squashed as it lands, then what is in it bobbing.
	local since = clock - good.SetAt
	if good.Kind == "Potion" then
		-- Caught, not dropped: glass does not squash, it rocks once on its foot.
		local rock = if since < 1 then math.rad(Tune.ROCK) * math.sin(since * 17) * math.exp(-since * 8) else 0
		return rest * CFrame.Angles(rock, 0, 0) * CFrame.new(0, middle, 0), 1, true, rest
	end
	local size = 1 + Tune.SQUASH * math.max(0, 1 - since / Tune.SQUASH_SECONDS) ^ 2
	local bob = Tune.BOB * math.sin(swayAt(good, clock))
	return onPad(good, clock, camera) * CFrame.new(0, middle * size + bob, 0), size, true, rest
end

-- Its vase's pieces at `foot`, `scale` of their size (each written only when either moved), drawn or not.
local function stepShell(good: TGood, foot: CFrame, scale: number, isDrawn: boolean, wasDrawn: boolean)
	local shell = good.Shell
	if #shell == 0 then return end
	if isDrawn ~= wasDrawn then
		for _, piece in shell do
			piece.Part.Transparency = if isDrawn then piece.Transparency else 1
		end
	end
	if not isDrawn then return end
	local isResized = good.ShellScale ~= scale
	if not isResized and good.ShellWritten == foot then return end
	good.ShellWritten = foot
	good.ShellScale = scale
	for _, piece in shell do
		local offset = piece.Offset
		piece.Part.CFrame = foot * CFrame.new(offset.Position * scale) * offset.Rotation
		if isResized then piece.Part.Size = piece.Size * scale end
	end
end

-- One frame of its model at `clock`: landing on its pad with a sparkle of its rarity, as a card comes up on the pod.
local function stepModel(good: TGood, clock: number, camera: Vector3)
	local frame, size, isDrawn, foot = poseAt(good, clock, camera)
	local root = good.Root
	if
		not good.HasLanded
		and not good.LeftAt
		and good.Mode ~= "Hidden"
		and good.Mode ~= "Held"
		and good.Mode ~= "Palm"
	then
		if clock >= good.SetAt then
			good.HasLanded = true
			upgradePodFx.Reveal(good.Rest.Position + UP * good.Middle, good.Color, good.Rarity)
		end
	end
	local wasDrawn = good.IsDrawn
	if isDrawn ~= wasDrawn then
		good.IsDrawn = isDrawn
		if not good.IsEmpty then root.Transparency = if isDrawn then 0 else 1 end
	end
	-- Grown in steps of a twentieth: a size from a moving number is written only when it moves a step.
	local scale = math.max(math.round(size * 20) / 20, 0.05)
	stepShell(good, foot, scale, isDrawn, wasDrawn)
	if not isDrawn or good.IsEmpty then return end
	if good.Scale ~= scale then
		good.Scale = scale
		root.Size = good.BaseSize * scale
	end
	if good.Written ~= frame then
		good.Written = frame
		root.CFrame = frame
	end
end

-- Whether `at` is on the screen or less than a third of one off it.
local function isOnScreen(at: Vector3): boolean
	local view = Workspace.CurrentCamera
	if not view then return true end
	local spot = view:WorldToViewportPoint(at)
	local size = view.ViewportSize
	return spot.Z > 0
		and math.abs(spot.X - size.X / 2) < size.X * Tune.SEEN_SCREENS
		and math.abs(spot.Y - size.Y / 2) < size.Y * Tune.SEEN_SCREENS
end

-- One frame of it at `clock`, the camera at `camera`, its price slamming in once it has landed. A vase that has been
-- opened is drawn by vaseOpen's own step.
function Goods.Step(good: TGood, clock: number, camera: Vector3)
	if not good.Vase then stepModel(good, clock, camera) end

	-- Offered (its plate up, its name on it) once it lands and while near; its price over it too, but not while a
	-- nearer price covers it or the BUY plate carries it.
	local distance = (camera - good.Rest.Position).Magnitude
	local isOffered = good.HasLanded
		and not good.LeftAt
		and not Goods.IsOpening(good)
		and clock >= good.SetAt + Tune.TAG_AFTER
		and distance < Tune.TAG_FAR
	if isOffered ~= good.IsOffered then
		good.IsOffered = isOffered
		local nameWords = good.NameWords
		if nameWords then
			if isOffered then
				nameWords.Show()
			else
				nameWords.Hide()
			end
		end
	end
	local isShown = isOffered and not good.IsCrowded and not good.IsPicked
	if isShown ~= good.IsTagShown then
		good.IsTagShown = isShown
		if isShown then
			good.Words.Show()
		else
			good.Words.Hide()
		end
	end
	-- Nineteen words waving at once were 10 ms a frame on a phone: the ones off the screen rest, and so do the names too
	-- far for it to show (past 13 studs on a phone, 36 at 1080). A price is never drawn that small.
	if isOffered then
		local isSeen = distance < Tune.SEEN_NEAR or isOnScreen(good.Rest.Position + UP * good.Middle)
		good.Words.SetSeen(isSeen)
		if good.NameWords then good.NameWords.SetSeen(isSeen and WorldWords.IsWaveSeen(NAME_STUDS, distance)) end
	end
	local isPriced = good.Words.IsDrawn()
	if good.TagGui.Enabled ~= isPriced then good.TagGui.Enabled = isPriced end
end

-- Whether it has gone for good.
function Goods.IsGone(good: TGood, clock: number): boolean
	local left = good.LeftAt
	local seconds = if good.Knock then Tune.KNOCK_GONE else Tune.GONE
	return left ~= nil and clock - left >= seconds and not good.Words.IsDrawn()
end

function Goods.Destroy(good: TGood)
	if good.Unmount then good.Unmount() end
	good.Words.Destroy()
	if good.NameWords then good.NameWords.Destroy() end
	local vase = good.Vase
	if vase then
		vaseOpen.Destroy(vase)
		if vase.Inside then vase.Inside:Destroy() end
	end
	for _, one in good.Owned do
		one:Destroy()
	end
end

return Goods

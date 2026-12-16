-- The one MarketplaceService.ProcessReceipt for the place; each place registers only the products it can grant.
--
-- A GRANT AND ITS RECEIPT ARE ONE WRITE (DatabaseService.ClaimReceipt), and the player has both at once. ROBLOX IS
-- TOLD ONLY ONCE THEY ARE IN THE DATASTORE (SaveAsync): it never sends a granted receipt again, so one told early is
-- lost with a server that crashes. Until then the receipt comes back (to this server or the next), where it is granted
-- if the profile does not hold it, and only saved and answered if it does.
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Ignis = require(ReplicatedStorage.Packages.Ignis)
local DatabaseService = require(script.Parent.DatabaseService)
local TPlayerEvents = require(ReplicatedStorage.Types.Events.TPlayerEvents)
local TProfile = require(ReplicatedStorage.Types.TProfile)

-- Grants into the draft and returns true, or returns false when it cannot be fulfilled right now. The buyer has paid
-- by then and ROBLOX NEVER REFUNDS IT: the receipt stays pending and comes back until some server grants it, so decline
-- only what a later try can give. `afterGrant` runs once a receipt, as soon as the grant is in the profile and before
-- it is saved, for run-side effects (respawn the player, add Gold). `receiptId` names the purchase, for a grant that
-- travels on (a gift).
export type THandler = (player: Player, profile: TProfile.TProfile, receiptId: string) -> (boolean, (() -> ())?)

type TDialogWait = { Thread: thread, ProductId: number, Timeout: thread }

local PurchasesService = {}

local Tune = table.freeze({
	-- A receipt waiting on its dialog goes on without it after this long: a close the server never hears must not
	-- lose what was paid for.
	DIALOG_WAIT_SECONDS = 10,
	-- A receipt left by another server comes as the player joins, before their profile: it waits this long for it. A
	-- server that crashed still holds the profile's lock, which takes 15 s to be given up on.
	PROFILE_WAIT_SECONDS = 40,
})

local handlers: { [number]: THandler } = {}
-- Products granted only once the buyer has closed Roblox's purchase dialog (pressed its OK), so what they do happens
-- in front of the player instead of under the dialog. A function is asked per receipt whether this one waits.
local afterDialog: { [number]: boolean | (player: Player) -> boolean } = {}
-- Each player's receipts waiting on their dialogs, and a dialog closed on a purchase before its receipt came (when).
local dialogWaits: { [Player]: { TDialogWait } } = {}
local dialogClosed: { [Player]: { ProductId: number, At: number } } = {}
-- The product of each player's receipt that did not wait for its dialog, while that dialog's close is still to come.
local dialogSkipped: { [Player]: number } = {}
-- The receipts that have had their wait: one declined comes back every few seconds, its dialog long gone.
local dialogDone: { [Player]: { [string]: boolean } } = {}

-- `isAfterDialog`: the grant waits for the purchase dialog to close, and checks it can be fulfilled only then. A
-- function answers for each receipt as it comes (the buyer's): some grants cannot wait.
function PurchasesService.Register(
	productId: number,
	handler: THandler,
	isAfterDialog: (boolean | (player: Player) -> boolean)?
)
	if productId == 0 then return end
	handlers[productId] = handler
	afterDialog[productId] = isAfterDialog or false
end

-- Resumes a receipt waiting on `player`'s dialog, telling it whether they are still here.
local function endDialogWait(player: Player, waiting: TDialogWait, isHere: boolean)
	local waits = dialogWaits[player]
	table.remove(waits, table.find(waits, waiting))
	if #waits == 0 then dialogWaits[player] = nil end
	if coroutine.status(waiting.Timeout) == "suspended" then task.cancel(waiting.Timeout) end
	task.spawn(waiting.Thread, isHere)
end

-- Yields until `player` closes the dialog of their purchase of `productId`, or Tune.DIALOG_WAIT_SECONDS. False when
-- they left meanwhile.
local function awaitDialog(player: Player, productId: number): boolean
	local closed = dialogClosed[player]
	dialogClosed[player] = nil
	if closed and closed.ProductId == productId and os.clock() - closed.At < Tune.DIALOG_WAIT_SECONDS then
		return true
	end

	local waiting = { Thread = coroutine.running(), ProductId = productId } :: TDialogWait
	waiting.Timeout = task.delay(Tune.DIALOG_WAIT_SECONDS, function()
		endDialogWait(player, waiting, true)
	end)
	local waits = dialogWaits[player] or {}
	table.insert(waits, waiting)
	dialogWaits[player] = waits

	return coroutine.yield()
end

-- `player`'s receipt for `productId` goes on without its dialog: that dialog's close, come already or still to
-- come, must not be taken for their next purchase's.
local function skipDialog(player: Player, productId: number)
	local closed = dialogClosed[player]
	if closed and closed.ProductId == productId then
		dialogClosed[player] = nil
	else
		dialogSkipped[player] = productId
	end
end

-- Yields until `player`'s profile is open. False when they left first, or it never opened.
local function awaitProfile(player: Player): boolean
	local giveUpAt = os.clock() + Tune.PROFILE_WAIT_SECONDS
	while not DatabaseService.Get(player) do
		if not player.Parent or os.clock() > giveUpAt then return false end
		task.wait(0.25)
	end

	return true
end

-- Puts what the receipt paid for into the profile, with the receipt. False when it cannot be fulfilled right now.
local function grant(player: Player, productId: number, receiptId: string): boolean
	local handler = handlers[productId]
	if not handler then return false end

	local done = dialogDone[player] or {}
	dialogDone[player] = done
	local waits = afterDialog[productId]
	if waits and not done[receiptId] then
		done[receiptId] = true
		if type(waits) == "function" and not waits(player) then
			skipDialog(player, productId)
		elseif not awaitDialog(player, productId) then
			return false
		end
	end

	local isHeld = false
	local afterGrant: (() -> ())? = nil
	local isGranted = DatabaseService.Update(player, function(profile)
		-- The same receipt may have been granted by another call while this one waited.
		if not DatabaseService.ClaimReceipt(profile, receiptId) then
			isHeld = true
			return false
		end
		local ok, after = handler(player, profile, receiptId)
		afterGrant = after
		return ok
	end)
	if isGranted and afterGrant then task.spawn(afterGrant) end

	return isGranted or isHeld
end

local function processReceipt(receipt: any): Enum.ProductPurchaseDecision
	local player = Players:GetPlayerByUserId(receipt.PlayerId)
	if not player or not awaitProfile(player) then return Enum.ProductPurchaseDecision.NotProcessedYet end

	-- One held already is only saved and answered, even by a place that does not sell its product.
	local receiptId = tostring(receipt.PurchaseId)
	local profile = DatabaseService.Get(player)
	local isHeld = profile ~= nil and DatabaseService.HasReceipt(profile, receiptId)
	if not isHeld and not grant(player, receipt.ProductId, receiptId) then
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end

	return if DatabaseService.SaveAsync(player)
		then Enum.ProductPurchaseDecision.PurchaseGranted
		else Enum.ProductPurchaseDecision.NotProcessedYet
end

PurchasesService.OnPlayerDisconnected = function(player: Player)
	dialogClosed[player] = nil
	dialogSkipped[player] = nil
	dialogDone[player] = nil
	-- Declined, and sent again where they join next: their document is closing.
	for _, waiting in table.clone(dialogWaits[player] or {}) do
		endDialogWait(player, waiting, false)
	end
end :: TPlayerEvents.OnPlayerDisconnected

-- Set as the module loads: Roblox takes a receipt that finds no callback as granted.
MarketplaceService.ProcessReceipt = processReceipt

-- The dialog's OK. It may come before the receipt (kept for it) or after (resumes the receipt waiting on it).
MarketplaceService.PromptProductPurchaseFinished:Connect(
	function(userId: number, productId: number, isPurchased: boolean)
		if not isPurchased or not afterDialog[productId] then return end
		local player = Players:GetPlayerByUserId(userId)
		if not player then return end
		if dialogSkipped[player] == productId then
			dialogSkipped[player] = nil
			return
		end
		for _, waiting in dialogWaits[player] or {} do
			if waiting.ProductId ~= productId then continue end
			endDialogWait(player, waiting, true)
			return
		end
		dialogClosed[player] = { ProductId = productId, At = os.clock() }
	end
)

return Ignis.Register(PurchasesService)

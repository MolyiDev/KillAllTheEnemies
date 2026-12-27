--!nonstrict
-- Paying the index's prizes, and showing it. The page on show is asked for the moment it comes up, so a quick look pays
-- as a long one does, and is played once its cards have settled, as an order's stamp is (OrdersController): each
-- strikes and its Gems burst out of it into the HUD's Gems counter (GemPayout), the XP into the level plate's
-- bar. CLAIM ALL pays every other page, each struck on its page's card.
--
-- The profile holds it all at once: what is still to land is held back from the HUD (HeldGems, HeldXp). A page left
-- with cards still to strike strikes once on its own card; with the screen shut all that has not flown goes straight to
-- the HUD.
--
-- What is paid and has been looked at is read: its NEW comes off by itself (readSeen), as nobody should have to press
-- each.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local vide = require(ReplicatedStorage.Packages.vide)
local GemPayout = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.GemPayout)
local UiClock = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.UiClock)
local PrizesCore = require(ReplicatedStorage.GlobalShared.Core.PrizesCore)
local Parts = require(script.Parent.Parts)
local Types = require(script.Parent.Types)
local uiSounds = require(StarterPlayer.StarterPlayerScripts.GlobalClient.Utils.uiSounds)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)

local derive = vide.derive
local source = vide.source

local Tune = table.freeze({
	-- A page is played this long after the screen opens on it, every panel in, or after it is picked, its cards dealt;
	-- never sooner than SOON after its answer.
	OPEN_SETTLE = 1.05,
	PICK_SETTLE = 0.75,
	SOON = 0.12,
	-- The page's cards strike this far apart, and CLAIM ALL's pages.
	CARD_GAP = 0.09,
	PAGE_GAP = 0.17,
	-- A card still being revealed strikes once it is all there.
	AFTER_REVEAL = 0.08,
	-- Cards whose Gems are in the air at once, as many as strike while one's fly: one past them takes the oldest's
	-- place, which hands over what it still carried.
	PAYOUTS = 16,
	-- The Gems in the air, shared by the cards that throw together: six each on a page of sixteen.
	IN_AIR = 96,
	-- How long a card's fly (GemPayout's last landing).
	FLIGHT = 1.45,
	LEAST = 4,
	-- Strikes closer together than this are one sound.
	SOUND_GAP = 0.06,
	-- The clock runs this long past the last strike.
	TAIL = 2.2,
	-- A page the server paid nothing for is asked for again no sooner.
	RETRY = 5,
	-- With no answer for this long it is let go of: CLAIM ALL can be pressed again.
	ANSWER_SECONDS = 6,
	-- A paid card in view wears NEW this long, looked for this often.
	READ_SECONDS = 2.5,
	READ_GAP = 0.1,
})

-- What is asked for the whole index in place of a page.
local WHOLE = 0

-- How good a claim sounds, by the Gems it pays.
local SOUNDS = table.freeze({
	table.freeze({ From = 600, Rarity = "Legendary" }),
	table.freeze({ From = 200, Rarity = "Epic" }),
	table.freeze({ From = 50, Rarity = "Rare" }),
	table.freeze({ From = 0, Rarity = "Uncommon" }),
})

export type TDeps = {
	-- `page`: its key, 0 the whole index.
	Ask: (page: number) -> (),
	-- The player's level and XP into it, as the profile has them now.
	LevelAndXp: () -> (number, number),
	-- Keeps the screen's clock running until a moment.
	Stir: (untilAt: number) -> (),
	-- Page `key`'s NEW marks, by its records' Ids, and `id` of it seen: its NEW comes off.
	UnreadOf: (key: number) -> { [number]: boolean },
	Read: (key: number, id: number) -> (),
}

-- One strike to come. `Glyph`: what its Gems fly out of (a card's prize key, a page's key); `Page` whose they are.
-- `IsWhole`: CLAIM ALL's. `Order` is its place in its payment, `Total` the Gems of all of it.
type TJob = {
	At: number,
	Glyph: number,
	Page: number,
	Gems: number,
	Xp: number,
	IsWhole: boolean,
	Order: number,
	Total: number,
	-- The most pieces its Gems fly as.
	Most: number,
}

-- The page on show paid, its cards still settling: which strike, and when, is worked out then, by what is in view.
type TPlan = { Page: number, Ids: { number }, At: number }

export type TClaims = {
	ClaimAll: () -> (),
	Answer: (pages: { number }, ids: { number }) -> (),
	Step: (now: number) -> (),
	Layers: () -> { Frame },
	MarkGlyph: (key: number, glyph: GuiObject, isGone: boolean?) -> (),
	MarkWindow: (window: ScrollingFrame) -> (),
	SetGemsTarget: (glyph: GuiObject) -> (),
	SetXpTarget: (bar: GuiObject) -> (),
	HeldGems: () -> number,
	HeldXp: () -> number,
	IsLandingGems: () -> boolean,
	IsPayingOut: () -> boolean,
}

local Claims = {}

local function soundOf(gems: number): string
	for _, sound in SOUNDS do
		if gems >= sound.From then return sound.Rarity end
	end
	return "Uncommon"
end

function Claims.New(state: Types.TIndexState, deps: TDeps): TClaims
	local heldGems, heldXp = source(0), source(0)
	local isLanding, isPayingOut = source(false), source(false)
	local glyphs: { [number]: GuiObject } = {}
	local window: ScrollingFrame? = nil
	local gemsTarget: GuiObject? = nil
	local xpTarget: GuiObject? = nil
	local payouts: { GemPayout.TPayout } = {}
	local xpPayout: GemPayout.TPayout? = nil
	-- Where the XP lands along the plate's bar: from and to, shares of it.
	local xpRange = Vector2.zero
	-- What each payout still owes, and what no strike has thrown yet.
	local owed: { number } = table.create(Tune.PAYOUTS, 0)
	local owedXp = 0
	local waitingGems, waitingXp = 0, 0
	local nextPayout = 0
	local jobs: { TJob } = {}
	local plans: { TPlan } = {}
	-- What was asked and not answered yet, oldest first: the answers come in that order.
	local asked: { number } = {}
	local askedAt = -math.huge
	-- Whether anything on the page on show waits to be paid (made with the layers, inside the screen's vide root).
	local isPageWaiting = function(): boolean
		return false
	end
	local retryAt = -math.huge
	local soundedAt = -math.huge
	-- When each card wearing NEW was first in view with its prize paid, by its prize key.
	local seenAt: { [number]: number } = {}
	local readAt = -math.huge

	local function hold()
		local gems, unstruck = waitingGems, 0
		for _, amount in owed do
			gems += amount
		end
		for _, job in jobs do
			if job.IsWhole then
				unstruck += job.Gems
			end
		end
		vide.batch(function()
			heldGems(gems)
			heldXp(waitingXp + owedXp)
			state.Unstruck(unstruck)
		end)
	end

	local function isUp(glyph: GuiObject?): boolean
		return glyph ~= nil and glyph.Parent ~= nil
	end

	-- Whether a card's chip is in its scroll's window now.
	local function isInView(key: number): boolean
		local glyph, frame = glyphs[key], window
		if not isUp(glyph) or not frame then return false end
		local middle = (glyph :: GuiObject).AbsolutePosition.Y + (glyph :: GuiObject).AbsoluteSize.Y / 2
		local top = frame.AbsolutePosition.Y
		return middle >= top and middle <= top + frame.AbsoluteWindowSize.Y
	end

	local function sumOf(key: number, ids: { number }): (number, number)
		local gems, xp = 0, 0
		for _, id in ids do
			local pays = Parts.PrizesOf(key, id)
			gems += PrizesCore.AmountOf(pays, "Gems")
			xp += PrizesCore.AmountOf(pays, "Xp")
		end

		return gems, xp
	end

	-- The Gems and XP of `job` out of its glyph.
	local function throw(job: TJob, now: number)
		waitingGems -= job.Gems
		waitingXp -= job.Xp
		local glyph = glyphs[job.Glyph]
		if not isUp(glyph) then
			hold()
			return
		end

		local from = (glyph :: GuiObject).AbsolutePosition + (glyph :: GuiObject).AbsoluteSize / 2
		if job.Gems > 0 and isUp(gemsTarget) then
			nextPayout = nextPayout % Tune.PAYOUTS + 1
			local slot = nextPayout
			payouts[slot].Burst(from, job.Gems, now, function(left: number)
				owed[slot] = left
				hold()
			end, job.Most)
			owed[slot] = job.Gems
		end
		local payout = xpPayout
		if job.Xp > 0 and payout and isUp(xpTarget) then
			-- Over a level, the pieces run to the old level's bar's end. What the last burst still owes lands as this starts.
			local level, xp = deps.LevelAndXp()
			local held = xp - waitingXp - job.Xp
			xpRange = Vector2.new(PrizesCore.BarSpan(level, held, job.Xp))
			payout.Burst(from, job.Xp, now, function(left: number)
				owedXp = left
				hold()
			end)
			owedXp = job.Xp
		end
		hold()
	end

	local function strike(job: TJob, now: number)
		if job.Order == 1 then
			uiSounds.Reward(soundOf(job.Total))
			soundedAt = now
		elseif job.IsWhole then
			uiSounds.Unlock(job.Order - 1)
			soundedAt = now
		elseif now - soundedAt >= Tune.SOUND_GAP then
			uiSounds.Play("Deal")
			soundedAt = now
		end
		throw(job, now)
	end

	-- When a card's reveal is over, for one still running.
	local function revealedAt(key: number, id: number): number
		local at = if key == Parts.EVENTS
			then state.EventsRevealAt()[id]
			elseif key == Parts.POTIONS then state.PotionsRevealAt()[id]
			elseif Parts.IsRelicPage(key) then state.RelicsRevealAt()[id]
			else state.RevealAt()[id]
		return if at then at + Parts.REVEAL_SECONDS + Tune.AFTER_REVEAL else -math.huge
	end

	-- The strikes still wanted: those long over go, so the table never grows.
	local function strikesNow(now: number): { [number]: number }
		local strikes = {}
		for key, at in state.Strikes() do
			if now < at + Parts.Timing.STRIKE then strikes[key] = at end
		end
		return strikes
	end

	local function addJobs(made: { TJob })
		for _, job in made do
			local together = 0
			for _, other in made do
				if math.abs(other.At - job.At) < Tune.FLIGHT then
					together += 1
				end
			end
			job.Most = math.max(Tune.IN_AIR // math.min(together, Tune.PAYOUTS), Tune.LEAST)
			table.insert(jobs, job)
		end
		table.sort(jobs, function(a: TJob, b: TJob): boolean
			return a.At < b.At
		end)
		if #made > 0 then deps.Stir(made[#made].At + Tune.TAIL) end
	end

	-- Page `key`'s `gems` and `xp` in one strike of its own card, now: it is not on show any more.
	local function strikePage(key: number, gems: number, xp: number, now: number)
		local strikes = strikesNow(now)
		strikes[key] = now
		state.Strikes(strikes)
		addJobs({
			{
				At = now,
				Glyph = key,
				Page = key,
				Gems = gems,
				Xp = xp,
				IsWhole = false,
				Order = 1,
				Total = gems,
				Most = 0,
			},
		})
	end

	-- The settled page's cards, struck one after another in its order. A card out of the window strikes unheard with the
	-- last one in it, its Gems with that one's; with none in it, all of them out of the page's own card.
	local function play(plan: TPlan, now: number)
		local key = plan.Page
		local gems, xp = sumOf(key, plan.Ids)
		local strikes = strikesNow(now)
		local made: { TJob } = {}
		local out = {}
		local last = now - Tune.CARD_GAP
		for _, id in plan.Ids do
			local card = Parts.PrizeKey(key, id)
			if not isInView(card) then
				table.insert(out, id)
				continue
			end
			last = math.max(last + Tune.CARD_GAP, revealedAt(key, id))
			strikes[card] = last
			table.insert(made, {
				At = last,
				Glyph = card,
				Page = key,
				Gems = Parts.GemsOf(key, id),
				Xp = 0,
				IsWhole = false,
				Order = #made + 1,
				Total = gems,
				Most = 0,
			})
		end
		local lastAt = math.max(last, now)
		for _, id in out do
			strikes[Parts.PrizeKey(key, id)] = lastAt
		end
		state.Strikes(strikes)
		if #made == 0 then
			strikePage(key, gems, xp, now)
			return
		end

		made[#made].Gems += (sumOf(key, out))
		made[#made].Xp = xp
		addJobs(made)
	end

	-- A page left before all of it struck: what is left of it, once, on its own card.
	local function leavePages(now: number)
		if #plans == 0 and #jobs == 0 then return end
		local open = state.Category()
		local left: { [number]: { Gems: number, Xp: number } } = {}
		local function add(key: number, gems: number, xp: number)
			local sum = left[key] or { Gems = 0, Xp = 0 }
			sum.Gems += gems
			sum.Xp += xp
			left[key] = sum
		end
		for index = #plans, 1, -1 do
			local plan = plans[index]
			if plan.Page == open then continue end
			table.remove(plans, index)
			add(plan.Page, sumOf(plan.Page, plan.Ids))
		end
		for index = #jobs, 1, -1 do
			local job = jobs[index]
			-- One of a page's own card strikes where it is, whatever page is up.
			if job.Page == open or job.Glyph == job.Page then continue end
			table.remove(jobs, index)
			add(job.Page, job.Gems, job.Xp)
		end
		if next(left) == nil then return end

		local strikes = state.Strikes()
		local kept = {}
		for key, at in strikes do
			-- A prize key's page (Parts.PrizeKey), 0 for a page's own.
			local page = key // Parts.PrizeKey(1, 0)
			if page == 0 or not left[page] or at <= now then kept[key] = at end
		end
		state.Strikes(kept)
		for key, sum in left do
			strikePage(key, sum.Gems, sum.Xp, now)
		end
	end

	-- With the screen shut, all that has not flown goes to the HUD at once.
	local function letThrough()
		if #plans == 0 and #jobs == 0 then return end
		table.clear(plans)
		table.clear(jobs)
		waitingGems, waitingXp = 0, 0
		state.Strikes({})
		hold()
	end

	-- NEW comes off a card by itself: seen in the window for READ_SECONDS once it is all there and paid, or seen and
	-- its page left. One further down keeps it until it is scrolled to.
	local function readSeen(now: number)
		if now < readAt + Tune.READ_GAP then return end
		readAt = now
		local open = if state.IsOpen() then state.Category() else nil
		local unread = if open then deps.UnreadOf(open) else {}
		if open and next(unread) ~= nil then
			local strikes = state.Strikes()
			for _, record in Parts.RecordsOf(Parts.CATEGORIES[open]) do
				local id = record.Id
				local card = Parts.PrizeKey(open, id)
				if not unread[id] or seenAt[card] or Parts.IsReady(state, open, id) then continue end
				if now < (strikes[card] or -math.huge) or now < revealedAt(open, id) or not isInView(card) then
					continue
				end
				seenAt[card] = now
			end
		end
		for card, at in seenAt do
			local page = card // Parts.PrizeKey(1, 0)
			if page == open and now < at + Tune.READ_SECONDS then continue end
			seenAt[card] = nil
			deps.Read(page, card % Parts.PrizeKey(1, 0))
			deps.Stir(now + Tune.TAIL)
		end
	end

	local function ask(page: number)
		table.insert(asked, page)
		askedAt = UiClock.Now()
		deps.Ask(page)
	end

	-- Asks for the page on show, once, while anything on it waits.
	local function askForPage(now: number)
		if not isPageWaiting() or now < retryAt or table.find(asked, WHOLE) then return end
		local key = state.Category()
		if not table.find(asked, key) then ask(key) end
	end

	-- An answer still to come after this is shown as any other: it says itself what it paid.
	local function forgetUnanswered(now: number)
		if #asked == 0 or now < askedAt + Tune.ANSWER_SECONDS then return end
		table.clear(asked)
		state.IsAskingAll(false)
	end

	local function answer(pages: { number }, dataIds: { number })
		local page = table.remove(asked, 1)
		if page == WHOLE then state.IsAskingAll(false) end
		local now = UiClock.Now()
		if #pages == 0 then
			if page ~= WHOLE then
				retryAt = now + Tune.RETRY
			elseif state.IsOpen() then
				uiSounds.Play("Back")
			end
			return
		end

		local claimed = table.clone(state.Claimed() or {})
		local paid: { [number]: { number } } = {}
		for index, key in pages do
			local id = Parts.RecordId(key, dataIds[index])
			claimed[Parts.PrizeKey(key, id)] = true
			paid[key] = paid[key] or {}
			table.insert(paid[key], id)
		end
		if not state.IsOpen() then
			state.Claimed(claimed)
			return
		end

		local open = state.Category()
		local strikes = strikesNow(now)
		local made: { TJob } = {}
		local elsewhere = 0
		for key in Parts.CATEGORIES do
			local ids = paid[key]
			if not ids then continue end
			local gems, xp = sumOf(key, ids)
			waitingGems += gems
			waitingXp += xp
			if key == open then
				for _, id in ids do
					strikes[Parts.PrizeKey(key, id)] = math.huge
				end
				local settledAt = math.max(state.ToggledAt() + Tune.OPEN_SETTLE, state.CategoryAt() + Tune.PICK_SETTLE)
				table.insert(plans, { Page = key, Ids = ids, At = math.max(settledAt, now + Tune.SOON) })
				deps.Stir(math.max(settledAt, now) + Tune.TAIL)
				continue
			end
			elsewhere += gems
			local at = now + Tune.SOON + Tune.PAGE_GAP * #made
			strikes[key] = at
			table.insert(made, {
				At = at,
				Glyph = key,
				Page = key,
				Gems = gems,
				Xp = xp,
				-- An answer to a page left before it came is no CLAIM ALL.
				IsWhole = page == WHOLE,
				Order = #made + 1,
				Total = 0,
				Most = 0,
			})
		end
		-- The XP of them all is one burst, on the last.
		local xp = 0
		for index, job in made do
			job.Total = elsewhere
			xp += job.Xp
			job.Xp = if index == #made then xp else 0
		end
		vide.batch(function()
			state.Claimed(claimed)
			state.Strikes(strikes)
			addJobs(made)
			hold()
		end)
	end

	return {
		ClaimAll = function()
			if table.find(asked, WHOLE) or Parts.ElsewhereGems(state) == 0 then return end
			state.IsAskingAll(true)
			deps.Stir(UiClock.Now() + Tune.TAIL)
			ask(WHOLE)
		end,
		Answer = answer,
		Step = function(now: number)
			forgetUnanswered(now)
			if state.IsOpen() then
				askForPage(now)
				leavePages(now)
				while plans[1] and now >= plans[1].At do
					play(table.remove(plans, 1) :: TPlan, now)
				end
				while jobs[1] and now >= jobs[1].At do
					strike(table.remove(jobs, 1) :: TJob, now)
				end
			else
				letThrough()
			end
			readSeen(now)

			local isGemsBusy = false
			for _, payout in payouts do
				if payout.Step(now) then isGemsBusy = true end
			end
			local isXpBusy = xpPayout ~= nil and xpPayout.Step(now)
			if isGemsBusy ~= isLanding() then isLanding(isGemsBusy) end
			if (isGemsBusy or isXpBusy) ~= isPayingOut() then isPayingOut(isGemsBusy or isXpBusy) end
		end,
		Layers = function(): { Frame }
			isPageWaiting = derive(function(): boolean
				return state.IsOpen() and (Parts.ReadyOf(state, state.Category())) > 0
			end)
			local layers = table.create(Tune.PAYOUTS + 1)
			for slot = 1, Tune.PAYOUTS do
				local payout = GemPayout.Build(state.Scale, function(): Vector2?
					local glyph = gemsTarget
					if not glyph or not glyph.Parent then return nil end
					return glyph.AbsolutePosition + glyph.AbsoluteSize / 2
				end)
				payouts[slot] = payout
				layers[slot] = payout.Layer
			end
			local payout = GemPayout.Build(state.Scale, function(share: number): Vector2?
				local bar = xpTarget
				if not bar or not bar.Parent then return nil end
				local size = bar.AbsoluteSize
				local along = xpRange.X + (xpRange.Y - xpRange.X) * share
				return bar.AbsolutePosition + Vector2.new(size.X * along, size.Y / 2)
			end, EIcons.Rank, "Reel")
			xpPayout = payout
			table.insert(layers, payout.Layer)
			return layers
		end,
		MarkGlyph = function(key: number, glyph: GuiObject, isGone: boolean?)
			-- A page built again marks its new cards before its old ones go.
			if not isGone then
				glyphs[key] = glyph
			elseif glyphs[key] == glyph then
				glyphs[key] = nil :: any
			end
		end,
		MarkWindow = function(frame: ScrollingFrame)
			window = frame
		end,
		SetGemsTarget = function(glyph: GuiObject)
			gemsTarget = glyph
		end,
		SetXpTarget = function(bar: GuiObject)
			xpTarget = bar
		end,
		HeldGems = heldGems :: () -> number,
		HeldXp = heldXp :: () -> number,
		IsLandingGems = isLanding :: () -> boolean,
		IsPayingOut = isPayingOut :: () -> boolean,
	}
end

return Claims

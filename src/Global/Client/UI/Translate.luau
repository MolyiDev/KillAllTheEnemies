-- Translates the words the UI's code builds or measures. Roblox translates a label's fixed words on its own
-- (AutoLocalize, from the cloud table its text capture fills), so this is only for what that cannot reach: a sentence
-- with a count or a name in it (`F`'s template, whole), and words the code measures, fits or splits into letters before
-- drawing (`T`). Either is drawn on a label with AutoLocalize off, or the engine looks it up again and its capture fills
-- the table with every count. Read inside a vide scope, both redraw when the translator arrives or the language changes.
-- Every literal given to T or F goes to the cloud table through tools/localization/extract.py: write it in the call.
-- Required by StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Translate everywhere: each require path is a copy of its
-- own at run time.
local LocalizationService = game:GetService("LocalizationService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local vide = require(ReplicatedStorage.Packages.vide)

local LocalPlayer = Players.LocalPlayer

local Translate = {}

-- Names that read the same in every language.
local KEPT: { [string]: boolean } = {
	GOOBER = true,
}

-- A translation is one engine call, the same all session, so kept; misses too (a count passed through T), up to a
-- bound, so a counter rewritten every kill cannot grow the table for ever.
local MOST_KEPT = 4096

local translator: Translator? = nil
local isPseudo = false
local kept: { [string]: string } = {}
local keptCount = 0
-- Bumped when what T answers changes: read by every T, so a vide scope that drew one redraws.
local version = vide.source(0)

-- The pseudo-language: every letter accented and every text about 40% longer, the run a German or Portuguese
-- translation takes (an English word of four letters often takes eight). Markup and {gaps} are left whole.
local ACCENTED: { [string]: string } = {}
-- selene: allow(manual_table_clone)
for plain, accented in
	string.gmatch(
		"AÅBƁCÇDÐEËGĞHĤIÏJĴKĶLŁNÑOÖRŔSŠTŦUÜWŴYÝZŽaåcçeëgğhĥiïnñoösšuüyýzž",
		"(%a)([\128-\255]+)"
	)
do
	ACCENTED[plain :: string] = accented :: string
end

local function pseudoOf(text: string): string
	-- Already dressed (a T of what F gave back).
	if string.sub(text, 1, 1) == "[" and string.sub(text, -1) == "]" then return text end
	local letters = 0
	for _ in string.gmatch(string.gsub(string.gsub(text, "%b<>", ""), "%b{}", ""), "%a") do
		letters += 1
	end
	if letters == 0 then return text end

	local pieces = {}
	local count = 0
	local at = 1
	-- Tags and gaps are copied as they are; only the words between them are dressed.
	while at <= #text do
		local open, close = string.find(text, "[<{]", at)
		local stop = if open then open - 1 else #text
		if stop >= at then
			count += 1
			pieces[count] = string.gsub(string.sub(text, at, stop), "%a", ACCENTED)
		end
		if not open then break end
		close = string.find(text, if string.sub(text, open, open) == "<" then ">" else "}", open, true)
		if not close then
			count += 1
			pieces[count] = string.sub(text, open)
			break
		end
		count += 1
		pieces[count] = string.sub(text, open, close)
		at = close + 1
	end

	local extra = math.max(2, math.ceil(letters * 0.4))
	return "[" .. table.concat(pieces) .. string.rep("~", extra - 2) .. "]"
end

local function forget()
	table.clear(kept)
	keptCount = 0
	version(version() + 1)
end

local function keep(source: string, text: string): string
	if keptCount >= MOST_KEPT then
		table.clear(kept)
		keptCount = 0
	end
	keptCount += 1
	kept[source] = text

	return text
end

-- `text` in the player's language: its translation when the cloud table has one, else as it is. A text with no letter
-- (a count, a price) comes back at once.
function Translate.T(text: string): string
	version()
	if text == "" or KEPT[text] then return text end
	local known = kept[text]
	if known then return known end
	if not string.find(text, "%a") then return text end

	if isPseudo then return keep(text, pseudoOf(text)) end
	-- Not loaded yet: the source, not kept, so the first read after it loads translates.
	if not translator then return text end
	local isTranslated, translated = pcall(translator.Translate, translator, LocalPlayer, text)
	if not isTranslated or type(translated) ~= "string" or translated == "" then translated = text end

	return keep(text, translated)
end

-- A whole sentence with gaps (`"WAVE {wave}"`), translated as one so a language can put its gaps where it needs them,
-- then filled from `values` (strings or numbers, already formatted: a price with its commas). A gap with no value stays.
function Translate.F(template: string, values: { [string]: string | number }): string
	-- gsub takes a number from the table as well as a string: the type it is given says string alone.
	return (string.gsub(Translate.T(template), "{(%w+)}", values :: any))
end

-- `text` as it is: marks a literal written away from where it is drawn (a table of words translated later with T) for
-- tools/localization/extract.py.
function Translate.Mark(text: string): string
	return text
end

-- A source of the language's version, for a piece that builds once what T answered (a word cut into letters).
function Translate.Version(): number
	return version()
end

-- The pseudo-language in place of the translation, for checking that every screen holds longer words. `SimulateEngine`
-- shows it on the labels Roblox would translate as well.
function Translate.SetPseudo(isOn: boolean)
	if isPseudo == isOn then return end
	isPseudo = isOn
	forget()
end

-- While the pseudo-language is on, rewrites every label under `root` that Roblox would translate (AutoLocalize on it
-- and every ancestor) as the engine would rewrite it, so a screen's fixed words grow too. Returns its stop.
function Translate.SimulateEngine(root: Instance): () -> ()
	local shown: { [Instance]: string } = setmetatable({}, { __mode = "k" }) :: any
	local connections: { RBXScriptConnection } = {}

	local function isTranslatedByEngine(label: GuiObject): boolean
		local node: Instance? = label
		while node and node ~= root.Parent do
			if node:IsA("GuiBase2d") and not (node :: GuiBase2d).AutoLocalize then return false end
			node = node.Parent
		end

		return true
	end

	local function rewrite(label: TextLabel)
		local text = label.Text
		if not isPseudo or text == shown[label] or not isTranslatedByEngine(label) then return end
		local dressed = pseudoOf(text)
		shown[label] = dressed
		label.Text = dressed
	end

	local function watch(instance: Instance)
		if not (instance:IsA("TextLabel") or instance:IsA("TextButton")) then return end
		local label = instance :: TextLabel
		rewrite(label)
		table.insert(
			connections,
			label:GetPropertyChangedSignal("Text"):Connect(function()
				rewrite(label)
			end)
		)
	end

	for _, descendant in root:GetDescendants() do
		watch(descendant)
	end
	table.insert(connections, root.DescendantAdded:Connect(watch))

	return function()
		for _, connection in connections do
			connection:Disconnect()
		end
		table.clear(connections)
	end
end

if LocalPlayer then
	task.spawn(function()
		local isLoaded, loaded =
			pcall(LocalizationService.GetTranslatorForPlayerAsync, LocalizationService, LocalPlayer)
		if not isLoaded or not loaded then return end
		translator = loaded
		forget()
		-- The player picked another language in Roblox's menu.
		loaded:GetPropertyChangedSignal("LocaleId"):Connect(forget)
	end)
end

return Translate

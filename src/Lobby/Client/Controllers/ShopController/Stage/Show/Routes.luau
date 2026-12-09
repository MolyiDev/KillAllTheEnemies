-- A show's own answer to an effects module's callback (bullRushFx.OnLanded, ghostAxeFx.OnJumped), keyed by the
-- caster id its beat drew under. The lobby's kinds hold the same modules' callbacks for the players' casts (and set
-- them as they load): the first route on a module's callback wraps whatever was there, answers a show's own ids
-- itself and hands every other id to what was there. A show's ids never reach the kinds: their sounds and camera
-- shakes are a player's cast's, and a show voices its own (Director's Cue, which the theatre can mute). A world show's
-- ids are negative, so no player's cast is ever mistaken for one. A callback that answers (corpseLanceFx.BodyFrame,
-- keyed by a body's id) hands back what its answer returns: a show's zombies have negative ids too.
local Routes = {}

-- Each module's callbacks that are wrapped: field -> { [id] = answer }.
-- Weak by module: the card's Silent modules are made for each play.
local routed: { [any]: { [string]: { [number]: (...any) -> ...any } } } = setmetatable({}, { __mode = "k" }) :: any

-- Answers `module[field]` for caster `id` with `answer` (its arguments as the module calls them), until Clear(id).
function Routes.On(module: any, field: string, id: number, answer: (...any) -> ...any)
	local fields = routed[module]
	if not fields then
		fields = {}
		routed[module] = fields
	end
	local answers = fields[field]
	if not answers then
		answers = {}
		fields[field] = answers
		local own = module[field]
		module[field] = function(casterId: any, ...)
			local found = if type(casterId) == "number" then answers[casterId] else nil
			if found then return found(casterId, ...) end
			if own then return own(casterId, ...) end
			return nil
		end
	end
	answers[id] = answer
end

-- A callback that carries no caster (skullFx's sound hooks) heard by `handler` first for as long as `key` holds it:
-- handler(own, ...) is handed what was there and returns true when it took the call (own is then not called).
local hooked: { [any]: { [string]: { [any]: (...any) -> boolean } } } = setmetatable({}, { __mode = "k" }) :: any

function Routes.Hook(module: any, field: string, key: any, handler: (own: any, ...any) -> boolean)
	local fields = hooked[module]
	if not fields then
		fields = {}
		hooked[module] = fields
	end
	local handlers = fields[field]
	if not handlers then
		handlers = {}
		fields[field] = handlers
		local own = module[field]
		module[field] = function(...)
			for _, each in handlers do
				if each(own, ...) then return end
			end
			if own then own(...) end
		end
	end
	handlers[key] = handler
end

-- Every hook `key` holds let go.
function Routes.Unhook(key: any)
	for _, fields in hooked do
		for _, handlers in fields do
			handlers[key] = nil
		end
	end
end

-- `answer` for caster `id` on `module[field]` let go (its show is over), unless another show answers there now. Every
-- card show draws under the same ids (caster 1, its zombies' -1001 on), so a show's end clears only its own answers:
-- clearing every module's answer for an id took the next page's (its new show answered first, the old one stopped
-- after), and its ghost axe landed with nothing dealt.
function Routes.Off(module: any, field: string, id: number, answer: (...any) -> ...any)
	local fields = routed[module]
	local answers = if fields then fields[field] else nil
	if answers and answers[id] == answer then answers[id] = nil end
end

return Routes

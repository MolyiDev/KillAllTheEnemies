-- A typed word as a name can be compared with, whatever a phone's keyboard made of it: small letters, no accents, no
-- spaces or marks but the ones in `kept` (`paìnt/` is `paint/`, `Big Bite` is `bigbite`). Both sides go through it.
local DASHES = { utf8.char(0x2010), utf8.char(0x2011), utf8.char(0x2013), utf8.char(0x2014), utf8.char(0x2212) }

-- `kept`: the marks that stay, as a Lua pattern's set holds them.
return function(text: string, kept: string?): string
	-- A letter and its accent apart, so the accent goes with the rest of what is left out. Bad UTF-8 is read as bytes.
	local apart = if utf8.len(text) then utf8.nfdnormalize(text) else text
	for _, dash in DASHES do
		apart = string.gsub(apart, dash, "-")
	end

	return (string.gsub(string.lower(apart), `[^a-z0-9{kept or ""}]`, ""))
end

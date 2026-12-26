-- Compiles every authored module at -O2, which catches the 200-local limit Selene cannot see, and names every module that
-- hands nothing back (a file cut short: one such module keeps the whole client on the loading screen):
--   lune run tools/lune/compile.luau src
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")
local failed = 0
local function walk(dir)
	for _, name in fs.readDir(dir) do
		local path = dir .. "/" .. name
		if fs.isDir(path) then
			if name ~= "PlayerModule" then walk(path) end
		elseif string.sub(name, -5) == ".luau" then
			local source = fs.readFile(path)
			local ok, err = pcall(luau.compile, source, { optimizationLevel = 2 })
			local isScript = string.match(name, "%.client%.luau$") or string.match(name, "%.server%.luau$")
			if ok and not isScript and not string.find("\n" .. source, "\nreturn[^%w_]") then
				ok, err = false, "it returns nothing"
			end
			if not ok then
				failed += 1
				print("FAIL", path, err)
			end
		end
	end
end
walk(process.args[1])
print("compile failures:", failed)

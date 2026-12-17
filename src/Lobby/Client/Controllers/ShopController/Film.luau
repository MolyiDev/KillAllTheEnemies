--!nonstrict
-- A class bundle's film on its hero page (Parts.FILMS, made in Assets/ui/shop/show): a VideoFrame over the card's
-- face. A video has no alpha, so the film carries the page's face at rest itself and covers the live one. Each time its
-- page comes on show (the shop opening on it, or a turn back to it) it plays from the start; past its closing loop's
-- end it goes back to the loop's start, so its last pose plays on until the page turns; off show it is paused. It is
-- drawn only once loaded, the page's Picture under it until then.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterPlayer = game:GetService("StarterPlayer")
local vide = require(ReplicatedStorage.Packages.vide)
local frameLabel = require(StarterPlayer.StarterPlayerScripts.GlobalClient.Utils.frameLabel)

local create = vide.create
local effect = vide.effect
local cleanup = vide.cleanup

local Film = {}

-- How early, before the loop's end, the film goes back to the loop's start: a frame the Heartbeat may land after it.
local LOOP_EARLY = 1 / 60

-- `IsShown` is told whether the film is drawn (loaded), so its page can stop drawing what it covers.
export type TSpec = {
	Film: { Video: string, LoopFrom: number, LoopTo: number },
	IsActive: () -> boolean,
	IsShown: (boolean) -> (),
}

function Film.Build(spec: TSpec, props: { [any]: any }): VideoFrame
	local film = spec.Film
	local isLoaded = spec.IsShown
	local frame = create("VideoFrame")({
		Name = "Film",
		Video = film.Video,
		Looped = false,
		Volume = 0,
		BackgroundTransparency = 1,
		Visible = isLoaded,
	})
	for key, value in props do
		frame[key] = value
	end
	isLoaded(frame.IsLoaded)
	local loadedConnection = frame:GetPropertyChangedSignal("IsLoaded"):Connect(function()
		isLoaded(frame.IsLoaded)
	end)

	-- Back to the loop's start just before its end; and if a frame was missed and the video ran out, from there again.
	local stepping: RBXScriptConnection? = nil
	local function loop()
		frame.TimePosition = film.LoopFrom
		frame:Play()
	end
	local function step()
		if frame.TimePosition >= film.LoopTo - LOOP_EARLY then frame.TimePosition = film.LoopFrom end
	end
	local function stop()
		if stepping then
			stepping:Disconnect()
			stepping = nil
		end
		frame:Pause()
	end
	local endedConnection = frame.Ended:Connect(function()
		if stepping then loop() end
	end)

	effect(function()
		if not spec.IsActive() then
			stop()
			return
		end
		frame.TimePosition = 0
		frame:Play()
		if not stepping then stepping = RunService.Heartbeat:Connect(frameLabel("ShopController.Film", step)) end
	end)
	cleanup(function()
		stop()
		loadedConnection:Disconnect()
		endedConnection:Disconnect()
	end)

	return frame
end

return Film

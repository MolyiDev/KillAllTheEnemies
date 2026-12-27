-- What the emotes' pieces hand one another. init.luau makes them all; the pieces only read them.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TData = require(ReplicatedStorage.Types.TData)

-- One player's emote on this client: a solo one, or a hand held out for whoever answers.
export type TPlaying = {
	Player: Player,
	Emote: TData.TEmote,
	-- Seconds since it began, on the emotes' own clock (it stands while the match does).
	Clock: number,
	-- What its clock is over at; a pair's own is the pair's.
	EndsAt: number,
	Pair: TPair?,
}

-- A hand and its answer. One held it out, Two answered (nobody, on a stage: EmotesController.Preview).
export type TPair = {
	One: Player,
	Two: Player,
	Emote: TData.TEmote,
	-- Between them, at the height of One's root, and the way from One to Two (flat, a unit).
	Middle: Vector3,
	Way: Vector3,
	-- Seconds since the answer, and when the hands meet. From there it runs at EmotesCore.INK_SPEED for EmotesCore.INK
	-- seconds of its own (a lucky dap's drawn frames), as the match does.
	Clock: number,
	MeetsAt: number,
	EndsAt: number,
	-- EDapLuck; Plain for any other emote.
	Luck: number,
	-- Rock, paper, scissors: One's and Two's throws, go after go (EmotesCore.Throws).
	Throws: { number },
	-- Whether the local player is one of the two.
	IsMine: boolean,
}

return nil

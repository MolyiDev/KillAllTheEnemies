# The emote wheel and the lucky daps

The user, 2026-12-24: an emote wheel, the dap earned by Rescue Bravo and used after a wave, a boss or in the lobby, with a small chance of a "super dap".
**For launch.** In `src` and played in Studio since the same day, unpublished. Films: `Assets/cinematics/emotes_fx/preview/`; stills: `Assets/ui/emotes/preview/`.

## Decided (the user's, 2026-12-24)
- Super dap, 1%: kills everything around and takes **a quarter off a boss**. Mega, 0.1%, SUPER MEGA INCREDIBLE DAP: kills a boss in one hit, **thrown out of the map until it is a star in the sky**.
- The keys, the phone's extra button too:

| | PC | Controller | Phone |
| --- | --- | --- | --- |
| The wheel | hold B, point with the mouse, let go; a tap plays the last one again | hold D-pad left, point with the right stick, let go; a tap is still AUTO-SKIP (the lobby: LAB), as it is let go | the hand beside the view button, tap a slice, X or outside closes |
| Answering a raised hand | F, as every prompt | L3, as every prompt | tap the plate |

- **Whoever has no dap can answer anybody's.**
- The wheel is scalable: emotes are equipped and taken off, with more slots to buy as the outfits' are, in the COSMETICS tab.
- The pictures are made without AI, from models, as the abilities' and classes' are.
- "Make sure its the most satisfying and juicier it can be."
- Round 2: **Absolute Cinema is out** (its id 2 is never used again). **67, Gangnam Style and the Dab are in**: the Decoy's own moves (`GlobalShared/Utils/decoyPose`), each got the first time the player's own Decoy does it.
  Each is an achievement that pays the emote (`SixSeven`, `GangnamStyle`, `Dab`), and so is Rescue Bravo (`RescueBravo`, the dap). The achievements' pictures are the Decoy in that pose.
- Rock, paper, scissors: **a fist through everything**, from the hand held out on; only the throw opens it. **The fist is held upright, its fingers to the side** (turned palm down it was sent back: "You rotated the arm"), and is a shape of its own, `Rock`, its thumb folded over the first two fingers: `Fist` from the front read as paper. Paper and scissors turn their palm to the other as they open: unturned, both are seen on edge (2026-12-26). **Since 2026-12-28 with the round 3 hands** (Models.md 130; "I Like it a lot more"): the arm itself rolls for it (no wrist), the fist clenches on every blow, the winner uses what won, and the hand held out beckons twice and opens, palm up, when nobody comes (`Moves.HAND_*`). Both arms are drawn as R6's own blocky ones while it has fingers (`equipmentPieces.HoldPlain`). The hands with fingers are Bravo's (`fingerHands`), in the player's own skin.
- The icons are the R6 body, not gauntlets. **The effects are squares, never circles**: a big blow a square shell, a small one bars of light with no ring.

- 2026-12-25, **the slots are bought in the circle itself**: the locker's wheel always stands with all 8, the four up, right, down and left everybody's, the four diagonals gold under a padlock and a price. The one pressed is the one that opens. **Since 2026-12-29 the two on the left are never sold**: only level 25's and 75's rewards open them, pink under a padlock that says LV 25 and LV 75 (`EmotesCore.REWARD_SLOTS`).

## Mine (say if one is wrong)
- The wheel held (lobby and match) shares its circle among the emotes on it, in the locker's order clockwise, **never under 4 slices** (2026-12-25, the user's yes: with 8 bought and 3 filled it was small pictures and dark slices). The empty slots go out of it, the bought ones first, so 4 emotes stand as everybody's wheel. The locker's shows all 8. The price: an emote can stand elsewhere once another is put on or taken off. With nothing on it the foot says EMPTY: FILL IT IN COSMETICS at once.
- 49 Robux a slot. They are for sale only while there are more emotes than free slots (`EmotesCore.IsSelling`): 10 emotes since 2026-12-25, more than the 8 slots.
- WAVE: everybody. ROCK, PAPER, SCISSORS: level 5. **An emote not got never stands on the wheel** (the user, 2026-12-26: "they should be empty"), and one just got does not put itself on: the lobby's toast tells of it (TRY IT), its card is NEW, and it goes on by hand, as every look does.
- The match never stops, the player still walks. The Gold, the gun and the boss's shares fade out from under the wheel.
- The server rolls a dap once a wave for each pair. 15 daps a run: a super in 1 run of 7, a mega in 1 of 67. Never sold for Robux.
- Everybody's camera stays theirs, and goes round their own emote (the user, 2026-12-25): the body keeps the way it faces and stands in the middle of the screen while its player turns the view, Shift lock, pad and gun or not (`CameraController.IsFacingHeld`, set by `EmotesController` each frame); the gun points ahead meanwhile. **In a run whoever moves, jumps or shoots is done with any emote**, the wave and a hand held out too; in the lobby those two are still played on the move (`TEmote.CanWalk`). The drawn black and white frames are for the two of them; for the whole squad on a lucky one. In the lobby a lucky one is only the show.
- Rock, paper, scissors is rolled by the server, played again after a draw.

## How it is built
- Rules, both sides: `Core/EmotesCore`; records `Data/Emotes` (`TData.TEmote`); luck `EDapLuck`. Saved in `TProfile.Emotes`; what is owned is worked out, never saved.
- A slot's number is its place, 1 to 8 clockwise from the top, in the save too (`TEmotesSave.Bought`, `Layout`); a layout is always 8 long, `EmotesCore.CLOSED` in one not bought, and `EmotesCore.WheelOf` is what the wheel held shows. The client says which one it is buying (`Emotes.Want`) before Roblox's dialog; a receipt with none waiting opens the first closed one.
- Server: `EmotesService` (Meta network, `Emotes.*`), the match's part `Game/Server/Utils/emotesArena` and `EnemiesService.DapBlast`. Off live: `ESystems.Emotes`, `ESystems.LuckyDaps`.
- Client: `Controllers/EmotesController`: `init` (what is played, on its clock), `Types`, and its pieces, each with its contract in its stub: `Bodies` (poses, the run at each other), `Show` (effects, sounds; `Utils/dapFx`), `Wheel` (`UI/EmoteWheel`), `Answers` (the plate over a raised hand).
- A Decoy's move: `TEmote.Dance` names the pose; `Bodies/Moves.Danced` lays its rows on the R6 joints, `Utils/emoteFx` throws its numbers, dance floor, rings and cubes, and the 67's burst of the daps' spikes (VFX.md 137). Those that loop go on till the player walks, jumps or shoots; two near each other are on one beat.
  The server knows which one a doll does from its id (`AbilityService.OnDecoyStood` -> `FeatsService`): the third doll of a server does Gangnam Style, the tenth the Dab, the eleventh the 67. A story's doll (the tutorial's) never counts.
- A pair: answered at 0, hands meet at `MeetsAt`, the drawn frames last `INK` of its own seconds at `INK_SPEED` (the server slows the match with them), the blast goes at `MeetsAt + INK`, the front rolls at `BLAST_SPEED`, all over at `EndsAt`.

## Open
- The four achievements have no Roblox badges yet (`EBadges` 0): needs the user's yes.
- To try a lucky one: the admin panel's LUCKY DAPS (`emote dap`, `emote luck`). DAP NOW needs nobody else.
- Not tried by anybody: two real players, a phone, buying a slot, Rescue Bravo's scene with the spikes.

## Four more: HUSS, AURA, FLOSS, COPY ME (in `src` 2026-12-25, unpublished)
- **Got by**: FLOSS at level 10. HUSS by WHILE THEY PARTIED (5 waves in a row unhit on Hard or harder), AURA by INFINITE AURA (a boss beaten unhit on Hard or harder, alone or in a squad), COPY ME by MONKEY SEE (wave 20 with a
  squad of 4 and nobody going down): Epic, 1,500 Gems each (the user: "Yes, they are good"; a wave unhit, a boss without going down and a full squad were "too easy"). Counted by `FeatsService` (`EFeats.CleanWaves`, `UnhitBosses`, `WaveTogether`). Their badges wait at 0 with the others.
- **COPY ME is joined by a button**, as the dap (the user's): `TEmote.Joins` names what a joiner plays (`CopyThem`, `Enabled = false`: nobody's own). The plate stands over the thrower (`Answers`), the server says yes within `EmotesCore.REACH` and with `JOIN_LEAST`
  left (`EmotesService`'s `join`), the joiner comes in where the thrower is and is over with them. It adds nothing to the network.
- **How they move**: `Bodies/Dances.luau` (Animations.md 82: HUSS took ten rounds). FLOSS, HUSS and whoever copies come in on the beat of one near (`Dances.Together`); AURA and COPY ME always from their start.
- **What they throw**: `Utils/danceFx`, on `Utils/emoteLayers` with `emoteFx` (VFX.md 139). The words HUSS!, +1000, +9000: `Assets/effects/dance/words/make.py`.
- **Sounds**: `Assets/sounds/Review/EmotesFour`, C for all 17, one shout of the small HUSS changed for being too high. `danceFx`'s `LEADS` is how long before its beat each begins.
- **The camera goes round the player's own emote, and in a run moving, jumping or shooting ends any** (the user's; "How it is built" above).
- Films: `Assets/cinematics/emotes_new/film.sh`, off `src` itself now.
- Played in Studio by probe (2026-12-25, Lobby and Game): every cue heard, no error, no frame over 7 ms once going; let go of, each is still in 0.35 s. **A probe puts the lens beside the body**: the Lobby's stood 621 studs off, past where an emote is drawn, and read as a fault.
- Icons (2026-12-25, the user: "Good, I like it"): the seven on the atlas's pages 58 and 59; HUSS's achievement keeps its party lights, all of them running into one point behind it (theirs: "so it doesn't have this part where is empty"). The wheel's goals are the short form (CLEAR 5 HARD WAVES UNHIT, WAVE 20 AS 4, NO DOWNS: a locked card holds two lines of 124 px), the achievements say it whole.
- 2026-12-25, looked over once more: a thrower who goes straight into another emote or a dap ends it for whoever joined (they went on copying nobody), and the aura's chunks hang still in a held match. The wheel by how many are on it was tried live in the Lobby: 4, 4, 5 and 8 slices, open in 11 ms at most.
- Not tried: two real players on a COPY ME, a phone.

## The locker's stage (2026-12-26)
- The locker says nothing of what an emote is, its cards nothing of how one is got: that is on the foot's button once a locked one is pressed (the user's).
- `EmotesController.Preview` plays one on the stage's copy through the world's own code (Bodies, Show, their clock), with its effects and its sounds; of a pair, the player's half with nobody opposite.
- Films: `Assets/wip/playtest_2026-12-26/emotes/film/film.sh <src> <label> <emote id> <seconds>` (`LOG=1` what is heard, `REPORT=1` how far each shoulder is off).
- Gangnam Style's lasso keeps its shoulder in the socket (`decoyPose`'s `LASSO_CLEAR`): it stood 0.17 to 0.35 studs off the body, now 0.04 at most, the Decoy's too.

## Files
- `Assets/ui/emotes`: `EmoteWheel.story.luau` (the wheel), `Pieces.story.luau` (the phone's button, the answer's plate), `art.py` (its faces), `lay.py`, `stills.py`.
- `Assets/cinematics/dap_tiers`: `film.sh dap` with `CAST` full, super or mega, on Bravo's coming home stage.
- Pictures: `emote_wave`, `emote_cinema`, `emote_rps`, `dap_super`, `dap_mega` in `Assets/ui/rendered` (prompts in its STYLE.md; not on an atlas page).

## Round 3 (2026-12-24)

- The user on the sounds: C for every big moment, B for the four small ones, and "I Don't like the pile of block sounds that you're adding to almost all the emotes". Round 2 is those picks with every block layer out: `Assets/sounds/Review/Emotes/round2/Emotes_sounds_2.html`. Not uploaded (the audio quota's first key opens on 2026-12-25), not wired.
- To wire: `Both` starts 0.35 s before its number (with the rings, `emoteFx`'s `CLIMBS`); each file's `lead` is in `round2/versions/`. A lucky dap's `Slap` takes the place of `BravoHome/Dap`.
- Icons in the game: R6 bodies for the emotes, the Decoy's pose for the achievements of 67, Gangnam Style and the Dab.
- Later the same day: the icons' body has the Decoy's face; the daps' explosions are the icons' painted spikes (`Utils/dapRays`, VFX.md 138), no drawn star, no light bars.
- 2026-12-25: no celebration after a dap (arms up, hops, the turn to the crowd: "doesn't look that good, I don't know if it should have a celebration"): the hands let go, come down, and they stand. No pixel art left in any dap.
- 2026-12-25, sounds final ("Go all with my pick without the blocky sounds"): `Assets/sounds/Review/Emotes/ship_picks.py` (`copy` done; `upload` once the audio quota opens, 05:53 UTC; then `bank`, `moderation`). Every cue is wired in `Show` (`CUES`, `GO`), `emoteFx` (its `play`), `bossLaunch` and the wheel, silent until the bank has `Emotes`. Bodies' `REPORT=1` prints every cue and its second, to lay beside `scenes.py`'s.
- Legs: a stood leg is tipped to its hip from its sole (`Acting` `LEG_GAP`), and no leg's top is ever drawn further than 0.45 off it (`HIP_FREE`, `HIP_MORE`); `REPORT=1` prints the widest gap. They stood up to 2.7 studs off ("the legs separate too much").
- 2026-12-25: the emote slot's product is made (49 Robux, `tools/shop/create_emote_slot.py`). The four badges (67, Gangnam Style, Dab, Rescue Bravo) wait in `tools/badges/catalog.py` at 0: "leave them there in the script for later".
- 2026-12-25, old and new effects seen side by side: Gangnam Style's 3x3 floor and the 67's inked numbers are round 1's again, the rest stays round 2's, and the 67 ends in the daps' painted spikes. Filmed (`Assets/cinematics/emotes_fx/preview/{gangnam_front,sixseven_front,sixseven_own}.mp4`), not seen in Studio.
- 2026-12-25, "I Like the emotes now": effects settled. `Both` (the 67's explosion) and `BeatNew` (no ring) remade to match before the upload; same leads, so the wiring stands.
- 2026-12-25, sounds in the bank: 45 files, all Approved. Played in Studio by probe (`tools/emotes/EmoteProbe.{client,server}.luau`, put in and taken out by hand; it writes no save), Lobby and Game: the three daps, rock paper scissors, 67, Gangnam Style and the Dab ask for every cue, no script error, longest frame 31 ms. Two things that look like silence and are not: on the lobby's title screen the lens is past `RANGE` (300), so no emote is drawn; and at a run's start the match is held, so an emote waits with it. Gangnam Style's lifted leg slides 1.16 studs up into the body, the Decoy's own step: no gap is seen.
- 2026-12-25, the slots in the circle: checks, every story and a Lobby run in Studio with a purchase played on the client alone; a real one never made. The locker's hidden sale cards (four, 16 sparks each) and the small wheel's invisible words are no longer built.

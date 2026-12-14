# Joining a run: what the client fetches (2026-12-13)

The game loads slowly on a phone and lags until everything is in. Measured in Studio, the Game place, one solo
playtest each, with `join-probe.client.luau` (in this folder) and Studio's **Settings > Network > Print Join Size
Breakdown**. Studio has every asset cached, so these runs show *what* a client fetches and *when*, never how long a
phone's download takes; Studio's memory tags count the playtest's server and client together.

## What a join sends

- **Instance data: 720,786 bytes** (Print Join Size Breakdown). By type: ParticleEmitter 37.3% (the effect kits),
  Part 19.6%, Sound 15.5%, MeshPart 11.2%, ModuleScript 5.6%, SurfaceAppearance 3.1%.
- The biggest single instance is `ReplicatedStorage.Models.Heli` (2,760 instances, 127 MeshParts on 44 meshes, a raw
  import). Two of its decals fail to load (`rbxassetid://123124232064482`, `128242980296924`: "Asset type does not
  match requested type"); `rbxassetid://203785492` fails the same way from something not in the DataModel by then.
- ReplicatedStorage: ~13,800 instances. Sounds 3,079 (2,397 Sounds), Models 5,709 (799 MeshParts), Effects 4,193.

Moving models to ServerStorage would cut part of those 720 KB: about a second on a slow phone connection.

## Every Sound in the DataModel fetches its audio on its own

| Seconds after the client starts | Sounds loaded of 2,397 | Events' | Guns' |
| --- | --- | --- | --- |
| 0 | 10 | 0 | 0 |
| 2.4 | 1,526 | 0 | 530 |
| 3.4 | 2,127 | 418 (all) | 790 (all) |
| 4.4 | 1,822 | 418 | 790 |

That is before the loading screen's assets are in (3.9 s) and before any warm (`warmAssets`) starts a Sound. Tested
alone in the running client, each over 5 s:

- A new Sound put in ReplicatedStorage with the id of an unloaded one: **loaded, never played**.
- The same with the Sound left out of the DataModel (no parent, or in an unparented Folder): **not loaded**.
- An unloaded Sound in ReplicatedStorage left alone: stays unloaded. Played muted and stopped: loaded.

So the engine fetches every Sound that comes into the DataModel: **every Sound under ReplicatedStorage is downloaded on
every join**, about 36 minutes of audio (2,181 s counted loaded, by folder: Events 758 s, Guns 659 s, Music 146 s,
Abilities 145 s, Bosses 129 s). It then lets hundreds go again (2,127 to 1,822 within a second), which is why
`warmAssets` found a match's earliest fetches unloaded a minute in. `warmAssets` cannot stop this: only keeping a Sound
out of the client's DataModel until it is needed does.

Studio's **Sounds** memory tag goes from 18-34 MB to 543-556 MB one to two seconds after the screen lifts, in every
run, before and after the change below: it is not `warmAssets`. What triggers it was not found.

## The client's first seconds

Two frames of 0.6-1.15 s in the first 3.5 s on a PC (the controllers loading and the first scene), every run. A
phone is several times slower: the loading screen stalls through them.

## warmAssets: only what comes next

Before, a run's client warmed every player's whole ladder in every look, every event's cues and models, both chests'
and the pod's, and fetched again every sound it had ever asked for at each countdown. It staged 21 model copies (675
instances): every event's model and four guns.

Now each warm is a group let go once it is past (`warmAssets.ForgetGun`, `Events`, `Boss`), and Refresh goes over held
groups only:

- **Guns**: each player's held step and the next, in the look they hold it in (`Weapons.Ladder` carries the looks); the
  held step is read off the Tool in their hands. Below High graphics a teammate's next step waits until they hold it.
- **Events**: the server draws the next kind as the last one ends (`EventsService`, the first at the run's start) and
  tells every client the kinds in play (`Events.InPlay`): the one running and the one coming. Seen in the playtest:
  `Events({Treasure})` at wave 1.
- **Bosses**: the next boss's group lets go of the one before.
- **Sounds a frame**: 10 started a frame, 24 in flight on High graphics; 4 and 12 on Medium, 2 and 6 on Low.

Staged after: 13 copies (the two guns held and next, the next boss's dynamite, the pod, the dome's five pieces, the four
chests). The audio half was unchanged: the engine fetched it all at the join (above).

## Dormant Sounds: the join's audio cut

Two ways to keep a Sound from fetching until it is needed: keep it in ServerStorage and have the server copy what a
match needs into ReplicatedStorage, or let it replicate with no id. The second was taken: no server round trip, every
instance path stays, and `warmAssets` stays the one gate.

- `tools/sounds/build.luau` builds every Sound with an empty `SoundId` and writes the ids by path to
  `src/Global/Shared/Utils/soundIds.luau` (2,397 entries, 137 KB of source; `Sounds.rbxmx` 1.42 MB -> 1.13 MB). The
  rebuilt file differs from the old one in its ids alone (every property of every Sound compared).
- `SoundsCore` keeps each dormant Sound's id on the client and fills it in as the Sound is woken: warmed
  (`SoundsCore.Wake`, from `warmAssets` and the loading screen's UI, music and shield cues), looked up (`FindNamed`,
  `FindTakes` with its whole bag, `CreatePool`) or played (every play path). The server never plays one, so it never
  writes an id, which would replicate.

The same playtest, the same probe:

| | Before | After |
| --- | --- | --- |
| Sounds with an id at the join | 2,397 | 566 (Footsteps 110, the next boss's bank 100, Enemies 79, Events' pod and chest cues 75, UI 54, ...) |
| Audio loaded 6 s in | 2,127 Sounds, ~2,200 s | 566 Sounds, 837 s |
| Studio's Sounds memory tag | 543-556 MB | 165 MB, 176 MB once wave 1 brought the Treasure event's 33 cues |

After the run's join, nothing in the DataModel outside `ReplicatedStorage.Sounds` (217 Sounds: pools, clones, avatars)
was left with no id, so no copy was made before its source woke. A cue nothing had woken (`Events.DrillStart`, no ids)
played through `PlayWorldNamed` had both takes' ids filled in and loaded 3 s later.

## Takes that were one take at another speed

`tools/sounds/speed_copies.py` decoded every line's source file and found 84 bags whose every take is the first
resampled (correlation 0.97 or better; the speeds came out on the factors they were made with, 0.96 to 1.04) and 5
identical takes under two ids. Those 200 lines now name the first take's id at their own PlaybackSpeed: 2,345 -> 2,145
ids, 218 s of the bank's 2,903 s of audio no longer downloaded. In a playtest the Eye Book's EyeBurst bag, through
`CreateVariantPools` and `PlayPooled`, played five takes on one id at 0.96, 0.975, 1, 1.025 and 1.04, each loaded.

Not measured: a phone's download time (Studio has every asset cached), and the lobby and AFK places, which share the
change (their Sounds come from the same file; the loading screen wakes UI and music, the lobby's `warmAssets.Place`
its folders, everything else wakes on its first lookup or play).

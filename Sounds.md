# Sound design in Last Wave

> **Carried over from Ballarc (Last Wave) on 2026-11-20.** The method, the engine facts and the measured lessons
> apply here; the old game's look does not. Kill All The Monsters is not pixel art and not anime: maps are stud-style
> (LEGO-like bricks at real scale), UI is sleek and modern (`UIMatt.md` is the designer's spec). Sections named after
> a Last Wave weapon, boss or screen are worked examples. A path that does not exist in this repo (`Assets/...`,
> `tools/vfx/...`, a `src/Survivors/...` module) is in `../Ballarc`; `../Anime Zombie Survival` holds the enemy rig,
> map and burst pipelines this repo's `tools/` came from.

Read this before choosing or changing audio in Ballarc. These rules come from the user's listening reviews,
not from a preference for any particular sound pack. The aim is satisfying feedback that matches the action,
its material, its size and its importance. A successful asset load and a matching loudness number do not
establish that a sound feels right.

The current source-owned bank is `Assets/Sounds/Feedback.model.json`, mounted in both places as
`ReplicatedStorage.Sounds.Feedback`. Its source files, upload IDs, playback settings and volume targets are
recorded in `Assets/Sounds/manifest.json`. Original game sounds also live elsewhere in the Studio place;
the feedback bank is not the entire game's audio inventory.

## 1. Keep the identity the user has already chosen

- Preserve existing attack voices when adding coverage. The user specifically caught replacements of Mortar
  Hat's launch and the original gunshots. Original Mortar Hat launches, Revolver shots and Shotgun blasts
  remain their baseline voices (the Mortar Hat's blast was replaced by the user's own pick, 2026-11-11: section 3's
  "Mortar Hat").
- Salvo already sounds special because many original Mortar Hat launches overlap. Rapid Fire gets its
  identity the same way from the original Revolver shots. Do not put a generic activation jingle over them,
  debounce their original overlapping voices, or replace each shot to invent a new effect.
- "The others are good" means keep those choices. Do not restart a complete redesign after every criticism.
  The approved Boots dash/blink/Stampede family, Shield Rally/dome family and Aura force pulses are examples (the Boots and Greatshield sets were later reopened
  by the user for their pixel effects).
  Check the latest manifest and audit rather than restoring an older candidate by name.
- Filling a silent action and strengthening an existing one are different tasks. Add a deliberate layer or a
  stronger version of its own timbre when appropriate. Do not silently substitute a different base attack.
- The original Greatshield template has Volume 0. Its asset remains; audible ShieldBite/ShieldHeavyBite
  layers were added at the jaw snap. A muted placeholder is not proof that the basic attack has audio.

## 2. Match the physical action; avoid unrelated music and comedy

| Context | Good starting point | What failed here |
| --- | --- | --- |
| Dash / recoil movement | Fast air displacement, pressure rush, short whoosh | A jump boing or rising game-note sequence |
| Sustained ground slide | Continuous friction scrape, a steady loop with a short fade and subtle speed response | Repeating an impact, an activation jingle, or looping while stationary or airborne |
| Teleport / blink | Short wind/force displacement | Dizzy-spin cartoon flourish |
| Shield planted into the ground | Ground/stone strike, then low pressure/energy expansion | Collectible stingers, a little tune, pitched bubble-like power-up |
| Shield support / Aura buff | Brief low force pulse, restrained nonmusical texture | A melody, alert sequence or electrical buzz unrelated to the desired feel |
| Heavy ground attack | Dense low/mid impact, short debris/rumble tail | A small tap or a thin high-frequency pop |
| Weapon ready / mode change | Cocking, chambering, catch, taut string or mechanical click | Generic power-up jingle or long synthetic scan |
| World objective taking damage | Impact appropriate to the actual representation | Error-message beep; assuming a physical cart when the current Convoy is a beam/sphere |
| Coins, score, rewards, quest/UI confirmation | Readable ticks, small pitch rises, short positive/negative cues | Applying the combat "no tunes" rule blindly to reward feedback |

The game can use retro sounds and physical stock sounds together. A folder called Retro, Positive Sounds,
Weird Sounds or Mechanical Noise is not evidence that a file suits the action. Pick the material/envelope
first. Do not choose a musical stinger merely because its name says power-up, or an enemy cry for a weapon
because its name says attack. Reserve beeps/alarms for an actual warning or UI indication. Avoid gratuitous
cartoon wobble, chirps, boings and electrical crackle in combat abilities.

## 3. Power has a hierarchy

An ultimate needs to feel larger than a normal attack. Matching every cue to the same body level loses that
hierarchy. Build weight with a fast transient, dense low/mid body and a controlled tail; lowering pitch alone
or extending the duration is not enough. Retain enough midrange attack to read beside the normal shots.

- Boots Stampede steps reuse the normal BootsImpact file at 0.72 playback speed and a 3 dB higher measured
  body target. This corrects the rejected version that was higher pitched than the ordinary step.
- Shovel's ultimate strikes should follow the same principle: deeper/heavier than its own basic strike,
  rather than a different, thin high-pitched explosion at the basic target.
- Death Line is a giant shot. Its release must be a massive initial **BOOM**, not a quiet pop, a funny laser
  chirp or a sound sustained for the whole moving rectangle. The user first requested full coverage, then
  explicitly corrected that choice. The current intent is a short, weighty launch and a silent continuation.
  When the effect became a held 3D ray (2026-11-09) the user found the sub-only shot "not at the level of the
  effect" and asked for more power, more volume and a "DEATH RAY" sound. They picked review B (a deep blaster boom
  and a Mecha laser beam) layered over the previous shot, built into one file by
  `Assets/Sounds/Review/DeathRay/make_release.py`: 2.1 s, the beam fading out while the ray is visibly held, still
  silent for most of the 5.7 s sweep. The previous shot is in `Revisions/DeathLineFire-v4`.
- **The Death Line's blast (2026-11-16)** is a second layer for the ground, not more boom: the release already has
  the boom, so the blast took the fast hit with the most midrange (Pixel Combat `Mecha Intense Hit`, 28% at 150 Hz-2
  kHz) at -6, 3 dB under the release. The user said "Add the sound", so it shipped unheard with its round beside it
  (`Review/DeathRay/` round 2); a sub-only wave (98% under 150 Hz) was left as a candidate, not the pick.
- A long visual is not permission for a long sound. Use a loop only for a genuinely sustained action or a
  charging phase that benefits from one. Buff activation can be brief while empowered hits carry its weight.
- Nuke and large landing bursts need more weight than small impacts. Frequent echoes sit below their parent
  attacks. A power difference should come from both timbre and gain, without overpowering every other event.

### Loudness: where a new cue belongs

Every number here is **in-game dB**: the loudest 100 ms window after a 10 kHz low-pass and K weighting,
times the template Volume and the call-site scale. World (Effects) cues are mixed to mono and lowered by the
12.5-stud default zoom (`ZOOM_DEFAULT` in `src/PlayerModule/CameraModule/ZoomController`, about -0.75 dB).
UI cues are measured in stereo with no distance loss. These tiers were set by ear on 2026-11-02;
`Assets/Sounds/volume-audit.json` has every sound's current value. Place a new cue by its role:

| Role | In game | Reference sounds already there |
| --- | --- | --- |
| Personal reward, box reveal | -4 to -6 | HealthGain / ShieldGain -4 (approved), rarity reveals Common -6 up to Godly / Secret -4 |
| Strong release, ultimate | -3.75 to -10 | Death Line shot -3.75 (asked louder), Aura Singularity blast -6.8, Nuke -8.8, Aura Shockwave (both layers) -8.8, Mortar Strike -9.8 |
| Basic weapon shot | -6 to -11 | Shotgun -6, Revolver -10.4, Mortar Hat -11 |
| Ultimate / ability ready | -6 / -8 | UltimateReady above AbilityReady |
| Ability or one-off world cue | about -12 | most of the Feedback bank |
| UI confirmation, quest event | -10 to -11 | QuestStarted / Completed -10, bank UI cues -11 |
| Frequent stream (many per second) | -11 to -15.5 | EnemyHit -11, counter ticks -14, small impacts -15, EnemyDeath -15.5 |
| Echo, hover, subtle | -17 to -20 | BootsEcho -17.8, HoverHud -20 |

The user judged EnemyHit at -8.7 and EnemyDeath at -13 "a little loud"; a frequent stream must sit below a
one-off of the same weight, because many of them overlap. Earlier passes at -23/-26 and then -13/-16 dB in
the old metric were both too quiet. Do not go back to either.

What the old numbers got wrong, so it is not repeated:

- **Measure what is heard.** Plain K weighting counted energy above 10 kHz as loudness. ShieldGain read
  -10 dB, had 81% of its energy above 10 kHz and was inaudible in game; it actually played at -22.5. Before
  trusting a clip's number, check its energy above 10 kHz, and compare it against a sound the user knows
  (EnemyHit) at its real Volume and call-site scale, not against another number.
- **Stereo world cues are mono in game.** Summing both channels read stereo Effects files 3 dB too loud, so
  they were set 3 dB too quiet.
- **No -3 dB peak cap.** It held cues such as HealthGain below their target; EnemyHit at Volume 2 already
  peaks above 0 dBFS in game. Roblox Volume goes to 10. The ceiling is now only a +6 dB sanity bound, and
  RevolverDeadEye, ShotgunBuckshot and MortarDetonatorArm still sit 2-5 dB under target at that bound.
- **A loudness number is not a listening check.** Say so when a volume has only been measured.
- **A long tail at the right number is louder; `balance.py` now measures it.** The 100 ms window let the Pixel
  Combat Boots set (2.5 s clips near full level for 300-860 ms, replacing 90-150 ms hits) measure like short hits,
  and they sounded far louder ("the boots sounds are too loud", 2026-11-11). The body level is now the 100 ms
  window or the 400 ms window + 2.5 dB, whichever is louder, so a sustained cue is lowered automatically. Cues
  heard and kept at their 100 ms level carry `legacyBodyMetric: true` (Quest/Challenge stingers, Nuke, Death Line,
  Aura abilities, pickups and others); do not remove it without a listening check, and never put it on a new cue.
- **Cues played at one moment are levelled as one sound.** Two layers each at the target sum ~3 dB over it. A
  second layer sets `layerOf: <head>`, the head sets `layerTargetBodyDb` (the pair's role level), and each layer's
  own `targetBodyDb` only sets the balance between them. `balance.py` fails when two `PlayWorldCue` calls with
  different cues sit within two lines of each other in `src` without one group. AuraShockwave and ShieldDome pairs
  are grouped but pinned (legacy head); their `layerTargetBodyDb` records the sum they were approved at.
- **A per-strike or per-step cue is a frequent stream even inside an ability or ultimate** (Stampede steps -14,
  Excavator strike and landing -13, Earthshaker strike -13, Boots step -16 and echo -19 for their ringing tails).
  `balance.py` cannot see call rates: put a new one in `FREQUENT` or give it a frequent-tier target.

### Aura and Fragmentation: audible versions (2026-11-09)

The user found every Aura ability and Revolver Fragmentation almost inaudible. Each one was a 0.2-0.4 s retro
blip. Several measured on target (-11) and still disappeared: Shockwave measured the same as MeteorImpact but read
smaller, because the meteor is a longer, fuller explosion. **A short blip at the right number is still too small
for an ability.** Picks came from three listening rounds (`Assets/Sounds/Review/Aura/`, `Review/Fragmentation/`).
The old files are in `Revisions/Aura-v1` and `Revisions/Fragmentation-v1`.

- Fragmentation: Free Sounds Pack `Sci-Fi Gun 1 Reload`, a two-stage mechanical load with real midrange.
- Shockwave: two layers that each roll one of four takes per cast (below). Blast: Gamemaster
  `fireball_blast_projectile_spell_02-05`. Body: Gamemaster `explosion_large_01/06/10`, `explosion_small_03`, at the
  same level. A single fireball take was rejected: its details stood out after hearing it over and over. Single
  `energy_blast_large` takes were "too cartoonish", and a Forge powerful impact read as a sword hit.
- Magnetism pull: Gamemaster `magic_conjure_charge1_01`. The first picks (reversed whooshes, time-warp casts) read
  as whooshes, not pulls; a conjure charge reads as a pull.
- Magnetism freeze (new): Gamemaster `ice_blast_projectile_spell_01`, on AuraAbilityFx's Frost beat (`Sound`
  field), so it follows Duration and is cancelled with the beat. It plays even with particles off.
- Resonance: Gamemaster `energy_blast_small_03`. Singularity charge: `magic_conjure_charge2_02` from 0.45 s.
- **Resonance's ring (2026-11-16, round 4 D)**: `AuraResonanceRing`, Pixel Combat `Mecha Engine Burst` 001-006 as six
  rolled takes (no regions: they hit within 10 ms), -14 (a frequent stream, one a pulse for 5 s). AuraClient.Attack queues
  it on the pulse's game-time queue to land with the echo's front (the Ring's lifetime x 8 / 16, then the Echo's x 5 / 16,
  ~0.37 s), at the disc. Queued from Attack, not PlayPulse: the bench's pulses stay silent, and Weapon Opacity hiding the
  echo does not mute it. Not yet heard in game.
- Singularity blast: the user asked for one sound with the blast of `cyberpunk_explosion_003` and the echo and tail
  of `sci-fi explosion_005`. `Review/Aura/make_singularity_release.py` builds it (crossover at 0.75 s).

### Boots Fault Line (2026-11-10)

Fault Line replaced Chainstep (a teleport) as the Boots' third ability. Its cast plays `BootsFaultLine` (Gamemaster
`rock_smashable_hit_impact_large_01`, -11) as the tear opens; when the ability ends, `BootsFaultErupt` (Pixel Combat
`Eruption` 002, with 005 and 006 as takes, -12) plays as the tear erupts. Both shipped at the user's request before
listening; `Assets/Sounds/Review/Boots/` has the alternatives. Chainstep's swoosh is in `Revisions/Chainstep-v1`,
out of the bank. The user picked Momentum C, Pixel Combat `Nova Whiplash` 001 ("feels super powerful"), over the
0.26 s twig whoosh (`Revisions/Momentum-v1`). They then reopened the older Boots sounds (step, echo, Shockdash,
Stampede and its steps): approved for the old effects, they don't fit the pixel ones. Round 2 picks: the step and
echo are Pixel Combat `Small Flare` (six takes; the echo plays the same uploads at 1.15x), Stampede's steps `Cruncher`
(six takes), and Stampede two layers played together (`Crunchy Burst` + `Mecha Engine Blast` as BootsStampedeBody).
Old files are in `Revisions/Boots-v1`. **A dash sound must be as fast as the dash** (0.25 s): every round 2 dash was
rejected as too slow; round 3's pick is Pixel Combat `Noise Zap` (six takes), whose body ends by 0.31 s. The
step's late takes were fixed with regions (section 4, "Measure every take's onset"). Shockdash's six takes all build
over 40-60 ms to -10 dB, evenly, so they were left alone; the rest (Stampede, its steps, Fault Line, Momentum) hit
within 12 ms.

### Yo-Yo (2026-11-11)

Every Yo-Yo cue was replaced for the pixel effects, from one review round (`Assets/Sounds/Review/YoYo/`, picks in its
README; old files in `Revisions/YoYo-v1`). Mostly Pixel Combat, avoiding the families the Boots and Shovel ship. The
beats the effect draws play from `YoYoFx`, not `YoYoClient`, so they land on the beat: the apex ting (or the heavy slam),
Counterweight's clack 0.15 s after the cast, the colossal's landing, the vortex pulse on every damage tick and the burst
when the colossal is home. Those beats run on game time, so a level-up pause holds them back; a test that stubs the
server's pause still has the client paused.

- **A merged pick is a layer group, previewed as it ships.** "A merged with D's then" became a head cue and a
  `layerOf` layer played on the same line pair, levelled together to the head's `layerTargetBodyDb`, so each layer sits
  1-2 dB under its solo preview. `Review/YoYo/render_shipped.py` writes each merge from the bank at its shipped volumes
  (`*_SHIPPED.wav`, at the round's shared gain) so the user can hear the merge they asked for, not the two halves.
- **Read an ambiguous merge back.** "A for the first part and merge it with B for the then" was read as A's then and
  B's then together; the README says which reading shipped and what to drop if the other was meant.
- **One upload per file.** A file used by two cues (the heavy throw's takeoff, also the colossal's at 0.85x; the
  thud, the heavy slam and a pulse take; the detonator, in two bursts) is uploaded once and its id reused
  (`Review/YoYo/uploads.json` maps library file to id; `ship_round1.py` builds the manifest and model from it).

- **Tether became a pluck (2026-11-16).** The cast keeps its scrape; the landing of the wave (the hit) borrows
  `YoYoHeavySlam` as a placeholder on the strings, the ring and the colossal, so no unheard sound shipped. Round 2
  (`Review/YoYo/round2`, `make_round2.py`) holds the candidates for two new cues, the pluck and the ring under Around
  the World; wire only the pick, in YoYoFx's landing beats.

### Greatshield (2026-11-11)

Every Greatshield cue was replaced for the pixel effects over two rounds (`Assets/Sounds/Review/Greatshield/`, picks
and the user's words in its README; old files in `Revisions/Greatshield-v1`). The user asked for **bass impacts** for
the chomp, the Bite and the Charge slam after a round of punchy midrange snaps and blasts. Shipped: the chomp is a
Pixel Combat `Gut Punch` with Gamemaster heavy kicks on top (six takes each), the Bite the chomp's punch at 0.8x
with a Forge powerful impact and a Pixel Combat `Bass Hit`, Rally `Mecha Morale`, the slam a bass hit with a metal
thud and a rock smash ("B with a dirt / rock sound"), Bastion Gamemaster's sci-fi shield boom and power-up, the dome
break `Laser Impact` with a glass break, and a new **ShieldHit** (below).

- **Time a moment to the animation, not to the button.** The first Charge start "doesn't sound anything like what the
  player does in the animation, he grabs the shield and puts it in front then rams forward". The Start animation's
  keyframes, read in a playtest (`KeyframeSequenceProvider:GetKeyframeSequenceAsync` on its AnimationId, the Handle
  pose per keyframe), put the shield in front at 0.38 s. The pick is three layers on those beats (a lance swing
  peaking at 0.38 s, a bass punch on the plant, a large pass-by for the ram), baked into one file by
  `Review/Greatshield/make_charge_start.py` so one cue keeps the beats.
- **A whoosh placed to peak on a beat keeps its lead-in.** The late-hit rule (section 4) trimmed the swings' and
  rushes' build-ups and moved their peaks off the plant. A layer that builds into its beat is played from its start.
- **Pin down which shield before wiring a hit sound.** "Use the same sounds for the hits when enemies hit the shield"
  was said in the Bastion line and meant its dome. It first shipped on every hit the Greatshield soaked on the player
  and the user heard it "when the player is being hit, the ultimate was not even used". ShieldHit (BeACastleLord's
  Core shield hit: this library's `Hits/Glitch` Epidemic Sound Debris Hit Short 03, six takes, over Glitch Impact
  Thud, three takes) plays at the dome on `Weapons.GreatshieldDomeHealth`, which the server sends every 0.1 s only while
  enemies bash it, at most once per 0.2 s. Read a request in the line it was said in (section 4: "Pin down which
  event the user means").
- **A weapon's sound lists live with its effects.** `GreatshieldFx.Sounds` holds every Greatshield moment as the cues
  heard together (a head and its `layerOf` layers) and `GreatshieldFx.PlaySound` plays a list whole, for the client
  and the bench alike. balance.py's adjacent-call check cannot see a list, so a new layer goes in the manifest group
  and the list together.
- "Bite: E and D" was read as one merge of both previews (their shared bass hit once). If it meant rolling between
  them, the two would be takes of one cue instead.

**Rounds 3 and 4 (2026-11-12): the moments the effects review asked for** (`Review/Greatshield/`, README "Round 3"
on): the user found the Charge's grab "not even hearable", Bastion silent where the animation grabs the shield and slams
it ("some dirt sounds would be nice"), the run quiet between its start and its end ("the footsteps ... thicker or more
stronger"), and asked for a sound when enemies hit the shield during the run. Shipped, all moderation Approved:

| Moment | Cues (layers play together) |
| --- | --- |
| Charge grab (round 3 B) | ShieldChargeGrab, BeACastleLord's equip grab (raised copy, below), a layer of ShieldChargeStart; the start plays from 0.15 s (round 4 B) so its swing follows the grab sooner; group -7.03 |
| Bastion grab (round 3 B) | ShieldBastionGrab, BeACastleLord's other equip grab (raised copy), -11 |
| Bastion dirt (round 3 C) | ShieldDomeDirt, BeACastleLord's building-landing rock crash (PM `Rock_Impact_Carsh_Big_Cinematic_41`), in ShieldDomeSlam's group, -6.12 |
| Charge steps (round 4 D) | ShieldChargeStep (Pixel Combat `Thud`, six takes) + ShieldChargeStepDirt (NOX grass jump landings, six takes), -13, FREQUENT |
| Rams (round 3 D) | ShieldRam (Gamemaster `kick_heavy_impact_02-07`, the chomp kick's uploads) + ShieldRamDull (Forge `Impact_Dull`, ten takes: BeACastleLord's Core hit), -14, FREQUENT |

- **New sounds asked for in an effects review still get a listening round first.** Round 3's sounds were first picked
  and wired unheard; the user: "You should had made me a round3 ... not add them right away", and pointed at
  BeACastleLord's grabs (its sword cinematic, its gift). Render candidates (the obvious pick as one of them, the user's
  other project's files when named, copied unchanged from `/home/molyi/Projects/BeACastleLord/Assets/sounds`) and wire
  only the pick. The rejected placeholders are in `Revisions/Greatshield-r3-placeholders`.
- **A file that starts late is silent where the motion starts.** ShieldChargeStart's swing is inaudible before 0.355 s
  (it builds to the plant at 0.38 s), so nothing played as the hand took the shield. A grab layer fills it; the user
  then wanted the swing "sooner" after the grab: a PlaybackRegion from 0.15 s, no new upload.
- **Ship a pick at the level it was previewed at.** A new layer in an approved group gets the preview's level less the
  head's present shift, and the group's target becomes the preview's sum (`ship_round3_picks.py`), so neither the new
  layer nor the approved head moves. Adding any layer to a group otherwise pulls the approved layers down.
- **Moving a layer in time changes its group's sum.** Starting the Charge start 0.15 s sooner overlapped it more with
  the grab; their sum read 0.45 dB louder and balance.py pulled both down. The group's target went up by the same.
  After any region or timing change in a group, compare the volumes with the preview's.
- **A source too quiet for Volume 10 gets a raised copy.** BeACastleLord's Epidemic Sound backpack grabs sit ~30 dB under
  the library (body -41 dB); at Volume 10 they played 8-13 dB under the preview. The bank file is a gain-only copy raised
  to a -1 dBFS peak (`Review/Greatshield/loud/`). Check `afterBodyDb` against the target in `loudness-report.json`
  whenever a volume lands on 10.
- **Grass under a step, not stone.** The game's floor is grass: Pixel Combat `Hard Step` with Gamemaster dirt landings
  "sounds like concrete or stone". The Thud "gives the shield vibe"; grass jump landings carry the ground.
- **A merge offered is not a merge taken.** Asked to "merge D and B" for the rams, the merge previewed in three balances
  lost to round 3's D alone. Keep the unmerged pick in the comparison.
- **A review script never reads the live bank.** Its "@Cue" layers read the manifest at render time, so re-running round
  3 and 4 after the picks shipped rewrote the files the user had heard (the new grab where the placeholder was, the
  start's new region skipped twice). Both now pin the bank as heard (`make_round3.PINNED`, archived placeholders) and
  re-render byte-identical. Rounds 1 and 2 still read the live bank: do not re-run them.

### Mortar Hat (2026-11-11)

Every Mortar Hat moment was reviewed for the pixel effects in one round (`Assets/Sounds/Review/MortarHat/`, picks and
the user's words in its README; old files in `Revisions/MortarHat-v1`). The launch keeps the original MortarHat voice
(section 1) with a pixel flare over it; the blast's original ExplosionEnemy was replaced at the user's pick (D) by
MortarImpact + MortarImpactBody. The fall whistle stayed. Two new cues: MortarDetonate (the plunger press) and
MortarFinal (the last bomb). `MortarHatFx.Sounds` holds each moment as a list, as GreatshieldFx does.

- **A chain is heard as a run.** "Not just casting every sound at the same moment, somewhat like the shard sounds or
  enemy hits": many blasts going off within a few frames stack into one wall. MortarHatFx's `chainPop` queues each
  pop at least 0.075 s after the last, a little higher and quieter each time, at most ten a run (pooled per take,
  since PlayWorldCue has no pitch). Use it for any burst of many identical hits.
- **A landing sound starts on its hit.** "The sound has some silence on the start": a layered impact for a visual
  landing is baked from each layer's hit (cut where it is last 24 dB under its peak), not from the file's start.
- **Salvo carries the new launch too (2026-11-12).** "Make the first ability sound be also the new Launch sound,
  because it used the old one too": a Salvo's shells leave on one frame, so the original launch stacked once per
  shell while PlayWorldCue's 35 ms gap let only one flare through, and the volley sounded like the old one.
  `MortarHatFx.PlaySalvoFlare` gives each shell its own flare (pooled per take, at most six, 0.045 s apart, each a
  little quieter, pitch within 6%); the original still stacks per shell (section 1). Any cue that must sound once
  per projectile on one frame needs the pooled path, not PlayWorldCue.
- **One run shape for both.** The chain's pops and the Salvo's flares are the same thing, a `TRun` (a cue's takes
  pooled, a gap, a cap, how long a run lingers) and one `queue(run)` that says when the next play is due; each caller
  only picks its pitch and level from `run.Count`. A new "many at once, heard as a run" sound is one more `newRun`.
- **Moderation can reject a take.** Two Flare Ignite takes came back Rejected ("Asset is not approved for the
  requester" in the playtest log). Check `get_asset` for every upload before calling a cue shipped; drop a rejected
  take rather than re-uploading it.

### Shotgun (2026-11-15)

The Shotgun's sounds are reviewed for its pixel effects in `Assets/Sounds/Review/Shotgun/` (picks and the user's words in
its README; old files in `Revisions/Shotgun-v1`). Round 1 shipped Blast C (the original voice kept, a Pixel Combat `Bit
Bomb` layer on every shot, the Stomp's too: ShotgunClient `playShot`), Buckshot B and Overdrive Cast A (two baked files,
the cast raised to the ultimate tier, -7).

- **A layer 6 dB under the shotgun is not heard.** The voice measures -5.2 in game, the loudest basic shot; every
  round 1 candidate for the Stomp and the Overdrive burn and shots sat at -11 to -17 under it, and the user: "the
  shotgun sound is louder than them". A cue played on the same frame as the shot (the Stomp's rise and dive) or right
  after it (the landing, the Overdrive shot layer) is levelled against the shot, not against the role table alone.
  Round 2 sets them at -5 to -8 (the burn loop -12).
- **A pass-by peaks late; the dive is over by then.** The body lands 0.35 s after the dive's shot. Round 2 dives that
  built to a peak at 0.4-0.8 s measured on target and were still "no volume compared to the actual shotgun shot": in
  the dive's own 0.35 s they sat 10 to 25 dB under it. Measure a cue in the window its action lasts, not only whole.
- Round 2 shipped Buckshot F (an "epic recharge": grab, slow rack, flare), the rise (Propulsor Ignition), the Overdrive
  burn (a loop ShotgunClient owns on the body, faded with the fire, paused with game time) and the Overdrive shot (a
  fireball and a spark on every shot under Overdrive, one group). Round 3 reopens the dive and the landing.
- **A low-end peak holds a cue under its target; give it `peakCeilingDb`.** Round 3's dive (a deep whoosh) and landing
  (an earthquake) peak 12-14 dB over their K-weighted body, so balance.py's +6 dB bound shipped them 4.4 and 1.3 dB
  under the picked previews. A baked limiter cannot fix it: the peak is the same broad low swell as the body. A
  manifest `peakCeilingDb` raises the bound for that cue alone (here 10.5 and 7.5, what their peak needs). Read
  `peakLimited` in loudness-report.json after every `--apply`.
- **TimeCore.OnTimeScaleChange fires before IsPaused is set.** A handler pausing owned audio reads the scale it is
  passed (`<= 0.01`), not `TimeCore.IsPaused`.

### Layered cues and alternate takes (how Guns N Goblins does it)

GnG's FMOD bank builds each big sound from layers, and a frequent layer rolls one take per play.
`python3 Assets/Sounds/Review/gng_bank_layers.py [regex]` (in `../Ballarc`, run from there) prints every GnG event whose samples match, with its
layers and takes; its header records the bank layout it relies on. Look there first when the user points at GnG. Its fireball explosion is one of five Gamemaster
fireball blasts over one of three grenade explosions. Its large explosions stack two to five sounds. Use the same
recipe here when one take repeated is noticeable:

- A template's child Sounds are its alternate takes (manifest `takeOf`). `SoundsCore.PlayWorldCue` rolls one per
  play, never the same take twice in a row. Each take is its own manifest entry and file, balanced by `balance.py`
  like any cue. Only the world-cue path rolls takes.
- A second layer is a second cue played at the same moment (`AuraShockwave` + `AuraShockwaveBody`), so the two
  layers combine freely.
- GnG's own sample files (grenade explosions, the zapsplat shockwave) exist only as extracted game assets marked
  "prototype only". Do not ship them; use the user's library files (Gamemaster is the same source for most of them).

**A PlaybackRegion end is a hard cut.** Previews that cut a tail at -30 or -35 dB under the peak were heard
stopping short ("cuts off at the final without fall off"). Let a one-shot decay to its file's own end; set a
region only to skip a lead-in. Check the file's last 50 ms is far below its peak (these were -69 dB or lower).

### Running a listening review

The Aura review (`Review/Aura/make_review.py`, `make_round3.py`) is the template for the next one:

- Give each moment 3-5 candidates, chosen by envelope and spectrum first (where the peak falls, what share sits
  at 150 Hz-2 kHz), then by name. Include the current cue at its shipped level and a reference the user named.
- Level every candidate with `balance.body_level_db` (not a copied 100 ms window) and sum layers before levelling,
  so a sustained or layered candidate previews at the level it ships at.
- Render every candidate as it would ship (its region, speed and level) and keep ONE shared gain across all
  previews and all rounds (-6.3 dB here), so a later round still compares with an earlier one.
- To judge repetition, render a sequence of several casts that rolls the takes the way the game would. A
  single preview cannot show that a take wears thin; the user caught it only by listening over and over.
- Keep each round's files in `roundN/` and log the picks and the reasons in the review README. Reasons in the
  user's words ("sounds like a whoosh, not a pull") are what pick the next round's candidates.
- A weapon's review script that imports the Aura's helpers (`from make_review import ...`) must not itself be named
  `make_review.py` for another script to import: Python finds the importer first and the import fails. Load it by
  path (`importlib.util.spec_from_file_location`), as `Review/YoYo/render_shipped.py` does.
- A cue voicing something that moves (a boss's step, roar, swing) is judged on a ror video of the move with the cue
  laid on, from the first round (section 8, "A boss or giant creature").
- Downmix stereo with `pan=mono|c0=0.5*c0+0.5*c1`, as `balance.py` does. FFmpeg's `-ac 1` reads correlated stereo
  about 3 dB louder, which made two current cues look 3 dB hot in the first render.

### Editing the bank by script

- `Feedback.model.json` and `manifest.json` are written with `indent=2` plus a trailing newline. Rewriting either
  with any other indent reformats the whole file (3,400 changed lines for one cue). Diff before moving on.
- `balance.py --apply` writes Volume into nested take Sounds as well as top-level templates.
- Moving a cue to a new file: reset its PlaybackSpeed to 1 and its region unless the new file needs them. The old
  Singularity blast had been played at 0.85x; carried over, that would have slowed the new composite.

### Win box reveal: keep the original sounds (2026-11-02)

The win box / lobby box screen (`winBoxScreen`, `winBoxCard`, `winBoxCardSealed`) keeps its original
ChestJump, ChestItemCycle and ObjectChange voices. A full set of eight retro replacements (open, deal whoosh, card
deal, flip, reel tick, stamp, breach, slam) was wired, played and rejected as "worse than before", then
reverted. The files and ids are in `Assets/Sounds/Revisions/WinBox-v1`. Do not swap these voices again unless the
user reopens it; if a moment there is silent, look for why the existing sound does not play before replacing it.

### Lobby reuse and review boundary (2026-11-06)

The user first authorized reusing existing game sounds, then replaced several review clips and explicitly
approved adding the revised selection, with the scrap choice delegated. The approved source list and current
implementation are in `Assets/Sounds/LobbyReview/README.md`. New, unfamiliar future candidates still need
local listening review before integration; copying a file alone is not approval.

- Original ChestBanish was missing only in Lobby. Restore the existing asset, not a replacement voice.
  Its Lobby-only source is `Assets/Sounds/Lobby/ChestBanish.model.json`, mounted directly under Sounds
  by `lobby.project.json`; the manifest/raw original are beside it. It preserves the verified Game asset,
  Volume 0.9 and base rate 1, with UI routing. The Game original remains Studio-owned and unchanged.
- Compare actual source hashes before deciding that a candidate needs uploading. Quest-ready reuses the
  existing QuestBegin. The first loadout candidate reused BarrierCollect, but the user's revised selection
  now uses `sfx_sounds_pause7_out.wav` as LoadoutApplied. BarrierCollect/pickups stay unchanged.
- Seven approved cues live in `Assets/Sounds/Lobby/Feedback.model.json`, mounted only in Lobby as
  `ReplicatedStorage.Sounds.Lobby`: AchievementClaimed, InvitationReceived, GiftReceived, LoadoutApplied,
  RerollConfirmed, ActionFailed and StashScrap. Their raw files, IDs, source hashes and per-instance volumes
  are in that folder's manifest; its loudness report uses the same measure as the shared bank. Do not add
  these assets to the Game place's preload. All templates/voices route to UI, at base rate 1, without loops.
- The user chose coin cluster 5 for invitation arrival, fanfare 1 for confirmed gifts, pause 7 in for
  confirmed rerolls and pause 7 out for loadout confirmation. The retained Shiny_object/error3 files cover
  achievement claims and generic lobby failures. Scrap uses single-shot 1 from the four approved options:
  a 139 ms hit with lower/mid body, at the confirmed stack crunch. Codex banishing keeps original ChestBanish.
- Loadout feedback follows a matching targeted LoadoutsCore.OnChanged after a local request. Full snapshot
  syncs carry nil and stay silent; hidden/closed Codex and replies older than five seconds do not play.
  No timer or per-frame scan is needed. A switch's active-slot echo and following snapshot play once.
- Generic lobby refusals and the kicked-from-run notice now use the approved ActionFailed; the originating
  screens share that name/gain so uiSound coalesces the notice with the local refusal. Skill-tree refusals
  and kick arming keep original BuyRefuse; SkillTreeUI passes it as the notice's optional sound override.
  Keep normal party departure's MenuOut. NotificationUI gates both display and sound during Ascension.
  AchievementClaimed overrides only that confirmed claim's generic toast accent, preserving payout audio.
- Reroll confirmation is part of the authoritative update: DailyQuestsUpdated includes the rerolled tab
  (Daily/Weekly, empty normally), and DailyDealsLoaded includes isRerolled. Only successful manual rerolls
  set these fields. Client handlers forward them on existing signals; visible matching UI refreshes then
  plays RerollConfirmed. Initial load, progress/reset sync, canceled payment and other tabs stay silent.
  Both Blink networks must be regenerated together after changing those payloads.
- **A UI cue never borrows a weapon's cue.** The shop box carousel's step whoosh played `BootsMomentum`, so the Boots
  round (2026-11-10) swapped it for Nova Whiplash too and the user heard the shop change. It is now `ShopBoxSwitch`
  here: the old twig whoosh's upload, Volume and speed unchanged (`Revisions/Momentum-v1`), so it plays as before.
- Seven approved assets were uploaded to group 35115431 and passed Roblox moderation and controlled Studio
  preload/playback checks. Prior review metadata is archived under `Revisions/Lobby-review-v1`. Keep the
  protected win-box voices, soundtrack, shared-bank gains and intentional slide silence.

## 4. Timing comes from the action, not the button

- Pin down which event the user means before wiring. "Health / shield increase" meant the **max** health /
  max shield going up from an upgrade, item or trait (`PassivesCore.OnPassiveStatChanged`), not regen,
  lifesteal or shield recharge (`Healed` / `ShieldHealed`, every 0.5 s). Those stay silent.

- Play on the actual visual/authoritative moment: jaw snap, fired shell, stuck shell, ground contact,
  dome raise, teleport shockwave, recall, collection arrival or confirmed claim result.
- Ability callbacks run on **both StartAbility and StopAbility**. Check the corresponding active flag before
  playing an activation cue. A release cue belongs in its release branch. Do not double a cast on stop.
- Shield Charge and Mortar Detonator accept a second press. Repress must not play another initial launch or
  arming cue. Keep the per-weapon guard and clear it on stop/removal.
- Gate sounds behind a valid action/model/root. A missing target or a rejected reward claim must stay silent.
- Snapshot shell payload at spawn: a heavy shell can land after its buff ends. Preserve the original launch
  and impact and add the heavy payload's intended impact weight.
- Mortar sky shells start 200 studs overhead, beyond the 150-stud world-cue range. Their incoming warning
  plays over the landing site, not at an inaudible spawn position.
- Aura ultimate start/release must have a fast attack. The rejected slow power-on swell lagged behind the
  immediate reaction. Current force hits begin promptly and decay in a fraction of a second.
- Long source files may have silence or windup. Author a PlaybackRegion to align the actual hit rather than
  delaying the action, and measure the selected region. Do not alter the raw WAV just to trim it.
- **Measure every take's onset, not only the first.** Takes of one family are not cut alike: Pixel Combat `Small
  Flare` 001 hits at 3 ms, but 002-006 swell quietly (about -22 dB under the peak) for 130-145 ms first. Rolled one
  per step, five plays in six came late, and the user heard "some steps" trigger after the effect. Report each take's
  time to -10 dB under its own peak (5 ms RMS window); takes of one cue should land within ~25 ms of each other. A
  quiet swell is not silence, so start the region at the last point still 24 dB under the peak, a few ms before the
  hit, not at the hit itself (a cut into loud material clicks). The steps' takes 2-6 (and the echo's, same files) now
  start at 0.112-0.133 s and reach -10 dB in 7-23 ms (2026-11-11). A region writes to the manifest
  (`playbackRegion: [start, end]`) and to the model Sound (`PlaybackRegionsEnabled` plus `PlaybackRegion`), and its
  end stays the file's end; SoundsCore clones each take with its region, so a take's region needs no code.

`RevolverClient` owns Death Line's charge and initial shot sound. The charge follows the visual clock.
The initial shot is non-looped and ends well before the rectangle; its fade-out is baked into the
combined file now, so it carries no `FadeOutSeconds`. `fadeOutSeconds` / the `FadeOutSeconds` attribute are currently
implemented by this owned shot only. Do not add that field to an ordinary pooled cue and assume its caller
will fade it. `balance.py` enforces this restriction and includes that envelope when measuring.

On cancellation, recast, death, missing root, weapon removal, normal completion or an error, destroy the
owned sound/anchor. Check cancellation again after yields so an old task cannot write to destroyed parts or
create late audio after a replacement cast. Pause/resume owned audio with the entity-scaled visual time.

### Ground slide: intentionally silent (2026-10-31)

**Final user decision: "Leave it silent."** Slide audio is intentionally absent. The slide voice logic and
sound enum entry were removed, and there is no active template or manifest entry. Do not resume the search,
buy a clip or restore any candidate unless the user explicitly reopens slide audio. The review history below
records what failed; it is not unfinished work. Slide movement/physics are unchanged.

**The first crop was rejected:** matching two endpoint sample values and seeing DidLoop fire did not make the
recording sound connected. A real loop must flow from its end into its beginning without an audible reset,
gap, changing noise texture or recurring attack/decay. Do not call a repeating one-shot seamless.

**The custom crossfade was also rejected.** The user explicitly wants an existing, clearly authored loop from
the library, not a reworked one-shot. Do not crop, crossfade, reverse, stretch or otherwise edit a recording to
force this sound into a loop. A successful playback test is not permission to repeat the same rejected choice.

**The rock-door loop was rejected too:** it sounds like an engine or stone drill. The floor is **grass/dirt**.
The slide needs soft dry ground friction/rustling, without a sustained mechanical/sub-bass grind. An authored
loop is necessary but does not excuse the wrong material. Do not reuse either rock-door variant, machinery,
vehicle loops, a running-footstep cadence or bird/weather ambience as if it were grass sliding.

There is **no active SlideLoop template**: the rejected stone voice has been removed from the bank
and manifest, and the controller no longer creates a slide sound.
Already-running clients retain their cloned voice until a character respawn or permitted playtest restart.
The three rejected versions and metadata are retained in `Revisions/Slide-loop-v1`, `Slide-loop-v2` and
`Slide-loop-v3`; the custom preparation script is archived in v2. An archive is not an approved fallback.

The current library search found dirt scuffs and grass/rustle one-shots, but no suitable authored grass/dirt
slide loop was verified, including archive filenames and sampler-loop metadata in 1,041 material WAVs.
The user authorized an external search, then chose silence. `Assets/Sounds/SlideLoopSearch.md` retains the
candidate history; no clip was purchased or installed from that search.

If the user reopens this later, a loop needs sustained-body/seam review, not just a valid ID or a promising filename.
Source hash, loudness, build and controlled playback evidence is in `slide-loop-verification.json`. Check
several wraps at actual playback rates, including envelope and texture. Neither a filename, a small sample
jump nor DidLoop alone proves perceptual continuity. Human listening remains the final check.

## 5. Choose, import and mix reproducibly

1. Inspect the owning code and existing sound before choosing a candidate. Read all basic attacks and four
   abilities, including impact/release events and empowered hits. Sentry currently has no playable data/kit;
   do not invent triggers for an empty placeholder module.
2. Search `/mnt/HDD/Assets/Sounds`. Copy unchanged WAVs into the project's `Assets/Sounds` subfolders. The
   user can review those files; do not post or upload them into chat as a listening deliverable. Stock sounds
   are the default here; generated audio is not required.
3. If in-game playback needs a Roblox asset, use the authorized Tripwire audio-upload workflow
   (`upload_asset`, type Audio). Current uploads belong to experience group 35115431. A local WAV alone is not
   playable in Roblox. Retain upload IDs in the manifest. Do not re-upload a file when an existing suitable
   asset can be reused with settings. A new upload can sit in moderation "Reviewing" and stay silent until
   `get_asset` reports Approved; say so if the user tests before then.
4. Before replacing an added cue, retain the prior raw file and manifest entry under `Assets/Sounds/Revisions`.
   Keep inactive alternatives out of the active bank and preload. They are review history, not fallback picks.
5. Update the manifest and model together. Preserve the SoundGroup reference, authored Volume,
   PlaybackSpeed, PlaybackRegion and LoopRegion. Reset obsolete loop/region overrides when returning to a
   simple one-shot. Add a name to `ESoundsNames` only for a new cue; `ESoundsIds` is derived from the names.
6. Give the manifest entry its `soundGroup` (UI if it only plays through `PlayUISound`, else Effects) and,
   when its role is not the default, a `targetBodyDb` from the role table in section 3. `balance.py`
   targets are before the distance loss: -11 ordinary (the default), -14 frequent (names in its `FREQUENT`
   set), -17 echo, -9.5 to -7 strong, -3 the Death Line shot. A UI personal reward such as HealthGain is
   set by ear with `fixedVolume`, which `balance.py` never changes.
7. Run `python3 Assets/Sounds/balance.py` to inspect, then `--apply` to write template volumes and reports.
   It needs FFmpeg and numpy, includes playback rate/region and the owned shot fade, and does not rewrite
   source audio. Delete the `__pycache__` it leaves when importing it from another script.
8. Original sounds outside the bank (`ReplicatedStorage.Sounds.*`, `.UI.*`) are Studio-only, not Rojo. Their
   source files are in `~/Documents` and `~/Documents/LastWave/Sounds` under the same names; confirm a match by
   duration against `source-inventory.json` / `mix-reference-measurements.json` before measuring. The Tripwire
   key cannot download assets (`download_asset` lacks the scope) and the public asset endpoint refuses group
   audio, so those local files are the only source. Change their Volume with Tripwire `mass_set_property`
   in **both** the Game and the Lobby Studio wherever the sound exists, record old and new values in
   `volume-audit.json`, and tell the user to save both places. A call-site scale in code (such as
   `DEATH_SOUND_VOLUME_SCALE`) is part of the level.
9. For a running client, existing cached pools retain their cloned settings; restart a permitted test or
   rebuild its pool before judging a change. Compare in the game against existing weapon, pickup and UI cues.
   Inspect both a solo event and a burst. Listen for body, transient, masking, cadence and fatigue.

Tripwire in this repo: its tools can appear as deferred `mcp__tripwire__*` tools (load them with ToolSearch;
`upload_asset` and `get_asset` worked on 2026-11-09). When they are absent, the daemon still runs at `http://127.0.0.1:44331/mcp` (streamable HTTP, needs an
`Mcp-Session-Id` from `initialize`, sessions expire and return 404). `list_studios` shows the open Studios;
`set_active_studio` picks one by instance-id prefix (place 137835287157016 is the Game, 127928217434499 the
Lobby). Switch it back to whatever was active when done. `get_instance_properties` does not return Sound
properties, and `run_luau` runs against the configured TestX place, not the game.

`Volume` is an amplitude multiplier, not a loudness unit. Playback gain also depends on the SoundGroup,
call-site scale and spatial attenuation. An AudioAnalyzer probe is an additional comparison metric; its
unweighted sampled RMS is not interchangeable with the offline in-game dB metric. Numeric matching and
file names cannot certify that something is non-goofy, satisfying or equally loud to a listener.

All game Sound instances need a group: Effects for world/combat, UI for menus/counters/announcements,
Music for the soundtrack. Shared cues may be routed to UI at a local HUD call site. Templates must also be
assigned; do not rely solely on a runtime helper to fix ungrouped sources. Both project files give the three
SoundGroups stable `$id` values; model `Rojo_Target_SoundGroup` attributes persist their references through
Rojo. Inspect a built place as well as the live instance. Leave editor plugin preview sounds alone.

## 6. Playback, performance and positive feedback

- Use `SoundsCore.PlayWorldCue` / `PlayWorldCueOnEntity` for the new detached positional one-shots. It lazily
  caches eight voices per cue, with a Terrain Attachment for each voice, linear rolloff (8 to 150 studs), and
  a 35 ms coalescing gap for identical new cues. It has no per-frame scan or cleanup timer per one-shot. A cue
  with alternate takes gets at least two voices per take and rolls one take per play (section 3).
- Keep the original entity and explosion pools where their cadence is part of the sound design. The new
  coalescing gap must not erase Salvo's original overlapping shots. The gap also drops every repeat of a NEW layer
  fired on one frame: a Salvo's six flares through PlayWorldCue played once (2026-11-12). Queue those as a run
  (section 3, "Mortar Hat").
- Fire-and-forget Sounds use cycling arrays. `Sound:Play()` restarts an occupied voice; increase a pool only
  when testing shows a genuine tail cutoff. Do not add an ObjectPooler return task to every sound. Owned,
  rare charge/shot sounds are bounded by their presentation's lifetime and clean up explicitly.
- Set `PlayOnRemove = false` on active voices, including character/entity clones. The original Jump template has it enabled. Keep template flags for the UI path that intentionally plays on removal; do not turn it off globally in `Clone`. Destroying or cancelling an active voice must not trigger playback.
- `uiSound.luau` caches templates. ScoreTick, TicketTick, StardustTick, StyleLine and StyleScore reuse four SoundService voices each;
  other UI cues use the established one-off path. Its name debounce is 30 ms.
- The first 49 ms menu-like ScoreTick candidate was inaudible during review; it was replaced with a 131 ms coin blip. A short file, a valid ID and a nonzero Volume do not establish a readable tick.
- Final stats play for the local screen, not once per visible player. Score ticks have a 75 ms minimum gap;
  ticket/stardust accents share a 140 ms cadence and alternate. Closing the screen stops new ticks, and
  reopening resets chains. Do not queue a backlog to play after a counter or panel has finished.
- `pitchChain.luau` raises consecutive reward/XP arrivals by 0.01 playback-speed steps, caps at 1.14 and resets
  after a 0.45 s gap. Scores, tickets, stardust and XP have independent chains. Multiply the template's base
  rate; reset on replay. This subtle positive-feedback climb is appropriate for pickups/counters, not a
  reason to pitch combat ultimates higher.
- Pickups batch same-frame arrivals. Anime Zombie Survival supplied the subtle coin-chain logic;
  BeACastleLord supplied batching/pooling ideas. Their actual audio files were not copied into this game.
- Lobby claim sounds play after server success, not on an unconfirmed click. Music and unrelated gameplay
  should retain their settings and behavior during an audio pass.

### Style meter: its own cues (2026-11-12)

The style meter (UI.md, "the style meter") first shipped with bank placeholders: `ScoreTick` per line,
`ScoreCategory` per headline, and per rank up `ChestJump` plus the win box's chest landing and chord for a matching
rarity. The user played it and rejected the chest voices: "the sounds should not really be the same as the winboxui
because that makes the actual things that come out of the chest have less value". **A reward screen's voice is
reserved for that reward.** The rank up still borrows the box reveal's screen hit, only the look.

Seven new cues, all Pixel Combat families no weapon uses, in `Assets/Sounds/Style/` (UI group, uploaded and Approved
2026-11-12), chosen by envelope (every one reaches -10 dB under its peak within 40 ms) and played through `uiSound`:

| Cue | Source (Pixel Combat, take 001) | When | Target |
| --- | --- | --- | --- |
| StyleLine | `FGHTImpt_HIT-Strong Smack` | a move takes a feed line (`pitchChain`); a repeat at 0.6 | -14, frequent (pooled 4) |
| StyleScore | `DSGNTonl_USABLE-Retro Zap` | a "+points" lands in the score (`pitchChain`), at 0.7 | -15, frequent (pooled 4) |
| StyleBig | `DSGNMisc_SKILL IMPACT-Critical Strike` | a headline move takes a line | -11 |
| StyleRankUp | `DSGNSynth_BUFF-Stats Up` | every rank up, 0.85x at D rising 0.06 a rank | -10 |
| StyleRankHigh | `DSGNTonl_SKILL IMPACT-Energetic Impact` | with StyleRankUp from S up | -12 |
| StyleRankTop | `DSGNMisc_SKILL IMPACT-Dramatic Finish` | with both at SSS | -9 |
| StyleRankDown | `MAGSpel_CAST-Teleport Downer` | a rank drop (was silent, then `MenuOut`) | -15 |

A fighting-game smack says "style" where a coin says "money"; the score tick is tonal, not a coin, so the run's
real coins and tickets keep their meaning. **Nothing here has been heard.** If a round is wanted, the same families
hold five more takes each, and the fit to test first is the frequent pair: a fight sends several lines and landings a
second, so they must stay under EnemyHit.

## 7. Verify the thing that changed

- Run the repository's StyLua and Selene checks; compare Selene with the before snapshot. Compile changed
  large modules with Lune's Luau compiler as well. Do not reformat unrelated work to hide an existing failure.
- Build both places. Verify serialized asset IDs, actual SoundGroup refs, Volume, PlaybackSpeed and regions. A
  binary `.rbxl` compresses its strings, so grep a `.rbxlx` build for ids.
  Local Lune reflection may not expose legacy SoundId: current builds serialize AudioContent; inspect the
  XML Content URI for that property rather than claiming the build is broken or changing working assets.
- In Studio check asset load success, not just the ID. Verify the template **and** pooled clone gains/groups.
  Check start, stop, repeat press, missing model, buff expiry, cancellation and cleanup where relevant.
- A temporary client probe belongs in StarterPlayerScripts. Tripwire's start-playtest ACK precedes F5 cloning:
  wait for a unique client BEGIN log before deleting the edit-mode probe, then read its result. Deleting it
  immediately after the ACK can prevent it from ever running. Remove disposable objects and end your test.
- Use the project's actual StarterPlayer Network and PlayerScripts controller paths; a second require can
  create another controller/network copy. Capturing a temporary module copy's listener registrations can
  exercise the actual presentation closures without replacing the live listeners. Restore all wrappers.
- LoadStringEnabled is disabled here. Do not enable it merely to run an audio probe. Do not use screenshots,
  desktop control, or reconnect/restart Rojo as a substitute for reading the live source and output.
- A probe that wraps `SoundsCore.PlayWorldCue` and `PlayWorldCueOnEntity` logs an entity cue twice: OnEntity calls
  PlayWorldCue through the module table. Wrap PlayWorldCue alone, or the log reads as a double play.
- Keep probes narrow. Use `os.clock()` for durations, not a guessed frame rate; this Studio can run well above
  60 Hz. Do not walk the whole DataModel every Heartbeat. Do not change saved data for a presentation test.
- Preserve a user's running playtest unless restarting has been authorized. A stopped test's heartbeat flag
  can lag; distinguish the runner/session from stale metadata. Say when a probe was running during review.
- Report exactly what passed: source checks, builds, controlled presentation playback, or full combat/mix
  listening. Human approval of timbre is separate from a passed numerical/probe check.

### Lessons from the Death Line release (2026-11-09)

- **Check the spectrum before trusting "weight".** The rejected shot was 97% energy under 150 Hz: it measured loud and
  felt heavy, but had nothing in the midrange to say what it was. A release that must read as a ray needs a
  midrange layer (the Mecha beams are 55-70% between 150 Hz and 2 kHz) over the low hit.
- **Render candidates as the combination they would ship as**, each layer cropped, sped and levelled by the same
  body metric, and write every preview with ONE shared gain. Peak-limiting each preview on its own made the current
  shot read 3 dB louder than the candidates, which is a false comparison.
- **A user-asked composite is a new authored file, built by a script that stays beside it**
  (`Review/DeathRay/make_release.py`): its sources unchanged in `Review/DeathRay/sources`, the old shot in
  `Revisions/`, the fade baked in (so no `FadeOutSeconds`), peak at -1 dBFS and the level left to `balance.py`.
  Copying unchanged WAVs is still the rule for everything else.
- A disabled `PlaybackRegion` in `Feedback.model.json` is written `[0, 0]` with `PlaybackRegionsEnabled: false`.
- A fresh audio upload stays in moderation ("Reviewing") and is silent in game until `get_asset` says Approved.

Use `Assets/Sounds/rules-audit.json` for the current per-cue review decisions, `sound-rules-verification.json`
for this pass's checks, and the manifest as the source of current values. Older reports document their own
revision; they do not override newer feedback. If a choice is rejected, retain the old file, record why it
failed, and change the rule/selection at its owner so the next session does not repeat the same experiment.

## 8. Kill All The Monsters

### This repo's bank and review pipeline

- **The guns, 2026-11-29**: only the four starters have sounds (Pistol `Starter`, Double Barrel `TerminatorGun`
  and `TerminatorGunPump`, Assault Rifle `StarterRifle`, the minigun's `StarterMinigun` sets). The nine paid guns have no
  `Sound` in their data and fire silently until their round: the user asked for no starter's sound to stand in
  for another gun, and for the old place's library sets to go (Bolt, Explosion, Launcher, Magnum, Minigun, Pistol,
  Pump, ReloadIn, ReloadOut, Rifle, Shotgun, SMG, Sniper: out of `Sounds.txt`). `StarterSniper` is still in the
  bank and nothing plays it. A round for a gun is judged on a film of it working: `tools/ree/viewmodel.sh` and
  `bodypose.sh` now move each gun's slide, bolt, pump or break on every shot, and the pump and the break land
  their far end 0.32 s after it (`gunAction.MOTIONS`, the cycle sound's delay).

- **The bank** is `tools/sounds/Sounds.txt`, one Sound a line (`path|SoundId|Volume|PlaybackSpeed|bus|flags`, flags
  `Looped`, `PlayOnRemove`, `RollOff=<mode>`, `Min=`, `Max=`), built by `lune run tools/sounds/build.luau "$PWD"` into
  `sounds/Sounds.rbxmx` (Rojo's `ReplicatedStorage.Sounds`). A folder of Sounds is a bag of takes and `SoundsCore`
  rolls one per play. The file is not sorted: add lines without reordering it (a sort rewrites 1,100 lines).
- **Uploads** go through `python3 tools/sounds/upload.py <files>` as group 34796361 (ids in
  `Assets/sounds/asset_ids.json`, keyed by file stem, so a stem must be unique). Every upload starts in moderation
  "Reviewing" and is silent until Approved. Tripwire is retired: check from a playtest's Client with
  `ContentProvider:PreloadAsync` over the bag's Sounds, its callback giving each id's status (`Success` = playable; the
  Dice Cup's 39 passed minutes after upload). An uploaded audio asset cannot take a new
  version (Open Cloud: "Updating Audio is not supported yet"): a replaced file ships under a new file name.
- **Before a round is offered and before an upload**, `python3 tools/sounds/late_swell.py <folder>` lists every take
  that comes back after dying away (a cut layer's next event: the Lich class's section).
- **Reviews** live in `Assets/sounds/Review/<Name>/`: `make_roundN.py`, `roundN/`, a README with the user's words
  and picks, and a `ship_picks.py` that copies the picks to `Assets/sounds/<Group>/`, writes `shipped.json` and the
  bank lines. The levels and shared gain come from `Review/Pistol/levels.py` (the body metric of section 3). This
  game's previews use **one shared gain of -8 dB**, and its in-game targets sit **2 dB under the section 3 table**
  (`Review/Enemies/ship_picks.py MIX_SHIFT_DB`): pistol shot -17, enemy hit -18 (-16 until the fight's mix pass),
  kill -13, overkill -10.5, nuke -5. A gun's shot is capped further by its held trigger ("The fight's mix" below).
- **Volume** puts the shipped file's body at its in-game target: `Volume = 10 ^ ((target - body) / 20)`, body
  measured on the file as shipped. A pack's authored parts (a loop, its start, its end) keep their balance: one gain
  for all three, set by the loop.
- **A later round loads the earlier one's helpers by path** (`importlib.util.spec_from_file_location`) and carries
  its letters on (round 2's first fire is E), so "Fire H" names one candidate across rounds. Adding an option to a
  shared helper must leave the earlier round's files byte-identical.
- **Every scene plays every pick made so far**, and a pick's challenger from a new pack sits beside it in its folder
  (the pick first), so a later round is judged in the fight as it will ship.
- **Name a file by what it is, not by its candidate**: a voice family's five moments all carry the family's name, and
  written as `<Family>.wav` they overwrote each other (TRex round 3 kept only the death cry). One file per moment.
- **A cue that builds into its beat ships with its lead.** The ship script bakes each pick again from its round's
  definition (deterministic, the file as heard), which returns how long it plays before its beat; the caller starts it
  that much early (`Client/Utils/trexSounds.Lead`). A bag shares one lead, so its takes are padded at the start to the
  longest (`Review/TRex/ship_picks.py`).
- **Packs the user buys mid-review land in `~/Downloads/sounds`**: look there at the start of every round, copy them into
  the library (zip or rar beside the unpacked folder) and say which candidates use them.
- **A new thing's sounds never borrow a source another cue already ships**, a sweetener, sub or sparkle layer
  included: the user knows the bank by ear, and a familiar layer makes a new weapon sound like a UI pop or another
  system ("you're reusing some sounds we are already using", the Spatula, below). A `shipped.json` does not name its
  sources, so check each source's file name (or, for a file holding several takes, its folder's) against every
  other review's scripts and READMEs before offering it: `Review/Spatula/make_round2.py`'s `fresh` does it and
  stops the build on a match (load it by path, as a later round loads its helpers). It errs safe: a name another
  review only offered is refused too. Start from families no review has opened; the Spatula's survey found JSE's
  designed melee hits and recorded metal impacts, Forge & Fantasy's swings and several Sonniss GDC samplers untouched
  (`grep -rl "<pack or folder>" Assets/sounds/Review --include=*.py --include=*.md` lists who used a family). Already
  shipped across many cues, so never a new thing's layer: Gamemaster's `collect_item_sparkle_pop`, ESM's
  `Designed_Bass_Hits`, Forge & Fantasy's `Impact_Powerful` and `Impact_Juicy`, FilmCow's `body fall`, Gamemaster's
  `punch_head_weapon_bat_impact` (the enemy hit), Plasma Core, ESM Fantasy, Gamemaster's `Magic_Spells`, and the Lego
  pack of the debris bricks. A layer the user picks anyway ships as picked; say so when handing over.
- **Rounds built at the same time reach for the same unused families**, and `fresh` only sees what another round has
  already written. On 2026-12-03 the Laser Cannon, the Lightning Staff and the Poison Flask, built side by side, each
  took Gamemaster's blaster boom zaps or its cooking sizzles. Before choosing sources, `ListAgents` and tell the busy
  sessions which families a round claims; a split agreed by word is written into the round's `fresh`
  (`Review/LaserCannon/make_round1.py`'s `RELEASED_BY`).
- **A shipped move heard on its video plays the bank, not a review.** `Sounds.txt` holds the levels the game plays
  after the fight's mix; a review's `shipped.json` is what was baked before it (the T-Rex's one-offs 1-2 dB under).
  `Assets/effects/trex/mix_sounds.py` lays every sound a ror preview logged as SoundsCore plays it: a 3D one by its
  RollOff from the camera with an equal-power pan, a pooled one (guns, hits, kills, coins) unpanned, fading linearly
  to nothing at 150 studs from the camera, and dropped when the same cue played under 35 ms before (`SoundsCore`'s
  `POOLED_MAX_DIST`, `MERGE_SECONDS`). It brings the mix's peak to -1 dB unless given `--gain` ("A video's level is the
  game's level" below: videos that are compared take one gain). Decode a take in its own channel count: ffmpeg's mono-to-stereo upmix halves the
  power, which put every pooled mono take 3 dB low. How a preview logs them is VFX.md 25, "A clip to show".

### A video's level is the game's level (2026-11-28)

The T-Rex's execution sounds were picked over four rounds of videos and then, in the game: "The sounds don't have the
volume nowhere near on how they sound in the video you sent me, for example I didn't even hear the cloth movements."
The wiring was right (every cue at its bank Volume, inside its Min, no muffle). The videos were not the game. Before
a round's videos go out, and again before a shipped sound is handed over:

1. **One gain for every video of the round.** `mix_sounds.py` brings a mix's peak to -1 dB unless told otherwise, so a
   quiet scene comes up and a loud one goes down: the wait's video was +7.7 dB and each ending's -8.3, and the wait
   played 16 dB quieter against the scene in the game than it had been picked at. Pass `--gain <dB>`, the same value
   for every video that will be compared (the loudest one's, so nothing clips), and say it in the report. The script
   prints the gain it used either way: read it.
2. **The video plays what the game keeps playing under the scene.** `EnemiesController` gives a body the crowd's
   idle groan every few seconds, a boss in its own scene included: four over the wait and two over the scene, each
   10-18 dB over the scene's quiet cues, and in no video. A scene with a voice of its own holds it
   (`EnemiesController.Hush`); for anything else that plays on (the music, the crowd, a held trigger), log it in the
   preview or lay a bed under the video.
3. **Nothing ships under the floor of what it plays beside.** By the engine's own measure (`PlaybackLoudness`, the
   clip before Volume, times Volume) a T-Rex step is about 400 and its quietest fight cues (the jaws drawn open, the
   leg lifted, the hunt) 90-110. The cloth at 35-75, the grab at 36, the fuse at 40 and a drip at 45 were not heard.
   Level a small cue against the quietest cue the user has already accepted in that fight, not against the scene's
   loudest.
4. **Measure the game, then hand it over.** `tools/sounds/studio-levels-probe.client.luau` (its header says how it
   is run and removed) prints each cue as the client plays it: Volume, that loudness, its distance over its Min,
   its bus's Volume and muffle. Run the scene once with it after wiring: a cue missing from its lines did not
   play, one past reach 1 is turned down by distance, one far under its neighbours will not be heard. In a playtest
   wait about 55 s before bringing a boss (sooner, it arrived on the server and never on the client), and stop the
   rounds and clear the crowd first (Animations.md section 19).
5. **A level is a line, not an upload**: Volume in `tools/sounds/Sounds.txt`, then `tools/sounds/build.luau`. Say so
   when handing over, so "louder" and "quieter" are asked for freely. The settings' SOUND EFFECTS slider (0.5 by
   default in the test) turns every world cue alike and is not why one is missing.

### Where a one-shot is heard from (2026-11-22)

The listener is the camera, so a 3D one-shot pans with every turn of it. A cue played at a position copied once
(`root.Position`, `CurrentCamera.CFrame.Position`) stays at that point while the clip rings: the body walks off it and
the camera turns away from it, and it slides into one ear. "At the camera" is the worst of these: the upgrade's
level-up was placed there for the taker and was heard "going to a left - right ear" as soon as they moved. Pick one of
three by what the sound belongs to:

- **A body's cue rides the body**: `SoundsCore.PlayNamedOnPart(group, name, part)` on the HumanoidRootPart (an arm
  for a throw), for the player's own body and a teammate's alike. The level-up, the Gold pack, the ability casts
  (decoy throw, foam spray, orbital call). With the default Min (10) the taker hears it from the camera 12.5 studs
  behind at about 2 dB under its preview; a Min past that (the Human kit's 50) keeps the preview's level.
- **A squad-wide moment is flat**: `SoundsCore.PlayFlatNamed(group, name)`, no position at all, the same in both ears
  for everybody and still on its bus (a muffle takes it). The nuke, a heal for everybody. Never "at the camera".
- **A cue that happens at a place stays there**: `PlayWorldNamed` at that place for what does not move or rings
  shorter than anything could move: an enemy's cries and blows, impacts, a telegraph's blow, the decoy's squeak and pop
  on the doll, foam setting on a body, the beam's foot, a placed defense.

Pooled cues (`PlayPooled`, guns, coins, kill hits) already play flat in SoundService and only fade with distance, so
they never pan. Before shipping a new 3D cue, ask who it belongs to, not where it starts.

### Nothing sounds on load (2026-11-28)

Pressing Play on the lobby played four cues under the loading screen, every time: the back gun's holster knock, two
equipment cloth rustles, and a Gem tick with the purchase's `RevealLegendary` ("the sound when a spin lands"). None was
a mistake in a cue. Each was a cue tied to a change that read the player's first state as a change. Two shapes, and the
rule for each:

- **A sound on a derived value must not fire on the value's first read.** A screen is built at startup, hidden, and
  its effects run once as they are made. A stamp that starts at `-math.huge` ("never") reads as long finished: Gems
  "paid at" minus infinity count as all landed, so the weapons screen's build played the last landing. Start the
  watcher from the value's resting state (`lastLanded = COUNT`) or skip the first read (`Parts.OnChange`), and keep
  one copy of such a watcher (`GlobalClient.UI.GemFlight`): the bug lived on in a hand copy after the shared one was
  fixed.
- **A cosmetic replicated per player sets its first word straight on.** A character is in before its profile loads,
  so what it wears (`Loadout.Worn`, `Equipment.Worn`) arrives after it and was played as putting it on. The client
  treats the first word it hears for a player as the joining state, set silently (`BackGunController`,
  `EquipmentWearController`), and the server sends that word on data load even when it is "nothing", or a player's
  first real change would be the silent one.

Check with a probe, not by ear: a `ReplicatedFirst` LocalScript that wraps every `SoundsCore.Play*` on the module table
and prints each call with `debug.traceback()` for the first 25 s of a playtest. A clean load prints no calls but the
hovers the mouse makes.

### The Human kit (2026-11-21, `Assets/sounds/Review/Abilities/`)

Four rounds for the Decoy, Foam Cannon and Orbital Cannon, 14 cues and 25 files shipped under `Sounds.Abilities`
(the README's "Shipped" table has every pick, level and caller).

- **Level a 3D cue for the distance it is heard from.** The kit shipped as Inverse rolloff from Min 8 (decoy, foam)
  and 30 (beam) and was heard "too low". This game's references lose nothing to distance: guns, hits and kills play
  pooled and flat from SoundService (one's own from the camera), the nuke flat. So the decoy 40 studs out
  played 16 dB under its preview, the foam on a body 25 studs out 13 dB, the beam at 60 studs 8 dB, and even the
  caster's own cues 4 dB (the camera sits 12.5 studs behind). Min now covers each ability's own reach (50 for the
  decoy and foam, 150 for the beam), so inside it a cue plays at its preview's level, and another player's ability
  across the map still fades.
- **Echo and poor recording sink a candidate whatever its material.** The Decoy's call (Gamemaster
  `squeaky_rubber_toy_cartoon`, FilmCow `rubber wobble`) was rejected: "they have some echo in it, they weren't
  recorded that good". Measure how long a candidate rings after its sound stops and its noise floor before offering
  it; the dry close-mic zapsplat foley packs replaced them.
- **A take that stands out in pitch spoils its bag.** The call's take 1 (a balloon squeak at 442 Hz) was "too acute"
  beside takes 2 and 3 (elastics at 180-220 Hz). Compare each take's dominant frequency and replace the outlier with
  the nearest in pitch from the same family.
- **A foley file often holds several events.** "The same sound at the final" in two sprays was the second squirt of
  the one layer they shared (zapsplat `frothy_squirt_squelch_short_dense`). Split a file into its events (gaps 40 dB
  down) before layering it whole, and cut a layer to the event wanted (`length_ms` in `make_round1.L`).
- **"A little bit" gets two amounts.** Asked for "a little bit of ice", round 3 rendered each ice layer light (9 dB
  under the head) and more (5 dB under): the user took more on the foam setting and light on the shatter and the
  crumble. It saved a round.
- **A pop has to be a bang.** Every round 2 pop (rubber band snaps over a cork and a small explosion) was rejected:
  "none of these sound like an explosion of a balloon, it should be bigger and stronger". Round 1's A (a cork pop's
  crack, `explosion_small_short_01` 3 dB under, an air hiss) shipped.
- **A weapon's end is low.** A power-down at 1-4 kHz "sounds like a toy, not like a real serious weapon". The pick is
  the beam pack's own loop end over Pixel Combat `Energy Dissipate` and a sub power-down.
- **A beam that burns for seconds needs an authored laser loop, and none of the libraries had one** (Mecha
  `LASER BEAM` files are 3.4 s one-shots that fade; force-field hums are not lasers: "none of these sound like a
  real laser / ray loop"). A web search found packs with start / loop / end beams (itch.io, AudioJungle); the user
  bought AbsintheMedia's Death Ray. Its loop plays on an Attachment that follows the beam's foot from the slam,
  its start with the slam, and it is destroyed with the end cue. Check a pack's loop with `sfx-inspect --loop`
  before offering it.
- **A charge that builds into a beat is cut under it.** The mark's rise is cut 80 ms after the beam lands, faded
  over 100 ms, so it never outlasts the second it fills.
- **A volley is heard once.** `SoundsCore`'s 35 ms merge still lets a nearer play through, so N bodies letting go on
  one frame can sound N times. Keep the first position in the loop and play once after it (the Foam Cannon's
  `Foamed` handler and `Step` in `AbilityController/Kinds/FoamCannon`).
- **An effect module plays the beats it draws** (`decoyFx`: a blow, the call, the pop), as section 3's Yo-Yo does.
  The decoy's first ping is on the landing, which the throw cue already carries, so the call starts from the second.

### The Gold pack (2026-11-21, `Assets/sounds/Review/GoldPack/`, round 1 unheard)

- **A cue over a stream it does not own carries only the ends.** The pack's coins land with the game's own coin
  sound, 24 to 40 times in 0.9 s with the chain climbing. The cue is a hit on the buy and a closing hit on the last
  landing (1.5 s, `CoinFlight.Shower.LAST`), and every preview that matters has the real coin takes placed on the
  shower's own schedule, one a frame, sped as the chain speeds them.
- **A named "coins payout" file is not a payout to the ear here**: the zapsplat `coins_payout` takes are 98% over
  6.5 kHz. The rattle is the shipped Bell, Thump and Clink.

### The upgrade's level-up on the body (2026-11-21, `Assets/sounds/Review/UpgradeBody/`, C Three Zaps shipped)

- **A coda after a cue that already celebrated**: the pick's own cue plays on the server's word and the body's show
  1.82 s later, once the screen has gone. Its candidates are previewed after the shipped pick (`_2_after_pick`) and
  sit at the Common pick's -9, under a personal reward's -7.
- **The pick counts the rings**: one rising zap a ring (three takes of Pixel Combat `Zap Up`, so no two match) and a
  crystal's low hit on the halo, the shortest of the five.
- **Wired before it had a take**: `UpgradePickController` called `Upgrades/LevelUp` from round 1, which `PlayWorldNamed`
  skips while the bank has no such node, so shipping the pick was a bank line and nothing else.

### Bullet impacts on the arena (2026-11-21, `Assets/sounds/Review/SurfaceImpacts/`, G Even and N Ice Shard shipped)

- **Count the maps' materials before building per-material cues.** Both maps are Plastic bricks, so one bag
  (`Impacts.Brick`) plays on every surface; the panes get their own. The `Sounds.Materials` bank is BeACastleLord's
  melee palette, played by nothing here.
- **"A combination of A and B" got three amounts** (B under A, even, A under B): the even one was picked.
- **The library's glass bullet hits are hiss** (25-63% over 6.5 kHz). A glass knock in their place was rejected for
  "other sounds, like ice breaking": round 3's ice shard hit over a bullet into ice (N) shipped, not the brighter
  full shatter.
- **A miss is heard where it lands** (the user's pick): Inverse from Min 60, the reach of a normal shot, so one's own
  misses play at the previewed level and a teammate's across the map fade.

### Casings on the floor (2026-11-22, `Assets/sounds/Review/Casings/`, E Brass Full Ring shipped)

- **A contact cut out of a rattle needs its whole ring.** Round 1's brass took each contact of a casing-bounce file up
  to where the next one began, 46-150 ms in, and was heard "cutted out at the final": the takes ended 26-51 dB under
  their peak. The pick keeps only contacts that ring out 40 dB before the next one starts (12 of 133), each to 45 dB
  down with a 25 ms fade, so every take ends 45-66 dB under.
- **One cue a bounce, as it is drawn.** A casing comes down about 0.4 s after its shot and once more 0.25 s later;
  `thrownPieces`' `Landed` callback plays a landing take on the first and a bag 6 dB lighter on the second.

### Debris bricks on the floor (2026-11-23, `Assets/sounds/Review/Debris/`, J Lego Drop Whole shipped)

- **A real toy brick is mostly click**: 44-77% of a dropped brick's energy sits over 6.5 kHz. The pick (E, then J)
  is Stormwave's Lego drops through a 6.5 kHz low-pass, chosen over the unfiltered recording (H) and over plastic,
  wood and designed-hit stand-ins with no toy brick in them (round 1).
- **A drop is a chain, so keep it whole.** A dropped brick bounces 10-150 ms apart, each contact starting while the
  last still sounds, so no single contact in these recordings dies on its own, and E's cut-out contacts were heard
  "cutted too early". Plot a take against its source before offering it (`round3/cuts.png`). J is each drop from its
  first hit to where it has died into the recording, with the fade after that point.
- **A take with its own rattle plays once.** A brick comes down twice about 0.2 s apart; with whole drops the second
  bounce is silent (`thrownPieces.BrickLanded`), unlike the casings' two contacts.

### The Skeleton T-Rex (2026-11-25, `Assets/sounds/Review/TRex/`, 37 cues shipped)

Nineteen rounds; the README has every pick in the user's words and the shipped table (cue, caller, lead). Round 12-13
added the intro's neck (`Hunt`, one file from `Intro.Hunt`) and held the roar to the chomp (`TRex_HallRoar`); round
19 voiced every fight move it made in silence (`BossController`'s `Tune.MOVE_SOUNDS`) and held the summon's short roar
to its jaws closing (`TRex_HeldRoarShort`). Round 20 (2026-11-28) shipped Hunt again as `TRex_HuntSettle`: its neck
grinds settle after each move instead of stopping with the neck (The Spider Queen, below).

- **A boss sounds real and deep, not arcade.** Every candidate built on Pixel Combat was "too arcadeish"; steps and
  stamps "should be deeper, something big is stepping". Deeper meant less above the body (a rock crash's crack made
  the stomp "too acute"), not more sub: a body (a colossus step, a stone giant's thump, a body falling) with the crash
  low-passed far under it.
- **Deeper is slower, not duller.** The spines slowed 0.8 and low-passed at 1.5-2.5 kHz were "underwater clips": 0-0.5%
  of their first 300 ms at 3-6.5 kHz, where the approved body cues keep 1.2-3.2% (the steps and stomp were slowed and
  never low-passed). Slow the cue, keep its air under the 6.5 kHz ceiling, and turn a bright layer down under a heavy
  body instead of filtering it; measure that share before offering a deeper take (`Review/TRex/make_round17.air`).
  Muffled suits only what is muffled in the world: the crack running under the floor took it (round 16 E).
- **A cue is as long as the motion it voices.** A whoosh layer holding two swings read as two tail swings; a 2.8 s
  file under a 0.55 s whip, a skid and a reassemble longer than their clips were all sent back. Read the clip
  (`Assets/models/Bosses/TRex/anim/trex_clips.py`) and envelope every layer of every take for a second event: a crack
  take was rejected twice for a dirt hit's second bounce and its debris layer's late pebbles.
- **The voice is one creature, picked as a family**, the full roar first: roar, short roar, idle, bite and death cry
  from one animal's recordings (Fusehive records each creature in every mood). And a voice needs its build: takes that
  reach their peak in 50-120 ms "start too fast like a snap"; pick by attack time, read from the first audible sound,
  and start the cue early (`trexSounds.Lead`) so the voice ARRIVES on its beat. The build never reaches back over a
  different motion: the summon's short roar, led 0.36 s, was heard "before the actual roar" while the head was still
  rearing; the rear takes its own sound (a breath in) and the roar starts with the jaws snapping open.
- **A death comes apart and lands**, not only a cry: the cry, a collapse (stone pieces dropping) and the fall.
- **A boss's warnings land silent**: it voices its own blows on its moves, and the generic slam would stack on them.
- **A new moment of a move starts on the cue it grew out of** (2026-11-25): the dive's dart (the crack shooting ahead
  of its target, VFX.md 40) plays the `Crack` it already had, throttled as the chase's steps are. A cue of its own
  waits for a listening round on its video (`preview_dodge.sh dive`), never wired unheard.

### A boss or giant creature: the order that saves rounds

Rounds 7-11 went to "the boss feels quiet, the steps have no weight". What the user took, in the order to offer it
next time:

1. **Judge on the boss from round 1.** The user asked for it ("I need to check them exactly how they go with the
   trex"): each candidate goes on the ror preview of the moves, not into an audio-only scene. The preview prints
   `CUE <name>` where the game plays a sound (`Assets/effects/trex/preview_trex.luau`), ree keeps the line and its time
   in `record/events.json`, and `Review/TRex/make_videos.py` lays each take there (its lead early) and muxes it on with
   ffmpeg. A new boss copies that: its preview's beats call `cue`, at the game's own timing.
2. **Time against the game's clock, not the clip's.** The intro slows for the roar (`BossesCore.IntroClock`), so the
   jaws stay open 2.62 s after the roar's beat: the shipped roar, sized to the clip, was gone by 2.15 s ("doesn't
   last the whole intro animation"). The preview runs the same clock now.
3. **Scale is one decision for the whole creature.** The user took the roar played 0.8 as fast (lower and longer
   together) and asked for the rest to follow: the short roar, idles, the bite's voice, the death cry and the snort 0.8,
   the steps 0.8, the stomp 0.9. Pick the speed once, on the roar, and offer every voice and body cue at it together.
   Check it by the hit's centre (`np.fft` over the first 200 ms): a bigger event lands lower than a smaller one; the
   stomp at 149 Hz over 109-131 Hz steps read smaller than a step.
4. **Size is the tail, not level or brightness.** Turned down, in order: harmonics of the low end for small speakers
   (a louder "just a bass"), short steps with a foot's contact. Taken: the step as it was, slowed, with pebbles shaken
   loose 0.12 s after the hit, 16 dB under (Gamemaster `rock_smashable_falling_debris`), and a dark reverb (round
   10's H; the stomp the same). This matches a web search on giants: slow the source, small secondary sounds after
   the big one ("rattling glass"), long tails, easy on the highs.
5. **A wet layer swells in under the hit.** A reverb set by its tail's level reached the hit's own level 0.1 s after
   it and was heard "two times". Ramp the impulse in over 150 ms and hold it 10 dB under the hit
   (`make_round10.swelling_reverb`).
6. **Level a cue with an added tail by its dry hit** (`ship_picks.py`'s third take field): the hit plays as loud as
   before and the tail comes on top, as previewed. Levelled by the whole file, the tail would turn the hit down.
7. **Clear the music for the set piece.** The Tension track plays at its peak on a boss wave; `MusicController.Duck`
   takes it to 20% from a second before the intro's stamp to after its chomp (`BossIntroController`).
8. **Reach the whole fight.** A boss's cues take Min = its longest reach plus the camera's distance behind the player
   (the T-Rex: 90 + 12.5, so 100), or the cue loses Min/d exactly where it is fought. Its Min 45 cost 3-7 dB at 60-90
   studs, and it lost to the guns even though each cue sat at its approved level ("The fight's mix" below).
9. **Find the silent stretches by measuring the clip, not by watching it.** The intro's hunt (3.35-6.29 s: the head
   rising, whipping to the camera, snapping back, the teeth shutting) had no sound and nobody had listed it. Turning
   speed of a bone against its parent, every frame of the pose list, names each move with its start, peak and end
   (`make_round12.neck_curve`: `intro.load()` and `trex_lib.fk_world`). The ror preview runs about 0.055 s behind
   the clip's markers. Do it for **every** clip before calling a boss's sound done, not only the one asked about
   ("if there is another time of dead silent that the trex is also moving ... make it have a sound"):
   `Review/TRex/make_round19.py silences` lists each clip's stretches where a bone turns over 40 deg/s while the cues
   sit under -45 dB, with the shipped bank and with a round's new cues. A move with no cue at all (the chained
   charge's turn) only shows up this way.
10. **A big voice lasts until the next one.** The roar held 1.9 s against jaws open 2.62 s and the chomp's voice at
    2.50 s: "falls short". Taken (round 12 E): the roar as picked to 0.4 s after its beat, the rest stretched 1.34
    times by `rubberband -3 -F` (R3, formants kept: the same voice and pitch, unlike slowing), so it holds to the next
    voice; a big hall under it (3.6 s decay, 60 ms pre-delay, 10 dB under the roar) and the stomp's earthquake rumble
    stretched under the hold (14 dB under). A sustained voice takes its wet 10 dB under, not a hit's swell: there is
    no second hit to hear twice.
11. **Small moves are quiet, and voiced by the creature's own material.** Round 12's neck (body whooshes, a rope
    creak 0.6 as fast, wood-block teeth clacks, a bright stone grind at 4.5 kHz) was "too cartoonish and doesn't go
    with the theme of the sounds, also they are too loud for a little movement", its fastest turn 3 dB under a step's
    peak. Taken (round 13 M), 13 dB under a step's peak: the boss's shipped slowed snort as the head rises, its idle
    growl low and short while it stares, and the stone creature's body grinding 0.6 as fast and under 1.8 kHz on each
    turn. For any small move, offer the bank's own breaths and growls and a low body texture first; no whoosh, rope or
    wood.
12. **Shape a texture by the move's speed, and level short layers by their peak.** A sustained texture times the
    bone's speed curve swells once per turn and is silent between (`make_round12.shaped`). Levelled by body, a 0.3 s
    whoosh came in 10 dB over the steps (its body is far under its peak): set short layers by their 10 ms peak.
13. **Ship one cue without touching the rest.** `ship_picks.py copy <Cue ...>` bakes only those cues and keeps the
    rest of `shipped.json`; a replaced cue gets a new file name (an audio asset takes no new version); then edit its
    line in `tools/sounds/Sounds.txt` by hand and run `tools/sounds/build.luau`. Never `ship_picks.py lines` now: it
    writes every T-Rex line back as baked and undoes the fight mix's rolloffs (Min 100, Max 1000) and its gains.
14. **A cue shipped after the mix pass takes the mix's offset of what it was judged against.** `ship_picks.py`
    prints Volume at the previewed level, but the mix raised most T-Rex lines (steps +3 dB, one-offs +1 to +2, the
    roar 0: `Review/Mix/README.md`). The hunt, judged 13 dB under the steps, ships at their +3 (0.383 -> 0.541); the
    held roar at the roar's 0.
15. **Before a cue is offered, check the game can start it there.** A cue voicing one outcome of a server decision
    starts no sooner than the client hears of it. The skid's panting was built from 0.55 s, but the server decides at
    SkidStop (0.6) whether a turn follows, from where the target stands then (`BossService.chainLine`), so a client
    playing it at 0.55 pants through every chained turn. Found after upload, it was cut to start at 0.70 and uploaded
    again under a new name (an audio asset takes no new version). For each new cue, read the server's phase code for
    the move: what decides that the motion happens, and when that reaches the client.
16. **Never end-fade a cue that ends on its loudest.** A breath in leading into a roar ends at its peak; `r9.end_faded`'s
    300 ms fade took its swell away twice (round 14's inhale, round 19's first SummonRear). Trim where the track falls
    55 dB under its peak instead (`ship_picks.trimmed`, `make_round19.cue_track`): each layer has its own fades.
17. **The preview plays every cue the game plays, where and when it plays it.** Recordings made before a scene printed
    `CUE` lines (the tail, the stomp) lay no sound at all, and a move no scene shows (the chained charge's turn) is
    missing from both the review and the silence audit. Add the scene (`preview_trex.luau`'s `Turn`), put each cue's
    `cue()` at BossController's time and under its conditions (no panting before a turn), re-render
    (`preview.sh <scene>`, seconds each), and check `record/events.json` lists every cue before laying sounds on it.
18. **A round's script builds from the file the round started from, never from the shipped bank.** Reading the
    source through `r7.shipped_heard()`, round 18 broke the moment its own pick (round 19's F) replaced the short roar
    in the bank. Load the source file by name (`make_round18.build`, `ship_picks.roar_short_f`).
19. **A cue of layers each levelled by its peak ships at its own track's level**: target None in `ship_picks.PICKS`
    (`moved`), so Volume only undoes the bake's normalising gain, then the mix offset of what it was judged against.

### A boss's scene with a player in it (2026-11-28, `Assets/sounds/Review/TRexExecution/`, 27 files shipped)

The T-Rex's hungry wait, kill and escape, four rounds. What cost rounds, in the user's words in its README:

- **Name every sound on the video.** "I don't know for what this sound is": from round 2 each video shows the cue's
  name and letter as it starts (`make_round2.captions`, drawtext per logged cue), and the report is a table of name,
  what it voices, when.
- **Everything heard is a candidate.** The scene's reused cues (the fight's whoosh for the toss, the downed kit's
  burst for the spit) and two fight cues added to fill silences drew "you added sounds without letting me choose
  them ... don't additions without revision". Offer each with versions, the game's own sound as one of them (the
  equip cloth and the stone landing were picked for the grab and the landings).
- **A sent-back sound returns in about four versions**, lettered on from the last round; video n plays each cue's
  n-th new version with every pick so far.
- **Leave sources at their own speed and brightness.** Round 1 slowed everything and put it under 5-6.5 kHz:
  crunches "recorded with a bad microphone", blasts "cheap", "none of these sounds like a fuse". The same fuse
  recording unfiltered was picked. Slow only what must be deeper (a swallow at half speed was).
- **A cue never stops dead**, even under the blast that covers it (two "cut out in a snap"): 0.1-0.4 s out.
- **A looping moment gets several takes as long as its loop.** One take a loop "will obviously be noticed"; three
  breaths cut at 3 s under a 4 s loop "stop and the animation still is going". A bag's takes must sound alike.
- **Count the motion off the clip.** The shake's hits were five (the scene's own beat list) under seven swings of the
  head: "you need one or two more hits". Read the bone's position for its turn-arounds (`make_round3.MIDS`). The
  scene's own beats are now those seven (`TREX.SWINGS`), so the effects and the sound mark the same swings.
- **Level a short take by its peak too.** By body alone a 0.4 s crunch came out 5 dB over the bite
  (`make_round1.CEILINGS`).
- **The player in the scene needs sounds as well**: clothes in the air and on each reach, feet landing, the grab.
  The preview does not have to log a candidate's moment: add it to a copy of the recording's `events.json`
  (`make_round4.PLAYER`) and lay it with `mix_sounds.py --extra`; log it in the preview once it ships.
- **Swap a shipped cue in a review video without touching the game**: `mix_sounds.py --extra` keyed by the bank
  path it replaces (`make_round2.REPLACES`: the toss over `Bosses/TRex/TailSweep`, the spit over `Revive/Spill`);
  a silent file under a key takes a cue out.
- **A reused recording judged at a boss's distance gets a line of its own**: the equip cloth and the stone landing
  were picked at the scene's 30 studs, where their own lines (Min 10) play 10 dB lower. `Bosses/TRex/Grab` and
  `FeetLand` are the same asset ids with the boss's rolloff; the originals stay as they are.
- **One sound that replaces another system's** takes a switch there, not a second sound on top: `reviveFx.Spill`'s
  `isQuiet` for the spit. And a wait's loop sounds are faded as the scene starts (`trexSounds.FadeOut`).
- **Ship from one folder**: each later round builds every pick so far again beside its new versions, and
  `ship_picks.py` bakes from those definitions under final stems, so nothing is copied by hand from four rounds.
- **The library has one fuse and no creature cough or large swallow**: say so and send pack links with the round
  rather than after it (the README's round 2 lists what was sent).
- **Its levels were wrong in the game the first time**: "A video's level is the game's level", above, is what
  that cost and the checks that stop it.
- **Other libraries**: the user's other games hold designed material the sound library lacks (Guns N Goblins'
  grenade explosions and gore, Megabonk's dragon breath and statue burst: `audio/AllSamples` in each). The blast
  picked came from there.

### The body awake before an execution (2026-11-28, `Assets/sounds/Review/Crawl/`, all seven cues shipped)

A claimed body crawls, is thrown clear, netted and hauled in (PlanBosses.md, "The crawl and the snare"). Its own
sounds are `Sounds.Executions` (`Fall`, `Flung`, `Land`, `Slap`, `Drag`, `Netted`, `Yanked`), said by
`BossController/Execution`'s `bodySound` and silent until picked. Round 1 is 33 versions on 12 captioned videos at
one gain of -8.5 dB, each cue's A the game's own shipped sound; its README has the tables, what was measured and
what the library lacks (a hand on a hard floor, a body dragged, a net, a line snapping tight). What it added to the
method:

Picked after round 1 (the user's words are in its README): Slap E, Flung B, Land B, Fall B, Netted "combine B and
C", Yanked "A (but it ends with a stop so fix it) combined with B". All five Drags were sent back with no reason
("I need you to replace the sounds to choose the drag"): round 2 offered five from other kinds of source (F to J) on
videos that play every pick, and the user took H, a sports bag's cloth moving. The seven picks are 17 files in
`Assets/sounds/Executions/`, uploaded 2026-11-28 (silent until moderation approves them) and in the bank as
`Executions/<Cue>`; not heard in the game yet.

- **An avatar's body is cloth and a padded bag, not a shoe, stone or plastic.** Every pick was soft: a holdall
  dropped (Fall), a ball caught in a glove (Slap), a sports bag's cloth (Drag), a throw's whoosh over a shirt
  (Flung), rope and a rucksack (Netted). What lost: the game's own stone step and stone skid, shoe scrapes, a board
  slide, toy bricks and plastic slides, and the low body thumps. The one hard sound kept is the stone landing with
  its skid, for a body thrown onto the floor. Start the next body's round from bags, gloves and cloth.
- **The game's own sound as version A is still worth offering, and is no longer the likely pick**: here it won only
  inside two mixes (the landing, the yank's cloth), where in the T-Rex's scene it won three cues outright.
- **A cue sent back with no reason comes back from other kinds of thing, each kind once** (a dirt scuff, a loaded
  box, bag cloth, toy bricks, a leather case), not five takes on the nearest miss. The pick was the kind furthest
  from the five that failed.
- **The round was built by a helper session from a written brief** (the cue table with what each voices and when,
  the files to read, the recordings to lay on, what not to touch, what to report) and checked before it went out:
  its captions on a frame, its audio tracks and peaks, the cue times against the code. The check found a cue the
  game no longer played and a camera that lost the body; the helper found a name clash in the logs. Both rounds'
  scripts and READMEs are in the folder.

- **A shipped cue that "ends with a stop" was cut on its loudest moment**: the T-Rex scene's `ClothThrow` is the
  first 0.45 s of a swing that peaks at 0.34 s, under a fade that takes it to nothing in 0.11 s. Measure where a
  source peaks before choosing its cut; the mended take carries on from the peak under a 0.35 s fade.
- **Two sounds combined are checked for one event or two**: the yank's rope thunk (0.05 s) and cloth swell (0.37 s)
  are 0.32 s apart as asked for; a second version with the swell moved onto the thunk is offered beside it.
- **A preview logs a body's cue under the group the game plays it from** (`Executions`), not the boss's: `Fall` and
  `Land` are also the Spider Queen's own cue names, and a mixer that maps her log through her stand-ins would have
  played the T-Rex's death fall on the body.
- **A round's first build is checked against the code it voices**: one Drag was logged after the haul had ended and
  one view lost the body. Both were fixed in the scene and the videos built again before anybody listened.
- **Level a short take by its loudest 10 ms, not its highest sample** (`make_round1.py`): by the sample the game's
  own stone landing came out 10 dB under how the game plays it.

### The Spider Queen and her young (2026-11-28, `Assets/sounds/Review/SpiderQueen/`, 69 cues in the bank)

Thirteen rounds; the README has the user's words for each round, every pick and what shipped (`picked/picks.json`,
`shipped.json`, `ship_picks.py`). 66 cues are hers under `Bosses/SpiderQueen/` (Collapse and Fall stay the T-Rex's, by
the user's choice, and so do ShieldUp and ShieldBreak: the T-Rex's shield sounds are every shielded boss's, her Brood's
sacs included, 2026-11-28), three are her young's under `Enemies/Spiderling/`, and the T-Rex's Hunt was shipped again without
its snap. Another session wired them (spiderSounds plays `Bosses.SpiderQueen` first). What it added to the method:

- **A folder for every sound on the videos, and a note in each.** "In the video there are sounds like 'Taut' that
  don't have folders. Also explain which sound is for which thing": from round 3 every round's folder holds every
  cue its videos play (an earlier round's files copied in for a cue with no new version), each with
  `0_What_this_is.txt` (what it voices, the scenes and seconds it is heard in, each version and the video playing it),
  and `TABLES.md` groups them all by what she does. Once a cue is picked its folder goes ("Remove the folders of the
  ones I already choosed"): the picks live in `picked/`.
- **Picks come as merges.** "Screech: L Merged with N", "Combine G and H", "WebBurst: Merge A and B": a pick may be
  two versions played together (`make_round6.combined`, the second at the first's body), two voice families at
  once (`make_round6.PAIRS`, applied to every voice cue once the screech was taken), or several versions rolled as
  one bag ("You can use E, F and H"). Build them as asked and mark them ASKED; heard after with no word against them,
  they shipped. A cue offered in one version only ships as it is ("I don't have anything to choose so just go with
  the only ones that there are").
- **Her size was slowing, then less space each round.** "The spider is big so some sounds like the steps should be
  slower and deeper and have like reverb / echo. The same thing we made for the trex": round 4 put the T-Rex's step
  space (1.6 s, 16 dB under) on every foot and blow and a 2.4-3.6 s hall under every voice cue, and it was "like the
  player being in a cave". Round 5 took it to 1.0 s at 24 dB under (voices 6 dB further, the screech's hall 2.0 s),
  and the steps, played every other landing, still had "too much reverb": they shipped with none, their pebbles 24 dB
  under the hit. A smaller space alone took 3 dB off the 0.15-0.4 s after a step; the pebbles and the slowed footfall
  linger too. The T-Rex's space was judged on a few cues; on every cue of a fight the tails stack into a room.
- **A boss's weapon is designed, not recorded.** Knife sharpeners, sword scrapes and scabbards for the intro's blades
  were "too realistic"; picked were JSE's designed draws over a magic charge, a designed block with a metallic magic
  sting, a designed sword's strike with a magic ring-out. The steps and blows that were taken carry designed
  impacts too (Forge & Fantasy's IMPACTS/Powerful under the floor breaking).
- **A sound shaped to a motion settles after it.** Her head-turn grinds, cut at the end of each turn, "finish in a
  snap", and so did spray landings ending 21-24 dB under their hit. The T-Rex's shipped Hunt had the same fault: a
  grind following the neck's speed stopped with the neck (TRex round 20). Each now falls at most 45 dB over 0.45 s
  after the move (`make_round9.settled`, `TRex/make_round20.shaped_settling`). Check every take 100 ms before its
  end: the taken ones sit 27 dB or more under their peak, the snaps were 5-17 dB under. A lead-in that ends on its
  loudest into the next sound (an inhale into a roar) is not a snap.
- **Find a creature's head turns the T-Rex's way.** "The spider needs sounds when it looks left and right just like
  the trex": her head's yaw over every clip (`spider_clips.py`'s pose functions, body rotation times the head's
  turn), turns over 40 deg/s, gave three looks in the intro and one in the brood's hang that nothing voiced; the turns
  inside her blows, spray and execution ride on those. The new cue `Look` is the T-Rex's neck grind and tail-settle
  grind, a take a turn's length.
- **A death with a burst needs its own cue when the burst cue repeats.** "In the trex the death has a big explosion
  death sound, but not this one": her Shatter also plays at each quarter of her health, so the big burst is `Burst`
  on the killing blow only (a designed heavy blast, bone snapping, bricks flying).
- **An enemy with no preview is filmed from its own clips.** The Spiderling had no sounds and no scene:
  `film_spiderlings.py` renders its FBX clips in Blender's Workbench (`blender -b`, seconds) into a scene the review's
  mixer reads (clean video, camera, events). Her young take the crowd's levels and reach (Idle a body of -18, Min 16
  Max 80; Attack and Death -15, Max 150, as `Enemies/Zombie`). The game's death sound scale
  (`enemyImpacts.DEATH_SOUND_VOLUME_SCALE`, 0.6) applies to theirs as to the zombie's.
- **Only lay what changed.** "Don't create all the videos again, just let me hear the look with the video on the
  intro": once most cues are picked, render only the scenes a round's cues play in.
- **Before a round, look at the user's new packs and the library for copies.** `~/Downloads/sounds` held Fusehive's
  Monster Insects (all 320 files already inside Fusehive Creatures) and six zapsplat packs already in the library;
  compare by checksum, not by name, and say so. A pack folder named like a scene release (`-DISCOVER`, with an `.nfo`)
  is flagged for its licence before anything from it ships.
- **A cue shipped again takes new stems** (`ship_picks.RESHIPPED`: the dry steps are `Spider_StepDry_1-4`), its old
  entries out of `shipped.json`, its lines in `Sounds.txt` swapped by hand. A pick that is the game's own sound
  (Flail, Draw, FeetLand, Flop: the T-Rex scene's uploads) is bank lines on the same asset ids, nothing uploaded.

### A boss's blows and its hurt cry (2026-11-25, `Assets/sounds/Review/BossHits/`, hit C shipped, cry open)

A boss stopped flinching and flashing on every bullet (VFX.md 41), so the ear carries the stream: `Enemies.BossHit`
plays on every bullet that lands on a boss, as it lands (`EnemyImpacts.EmitBossHit`, at most 15 a second), in place of
the palette's hit that played once a body each 0.5 s. `Bosses.TRex.Hurt` voices each quarter of its health.

- **A cue on every bullet is short and sits under the one-a-body hit**: 0.22 s takes with their last 0.1 s faded (a
  stone's ring dies away instead of stopping), at -21 against an enemy hit's -18.
- **Judged on the fight, not alone**: four sets on one ror film of the T-Rex under a minigun, a sniper and a shotgun
  (`mix_sounds.py --extra` lays a review's takes over a recording without filming again, `inOrder` plays a set's
  files one after another, so one film carries three cries at its three quarters).
- **Picked: C Bone Knock** ("Go with C"), zapsplat single rock hits on dirt at 0.85 speed under 5 kHz, over the
  enemies' own hit slowed, a real bullet into a body, and the hit over a bass thump. A skeleton boss took the dry
  heavy knock of its own material, as its steps and stomps took stone. Shipped at the bag's Volume as the videos
  played it (1.122 every take), not each take's own.
- **A hurt cry comes from the creature's own family** (the Lizard's `HURT CRY SCREAM` at the family's 0.8 speed),
  picked by how long it holds against the rear (about 1.1 s).

### The fight's mix (2026-11-25, `Assets/sounds/Review/Mix/`, shipped unheard)

"The boss sounds cannot really be heard with all the bullets going on." Each cue had been levelled alone, in its own
round, and nothing had checked them played together. `Review/Mix/mix.py` measures the bank as heard (`levels`), a
held trigger of every gun with its hits and kills (`beds`), the boss's cues at the distances it is fought from
(`boss`) and renders before / after fights to listen to (`render`); its README has every number.

- **Level a gun by its held trigger, not its shot.** A stream of shots is louder than one: the Starter SMG's shots at
  -12.5 to -15.6, 20 a second, held at -9 (400 ms window), louder than every T-Rex cue but the roar. No gun's held
  trigger goes over -17.5 now; a slow gun keeps its heavy shot (Sniper -12) because its gaps keep the bed low. Check
  `mix.py beds` before shipping a new gun or a new fire rate.
- **Measure every line, including the ones no review shipped.** The non-starter guns came from the old place and had
  never been measured: the Sniper (both AWPs and the Sandan Gun) played the Shotgun's asset at -7.3 with a 5 s ring,
  the RPG -6.6, the Desert Eagle under the starter pistol, the bolt at -36 (inaudible). Look for two bank paths on one
  asset id: they are the same sound whatever their names say.
- **Hits are part of the gun's bed.** With a fast gun, a hit a shot adds 3-4 dB to it; Enemies.Hit went to -18.
- **Judge a boss against the bed, never alone.** The T-Rex scenes played it with the Starter Pistol, a bed near -20; with
  a fast gun the bed is 6-11 dB louder. Before a boss ships, run `mix.py boss` against `mix.py beds`: its attack voices
  (bite, tail, stomp, spines) above the loudest bed, steps level with it.
- **The music is not the masker**: Tension at its peak measures -30 or under.
- **Tripwire `download_asset` fetches Roblox library audio here** (the old guns, the music; section 5 says otherwise
  for Ballarc's key). Keep what it fetches in `Assets/sounds/Library/<asset id>.ogg`, which `mix.py` reads.
- **Save a bank's lines before rewriting them.** The first before / after render read the already-written bank for
  "before" and played the new mix twice; `Review/Mix/before.json` holds the old lines, `mix.py --before` reads them.

### The bank's outliers (2026-12-08, `Assets/sounds/Review/Mix/mix.py levels`)

After the Double Axe's swings were found under every gun's shot, the user asked what else in the game was too loud or
too quiet. `mix.py levels` over the whole bank, each cue against its family, found nothing too loud (the -5 to -7 cues
are ultimates, boss roars and the biggest blows) and these too quiet:

- **A bag given another bag's Volume.** `Enemies/Kills/KillBig` (more than 8 kills in a frame) had KillHuge's 0.45,
  but its files peak at -11 dBFS where KillHuge's peak at 0: it played at -28 under the single kills it comes with.
  Now 2.01 (-15 to -16, between Kill and KillHuge). After copying a Volume, measure the bag.
- **A quiet recording at Volume 4.** `Equip/Cloth` (a piece settling on the body) peaks at -30 to -37 dBFS: -30 to
  -35 in game. Now 10, Roblox's ceiling (-22 to -27). Louder needs the files normalized.
- **The Spatula's swing**, by the Double Axe's rule (a melee swing is its shot): -19 to -16, under the axe's first
  sweep (-14.5).
- **A fast gun's ring sits 9-13 dB under its shot.** The Machine Gun's two (-36, -32) went to -27 each, a Volume a
  take.
- **A take of near silence.** The AK-47's `AkRelease1` (0.26 s of hiss, -56) is out of the bank: its let-go rang half
  the time. The SMG's only ring was the same (0.09 s, -58.5): the pack's bursts are dry, so the ring cut after the
  last round held nothing. A ring cut out of a recording is measured before it ships: `PaidGuns/ship_picks.py`
  dropped rings under 0.03 s, not rings with nothing in them.
- **A ring may be shared by guns of one kind; a casing is never a ring.** The SMG now plays the UZI's two rings (the
  same assets, at the SMG's level). The user turned down its own pack's shell drops: "the shells are no ring", and the
  casings landing have their own sound (`Review/SmgRelease/`).

### The surprise gift toast (2026-11-26, `Assets/sounds/Review/InviteGift/`, D Retro Zap shipped)

- **A cue the user names is reused as is, everything else gets its own.** The toast comes in on the quest card's arrive
  (`UI.UpgradePick` `Deal`, "I like its sound of coming out, so it can be reused"). Borrowing the quest's COMPLETE stamp
  for its Gems as well was sent back: "no, get new sounds other than the 'coming in' sound".
- **A button is never given a sound of its own.** Every `Components.Button` plays the universal hover and click
  (`Components.ButtonSounds`). A borrowed cue stacked on INVITE and the X, then a round of new candidates for them, drew
  "Don't come up with new click / hover sounds, use the universal ones that the ui is already using". A UI piece's
  review covers only its own moments (an arrival, a stamp, a reward landing), never its presses.
- **Most Pixel Combat families no review has used are hiss.** `survey.py` measured 33 of them: over half are past 50%
  energy above 6.5 kHz (Coin Toss, Metallic Item, Chirps, Generic Consume near 100%). Survey before naming candidates;
  the usable mid-range ones left are Generic Use, Tonal Item, Retro Zap, Coin Zap, Tonal Click, Energy Riser, Bubbly
  Gather, Casting Buff and Pew Laser.
- The stamp's level, -11, is a UI confirmation, under the quest's COMPLETE (-8.5): the Gems are on offer, not paid.

### The match's potions banner and souls (2026-11-26, `Assets/sounds/Review/MatchMutation/`, D Potion Brew and A Zapbubble shipped)

- **A count that stacks is a bag, not a climb.** The soul chip borrowed the upgrade pick's Tick, sped up 6% a soul in a
  row from code; the pick (four Zapbubble takes, rolled) replaced it, played as authored.
- **zapsplat's `Attach_Single_Block_Base` 1 and 4 rattle** (13 and 8 clicks over 0.7 and 0.9 s): as a snap under a
  short take they doubled its length. Takes 2, 3 and 5 are one click each.
- **A HUD moment driven by the server is filmed whole**: rur's loopback runs the real controller while a server harness
  fires its real Blink events (`tools/uimatt/MatchMutation.story.luau` and `.harness.luau`); each event's frame is
  read off the trace (the chip's punch), and the sounds are laid on there.
- Levels: the banner -11 (a UI confirmation once a run), a soul -15 (the kill coin's, 2 dB under a kill).

### The Eye Book (2026-11-30, `Assets/sounds/Review/EyeBook/`, set F shipped)

Seven moments (the book out, each cast, each small eye's burst, the big eye full, the hole thrown, the hole's open /
pull / collapse as one file, its burst), two rounds; the README has every candidate, the pick and where each is
played. What it added to the method:

- **A spell has no gun sound.** WeaponController hands a spell's shot to `CastSpell` and plays none of `TGun.Sound`:
  the book's controller plays its sounds (`Sounds.Guns.EyeBook`), the cast and the eye's burst pooled like a gun's
  shot and a blow (one's own burst heard from the camera, as `enemyImpacts` plays one's own blows), the hole's 3D at
  the hole with a Min of 50, the rest on the holder.
- **Film a weapon on its own beats.** The review's `scene.luau` is the effect's preview scene with the game's cadence
  and a `BEAT <name>|<x,y,z>` print on every beat a sound can sit on; the mixer lays each candidate on its beat.
  The preview's `enemyImpacts.EmitHit` / `EmitKill` play nothing (the game calls `PlayHit` / `PlayDeath` apart):
  call those too, or the film has no hit and kill bed under the candidates.
- **Once shipped, the film logs the shipped cues.** A re-rendered round laid the bank's Eye Book sounds from the film
  under its own candidates, 3-4 dB hotter; a review's bed skips the cues it reviews.
- **A take cut for a stream dies away, never fades at the end.** Casts and bursts cut to 0.34-0.6 s with an end fade
  still ended 2-7 dB under their peak (a snap); held for the hit, then falling evenly to -42 dB (`decayed`), they end
  30 dB and more under.
- **A cue on a scheduled beat can lead it.** The eye's burst comes 0.3 s after it lands, known at the cast, so a rise
  can be the gather and its hit the burst; a moment the player decides (the full, a tap) cannot lead.
- **Guns N Goblins' magic is Gamemaster's.** The event names are in `Master.strings.bank` (`strings`): its fireball
  weapon has Launch, Travel, Explosion, and the explosion uses `fireball_blast_projectile_spell` as the HIT (round 1
  had used it as a cast). Its grenades are in no library folder (0.4 at best by sample cross-correlation); Gamemaster's
  `explosion_small` 01, 03, 04 measure like them. Its LargeExplosion is Gamemaster's `explosion_large_08`. The
  library's `Maybe/` folder is GnG's extracted samples byte for byte, Epidemic ones included: never shipped.

### The Rocket Launcher (2026-12-01, `Assets/sounds/Review/RocketLauncher/`, four rounds, shipped)

Four moments: the launch, the rocket in flight, the blast, the next rocket seated. The README has every candidate, the
picks, levels and where each is played. What it added to the method:

- **A shot that flies is filmed with its flight.** The review's `scene.luau` prints `FLY <from>|<to>|<seconds>` beside
  its `BEAT`s, and the mixer moves the flight's sound along that line (gain and pan every 10 ms, Min 20) and cuts it
  on the blast. Stand the crowds at least 40 studs apart: a 17.5-stud blast throws bodies 20 studs out, and the first
  film's blasts threw two crowds at once. The bricks a blast throws already land with the shipped `Debris.Land`.
- **A second launch laid under a first lands its own hit again.** Round 1's juiced launch put ESM's missile launch
  (its roar wanted) 30 ms under the rocket launch; the missile's blast peaks 0.1-0.18 s after its start, heard as "a
  sound after the launch, like a punch". The roar went in from past its own blast, taking over 0.2 s in at the
  launch's level, so the take only falls from the launch (no rise over 4 dB, the roar's own flutter). Envelope each
  layer to find the one that hits late before taking any out: round 2 also dropped the sub boom as a suspect, which
  was the wrong layer.
- **"The start is too loud" at the same loudness was its balance.** Round 2's launch measured within 0.2 dB of round
  1's over its first 0.15 s, but 2-3 dB brighter over 2 kHz (the launch's click and hiss) and 1.5-3 dB lighter under
  150 Hz: the sub boom taken out had filled the start and set the crack back. Compare a start's bands, not only its
  level, against the one the user liked.
- **A layer the user liked keeps its own tail.** The juiced blast faded its fireball from 0.3 s to fit a 0.6 s
  cadence; sent back as "cutted out, leave the explosion echo and trail that has the original sound". Shipped whole,
  the held trigger stayed at -11.6. Gamemaster's `explosion_large_*` are not its `explosion_large_no_tail_*` with
  their tails (no pair correlates over 0.26), so "the original trail" is what the no-tail files hold.
- **A bag built from layers cycles each layer on its own.** Starts made as launch `i % 3` over roars put the same
  launch on two takes the bag then chose together (two pairs of identical starts); launch `i % 3` with fire burst
  `i % 2` gives six different starts. Check the first 0.15 s of every pair before shipping.
- **`alike.py` reads high for a take with a lead.** A reload starting 0.28 s before its lock measures 3.2-6.9 between
  one recording and its 2.5-4% speed copies: the lock moves 11 ms inside the 400 ms the measure reads. One sound to
  the ear.
- **The picks heard together can clip where each round did not**: round 3's video of the picks peaked 1.2 dB over
  round 1's gain (the launch's roar under the blast's whole tail) and took a gain of its own; say so, since those
  videos then compare only with each other.
- **The flight in the game**: `PlayWorldNamed` returns the Sound on its own throwaway Attachment, which `gunFx` moves
  with the rocket's head and fades over 0.05 s on landing. A stopped Sound never fires `Ended`, so the fade destroys
  that Attachment itself.
- **Sources**: the library has no recording of a rocket in flight. Its closest are ESM's `missile_launch_blast_
  distorted_launch_heavy_bass` (a steady burn past its blast), the Mecha pack's `FLYBY` from its peak (a roar tearing
  away) and ESM Fantasy's `Felflame` (a fire swoosh); the pick layers all three. The web had no free, clearly licensed
  one (Freesound's CC0 fly-bys need a login, Mixkit has its own licence, the rest are paid). ESM's `Rocket_Launcher`
  folder holds the launches ("launching 1 rocket ... long gas") and reloads used here.

### The Grenade Launcher (2026-12-01, `Assets/sounds/Review/GrenadeLauncher/`, one round, all d shipped)

Five moments: the launch, the drum's sixth turning home, the grenade in flight, its bounce, its blast. The README has
every candidate, the levels and where each is played. What it added to the method:

- **A lob is filmed along its arc.** The review's `scene.luau` prints `ARC <seconds>|<p>;<p>;...` (a point every
  0.02 s, the first leg from the muzzle as `gunFx.Lob` draws it) and the mixer moves the flight's sound along it; the
  bounce's beat is the floor impact gunFx already plays there (`SND 3d|Impacts|...`).
- **Measure a source's bands before choosing it for a whoosh.** Gamemaster's `fan_spin_whoosh_*`, `whoosh_low_deep_*`
  and `whoosh_swish_med_*` hold 98-100% of their energy under 150 Hz: levelled by the body metric they come up as a
  rumble a phone or laptop barely plays. `whoosh_weapon_spin_*` (90% mid), `whoosh_slow_deep` 02, 03, 08, 09, 11, 12
  and `bullet_flyby_designed_*` carry the swish.
- **A bounce says it is about to blow**: the pick lays the burning fuse loop under the clink for the Lob's Fuse (0.4 s).

### The crit (2026-12-02, `Assets/sounds/Review/Crit/`, one round, B shipped)

`Enemies.Crit`, played over the hit or the kill a gun's crit lands with (`enemyImpacts.PlayCrit`, once a volley).
The pick is Be A Castle Lord's crit (heavy glass bullet impacts and a metal ring) with a Lego brick and a deep punch in
place of its gunshot and sword layers. What it added to the method:

- **A crit rides a gunshot, so it sits over a kill (-12).** At -14 it stood only 1.6-6 dB over a plain shot in the
  game's crit film.
- **A crit rolls on every shot**, so a minigun plays it about twice a second: judge it on a stream as well as on a
  pistol. The round's minigun video is a still with the stream's sounds laid by `mix_sounds.py`.
- **Glass transients reach a take's peak limit before its body is up**: write the takes low (body -20) and let the
  Volume (2.512) bring them to the level, or the limited takes of a bag play quieter than the rest.

### The Spatula (2026-12-02, `Assets/sounds/Review/Spatula/`, two rounds, shipped)

Seven moments: the swing, the smack as the blade meets a body, a kill batted away, a batted body bowling one over,
the flip coming due, the flip, a flip's body landing. The README has every candidate, the picks, levels and where each
is played (all in `SpatulaController`, so `spatulaFx` stays free of sounds and its previews run offline). What it
added to the method:

- **Round 1 reused the bank and lost three moments to it.** The flip ready, the flip and the landing were all sent
  back, "you're reusing some sounds we are already using": their sparkle, bass, powerful-impact and body-fall layers
  were already in the UI, the boss bar and the executions, and two smack candidates carried the shipped enemy hit.
  Round 2 drew every candidate from families no review had touched, checked by `fresh` ("A new thing's sounds never
  borrow a source", above), and all four moments were picked from it.
- **A layer cut short under a mix faded again snaps.** The picked smack layered a plate, a hammer and a ring each cut
  at 0.5-0.6 s, then faded the mix: it fell from 20 to 40 dB under its peak in 70 ms, where its hammer rings down in
  240, and was heard "cuts in a snap". Shipped with each layer whole and the mix trimmed only where it has fallen
  55 dB under its peak (`ship_picks.trimmed`). Measure that fall against the layers' own before offering a juiced take.
- **A recording that rebounds is two hits.** Most of FilmCow's spatula hits rebound 20-140 ms after the slap, 4-5 dB
  under it, and slow-swelling layers (clangs that peak 280-495 ms in) laid by their onsets landed a second hit 60-100
  ms after the first. Lay layers by their peaks (`make_round1.on_peak`) and read each take for a second peak within
  6 dB before offering it.
- **A sound on a contact is decided at the press.** The smack plays as the blade crosses, but asked then, the server's
  kill had already taken the body (in Studio it arrives 0.02 s after the press, before the 0.12 s crossing), so it
  never played; a body in the swing's sector at the press decides it. The range's dummies stand 30 studs and more from
  a booth and apart, past the Spatula's 12: a probe walks the body up to one, and the bowl needs a match's crowd.

### The Poison Flask (2026-12-03, `Assets/sounds/Review/PoisonFlask/`, one round, all d shipped)

Eight moments: the throw, the flask in flight, the break, the smog's 4 s, a body stirring it each tick, a melt, the
cork landing, the next flask in the hand. The README has every candidate, the levels and where each is played. What it
added to the method:

- **Sound rounds built at the same time split the library first.** The Laser Cannon's and the Lightning Staff's rounds
  were built beside this one; `fresh` only sees what a review has already written, so the three sessions traded the
  families each would offer by message (the Gamemaster sizzles split file by file) before any candidate was built.
- **The effect can change under a round.** The puddle became smog the day the round was built: film from the effect
  as it is now (`film.sh` uses the live `flaskFx` and kit) and ask the effects session what changed before laying
  candidates for a moment that is drawn differently.
- **Liquids land twice.** Most splash and slime-hit recordings land a second hit 0.15-0.32 s after the first (the
  liquid falling back), and a bottle smash's pieces can crash again 0.18 s in: heard as two breaks. `lands_once`
  (`make_round1.py`) reads a take for it, and a juiced take keeps only the layered takes that pass.
- **A helper loaded by path keeps its own film.** The Eye Book's `events()` read the Eye Book's film until this round's
  `FILM` was set on it: set a loaded helper's `FILM`, `CAMERA` and `TARGET` right after loading it, not in `bed()`.
- **An effect module stays silent; its controller plays from hooks.** `flaskFx` hands `FlaskController` what a sound
  needs (`OnBroke`'s smog floor and flying copy, `OnCorkLanded`, `Throw`'s flying copy), so its ror previews still run
  with no bank; a tick or a kill is voiced once a volley where `EnemiesController` already finds the nearest body.

**The Potion Flask (2026-12-09): a round still to make.** The flask became five potions and a big one every 8th
(VFX.md 53). Every potion still plays the poison's bag. FlaskController already plays `ReadyBig` on the holder as a
big flask comes up and `BreakBig` where one breaks, over the plain `Ready` and `Break`: silent until the bank has them.
What the round needs: each potion's own layer on the break and its puddle (a frost crack and chime, a fire whoosh and
crackle, a shock zap and buzz, a curse's low whisper), and the big one's cues. The debuffs' own sounds on bodies (a
burn, a freeze, a shock's strike) already play as they land.

### The Laser Cannon (2026-12-03, `Assets/sounds/Review/LaserCannon/`, two rounds, shipped)

Five moments: the beam lighting, the beam held (a loop), where it burns (a loop riding the burn point), its first touch
on a surface, the let-go. The README has every candidate, the picks, levels and where each is played (`laserFx`, on its
own beats). What it added to the method:

- **A beam is not a stream of shots.** Its ticks come every 0.1 s, so a per-tick gun sound is a machine gun: the data
  has no `Sound`, and the beam's own sounds sit on what laserFx draws (it lights, it is on, it burns, it lands, it lets
  go). The enemy hits and kills on each tick already play.
- **A laser loop can be made from a one-shot's steady middle.** The library's only authored laser loop is the Death
  Ray (the Orbital's); Mecha's `LASER BEAM` and ESM's energy launcher beams settle into a steady buzz after their start,
  and their middle with its end crossfaded into its start passes `sfx-inspect --loop` (`make_round1.loop`). The pick
  was ESM's deep energy beam.
- **A recognisable recording under a beam goes lower, not out.** The burn's pick (a frying sizzle under a torch hiss)
  read as "a frying pan" at -18 beside a -12.5 beam: shipped 3 dB under (-21), a line's Volume to move again.
- **Film beats come from the effect's own clock.** The scene marked the landing on the lighting frame, before the beam
  reaches its end 0.07 s later; once laserFx played the cue, the stub's log showed it 0.08 s after the film's beat.
  Compare a scene's printed beat with the cue the module logs once it is wired.

### The Lightning Staff (2026-12-03, `Assets/sounds/Review/LightningStaff/`, two rounds, shipped)

Five moments: the cast (the bolt leaves the crystal and strikes in one frame), each jump of the chain, the strike due,
the staff raised to call it (a rise peaking as it lands), the thunder strike landing. The README has every candidate,
the picks, levels and where each is played. What it added to the method:

- **A weapon's round starts from designed game sounds, never recordings of the real thing.** Round 1 was built from a
  stun gun, flint sparks, radio static and a recorded storm, with a crackle under most moments (the held staff's own
  idle crackle among them), and was sent back whole: "The sounds don't go with our style." Section 2 already ruled out
  electrical crackle in combat, and the bosses' blades were "too realistic". Round 2 (Plasma Core's arc impacts, Epic
  Stock Media's lightning casts, stingers and designed crystal impacts, zapsplat's designed magic hits, whooshes and
  booms), each a hit held a beat and dying away, was picked. The idle crackle stays silent.
- **A recording can still be a layer under a designed head.** The user asked for round 1's recorded thunder and storm
  crash under round 2's designed triple arc boom for the strike: real weather as weight under a designed hit is in the
  style; as the whole sound it was not.
- **A moment that lands in the same frame as another is one cue.** The bolt's zap on the body and the cast are one
  frame apart at most: the cast carries the hit (1 dB louder) and the body has the game's own hit and kill.
- **A probe run through `execute_luau` on the Client gets its own copies of the modules**: a trigger set and
  SoundsCore wrapped there touched nothing of the game's. The probe that worked is a LocalScript parented to the
  playtest client's PlayerScripts, printing tagged lines (CLAUDE.md, "Before Calling It Done").

### The Whip (2026-12-03, `Assets/sounds/Review/Whip/`, two rounds, set G shipped)

Three moments, the bags `WhipController` already asked for: the throw at the press, the crack where the cracker breaks
(0.28 s later, every crack), the snap on the first body its sweet spot catches. The README has every candidate, the
levels and the picks. What it added to the method:

- **The library's folder of the thing itself is used whole.** Round 1 left Forge & Fantasy's whip cracks 01 and 03 out
  (the Spider Queen ships them) and the bag rule (`alike.tightest`, pairs under 3, topped up with speed copies) kept
  one recording a bag, so the user heard the pack as unused: "you literally have whip sounds here and you didn't used
  them". Round 2 took all ten whooshes and all five cracks, each a recording of its own, and was picked. Say which
  takes also play elsewhere instead of dropping them, and never let the alike rule cut a real pack to one take.
- **A cracking weapon's held level reads low.** A crack is over in 0.1 s, so cracking into a crowd every 0.45 s held
  -13.5 over 400 ms with the crack 1 dB over the tier's Double Barrel by the body metric; raising the crack and the snap
  1.5 dB moved the held level 0.9 dB. Judge a crack by its 0.1 s level, not the held one.
- **A throw played at the press can rise into a hit it knows is coming**: the crack is `CRACK_AFTER` away, so the
  throw's loudest moment sits 0.24 s in and its supersonic zip 0.265 s in. A Fire Rate card brings the crack sooner and
  the zip lands a little after it.

### The Dice Cup (2026-12-03, `Assets/sounds/Review/DiceCup/`, one round, shipped)

Eleven moments, all played by `DiceController` on hooks `diceFx` hands it (the throw at the press, the lucky
sweetener, luck full, the refill, each die's clacks, ticks and lock, its face's blow, the fuse, the crush, the
jackpot); the idle clatter had no pick and is silent. The README has every candidate, the picks, levels and where each
is played. What it added to the method:

- **A weapon of a real object takes the object's own sound as its material.** The library had no dice, so Kenney's
  Casino Audio (CC0) was downloaded for them; the hits over them are designed (ESM, zapsplat's designed fantasy
  impacts, Gamemaster magic, Plasma Core), as the stud toys sit under the game's designed hits.
- **Film the beats off the effect's own clock by patching a copy of it.** `patch_fx.py` copies `Client/Utils` and
  puts a `BEAT` print after each of `diceFx`'s own bursts (a landing, each slap, each turn of the number, the stop, the
  fuse, the crush); an anchor not found once stops it, so a changed effect is caught before a film lies.
- **A blow known in advance carries its own swell.** A die blows a fixed 0.2 s after it stops, so its blow is played
  at the stop and leads in with its own tail turned backwards (`make_round1.swell`): no outside source to sound like
  another weapon's charge. Cut a tail shorter than the lead and the swell left a 60-80 ms hole before the hit:
  place the rise to end on the hit, never at the take's start.
- **One cue a face, levelled up the ladder.** The six faces are six bags (`Blow1` to `Blow6`), -18 at a 1 rising 1.5 dB
  a face to -10.5 at a 6, so a 1 is still a clear hit; the tick and the lock are one take each, pitched up 5% a face.
- **A source almost all over 10 kHz is no candidate.** ESM's ring pickups and Gamemaster's magical bells measured
  85-100% of their energy above 10 kHz: levelled by the body metric they come up as hiss. Read `bands` before offering.
- **`fresh` lists every stale source at once.** Refusing on the first stopped the build eleven moments deep each time
  (FilmCow swooshes 2, 5, 7 and two toy-block rummages were already taken); `make_round1.py` collects them in `STALE`
  and stops with the whole list after building every candidate.
- **A sound that softens with what it voices takes a pooled volume scale.** `SoundsCore.PlayPooledRandom`'s
  `volumeScale` (the clacks, x0.35 at a roll's last slap to x1 at the landing); its `playbackSpeed` pitches the ticks
  and locks by face. Two dice landing inside 35 ms are one pooled cue (`claim`), heard once: by design.
- **Wiring checked by a probe, as the Lightning Staff's**: a LocalScript in `StarterPlayerScripts` wrapping
  `PlayPooledRandom`, `PlayWorldNamed`, `PlayNamedOnPart` and `PlaySoundOnPart` on the module table and printing each
  call with its speed and scale, the cup taken by `RangeController.Try(44, 0)` and fired through
  `WeaponController.IsTouchTriggerDown`. The range has no crowd, but every dice moment plays on the floor alone.
- **The user picked in one round, the juiced d for seven moments of eleven** (throw b, luck full a, refill b, tick c):
  layered takes of a real object's sound under designed hits were the style, not a departure from it.

### The Electric Guitar (2026-12-03, `Assets/sounds/Review/ElectricGuitar/`, two rounds, shipped)

Five moments: each strum, the pyro, the feedback rising into it, the arc of fire, each row of jets. The README has every
candidate, the picks, levels and where each is played (`Client/Utils/guitarSounds`). What it added to the method:

- **A weapon whose motion already changes can play music.** The fretting hand moves through four chords; each became a
  note, so a held trigger plays a riff (one bag a chord, the count picking it) and the pyro resolves it. A strum chokes
  the last chord's ring (its own Sound, faded over 0.05 s), so chords never smear.
- **A pack of the thing in no key is matched, not dropped.** The bought distorted guitar pack is effects, each on its
  own note: its takes were measured for pitch and moved onto the riff (up to 5 semitones), and the chords it lacks were
  synthesized (`guitar.py`) and set to the pack's measured long-term spectrum, so both sit in one sound.
- **"The takes are too different" is read with `alike`.** The liked feedback take was one held note; windows from the
  same recording's first half still measured 8-9 apart from it. Every take was cut from just before the liked window
  (worst pair 2.1).
- **Fire sources are mostly sub.** Epic Stock Media's fire spells and instant casts held 90-99% of their energy under
  150 Hz (a phone lost 12-19 dB); cut under 110-160 Hz they lose 4-6.

### The Hand Crossbow (2026-12-03, `Assets/sounds/Review/HandCrossbow/`, one round, set D shipped)

Eight moments: the shot, the bolt's zip (laid into the shot's takes), the cycle (lever, latch, next bolt), a bolt into a
body, a bolt into the arena, each fuse beat, the gather into the blow, the blow by its bolts. The README has every
candidate, the levels and where each is played (`Client/Utils/crossbowSounds` on `boltFx`'s hooks). What it added to
the method:

- **A beep repeated fast never overlaps.** The user's word on shipping: a fuse beat within 5 frames (0.083 s) of the
  last one played, any stack's, is not played at all, "like the coins" (`crossbowSounds.Tune.TICK_GAP`). SoundsCore's
  35 ms merge still lets a nearer play through, so a tonal cue that speeds up keeps its own stricter gap. Film the
  gap too (`make_round1.TICK_GAP`, set by `ship_picks.py`): a fuse's last beats then play every other one.
- **A blow whose take leads into it is told early.** Set D's blow plays one pop a bolt 0.03 s apart before the burst, so
  `boltFx` calls `OnBlowDue` `BlowLeads[bolts]` before the blow (once a stack; on the blow if that frame came late).
  An effect module that knows a moment's time in advance hands the sound its lead, not the moment.
- **A rise that ends on a hit can end at its top**: the gather is cut on its loudest moment because the blow always
  lands there. Shape it to climb the whole lead (14 dB here): two of its sources peaked early and fell into the blow.
- **A layer cut through an FFT keeps ringing to its end.** Rumble-cut booms (`lowcut`) too short for their cut ended
  24 dB under their peak; every blow is now faded down to its end whatever its length.
- **The thing's own folders, whole, went further than the Whip's**: Forge & Fantasy's crossbow, bow and arrow impact
  folders, zapsplat's arrow impacts and Gamemaster's Bow_Arrow were each used whole, four takes another review had only
  offered included and named; a take another cue ships (Bow_Release 02, 04, 06) still left out.

### The Tyrant set's tricks (2026-12-04, `Assets/sounds/Review/TyrantSet/`, one round, set D shipped)

Five moments of the T-Rex's equipment (`Sounds.Equipment.Tyrant`): the Rex Legs' stomp and its coming back, the Fossil
Plate's bone shield growing and bursting, the Rex Skull's roar. Judged on the tricks' own effect film
(`Assets/effects/tyrant/preview.sh`), whose SoundsCore stub already printed each cue. The README has every candidate,
the levels and where each plays. What it added to the method:

- **A boss's equipment is the boss's sounds at a player's size** (the user: "you can base off the trex sounds"): the
  T-Rex's shipped files played 1.15-1.36 as fast, which undoes the 0.8 the boss was slowed by, with their dark space
  cut short, and its voice's animal in takes the boss never plays. Its own files pass the fresh rule by the user's word;
  every added layer (a hammer's punch, a blade's glint, a bubble, a sub) is fresh.
- **A boss's sub-heavy hit needs midrange to read on a phone, and adding it does not make it louder.** Levelled to one
  body, the war hammer and rock under the stomp raised the first 150 ms's midrange from 0.05-0.12 to 0.17-0.27: the
  same loudness, punchier. Measure the first 150 ms, not the whole take, whose sub tail hides the change.
- **Time a body's cue to its pose's timeline**: the roar holds to the jaw's clack at 1.1 s and dies by the body's
  settle at 1.6 (`roarPose`), with the teeth shutting laid at 1.1.
- **A trick's cue on a moving body rides it** (`Local.PlayOn`): the roar and the shield growing; the stomp and the burst
  happen at a place.

### The Double Axe (2026-12-04, `Assets/sounds/Review/DoubleAxe/`, four rounds, shipped)

Six cues under `Sounds.Guns.DoubleAxe`, all played by `AxeController`: a sweep's swing as four bags by the combo's heat
(`Swing1` to `Swing4`), the bite, the slam's raise, the slam, the crack it runs, a soul reaching its holder (`Mend`); and
the slam's thrown bricks land on the game's brick sound. The README has every candidate, the picks and the levels. The
film is the axe's own effect preview patched to print its beats (`patch_fx.py`); `film.sh air` films the same swings with
no crowd. What it added to the method:

- **A giant's weapon is the pack's own weapon, slowed.** Round 1 (JSE's designed axes, fresh rock and fire) was sent
  back whole: "The sounds don't represent the 'giant' of the double axe, you have sounds for axes and heavy impacts
  already on Forge & Fantasy". Round 2 played Forge & Fantasy's axe swings, powerful, juicy, dull and body impacts and
  strong clashes slower than recorded (swing 0.8, bite 0.85) and the swing and the bite were picked. Those files ship in
  the Spider Queen and the Spatula; used by the user's word (the fresh rule gives way to it), slowed they did not read as
  either.
- **"Acute like glass or prizes" is gems, glass, an anvil's ring, metal clashes and stones on a pile.** A ground slam is
  built as the T-Rex's stomp and step were (a colossus step, a body falling, an earthquake, a stone giant's thump) under
  the weapon's own blow, with none of those.
- **Too slowed and deep is a direction too.** Round 3 played the slam's blow at 0.7, cut everything over 3.5 kHz and
  kept the sub whole (71-95% under 150 Hz): "too slowed and deep", the crack at 0.8 the same. The picks: the blow at 0.85,
  the ground layers as recorded, the rumble cut under 110 Hz and the top open to 6 kHz (24-76% under 150 Hz); the crack
  at 0.9. Offer a ladder of depth, not one extreme.
- **A rise cut at full level on the hit it leads into snaps, even under the hit.** The raise (a big falling whoosh into
  the slam) stopped where the head lands and was heard: "h snaps cut the sound at the final". Every layer now runs on
  past the impact under the slam and dies away; its swell lets go over 60 ms. (The crossbow's gather, small under a loud
  blow, ended on its top unheard; a big whoosh does not.)
- **Effort is a rope under load.** The user asked for BeACastleLord's split (its revolver's ChargeDrawStress: a thick old
  rope creaking under tension beside the mechanism): the heave of the raise carries zapsplat's rope creak at its top,
  the tighten creak under it.
- **A combo's build is heard as bags by step.** One bag a sweep of the combo, a dB louder and 2% deeper each (pitched in
  the files), a flame layer growing under it; the slam spends it (the first bag again).
- **Offer the film without the crowd.** The user asked for it after round 4: with no bodies the weapon's own cues are
  heard alone (the bite and the souls do not play there), beside the crowd's version.
- **A melee weapon's swing is its shot, levelled with the guns'.** Shipped at -19.5 to -16.5 (under the bite at
  -14.5, as a whoosh leading into a hit), the swings were barely heard: with nothing in reach a swing is all the weapon
  plays, and the theatre hears it from outside the glass. Raised 5 dB (2026-12-08) to -14.5 to -11.5, among the shots.
- **A probe counting `Played` on world clones counted none.** `SoundsCore.PlayWorldSound` clones a Sound under an
  Attachment in Terrain; connecting `Played` there caught no brick landings, while counting the Sounds added under
  Workspace caught 68 of them. Pooled cues (clones under SoundService) did fire `Played`.

### The Phylactery's Soul Jar (2026-12-04, `Assets/sounds/Review/Phylactery/`, one round, shipped)

Six cues under `Sounds.Equipment.Lich`, all played by `EquipmentTricksController/Tricks/SoulJar` at a place: a soul
pulled out of each dying body (`Lift`), the jar taking it (`Catch`), the jar thrown open (`Release`), each ray from
the skull's eyes (`Ray`) and on its body (`Strike`), the lid slammed (`Shut`). Picked in one round: Lift, Strike and
Shut d, Catch b, Ray c, and Release d with its death whistle taken out. The README has every candidate, the picks and
the levels. What it added to the method:

- **A trick filmed by a preview with no game sounds gets the game's bed laid by the round**: the accessories' film
  kills and strikes from a script, so the round adds the game's kill on every `Lift` (each is a death) and its hit
  on every `Strike` (`make_round1.py`'s `film_events`), or the candidates are judged over silence.
- **A count can climb as bags by step, offered beside a flat one**: Catch d was five bags, one a fifth of the jar,
  4% higher and 0.6 dB louder each, every take levelled on its own (uneven choir slices had put one step's takes 12 dB
  apart). The user took the flat b.
- **A recording that stops short ships faded**: a fire take ending 0.26 s after its hit and stabs cut to 0.34 s for
  a 0.25 s stream ended 24-30 dB under their peak; the ship script fades the last 80 ms of any take ending within 35
  dB of its peak.

### The Trophy Belt (2026-12-04, `Assets/sounds/Review/TrophyBelt/`, one round, set d shipped)

Five moments of the Minotaur bundle's accessory (`Sounds.Equipment.Minotaur`, played by
`EquipmentTricksController/Tricks/Trophies`): a skull torn off a body (Rip), hooked on the belt (Hang, a bag a skull:
`Hang1` to `Hang6`), the sixth on (Full), a skull broken by a blow (Break) and its burst round the feet (Quake). Judged
on the belt's own effect film (`Assets/effects/accessories/preview_motion.sh`, `self`) with the game's kill laid on
every body it cut down. The README has every candidate, the picks, the levels and the playtest's measure. What it added
to the method:

- **A reward that comes in a run climbs.** The hang's chime goes up a step for each skull on the belt (a major
  pentatonic run, the sixth an octave over the first), one bag a step at one Volume: the belt filling is heard, as
  a combo's build is (the Double Axe's swings). The client plays the step's bag by name (`Hang<index>`).
- **"Cut out in a snap at the final" is a fade on sound still ringing.** The quake's layers were cut at 0.35-0.6 s and
  its take fell 47 dB in its last 120 ms with a roar and shards still sounding. Shipped, every layer rings out and the
  take's last half (0.5 s at least) falls evenly to silence. A short fade over a busy crunch is the same fault: 50 ms
  ended 21 dB under the peak. Check a take's fall rate, not only how far under it ends.
- **A frequent cue's bag is tightened before it is offered.** Rip, hang, break and quake come every few seconds: each
  bag keeps only takes whose every pair measures under 4 (`PaidGuns/alike.py`), topped up with copies 3% slower and
  faster.
- **A cue played with another is shaped for the pair.** The break and the quake land on the same blow: the quake
  carries the punch and body (a kick and a bowling ball landing over a deep thud), the break the bone on top. With the
  thud on top the quake's first 150 ms held 5-11% midrange; the kick leading, 13-34%.
- **A review's bed plays the bank, so a shipped cue played twice.** The bed lays every cue the film logged from
  `Sounds.txt`; once the belt's lines landed, every film made after had its cues from the bank under the candidates'
  own (the quake 3.4 dB louder). `bed_events` leaves the round's own group out of the bed.
- **Families split by word.** Three equipment rounds were built the same day (the Brood set's, the Phylactery's, this);
  each told the others its families before choosing, and none shares a file. Celery snapping is the bone here (the
  foley trick), with Gamemaster's neck snaps.

### The Minotaur class (2026-12-05, `Assets/sounds/Review/Minotaur/`, 15 cues and 54 files shipped; round 5 out for the Ghost Axe's jumps)

Fifteen moments (the fourteen `Sounds.Abilities` cues the class's kinds already play, silent, and a new Brake), four
candidates each, judged on the class's own effect films (`film.sh`: `film/scene.luau` runs
`Assets/effects/minotaur/preview_abilities.luau` unchanged, wrapping the fx modules to print each cue where its kind
plays it, so another session's effect preview is never edited). What it added to the method:

- **A source is not fresh because its name appears nowhere: other rounds name files by patterns**
  (`Club_Swing_{:02d}.wav`, `explosion_large_0*.wav`, `DSGNBram____... Huge-{n}.wav`). The plain-name check let
  Forge & Fantasy's lance, spear, club and mace swings, the Horn Braams and Gamemaster's large explosions and low
  whooshes through. `Review/Minotaur/fresh_check.py` also matches every string literal in the other rounds that holds
  `{..}`, `*` or `[..]` as a file pattern, skipping code fragments and patterns with no run of 10 plain characters
  (`zapsplat_{stem}_[0-9]*.wav` would refuse the whole library). Rounds also name zapsplat files without their
  `zapsplat_` prefix through a helper (`zap(folder, stem)`), which a full-stem check never finds: the check also looks
  for the bare stem and for zapsplat's own number (the Lich round's addition, 2026-12-05). `survey.py <folder>` lists a
  folder's fresh files.
- **A note with no moment's name is placed by its take numbers before anything is built.** "the c takes ... take 2
  of c ... take4 of d" sat under the Horns line in round 1's answer and was read as the Horns'; it was the Ghost
  Axe's jumps (the only bag of four takes). Three Horns rounds carried a grunt the user never asked for. Check which
  moments have the takes a note names; when more than one could, ask.
- **A liked part of a take ships in every take of the bag.** Rebuild the candidates and read `alike.tightest`'s kept
  indices to see which layer each take was built on, then measure the liked element (the Grow's thin sound: a ring at
  1720 Hz standing 30 dB over its band, `make_round5.py`) in every take, and carry that one file through the bag.
- **"More impactful" at one level is the first 150 ms's midrange.** FrenzyLand's take 1 held 27% of its first 150 ms
  between 150 Hz and 2 kHz, takes 2-3 7-11%, all at one body level. Evened by turning that band up or down
  (`make_round2.mid_to`), never by level alone.
- **A player's ability takes the Spider Queen's room, not the T-Rex's.** Asked for "like the roar of the trex ...
  reverb and a lot more", round 2 put the T-Rex roar's hall (10 dB under, 3.6 s) on the Bull Rush roar and the T-Rex
  step's space (16 dB under, 1.6 s) on Frenzy's steps: "too much echo / reverb", both. Round 3 offers none to a 1.0 s
  space 22-30 dB under; when a request names the T-Rex's reverb, start the ladder there and offer the hall at most as
  its top.
- **"Cartoonish" in a body hit is a blop: a pitch rung by the hit.** zapsplat's `body_hit_punch_or_kick` rings
  100-160 Hz for its first 120 ms, 15-24 dB over its band (`Review/Minotaur/blop.py`); a rucksack caught or set down
  measures 6-11, a shirt's punch impact 9-13. Measure a body layer's ring before offering it; a liked tonal voice on top
  (the Horns' grunt, 270 Hz) reads the same way, so measure the body alone.
- **A class's cues on its body are clones under the part, not `PlayWorldSound`.** `studio-levels-probe` wraps
  `SoundsCore.PlayWorldSound`; `PlayNamedOnPart` clones straight under the part and slips past it. A probe watching
  `Workspace.DescendantAdded` for Sounds by their bank names catches both. Casting through the client's
  `Abilities.Cast` from a probe does not run the local body's half of a move (a charge's steering): a move the caster's
  own client drives is measured in a real match, or by the keys.
- **A recording of a throw hits late.** The monster-against-a-wall takes throw the body for 0.3 s first; a cue played
  on the crash plays them from their hit (`from_peak`), or the crash lands a third of a second after the picture.

### The Lich class (2026-12-05, `Assets/sounds/Review/Lich/`, six rounds, 30 cues and 107 files shipped)

Thirty moments (every `Sounds.Abilities` cue the class's kinds play, all silent), four candidates each, judged on the
class's own effect films (`film.sh`: `film/scene.luau` runs `Assets/effects/lich/preview_abilities.luau` unchanged and
prints each cue where its kind plays it), the Minotaur's round machinery loaded by path. What it added to the method:

- **Rounds name zapsplat files without their prefix** (`zap(folder, stem)`), so the plain check took the Minotaur's
  shipped dark magic whooshes for fresh. `Review/Lich/fresh_check.py` also matches a zapsplat file by its stem without
  `zapsplat_` and by its number (`_86039`).
- **A film shot from `--start` logs its events from the scene's start.** A round laying cues on it moves them into film
  time (`make_round1.py`'s `STARTS`), or every cue lands `--start` seconds late.
- **Round 1 was "bad" for most moments: recorded foley as the base.** Celery bones, a box of small things, bricks, a
  gas stove, real thunder and church bells were the Lightning Staff's "too realistic" again, and cutting the low end
  for phones made the giants thin. The user named the references: the Minotaur's blows for terrain and explosions,
  the Laser and Orbital Cannons for lasers, the bosses for anything giant. **A new class or creature starts from the
  shipped cues of its kind**: measure them (attack, bands, length: Frenzy's landing is 90% under 150 Hz, the T-Rex's
  fall 96%) and build on their recipes and families.
- **A reference opens its family, not its files.** Refusing every file any review names (`fresh_check.py`) left only
  what nobody used. Round 2's rule (`Review/Lich/shipped_check.py`): refuse a file a shipped cue is built from
  (`used_sources.json`, built 2026-12-02, and the names in reviews shipped since), take its siblings, and name the
  shared families in the README.
- **A bag's takes are one sound.** "You make the takes differ too much from each other" (round 3): takes rolled from
  different files of a family (three explosions, three roars) changed the move's feel each play. Build one take and
  copy it 3% slower and faster, lined up on its peak (`Review/Lich/make_round4.py` `copies`); render the takes in a row
  (`round4/bags/`).
- **A take's last 40% is its fade** (`ends`): a wind-up whose peak is near its end (a swing swelling into the blow)
  loses the peak and reads as rising ("seems like a raise instead of a fall"). Give a lead-in cue tail past its peak
  (`P(s, before, after)` with `after` at least 0.6 of `before`), ringing on under the blow.
- **The pattern check over-refuses and the exact check under-refuses.** A round's `sky(name)` or `fuse(kind, n)` hides
  its exact names (round 2 shipped two layers another cue ships); its `science_fiction_{}` pattern refuses a whole
  family. `shipped_check.py` refuses both and keeps an `ALLOW` list of pattern-only matches checked by hand against what
  the other round shipped.
- **"Like the Minotaur's slam" is a shape: a blow that lands at once.** Its slam and crash come within 3 dB of their
  peak in 5-10 ms, peak 0.06-0.10 s in and stay within 20 dB 0.4-0.6 s; GraspSlam h swelled 265 ms and held a second.
  A rumble or a boom is a plateau, and its loudest 10 ms (or its sample peak, a spike before the body) can sit anywhere
  in it: cut each layer from where it first comes within 3 dB of its top and give it a hit's decay
  (`Review/Lich/make_round5.py` `epk`, `fe`), then measure attack, peak and hold beside the reference's shipped file.
- **A reference family can be wholly shipped.** The T-Rex neck's grind (Fusehive's STONE CRUMBLING BODY MOVEMENT) is
  four files and every one ships somewhere. When the user points at it, use the sibling that ships in the least related
  cue, name it, and offer an open alternative beside it (`make_round5.pointed`).
- **A giant's slam took the deep end of the ladder.** Asked "deeper and slower with a little of reverb", the slams
  were offered at 0.85 and 0.75 with a 1.4 s space 18 dB under or a 1.8 s one 15 dB under; picked: 0.75 with the 1.8 s
  space (`make_round6.py` x), slowed only, never low-passed. A player's giant (a guard, a hand the size of a house)
  sits deeper and roomier than the Minotaur's own blows.
- **A layer cut from a longer recording ends where it first dies away, never at a fixed length.** Shipped and
  uploaded, GuardThud had "a sound at the final when all the sound was already silent": its rumble and boom were cut
  by `fp` / `decayed` at 1.6 and 2.4 s, whose fade reaches only 42 dB under at the cut, and each recording's next
  event sat just inside it, so every take fell to 56 dB under its hit and came back to 14 dB under at 1.7 s.
  GuardRake, GuardFall and GuardRise had the same (their booms, 23-43 dB under), and the user heard those too. Cut
  such a layer with `Review/Lich/make_round2.py`'s `quiet_end(s, after)` (its quietest 20 ms past `after`, a 20 ms
  fade), and before offering a round run `python3 tools/sounds/late_swell.py <round folder>`: it flags a take that
  climbs 15 dB or more over its own quietest moment after its peak, back within 50 dB of it. A flag that is the
  sound's own (a storm's next roll) is said in the README, not left for the user to find. A cue already uploaded is
  fixed under new file names (`ship_picks.py`'s `STEMS`) with only its lines swapped in `Sounds.txt`.

### The Witch class (2026-12-06, `Assets/sounds/Review/Witch/`, six rounds, 26 cues and 85 files shipped)

Twenty-three moments (the twenty-one cues her kinds and her broom play, silent, and two new: CauldronSink and RideFly,
a loop), four candidates each, built with the Lich's lessons from round 1 (every bag one sound, designed on top and
recorded material under, lead-ins ringing past their beat, `quiet_end`), judged on the class's own effect films. What
it added to the method:

- **ror sets `Context.Seconds` to the film's length**, over whatever `--context` says: a preview that reads it for a
  duration (the pot's boil, the ride) ran past the film's end and its last beats never printed. The film's scene passes
  the value under another name (`Hold`) and hands the preview a copy of Context with it as `Seconds`.
- **The last class's own sources, exactly**: a review shipped since `used_sources.json` names many files it offered
  and never shipped, so refusing every name in its scripts closed whole families (all 48 sci-fi explosions).
  `Review/Witch/lich_used.py` runs that review's `ship_picks.picks()` with every decoded file recorded
  (`lich_used.json`, 141 files) and refuses those only.
- **Recorded foley holds air**: bristles, a dropped stick and glass smashes held 30-70% of their energy over 6.5 kHz,
  the shipped hits 1-8%. Only those layers are low-passed, never the whole cue.
- **Round 1's answer**: d for most moments. Read as "too retro": Gamemaster's `twinkle_glitter_*` ("that twinkle seems to
  be in other sounds": taken out of the picks that had it too), its `potion_bubble_effect_brew` and zapsplat's
  "multimedia game designed" bubble pops. Asked for: a sound for as long as a placed thing stands (the Cauldron's loop)
  and one for a mount that hushes its rider's footsteps ("the player doesn't have footsteps with the broom"); an ending
  that dies away over a second or two, not one that "finishes in a snap".
- **A loop heard all the time is long, and follows the motion** (round 3's answer: a 2.6 s hover loop's "start and
  finish" were "really noticeable"; a two-second use in the ultimate passed). Games use loops of 30 s and more of steady
  material, layers of different lengths, Volume and PlaybackSpeed from the speed, or generated noise. Check a seam with
  `sfx-inspect --loop` (its step under the material's own 99th percentile); Gamemaster's `wind_general_*_loop` files
  (24-33 s) are seamless as authored. A short slice of a moving thing looped (0.6 s of a broom's pass) warbles: "the
  little laughter".
- **A cue played every second for ten is a bag of different takes**, not one sound 3% apart (round 2's answer on the
  Cauldron's boil): the one-sound rule is for a move's repeats, not a pulse that is the thing itself.
- **A pack's "object" recordings can carry a voice.** 344 Audio's witch's broom fly-bys are a witch laughing as she
  passes: heard as "the little laughter" in a looped slice of one and sent back as "without voices" in a turn swoosh. No
  transcription is installed, so voice is measured: a 50 ms frame within 25 dB of the file's peak is voiced when its
  150-4000 Hz band repeats at 150-700 Hz with a correlation over 0.6 (`Review/Witch` README, round 5's answer). A cackle
  scores 17 such frames, the fly-bys 02-05 10-19, 01 one. Measure every source from a pack named for a character before
  using it as an object's sound.
- **A phrase for a move is as long as the move.** The Cauldron's call is 0.57 s from press to crash: spoken phrases of
  1.6-2 s "don't really fit the length of the call", 0.5-0.7 s ones did, and the user then took no voice at all.
  Offer every candidate phrase as its own file on the move (`round4/CauldronCall/voices/`) beside the four in the films.
- **Dropped ideas are said plainly in the round**: the user rejected footstep-rhythm cues for a mount ("the broom has no
  steps"); a mount's moving sound is a loop by speed (games' recipe: long loops, level and pitch from the speed). The
  broom's swoosh on a turn, set-off or spin (`BroomTurn`) was taken out on 2026-12-09 at the user's word: the hover
  loop alone.
- **Wiring a loop**: `AbilityController/Cues.Loop(name, parent)` clones the bank's Looped Sound under what it follows
  (an Attachment where a thing stands, a root, the broom's part) and `Cues.FadeOut(sound, seconds, holder)` stops it over
  the thing's exit (the Cauldron's 0.7 s sink, the ride's 0.4 s landing). A loop whose level follows motion writes its
  Volume and PlaybackSpeed only when its share moves (`Kinds/MidnightRide` `HOVER_WRITE_STEP`).
- **Checking a class's wiring in the Lobby** (2026-12-06): `ContentProvider:PreloadAsync` over the cues' Sounds from the
  playtest's Client (all `Success` minutes after upload); a `workspace.DescendantAdded` watcher logging Sounds by bank
  name while the keys play the moves (W to walk, D to strafe; at a range booth, set from the Server with
  `RangeCore.BOOTHS[1]`, Q, E and G cast); and the loop's Volume and PlaybackSpeed read standing, walking and after.

### The Harpoon Gun (2026-12-06, `Assets/sounds/Review/HarpoonGun/`, one round, all d shipped)

Nine moments: the shot, the line paying out, a thunk through each body, the pile dragged, the head biting in, the slam
by its pile (none, 1-2, 3-5, 6-8 bodies), the rip, the reel home, the seat. The README has every candidate, the levels
and where each is played (`Client/Utils/harpoonSounds` on `harpoonFx`'s hooks). What it added to the method:

- **Ask for the thing's own recordings before building the round.** The library had no harpoon, reel, winch or
  cable; the user downloaded zapsplat's fishing reel, tape measure and metal cable packs, and those are the gun's
  moving parts in every set (the reel's clicks and the tape slowed a fifth or more read as a big reel). Only the shot
  is a designed stand-in (an air-and-steam shotgun blast): no free spear gun shot exists.
- **A cue that lasts as long as something does is a Sound of its own, cut there** (the line to the bite, the drag to
  the bite, the reel to home and 0.06 s past it, a 0.04 s fade): the review's film cuts it at the same beat, and the
  hits stay pooled. The fx module hands its handle with each hook, so every running cue is cut for the harpoon it
  belongs to, and a harpoon dropped with its holder cuts what it left running.
- **A recording that lands again later is cut to its first hit under a layer it does not lead**: the rubble's pieces
  landing 0.3 s after its crack read as a second slam under the punch (`late_swell.py` found it, and a rope spin's
  second pass).
- Checked in a Lobby playtest (a client probe took the gun at a booth and held the trigger 3 s): every cue played in
  order on each of six harpoons, the line and drag faded out at the bite, the reel at home, the slam's bag by the
  pile. All 40 takes passed moderation at upload (`PreloadAsync`: Success). Not heard there.

### The Skull Staff (2026-12-06, `Assets/sounds/Review/SkullStaff/`, two rounds, 10 cues and 35 files shipped)

Ten moments: the cast, each skull's bite, its burn-out, the Death's Head due, growing, let out, flying (cut at its
burst), chomping, gulping a body and bursting. Judged on the effect's own "play" film through copies that print its
beats (`patch_fx.py`, the effect preview unedited). The README has every candidate and the levels. What it added to
the method:

- **A toy's clack is two strikes.** Every clack of the clockwork chattering teeth is a pair 36-40 ms apart (the teeth
  bounce), which reads as chattering: a bite takes one strike, cut at the quietest 2 ms between them, then slowed
  (0.55 for a skull's teeth, 0.36 for the Death's Head's). Measure a 1 ms envelope of any object recording used as a
  single hit.
- **A pattern-only refusal is checked by hand, then allowed by name** (`make_round1.py`'s `ALLOW`, the Lich's round 2
  rule): another round's `skyclad_sound_{name}` refused a file downloaded the same day. The round's `fresh_check.py` is
  the Lich's, loaded from the round's own folder so the Lich's scripts count too.
- **"Underwhelming for a mythic" was level first.** Round 1's casts into the crowd held -13.6 to -14 dB over 400 ms
  where the Double Axe holds -9.8 to -10.8, its nine bites a cast under the game's own enemy hit. Round 2 raised the
  cast 4.5 dB, the bites 3.5 (over the hit), the Death's Head's moments 1.5-3, to -11.4 casting and the axe's slam
  level for the burst, and gave the cast weight (round 1's flame alone was "not enough"). Measure a weapon's film
  against the shipped weapon of its rarity before its first round.
- **Wired as the Harpoon Gun is**: `skullFx` plays nothing and calls hooks on its beats; `Client/Utils/skullSounds`
  plays the bank on them (pooled one-shots, the flight a Sound on the head's core part cut at its burst), and
  `SkullStaffController` plays Due 0.3 s after the cast that fills the charge. Checked in an AFK place playtest by a
  client probe wrapping `SoundsCore` (README); Gulp only happens in a match.

### The Flare Gun (2026-12-06, `Assets/sounds/Review/FlareGun/`, two rounds, all d shipped)

Eleven moments: the shot, the flare's flight, the cycle (the barrel thrown open, the case out, the next shell home,
shut, one take on flareAction's beats played at the shot), the spent case landing, the thunk, the stuck flare's burn
(a loop dying down with it), its going out, a burning flare dropped from its dead body, the fire's leap between
bodies, a body catching fire, and one flames loop on the burning body nearest the camera. The README has every
candidate, the picks, levels and where each is played (the data's `Sound` and `CycleSound`, the rest
`Client/Utils/flareSounds` on `flareFx`'s hooks). What it added to the method:

- **A thing with no recording can be built from its nearest neighbours.** The library has no flare burning; the user
  bought the designed flare gun shots (OGsoundFX's Hand Guns pack) and asked for a workaround for the burn. The pick
  is a gas vent's hiss made to sputter by the script (its level jumping every 25-70 ms), a lighter's flame fluttering
  in the wind, frying and scattered flint sparks.
- **`fresh` matches a zapsplat id alone.** The Skull Staff's round names its fire whooshes by id, so the name check let
  round 1 take its shipped torch swooshes and fireball fizzes (its session caught it); the id check then found the
  Fireball's two Zippo flutters too (`make_round1.is_fresh`).
- **Loops are layered from the same start, never by their peaks.** `under` lines a layer's peak up with the head's,
  which moves a loop's seam and lengthens it (a 2.6 s loop came out 3.7 s): `layered` mixes two loops of one length
  from zero, so they stay one seamless loop.
- **Every take ends where it has died away.** "Some end in a snap": three thunks ended 22-25 dB under their peak (a
  layer of sparks cut mid-spark at its end), two ignites 36 dB, the leaps and flights at full level. Round 2 checks
  each take's last 20 ms against its peak (55 dB under, `make_round2.clean_end`), and a scattered layer ends faded.
- **A loop that dies with its thing fades as the square of its level.** The burn's straight fade to nothing was heard
  as snapping at its end; `flareSounds.Lit` writes the burn's Volume as the square of flareFx's `lit`, which reaches
  nothing with no step. The review's files of a loop are heard as the game plays it (`take<N>`), the loop that ships
  beside them (`loop<N>`).
- **"The takes are too different" can be their lengths.** The Out's takes ran 1.0 to 1.8 s; round 2 made every take
  one fuse burning out, one length and one shape, a few percent faster or slower (worst pair 3.4 to 2.4).
- **The juiced d is a starting point, not a rule.** The user took d everywhere but asked for the sparks it added to the
  flight and the leap to go, and the burn's gas lower.
- **Fire is many at once**: a leap or an ignite never plays within 0.083 s of the last (the crossbow's beeps), a fire
  caught from a neighbour plays 4 dB under one passed on, at most four burns play at once (the newest), and the flames
  are one loop that moves to the nearest burning body.
- Checked in a Lobby playtest (a client probe took the gun at a booth and held the trigger): every shot played its shot,
  flight, cycle and thunk, every burn held 1.3 s, fell as the square to 0.01-0.05 and was gone with the out at 2.0 s,
  and the cases and dropped flares landed. All 48 takes passed moderation (`PreloadAsync`: Success). The range deals
  no burn, so the leaps, ignites and flames were not played in Studio (the Game place was in another playtest): checked
  by the code and the review's film only. Not heard there.

### The Gargoyle class (2026-12-07, `Assets/sounds/Review/Gargoyle/`, five rounds, 22 cues and 79 files shipped)

Twenty-one moments (every cue its kinds and `statueFx` play, all silent), four candidates each, judged on the class's
own effect films (`film.sh`: `film/scene.luau` runs `Assets/effects/gargoyle/preview_gargoyle.luau` unchanged, wraps
`statueFx.OnCue` and its Drop, Shatter and Wake to print each cue, and logs the kills under each blow). The Witch's
round machinery is loaded by path. What it added to the method:

- **A placed thing the size of a giant is judged against the giant cues**: the statue's first landings and slams held
  3-11% of their first 150 ms in 150 Hz-2 kHz where the shipped giant blows hold 15-44% (the Lich's guard slam, the
  Cauldron, the axe); `make_round1.mid_to` brings them there at their own body before a round is offered.
- **A lead-in cut from a long rise starts at its plateau**: cut 0.53 s before its loudest moment, a reverse whoosh began
  1 dB under its peak and never swelled. Fade it in from 24 dB under to its beat (`swell`), and measure its 50 ms
  envelope before offering it.
- **A review film shows one of a thing that comes in numbers**: two statues waking 0.12 s apart put every Awakening cue
  on top of its twin, and the user judged none of them ("it's confusing hearing the two at the same time"). Film one,
  close (`film/scene.luau`'s `One`), and leave the many-at-once mix to the game's caps.
- **Recorded stone sliding on stone reads as furniture dragged** ("sounds like moving a sofa"): keep it out of a
  call or a body's shake; the user took it only far under a statue's gather.
- **A band split by FFT pads first**: one FFT over the take wraps the band's ringing round to its end (`mid_to`'s first
  version left a rise 33 dB under the peak in a take's last 0.3 s).
- **The statue's clips changed on 2026-12-07 and its flaps were read off them again** (Animations.md 44, "The
  wingbeat again"): `garg_clips.py beats` prints where each downstroke is fastest (`GargoyleCore.FLAPS`: the hover's
  four at 0.242, 0.992, 1.742, 2.492 s of a 3 s loop) and where it ends (`GUSTS`, for its dust). A flying clip changed
  without those tables read again plays its flaps off the wings.
- **Every wingbeat is heard, on the wing**: "there is no sound for every flap of its wings or movement changes". A
  creature that flies plays a cue on each downstroke of whatever clip is playing, read off the clips' own maths
  (`GargoyleCore.FLAPS`, `statueFx`'s `stepFlaps` on the track's `TimePosition`), and a cue where its movement
  changes (setting off, stopping in the air, diving, leaping, landing). Measure a clip's beats before wiring a flight.
- **No sound where nothing is seen**: a beat with no effect and no motion (the statue's glow going out, already still)
  played a groan "after everything has already passed": take the cue out of the code, not just the bank.
- **A call is a swell, not a hit**: a summon built on a spell's blast and a thump was "like an explosion". Measure each
  layer's rise (30 dB under its peak to its peak) and keep a call's over 0.3 s.
- **"Hollow" is a ring at one pitch, and it can be measured** (`Review/Gargoyle/hollow.py`): rocks knocked and
  bricks set down ring 15-23 dB over their band and are mostly tone; heard as "hollow wood being punched" and "doesn't
  sound like stone" three rounds running. A stone chip is a dry crack, mostly noise: bullets striking concrete or rock
  and bricks crunching on gravel ring 11-15 dB at a flatness of 0.3-0.5. Score a material's candidates before offering
  them, and when a moment comes back twice, offer a dozen in one video, numbered (`make_round5.py`'s `Bites.mp4`).
- **The source rule after the Witch**: her picks' files exactly (`witch_used.py`, as `lich_used.py` did for the Lich),
  and every file named by the reviews shipped since (`shipped_check.py`).
- **A Gargoyle's own flight reuses the statue's wings** (the user's, 2026-12-07: "the same sounds the gargoyle uses for
  the wings and flight"), on the way DOWN (the same day: "the sounds and effects don't happen when the swing goes
  down, happens when the swing goes up"). `Passives/StoneHeart`'s client plays `StatueFlap` on each beat's Flap,
  `StatueLeap` on a hop's or a push's hard stroke (Surge) and `StatueBrake` on a landing and a stop (each covering
  the next 0.3 s of beats), at the wings, played as authored.
  - **A sound that voices a stroke is told by its own attack before the stroke's fastest moment AS DRAWN**: Flap was
    told 0.1 s before the top of the stroke (the take peaks 0.1 s in), and the wings are drawn 0.05 s behind the beat
    on their springs, so it peaked as they finished rising. It is told now so the peak falls where the drawn wings
    are fastest (0.24 of a beat in: `Wingbeat`'s FAST, SHOWN_LAG, FLAP_LEAD). Measure where the motion is fastest on
    what is drawn (a probe of the joint, or the film's angles), never on the clock that drives it.
  - **A hop's and a push's sound is their hard stroke's** (Surge, told in that stroke's Flap's place): played at the
    hop itself it came up to 0.25 s before the stroke, and the push's two-beat take (`StatueWings`) over one visible
    stroke. `StatueWings` no longer plays for a player's flight.
  - **Its own round was offered and the user kept a, what plays today** ("Get A for this sounds round",
    2026-12-07: the statue's wings, moved onto the downstroke, were the pick over two lighter new sounds and a layered
    one) (`Review/Gargoyle/make_flight1.py`, `film_flight.sh`,
    `flight1/preview/A.mp4` to `D.mp4`, the flight's own film with the camera carried with the body): WingFlap,
    WingSurge and WingBrake, a what plays today, b and c two new sounds a size under the statue's (a leathery skin
    beat; a medium wing with a deep whoosh), d both with a soft low push and a cloth snap at the stroke's start. The
    statue's big wings measure 76-89% under 150 Hz (a phone plays nothing): the new big layers are brought to a
    midrange of 0.22-0.25 in their first 150 ms (`mid_to`).
  - **The web's recipe for a skin wing** (2026-12-07): a leather or rubber snap for the transient (the skin going
    taut), a large sheet or tarp for the body, a wind or stick whoosh with its mids taken out for the air, a low
    single-flap sweetener for the whoomph, time-aligned so they "sound like one big flap"; softer hover beats drop the
    snap and the whoomph; about ten variations, shuffled, never the last one again. Game of Thrones' dragons were
    parachutes, canvas, tarps and leather twists; How to Train Your Dragon's a Doppler-shifted wind with cloth and
    leather over it. The library has 23 wing files in all (Fusehive's, four a size), no leather, tarp or umbrella: a
    wing pack is the gap (Bonson's WINGS on A Sound Effect has a designed gargoyle set of 15 single flaps, dragons in
    four sizes and 1,240 dry source flaps; Systematic Sound's Wings In Motion 01 is the dry foley alternative).

### The Freeze Ray (2026-12-07, `Assets/sounds/Review/FreezeRay/`, three rounds, 7 cues and 31 files shipped)

Seven moments: the charge (0.7 s, riding the gun, cut at the shot or the fizzle), the fizzle, the shot (the data's
`Sound`), a body frozen through, thawed, shattered, and each shard into a body (`Client/Utils/freezeSounds` on
`freezeFx`'s hooks, `OnCharge`, `OnChargeEnd` and `OnFizzle` added for it). Judged on the effect's preview scripted for
the sounds (`scene.luau`: freezeFx's own hooks print the beats). The README has every candidate, the picks and the
levels. What it added to the method:

- **A moment within 60 ms of another is carried by it, even far away**: the ray reaches every body on its line 0.06 s
  after the boom, so the shot carries the crack and each body plays the game's own hit; no Crack cue.
- **A charge ends drawn in**: its take falls 26 dB over its last 0.09 s with the crystal's held breath, so the boom
  lands out of a breath and the rise is never cut at its top (the Double Axe's "snaps at the final"). Rebuilt on the
  liked layer: round 1's a ("good but as alone is not enough") with the ice gun's own tail reversed under it (f).
- **A layer laid "under" can vanish by where it is cut, not its level**: the fizzle's power-down was unheard at 8, 3 and
  0 dB under. `from_peak` cut it from its loudest 5 ms and faded it 0.1 s later, which kept only its dull low end: its
  bright wobble sits 0.15-0.45 s into the file and its fall 0.5-0.7 s in. Played whole from its start and leading (the
  crumble 6 dB, the puff 9 dB under it), it was picked. Before raising a layer the user cannot hear, trace its level
  and brightness over time in the take as built.
- **A glittering beam over an ice blast takes the ice**: "the beam takes all the ice / frost sounds" at 7 dB under the
  head. The shot ships without it.
- Checked in a Lobby playtest (a client probe took the gun at a booth): the charge cloned on the Handle at each press
  and cut 0.69 s later at each shot, the shot pooled, a 0.35 s press fizzled and cut its charge; the range's dummies
  die to one ray, so freeze, thaw, shatter and shard were driven through the real freezeFx on dummy ids (three freezes
  at once played one Freeze, two shards one Shard). All 31 takes passed moderation (`PreloadAsync`: Success). Not
  heard there, and not in a match.

### The Shark Launcher (2026-12-08, `Assets/sounds/Review/SharkLauncher/`, three rounds, 9 cues and 34 files shipped)

Ten moments: the launch, the flight (a loop riding each shark), a bite on its way, the dive, the reload and the shark's
voice, the giant's launch, dive and voice its own (`Client/Utils/sharkSounds` on SharkController's hooks). Judged on the
effect's own preview patched to print every beat (`patch_scene.py`: it runs `Assets/effects/shark/preview_shark.luau`
with its hooks wrapped, so the effect session's film stays theirs). The README has every candidate, the picks and the
levels. What it added to the method:

- **A sound that follows how big the thing is**: the shark grows as it flies and its bite is `SharkCore.Power` (0.6 to
  1.3), which the effect session passed to Pass and Dive on request. A dive's Volume and PlaybackSpeed follow it and
  a depth layer swells in past 1.0; the review lays the same rule (`make_round1`'s POWER tables), and the film puts near
  and far dives side by side.
- **"Acute" is high-pitched, and it can be measured**: the spectral centroid of a voice's first 150 ms. The user sent
  back every snarl at 2.3-4.9 kHz ("they don't need acute sounds") and a giant's roar starting at 3.1 kHz ("too acute the
  first part"); the pick starts at 1.7 kHz. **"Like underwater" is a voice with no air**: round 2's Deep One growls held
  0.01-0.03 of their spectrum over 4 kHz; the pick holds 0.16. Score both before offering a creature's voice.
- **A normal thing can stay silent while its big version speaks**: the normal shark has no voice (offered as "No Voice",
  picked), only the giant snarls; size is told by the voice, as by the slowing (the giant is its set's sounds at 0.8).
- **A loop that rides a moving thing** is a Looped Sound on an Attachment the module moves each Step (a `getAt` from the
  fx), started at a random point of a 20 s loop so its many short flights never repeat, faded in and out by its own
  Volume; a voice on the same holder rings on where the thing went in, let go after a cap (an asset that never loads
  never ends).
- Checked in a Lobby playtest (README, "Shipped"); bites on the way and the depth layer were not played in Studio.

### The Boulder (2026-12-08, `Assets/sounds/Review/Boulder/`, four rounds, 15 cues and 62 files shipped)

Twelve moments (the throw in two sizes, the burst in three: one recipe played bigger): the heart lighting, each stone
torn from the floor and snapping into the rock, the crystals growing, the timed press's window, Perfect and Crack (the
holder's own presses), Snap (a timed rock thrown, heard by everybody), the throw riding the rock and cut where it
bursts, a body ploughed through, the burst and each piece's bounce. boulderFx plays nothing and calls one hook,
`boulderFx.OnCue(cue, at, stage, part)`; `Client/Utils/boulderSounds` plays the bank on it. Judged on the
effect's preview scripted for the sounds (`scene.luau`: all eight throws, timed and early presses, the boulder
flattening a lane). The README has every candidate, the picks and the levels. What it added to the method:

- **The library's rock is spent**: the Gargoyle, the Minotaur and the Double Axe took most recorded stone. The round
  built stone from zapsplat's brick packs (`Bricks/`, never opened before) and Epic Stock Media's Fantasy Game stone,
  earth, lava and meteor sets; `hollow.py` kept FilmCow's rocks out (they ring 15-34 dB at one pitch).
- **A "well done" sound must not fall in pitch.** Snap was sent back three times: designed stone was "not satisfying",
  a sci-fi shield deflect "underwhelming", sci-fi power-ups and an anime crunch "too retroish", and 344 Audio's
  jump-start drop "good but sounds like something bad". Measured, that drop is a downer: its brightness falls from 1.7
  to 0.6 kHz over 1.5 s, the shape of a power failing. Taken: its first 0.3 s (the punch, level at 1.6-1.75 kHz) cut
  before the fall, with Gamemaster's harnessed magic rising out of it at the punch's level (brightness climbing 3.6 to
  6.6 kHz). For a reward, trace each layer's brightness over time and keep only what holds or climbs.
- **"Missed" reads as a game's "no", not as material.** A debuff, a crumble and a trickle "doesnt hear as a missed";
  taken: a designed low dark deny, a glass smash with an error tone under it, a lighter's spark that fails to catch
  and a flame blown out as the glow dims.
- **"Like the Fireball" is a pointer to its recipe, by the user's word.** The ignite was rebuilt as torch flames lit
  on the beat and roaring 0.12 s later, with the Fireball cast's own torch family (its unshipped siblings, allowed by
  name in `make_round2.ALLOW`) and no throw in it ("like the cast of the fireball but without a cast").
- Checked in a Lobby playtest by a client probe logging every Boulder Sound by asset id as it played (README); not
  heard there and not played in a match.

### The Mandrake class (2026-12-08, `Assets/sounds/Review/BogMonster/`, five rounds, 33 cues and 116 files shipped)

Thirty-three moments (the 26 cues its kinds, `podFx` and `biteFx` play, the six of the worn Spitter Shoulders, and a
new BiteSwamp), four candidates each, judged on the class's own effect films (`film.sh`: `film/scene.luau` runs
`Assets/effects/bog/preview_bog.luau` unchanged and prints each cue) and the shoulders' film cut from the effects
session's (`film_spitters.py`). The README has every candidate and level. What it added to the method:

- **A review's own scripts are not "another review"**: the Boulder's rule refuses any file any review names and skips
  only its own folder, so a round loading it refused all 30 files its own `make_round1.py` named. A round's check
  rebuilds that text without its own folder (`Review/BogMonster/shipped_check.py`).
- **A film plays what the kind lets through**: a dozen pods spit and hit many times a second, and the SpitterPod kind
  plays a cue again within its gap only from half as far from the camera (`CUE_GAPS`). The film wrapper applies the
  same gaps from the film's camera, or the review hears a rattle the game never plays.
- **A reward's layers are traced before the round**: the level-up's first build fell from 3.4 to 0.6 kHz in 0.25 s
  (a designed plant impact under a chime), the Boulder's Snap shape. Every candidate is now built only from layers
  whose brightness holds or climbs, the impact kept only under 1.2 kHz.
- **A whole-round preview names its sounds by their folders.** Round 1's labels were plain descriptions ("Big Bite: the
  swamp (new)") and the folders cue names (`BiteSwamp/d_Mud_Goo_Drips`): "difficult to match". From round 2 each label is
  the folder it names (`BiteSwamp h: Deep Bubbles Lap`), a pick reads `BiteSnap: picked (d)`, and the README lists what
  each folder still to pick is the sound of (`make_round2.labels_for`).
- **A thing in the world is voiced by its own material, never a game's reward.** A seed landing built on zapsplat's
  designed "positive warm" plant impact was "like a slot machine"; a pod's level-up on chimes and collect jingles was
  "like an agreement in a UI rather than something in the world". A world event that is still a reward (a level bought)
  climbs by its material: a stalk's low creak, then its leaves bursting brighter (`make_round3.pod_grow`).
- **"I need variance to choose from"**: after two rounds of a, b and their mixes for a moment, the user wants a row of
  versions each from its own source family, in a numbered film of the moment (`make_round4.py`, the Gargoyle round 5's
  shape), the game's own shipped sounds included (2026-12-09: "you are not prohibited from giving me something that
  were already in the game"). Offer the row from the start for a moment sent back once.

### The Frog Launcher (2026-12-09, `Assets/sounds/Review/FrogLauncher/`, six rounds, 12 cues and 49 files shipped)

Twelve moments, the bullfrog's five its own (Launch, Hop, Land, Squash, Plop, Croak, Reload; BullLaunch, BullLand,
BullSquash, BullPlop, BullCroak), on `Client/Utils/frogSounds` (FrogController's hooks), judged on the effect's own
preview patched to print every beat (`patch_scene.py`). The README has every candidate, pick and level. What it added
to the method:

- **A source check reads names, not patterns.** `shipped_check.py` matches file names in other reviews' text, and a
  review that names its files as `water_spell_impact_hit_{:02d}.wav` over a range hides them: round 1's landing was
  built on the hit the Shark Launcher's bite ships. Before a round, list each family a candidate draws from and grep
  every review for the family's prefix with `{` after it, then read the numbers (round 2, "Swapped since round 1").
  `Review/used_sources.json` lists shipped sources but stops at 2026-12-02.
- **A quiet loop under busy hits is not heard**: the flight's loop at -26 under hops (-22) and landings (-18) every
  0.3 s was "I didn't even hear it", and the frog has none. A loop earns its place on one long flight (the Shark's).
- **"Too different takes" is answered with one sound**: Reload's packs' takes were sent back for differing; every
  round after built each candidate on one take and copies 1.5-3% slower and faster, the plops too.
- **A merge asked for is laid on the leader's peak, the rest a few dB under**, and a "remix" of several versions is a
  row of different leads, balances and offsets (round 6), each one sound, each at the moment's level so none wins by
  being louder.
- **The library's first real frog** is OpenGameArt's CC0 croaks (Sources); the pick was Gamemaster's actor croak, the
  bullfrog's with a monster toad's lowest croak under it.
- Checked in a Lobby playtest (README, "Shipped"): 49 of 49 passed moderation, every bag played; not heard there.

### Sources

- The library at `/mnt/HDD/Assets/Sounds` gained the user's packs on 2026-11-21: `Balloon/`, `Rubber/`, `Plastic/`,
  `Foam/` and `Sci-Fi Weapons/` (zapsplat, plus glitchedtones' sci-fi elements and the Death Ray), each zip beside
  its unpacked folder, without `__MACOSX`. Packs the user buys land in `~/Downloads/Sounds`. On 2026-11-23:
  `Toy Blocks/` (zapsplat's toy building blocks and Stormwave's Lego Building Bricks), `Bricks/`, `Rocks/`, `Toys/`
  and a robot-tracks pack in `Mecha/`. Packs from before November keep their zips in `Zips/` instead.
- On 2026-11-25, `Dinosaurs/`: KingBell's Dino Sounds, Ririsaurus' Dinosaurs, Smartsound's colossus steps (four to a
  file) and Fusehive's Creatures, Monsters, Beasts, Dragons & Dinosaurs (every creature in every mood, plus body
  falls, thumps, throws, bites, claws, breaths). The only real T-Rex is 344 Audio's (`Sonniss/`), 88% under 150 Hz.
- On 2026-11-28, for the Spider Queen: `Insects/` (Leohpaz's Insectoid Creatures, one small creature in every mood,
  her voice and her young's; zapsplat's nasty bug, cockroach squish, robotic insect chirps), `Monsters/` (zapsplat's
  monster sounds with gore and claws on wood, baby alien with an egg hatching, demonic screeching and growls, deep
  growls, grunts, nasty, sleeping and slime monsters), `Slime/Bubbling`, `Slime/Swamp Mud`, `Slime/Cartoon Splat and
  Squelch`, `Sci-Fi Energy/` (AudioHero), `Epic Stock Media/Fantasy Game` (24-bit only; its metallic magic sting) and
  `Epic Stock Media/Game Weapons Gun & Firearm` (designed explosions and bass hits), and `JSE - Melee Weapons`
  (designed and recorded sword, axe, dagger, mace and rapier draws, blocks, hits, scrapes; each file holds several
  takes in a row). Forge & Fantasy's `IMPACTS/Powerful`, `Axe`, `Bow`, `Crossbow`, `Whip`, `Whip Chain` and
  `Slingshot` were already here. There is still no recording of a spider or of silk.
- On 2026-11-29, for the minigun's spin: `Vacuum/` (zapsplat's vacuum cleaner pack, a Dyson V7 stick close up: motor
  and brush-head bursts each with their own power-on, run and power-off; and the robot vacuum pack, mostly room
  perspective). The only minigun-specific files in the library are Gamemaster's `gun_auto_barrel_spin_*` (slow, med,
  fast: start, loop, stops); there are no minigun shots.
- On 2026-12-03 (zapsplat): `Guitar/` (acoustic guitar foley: nylon strums out of tune, string picks stopped by a
  finger, tuning, a hand sliding up the fretboard, a grab of the neck, set down on carpet or leant on a wall; and
  Dark Harmonics' 33 distorted guitar effects), `Monsters/Monster Fight` (monster hits, hurts and kills, bloody guts
  squelches, small dying screeches, a body thrown against a wall, designed magical / warp / vanish kills: 19 of its
  52 files are already in `Monster Sounds` and `Deep Growls`, the same audio under other metadata) and
  `Impacts/Fantasy Game` (designed rock, gem and glass smashes with debris, chimed glass breaks, heavy thuds, wet and
  magical hits; one file also in `Whooshes/Dark Magic`), its zip in `Zips/`.
- On 2026-12-03, `Kenney/Casino Audio/` (CC0, from kenney.nl, its zip beside it): the library's only real dice (three
  shakes in a cup, throws, grabs) and casino chips, for the Dice Cup. Kenney's free packs download through a signed
  link: GET `kenney.nl/download-link/<the page's data-download-id>` with the page's cookies and Referer returns the
  zip's `url`. Kenney has more CC0 audio packs (Interface Sounds, UI Audio, RPG Audio, checked on kenney.nl): look
  there first for a real object the library lacks.
- BeACastleLord's shard burst ice is Gamemaster `ice_spell_impact_shatter` (01, 02, 03, 05, 06, 08, 10), in this
  library too.
- Gamemaster's sustained sci-fi files and the glitchedtones Force Field, Drone and Hover fade in and out: none is a
  loop. Its only seamless loops here are `fire_large_flames_magic_loop_01`, `sci-fi_forcefield_hum_loop` 01, 02, 06,
  07, 09, `sci-fi_vehicle_spaceship_jet_engine_loop2` and `sci-fi_sub_bass_rumble_loop` (`sfx-inspect --loop`).
- On 2026-12-06, for the Witch class: `Witch/344 SFX - Witch Essentials` (the user's purchase, its zip beside it): 20
  witch cackles (a single laugh to four seconds), five witch's broom fly-bys (Doppler passes, 70-97% under 150 Hz),
  seven cauldron lid movements, three minutes of a cauldron bubbling and fizzing, spoken spells ("Abracadabra" and
  longer chants) and seven long spell-casting drones. Dry, 48 kHz 24-bit stereo. The library's only cackles and broom.
- On 2026-12-06, for the Harpoon Gun (zapsplat, the user's downloads): `Fishing/` (a fishing reel wound with its spool
  clicks, two long and two short hard; fishing nets splashing into water), `Cable/` (Metal Cable Under Tension: thick
  wire hits that rattle and ring, and wobbles and hums under tension; each file holds many hits) and `Tape Measure/`
  (Tape Measure Sounds: metal and plastic tapes pulled out, let go and zipping back into the housing with its clack,
  bent, locked, set down), each zip beside its folder. All 96 kHz; the reel and the tapes are bright (the reel 86-91% of
  its energy over 6.5 kHz, the tapes 86-98% over 2 kHz) and come down a fifth or more to read big. The user turned down zapsplat's rod casts (whooshes, not deep
  enough), its retractable hose reel ("sounds like boxes") and its gas canister air release. There is still no
  recording of a harpoon or spear gun: zapsplat has none, the paid ones are in `Review/HarpoonGun/README.md`.
- On 2026-12-06, for the Flare Gun: `Guns/OGsoundFX - Hand Guns SFX Pack` (the user's purchase on itch.io, its zip in
  `Guns/`), sorted by kind: `Flare Gun` (11 shots, a pop and the flare's rise, 1-3 s), `Hand Gun Shots` and `Bullet
  Impacts` (each with the pack's `Light Versions`), `Bullet Whips`, `Bullet Shell Drops`, `Gun Loading`, `Gun
  Manipulation`; its list and licence in `Docs/`. Designed, not recorded ("made from scratch"), 48 kHz 24-bit stereo.
  The library's only flare gun shots besides Pixel Combat's retro ones. Still no recording of a flare burning (the
  sputtering hiss in flight, stuck in a body, fizzling out): Freesound's CC0 "Road Flares" (frankelmedico) and Airborne
  Sound's Fireworks and Firecrackers (flares, fountains, mortar tubes, crackle) were offered for it.
- On 2026-12-06, for the Skull Staff (zapsplat and Skyclad, the user's downloads): `Whooshes/Fire/` (zapsplat's Fire
  Whooshes, 18 designed fire whooshes, some into an explosion, and Fireball and Flame Whooshes, 37 fireball, flame and
  torch swooshes), `Monsters/Ghost Breath/` (zapsplat's Horror Ghost Breath, 40 ghostly breaths, dry and processed
  with long reverbs, male and low) and `Toys/Chattering Teeth/` (Skyclad's clockwork chattering teeth wound and
  rattling down: the library's only teeth clacking), each zip beside its folder. zapsplat's Demonic Screeching pack
  was already `Monsters/Demonic Screeching`, byte for byte. No pack of skull or bone knocks was bought: the user, "we
  have a lot of impacts for the bone / skull hits, there is not really that much difference".
- On 2026-12-07, for the Shark Launcher (zapsplat, the user's downloads): `Water/`, one folder a pack, each zip beside
  it: watery whooshes (14 designed: slaps, risers, a sudden deep plunge, a heavy splash, a surface shockwave), stone
  splashes, a large stick, a plastic bag and a metal canister in water (drops, throws, drags, submerges with bubbles,
  lifts out), deep water moved at its surface, a bucket poured and knocked over onto grass, gravel, concrete and
  decking, a small waterfall (12 recordings of one to two and a half minutes at 96 kHz: steady rushes that loop) and
  underwater (an underwater explosion, heavy things set down, air let out under water, bubble rises, swims and scuba
  passes, hydrophone splashes, designed underwater whooshes, deep ambiences). The `sp_pack_water_whooshes_and_textures`
  zip is the seven Slava Pogorelsky files already in `Whooshes/Water`, byte for byte: only its zip was kept, beside
  that folder. Still no recording of a shark or of a bite in water.
- On 2026-12-07, for the Shark Launcher's voice: `Monsters/Abyssal Horror SFX Vol.1` (Ririsaurus, the user's download,
  its rar beside it in `Monsters/`): 19 MP3s at 44.1 kHz of a "Deep One" sea creature, short grunts and growls, long
  frothy growls, groans, rumbles (nearly all sub) and two descending calls. Commercial use allowed, no redistribution,
  credit optional (`Ririsaurus_Asset_USAGE.txt`). The library's other fish or sea creature voices are Fusehive's
  `FISH or REPTILE` kinds (the Large ones were T-Rex candidates) and one Vox Bestiae aquatic gurgle.
- Local Stable Audio is not installed (the repo is absent and its weights are gated). ElevenLabs can generate loops
  up to 5 s but costs credits: ask first.
- On 2026-12-09, for the Frog Launcher: `Frogs/OpenGameArt Frog Croaks (CC0)` (four croaks of a real frog, MP3,
  downloaded from opengameart.org/content/frog-croaks, `SOURCE.txt` beside them). The library's only real frog: before
  it, an actor's impersonation (Gamemaster `Animal_Impersonations/frog_deep_croak_*`), a game's monster toad
  (`Beasts/ToadKing_Croak*`) and frog choruses in swamp ambiences. Quiet recordings (peaks near -40 dBFS) with a low
  floor (45 dB under). Packs with many frogs and a bullfrog are in `Review/FrogLauncher/README.md`.

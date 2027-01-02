---
paths:
  - "src/**/Client/**"
  - "Assets/effects/**"
  - "VFX.md"
  - "performance/**"
---

# What a client draws: graphics quality, effects, per-frame cost

### What a client draws (graphics quality)

There is no graphics setting of our own: `GraphicsQualityController` (global) turns the player's Roblox graphics level
into a tier (levels 1-3 Low, 4-6 Medium, 7-10 High; Automatic is High on a PC, Medium on a phone, a step down if the
place cannot hold 45 fps over its first 20 s, and for any later 20 s under 25: scale 0.7, then 0.4, never back up; `tools/lune/graphics.luau`) and a `Scale` (0.4 at level 1 to 1.6 at 10, 1 on Automatic). The norm
is the device's (PC / phone) and the slider moves it. New distances and counts a client spends on (bodies drawn or
animated, numbers, effects) read `Scale()` and follow `OnChanged`; never a settings row for them. The tier also
switches the place's Lighting (Medium: SunRays, DepthOfField off; Low: Bloom, shadows off).

- **No blood, no gore, so the game answers "None" in the content questionnaire** (VFX.md 142): no red drops, cubes or patches off a body or left on a floor; no wounds, severed
  parts or raw flesh, in paint, icons or words. A monster breaks into bricks in colours seen on it (`TEnemy.Pieces`); fire cools gold, orange, dark. Warnings, eyes, cloth and
  light may be red.
- **Every loose pixel is a studded voxel** (VFX.md 105): an emitter built in code with the `block` sprite calls
  `voxels.Dress(emitter)` (`GlobalClient/Utils/voxels`) beside its Texture, and a kit's generator does it through
  `pistol/voxel.py`, the same rule (change both). What lies on the floor, a streak and a flash's heart stay flat.
- **A drawn shape of an effect is smooth, never pixel art** (the user, 2026-12-31, on the Dragon Claw's marks and the slime's splats: "too much pixel art ... see our style of other weapons, the sword how its smooth"): a slash, flame, splat, puddle, scorch or
  floor gouge has clean curved antialiased edges, flowing tones and a soft glow, as the Knight Sword, Double Axe and Scythe; `ResampleMode` Default. Pixel paint is for models; squares are for the flying voxels alone.
  **Smooth is not illustrated** (the user, the same day, on what that brought: "the slime decal looks strange honestly, not fitting the game"; of the painted flames: "wouldn't it be better do the fire like the fire debuff and the fire of the electric guitar"): two or three FLAT close tones
  in a clean simple shape, soft edgeless glows and the studded cubes; no painted flame tongues, no bevel, gloss or glint on a liquid, no dark outline, no comic lines. **Any fire is the house fire** (VFX.md 59, 75, 101, 143: cubes and glow). **A slash is right from beside too**: cuts on a strip bent round
  the swing, never a flat crescent (`SLIME_DRAGON_ROUND3.md`).
- **Solid pieces an effect stands are thinned by hand**: `fxBudget.Share()` of them below High, and one distance check before
  the floor is looked for under each (`minotaurFx.IsNear`, `SpikeShare`): `fxBudget.Emit` covers particles alone.
- **An effect that follows a held tool rides its Handle** (`Client/Utils/heldRide`: a part on a Weld, attachments on a
  welded carrier; in first person the host is `ViewmodelController.GetHandlePart()`), never placed in the world from a
  Handle read at PreRender: the body's lean, the aim's turn and first person's copy move it later in the frame, and
  RunService connections fire last-connected-first. Never on the tool itself (first person's copy is its clone). VFX.md
  section 6.
- **A glow that moves never lives inside a Humanoid's model or on a skinned mesh** (VFX.md 76, performance/17): each is
  one FastCluster, and an `EmissiveStrength` / `EmissiveTint` write (or `Material`, `Size`, `Transparency` crossing 0)
  rebuilds all of it (1.9 ms a dressed avatar, every frame it changes); `SurfaceAppearance.Color` and a Weld's `C1` are
  free. Worn pieces, class marks and held Tools' models are drawn outside the character
  (`GlobalClient/Utils/wornLooks`), so **anything that hides, fades or copies a body covers `wornLooks.Parts` too**, and
  anything that looks into a held Tool asks `wornLooks.ModelOf` / `ToolDescendants` / `CloneTool`, never `tool.Model` or
  `tool:Clone()` (Architecture.md, What a client draws). The glows are kept: never drop one to save the rebuild.
- **A Sound under `ReplicatedStorage.Sounds` comes with no `SoundId`** (a Sound in the DataModel fetches its audio on
  its own: every client downloaded all 2,397 at the join, performance/load-2026-12-13): `SoundsCore` fills it in from
  `GlobalShared.Utils.soundIds` as it is warmed, looked up or played, so a cue is reached only through `SoundsCore`, and
  `warmAssets` fetches only what comes next (the held and next ladder gun, the events in play, the next boss).
  The lobby's screens are the exception (`warmAssets.Shown`: every gun's and look's model behind the player's back, on Low
  let go of once down), so **a new kind of thing a lobby screen puts on show joins it**.
  **A sound is never stopped nor destroyed while it loads**: the engine's sound step stands behind it until it is in (400
  ms a frame at a phone's join, 2026-12-26); one given its id fetches itself, and one let go of comes back with its id given again.
- **Jointed parts (Motor6D) that stand in the world by the hundred go in a Model**, never straight in a Folder or Workspace: loose, the engine
  rebuilds all of them together, parked ones too (45 to 180 ms about once a second, 1 ms in a Model; performance/17). `motorParts` does it.
- **What a scene or a boss needs is built before it, and goes after it, a few pieces a frame** (performance/bench, the T-Rex's scenes): pools by
  `motorParts.Warm` / `brokenFloor.Warm` / a kit's `WarmFloor` while `nextBoss` leads to him, a scene's parts parked at its end and destroyed a dozen a frame,
  the next scene's fetch 1.5 s later. A scene that begins on a cut takes the HUD out with `UiFade.Cut`, never the fade (its groups are a long frame each way).
- **Lettering in the world that the camera moves about goes on `GlobalClient/Utils/facingPanel`, not a BillboardGui**: a billboard's
  every letter is fitted and drawn anew in each frame its size on the screen changes (four signs: 11 of a phone's 48 ms). Thin
  bright edges lose a hairline far off on it: compare pictures first.
- **Every client per-frame hook carries its own MicroProfiler label**: `RunService.X:Connect(frameLabel("Name", fn))`
  (`GlobalClient/Utils/frameLabel`), or a phone's dump shows all our code as one `Script_Client`.
- **UI gestures step at `UiClock`'s rate** (`SetRate`, set by tier: 24 a second below High, slower with a low frame
  rate, never under 8; 60 on High): a new UI clock is a `UiClock.Motion`, never a PreRender of its own writing a
  ScreenGui every frame; the HUD's whole update runs on its steps (`UiClock.HasStepped`). **`UiClock` is required by
  `StarterPlayer.StarterPlayerScripts.GlobalClient.UI.UiClock` everywhere**: each require path is a copy of its own at
  run time, and the rate `GraphicsQualityController` once set on its own copy stepped nothing else (performance/phone,
  round 13).
- **Fetching a sound costs a phone's fight** (15 ms a frame at full pace, `turns/` 2026-12-25; a phone keeps 30 to 200 of
  1,650): `warmAssets` holds its queue back while monsters are about on Low (`HEAR`). A set about to be heard is asked for
  by name (`warmAssets.Next`), never by a `Refresh` on a timer.
- **A screen that ends or covers a run hushes the world** (`SoundsCore.SetHushed(reason, isOn)`: UI, music and voices go on), and **a scene's
  sounds ring on into its black** (`StoryScenesCore.Ring`; the match is held for it), never stopped by the scene itself.
- **A stream of world cues plays on kept voices** (`SoundsCore`: a Crowd clip's one-shots, `crowdVoice`; pools for
  what fires many times a frame), never a Sound cloned and played each time: on a phone each fresh clone loads its
  audio again, and the engine's sound step went 5-6 ms -> 0.4 ms (performance/phone). Below High the Crowd bus is held
  to a few voices at once (`SetCrowdVoices`).
- **What rides on the monsters stops with the match** (`GlobalClient.Utils.heldFx`): a kit made for them is `heldFx.Kit(...)`, an
  emitter, trail or beam of its own carriers `heldFx.Add`ed, and its beats are timed on `heldFx.Now()`, never `os.clock`.
- **Every particle burst goes through `fxBudget.Emit(emitter, count, at?)`**, never `emitter:Emit`: scaled by tier,
  thinned with distance from the camera's focus (none behind it), spent from one estimate of live burst particles.
  Ground warnings (`telegraphFx`) go through `fxBudget.Throw`, whole: a warning is the hitbox. VFX.md section 5.
- **Nothing calls `emitter:Emit` itself: `fxBudget.Emit`, or `fxBudget.Throw` for what must not be thinned.** A window not on show (alt-tab, another desktop) is not drawn while its frames go on, and what is thrown by hand waits whole: minutes
  of an aura came back as one solid block (the user, 2026-12-31). `Throw` notes what throws meanwhile and clears it as the window is back; an emitter's own `Rate` does not pile up. The cards' stand-in (`CardBudget`) has the same functions.
- **A body is never shown in the frame its clip starts in**: the Animator runs after that frame is drawn, so it stands in its rest pose for it (the red
  Queen on the floor, then up on her thread). Start the clip ahead with the body unseen, or hold it under the floor until `GlobalClient/Utils/isPosed`
  says the clip is on it. `EnemiesController` places after the Animator (PreSimulation), so a clip played there from an event or PreRender is on in time.
- **Emitters loose in the world hang on `GlobalClient/Utils/burstHost`** (`New`, `Adopt`, then `Place` / `PlaceAt`), never on an Attachment under
  `Terrain` that is moved itself: each write to an Attachment's own CFrame builds every emitter on it again, off ones too, about 0.1 ms each on a phone,
  and the whole frame waits (2.0 ms a frame in a crowd, +- 0.9; performance/bench/LOOP.md, 2026-12-31). Beams, Trails and lights do not mind. What is given to `Place` was made by `New` or `Adopt`: any other fails.
- **An emitter moved and fired twice in one frame draws only one of the bursts**, and ror and ree draw both: a boss kit
  throws through `Client/Utils/kitLayers` (`Place`), anything else takes its copies in turn.
- **A joint that moves every frame is moved by a Motor6D's `Transform`, never its `C0` or `C1`**: a `C0`/`C1` write
  solves the whole assembly again (4.7 us on a dressed body of 51 parts, against 0.23 us; performance/18). Worn pieces'
  joints are Motor6Ds (`equipmentPieces.Move`), their `C1` at rest; a body pose's `C0` is written only when it moved.
- **A drawn thing is written only when it changes, and sized from a small set**: a row of Beams or Attachments that does
  not move is laid once (each write is an engine call; the axe's slash painted whole each frame was 23 ms of a phone's,
  `axeFx.fadeBeam`), and `kitLayers.PlaceSized` rounds the size asked to steps of 4%: a copy of your own made by size
  needs the same, or it makes copies without end. **"Has it changed" is asked of a
  number you kept, never of the property**: it holds fewer digits, so `part.Transparency ~= 0.04` is true for ever.
- **Below high graphics only the nearest other players wear their aura** (2 on low, 4 on medium: `fxBudget.OthersAuras`,
  `EquipmentWearController`'s `pickAuras`; the user, 2026-12-30): a new kind of aura is held there too.
- **A damped spring stepped once a frame goes through `GlobalClient/Utils/springStep`**, never `velocity += ...` by hand: a
  stiff one gains speed on every slow frame (stiffness 22 at 24 fps threw the Lich's crown out of the world on a phone,
  and was perfect on every PC).
- **What comes between the eye and the fight is drawn see-through** (`GlobalClient/Utils/nearView`, VFX.md 141): a loose piece near the lens by how much of
  the view it fills, a crystal while it stands nearer than the player's own body. `thrownPieces`, `brokenFloor`, the coins, the shards, the admin rains and `meteorPieces` do it by
  themselves; a new thing that flies at the player or stands tall on the map asks `nearView` too. Never a skinned mesh (a rebuild a write), **never any part of a boss's body** (the user, 2026-12-28: a limb gone clear hides the move).
- **A thing of many parts rides one part of it**: every piece on a Weld to its heart, only the heart placed each frame
  (the Boulder: one write a frame where it cost 38).
- **Never `Pixelated` on an appearance built on an EditableImage**: the engine then samples a tiny copy and the whole
  hat came out one flat colour; a painting is drawn 4x and sampled smoothly (`lookPaint`'s SCALE), and ree / ror do not
  show the fault. **A client's editable images share about 78 MiB** (measured 2026-12-07): spend them on the nearest.
- **An effect finds the floor through `GlobalClient/Utils/floorMap.Under`**, never a ray of its own: it reads the map's nav grid (14 us on a phone, a ray 165 to 274) and casts only by an edge, a stair or a drop. Shots, aim and sight keep their rays.
- **What a cast throws is kept and used again** (`motorParts`, `corpseLanceFx`'s lances), never cloned and destroyed each time, and taken as it rises, not all in the frame that asks (performance/20-phone-findings.md).
- **Effects** (VFX.md): a finisher that hits the floor breaks it with `Client/Utils/brokenFloor` (64); a thing far over
  the play is scenery fed to `fxBudget` with the camera's focus as its place (`lichFx.Feed`, `lichFx.Stand`: 67); every
  kit follows the sweep's look (a deep tone among the bright, ramps that end dark, staged beats, sparks that hang:
  VFX.md 68 and 69), filmed before and after (`Assets/effects/vfxpacks/sweep/pair.sh`); **a new kit names the shipped effect each of its own is copied from and is filmed beside it** (VFX.md 144: a whole boss was redrawn for shapes of its own); a beat that waits is
  `delay=` in the template or `Client/Utils/fxLater`, never `task.delay`; **a streak flies thick and glowing and is gone
  before it settles or points down** (69); a new boss's kit follows section 44 (no Neon lines on the floor) and 144 (his shines are the house's, safe ground is the yellow green telegraph with the pads' arrow), an
  explosion the shared glow layers (51). **Fire is the house fire** (`GlobalClient/Utils/houseFire`: square pixels
  cooling while solid, an unlit twin, soot), never a coloured puff or soft glow (the Dragon's too, at a dragon's size: studded cubes over soft edgeless glow, never a painted tongue of flame, which was sent back: VFX.md 149; and a fire that stops burns out, nothing cleared while it is seen), and every emitter of the `puff` sprite
  takes its 2x2 sheet (`houseFire.Sheet`; VFX.md 101). **A light is a soft glow, never a full disc** (86): a PointLight that stays
  peaks at 0.35 with every pulse and flash added in, a flash at 0.8, Range at least 12; past it the light washes its
  own model's paint flat. A preview whose log says `yielded` or `script error` drew nothing.
- The measurements behind all of it, the harnesses to re-run, and how far ree / rur / ror match Studio:
  `performance/optimization-2026-11-26/RESULTS.md`.
- **A weapon in first person**: Viewmodel.md 1, 27 and 28 before any hold (`HOLDS`, `OWN_HOLDS`) or sight is touched: one to three guns a round, tried with `try_hold.py` on a
  copy, shown held and with the right click before it is in the game. A hold without a `Fist` is an old one: never a source to copy. **A melee weapon: Viewmodel.md 20 and 29, Animations.md 89.**

# GOOBER's loaners (the user's go, 2026-12-28)

Every few waves GOOBER drops each player a weapon they do not have, far stronger than theirs, for 15 seconds. Then it runs
dry, their own is back in hand, and GOOBER has another one coming. It is there so that a player stays for "what will I
get next": of 74 first runs 64% cleared wave 5 and 28% wave 10; 33 of the 43 who left standing did so before wave 8.

**The user's words, and what they decide:**

- "give the players one weapon every 5 waves for 10-15 seconds, like a really good one, it can be random from the ones the
  player don't have at that moment and it should feel and be better than the one that the player has at that moment".
- "get the laser cannon at wave 5, get the eye book at wave 10, get the double axe at wave 15 (never in a boss wave)".
- "we can also use weapons of different tiers, but all of them should be for every moment of the game and feel like a big
  power up for those seconds, so if I get for example the spatula when I already have a tier 4 weapon, I need the spatula to
  be like two or three times stronger than my current weapon, so have like more range, damage, etc."
- "In a squad each player should get a different weapon, never give a player something they already have in that game, and
  always should feel like a powerup."
- "it should just come from the sky or something like that, no need to grab it, like in the tutorial the player got the
  minigun, something like that but with coherence, like groober giving it to the players and then it runs out of ammo or
  something and then goober says that it will recharge in 5 more waves and get another weapon."
- Agreed after: the first on wave 3, then 8, 13, 18; for every player; 15 seconds from the first shot; about 3 times the
  kills of the gun in hand; the next one always on the screen as a mystery weapon with its wave; "Make sure its the most
  satisfying and juicier it can be."

On for the live game since the user's word (2026-12-29: "we need to also upload on the update the weapon at wave 3 and every 5 waves"; `LoanerCore.IS_LIVE`); the live switch is `ESystems.Loaners`.
**`LoanerCore.ROWS` is measured on a crowd**: src's rows are on the giants' session's new monster weights, the update of 2026-12-29 went out with rows of its own, measured on the live crowd. After any change to the monsters: `WRITE=1 ... loaners.luau "$PWD" rows`, or a loan is weaker or stronger than told.

## The beats (LoanerCore; the match's clock, both sides)

| When | World | HUD | Sound |
| --- | --- | --- | --- |
| Always, between two | - | the mystery weapon's dark shape and "WAVE 8" | - |
| Its wave has come and nothing else is on | - | the shape wakes | - |
| 0: `Dropped` | the capsule falls out of the sky (through a rock roof: it bores in) onto the floor by the player | GOOBER: "Try this one! It won't last!" | the call, the fall |
| `FALL_SECONDS` 1.6 | lands, throws the crowd near it back | - | the slam |
| + `OPEN_SECONDS` 0.35 | bursts open, the weapon thrown up out of it | - | the burst |
| + `FLY_SECONDS` 0.75 | the weapon slams into the hands (`Weapons.Equipped`), a ring of power, the body and weapon charged | the weapon's name slams, the charge bar full | the power up |
| first shot, or `GRACE_SECONDS` 6 | `Started`: the charge runs | the bar runs down over `CHARGE_SECONDS` 15 | - |
| last `LOW_SECONDS` 4 | the weapon sputters | the bar warns | ticks that climb |
| `Ended` Dry | clicks empty, is thrown away and bursts into bricks; their own weapon comes back up | the bar breaks; GOOBER: "Out of juice! I'll have another in 5 waves." | the dry click, the throw |
| + `DRY_SECONDS` 0.7 | their own weapon in hand | the next shape comes in with its wave | - |

## Rules

- **Beside an event and the upgrade pod, neither waiting for the other** (the user, 2026-12-29: "there is no reason to make one or another wait, the events don't
  stop enemies from spawning so you can still kill them with your dropped weapon"). Never with a boss due or up, a rest, a story scene or the tutorial; while one is
  on, a boss waits (`RoundService.HoldBossArrival(isHeld, "Loaner")`). The next one's wave counts from the wave it came on. Who mans a Siege turret gets theirs as they get off it.
- **Its wave is the last one that OPENED** (`openedWave`), never `RoundService.Round` in `Fighting`: a skipped wave is in `Fighting` for under half a second, and a player
  on auto-skip had their first on wave 11 (`tools/lune/loaners_game.luau`, "auto-skip, killing fast").
- Everybody's comes at the same moment, each by its own player. Who is down gets none that time; who falls with one loses it.
- Never a weapon of their run's ladder, one bought for the run, one they had on loan this run, or one a squad mate gets
  with it. The pick is made as the last one ends and told at once (`Loaners.Next`), so its shape is a true tease.
- Buying the next gun, a weapon pad's or a run weapon level while one is in hand goes through at once and is in hand after.
- Its strength is measured, not guessed: `LIFT` times the kills a second of the gun it replaces, at that gun's level, in the
  crowd of that wave, for every weapon against every gun (`tools/lune/loaners.luau`).
- A melee or short one also reaches further. **What is drawn is what is dealt**: its reach grows through the passives both
  sides shape with (`GlobalShared/Utils/lentGuns`), never a number on one side alone.

## Who holds what (the contract; change it here first)

| Piece | File |
| --- | --- |
| Beats, waves, `IsOut` | `src/Game/Shared/Core/LoanerCore.luau` |
| What a loan makes of its weapon | `src/Global/Shared/Utils/lentGuns.luau` |
| Messages (Meta network) | `blink/Server/Loaners.blink`: `Next`, `Dropped`, `Started`, `Ended` |
| Who gets what and when, the push, the holds | `src/Game/Server/Services/LoanerService.luau` |
| Handing it over and back | `WeaponService.Lend(player, gun, damage)` / `WeaponService.TakeBack(player)` |
| The client's state, one place | `src/Game/Client/Controllers/LoanerController.luau` |
| The capsule and all its effects | `src/Game/Client/Utils/loanerShow.luau` (and `loanerFx.luau`) |
| The mystery weapon, the bar, the name, GOOBER's lines | `src/Game/Client/Controllers/HudController/Loaner.luau` |
| The capsule's model | `ReplicatedStorage.Models.Events.Loaner`, source `Assets/models/Events/Loaner/` |
| Sounds | `Sounds.Events.Loaner.<Cue>`: Call, Fall, Slam, Burst, PowerUp, Held (loop), Low (one over the last 4 s), Dry, Throw, Return, Next, Leave: in the bank since 2026-12-29 |

`LoanerController` listens to the four messages alone and is read by everybody else on the client:

```lua
LoanerController.Next: { Gun: TGun?, Wave: number }                -- the coming one
LoanerController.Loans: { [Player]: TLoan }                       -- the ones on now
type TLoan = { Gun: TGun, At: Vector3, LandAt: number, HeldAt: number,  -- TimeCore.GameClock
               StartedAt: number?, EndsAt: number?, EndedAt: number?, Why: number? }
LoanerController.OnChanged: Signal   -- (player, "Next" | "Dropped" | "Started" | "Ended")
LoanerController.Charge(player): number   -- 1 to 0, 1 before it has begun
```

## The user on rounds 1 and 2 (2026-12-28)

- **The look**: "I Think it would be better to have flames instead of lightning, somewhat like the electric guitar has flames." The weapon burns while it is held (round 3 of the show); the capsule, its landing and the throw drew no complaint.
- **The sounds**: "I don't like most of them." Picked: `Call` C, `Fall` A (the burning shell), `Throw` C, `PowerUp` C "Remove the 'power' sound". Sent back: `Slam` "Sounds really underwhelming compared to other landings / craters sounds", `Burst` "really underwhelming and stop using the 'power' sound, sounds like bubbles". 
- **Round 2 of the sounds** (2026-12-29): "The sounds are not really good, look how we do others". Picked: `Slam` F, `Burst` D, GOOBER's lines E (only the first words). `PowerUp` E "I Think I liked more the one of before though, let me hear it again too". Sent back: `Held` ("the fire kinda goes in and out of 'd'"), `Low` ("Super underwhelming just like tapping a box"), `Dry`, `Return` ("we've made equip sounds before"). `Next` and `Leave` not answered. Round 3 is out (`Assets/sounds/Review/Loaner/round3/`, page 3b): **all 14 are picked** (Call C of round 1, Fall A, Slam F, Burst D, PowerUp K, Held the Fireball's own loop, Low I, Dry J, Throw C, Return G, Next I, Leave I, GOOBER's lines E: only the first words), in the bank, not heard in a match.
- **`PowerUp` is K** (2026-12-29): round 1's C with recording 10 out (`energy_force_spell_loop_03`, "literally the one that you labeled 'bubbles raising'") and nothing else. `Call` is round 1's C exactly as picked (`round1/Call/C_*.wav`): its pump charge was taken out in round 2 and nobody had asked for it.
- **The fire** (round 3 of the look) is out: A the Guitar's orange, B GOOBER's blue (`Tune.FIRE` in `loanerFx`), theirs to pick: **B, GOOBER's blue** ("Blue is better.", 2026-12-29). "the fire is like the one of the electric guitar just like I've said, right?": it was not whole, so round 4 is the Guitar's own fire (its emitters, sizes and rates) on every weapon.

**The user on the blue fire (2026-12-29):** "Good, but why they don't read as full in first person? From that perspective it looks like the particles come mostly
from the right". So in first person the whole weapon burns, both sides alike: the aim is kept clear by low flames near the crosshair, never by moving the fire to one side.

## Rules added as it was built (2026-12-28, each still the user's to change)

- While a loan is out the next two countdowns are skipped (`LoanerCore.RUSHED_WAVES`; 0 turns it off): wave 3 is 8 monsters, and a charge over an empty map is no gift.
- **Only Epic, Legendary and Mythic weapons** (`LoanerCore.LEAST_RARITY`; the user, sent a Pistol, 2026-12-29: "its supposed to come good weapons", "leave the legendary to mythic or epic,
  legendary and mythic"): 19 of the 36. One who has had them all starts over.
- A weapon they do not own in the lobby comes first, then the rest.
- With less than half of its wave left it waits for the next one.
- `BOOSTED` holds `FireRate` too, and the slam throws back what is within `PUSH_REACH` (14). Every loan is measured (`tools/lune/loaners.sh`): twice the kills of the gun it stands in for at the least, about 4 times in the middle. The Whip's gets no more reach.

## The capsule's rig (what the model gives and the show moves)

**Its coat is A, GOOBER's own jacket** (the user, 2026-12-28: "Go with A"; `Assets/models/Events/Loaner/`, Models.md 144). B, the drop pod's
white panels, stays in `crate/` and is not uploaded. A goes up once the biggest weapons have been seen between its claws.

`Loaner`, a Model about 3 studs wide and 5 tall standing on its foot (pivot at the foot's middle, +Z its front), GOOBER's own
make: his screen face on its nose, his colours. Every piece one MeshPart, joined to `Body` by a Motor6D of the piece's name, its
C0 at the hinge so the show writes only `Transform`:

- `Body`: the shell's foot and the cradle the weapon stands in. Attachments `Cradle` (the weapon's middle, +Y up), `Jet` (under
  it, the way the braking fire goes), `Ring` (at the floor).
- `Petal1` to `Petal4`: the shell's four sides, hinged at their foot, +Transform angle about their own X opens them outward.
- `Nose`: the cap with GOOBER's face, blown off as it opens. Attachment `Face`.

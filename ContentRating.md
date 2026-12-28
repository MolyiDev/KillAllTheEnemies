# Content rating: what the game may show

Roblox's content questionnaire sets the age rating in every country. The answers must be true of everything the game draws, says and names, so anything new is checked
against this page first. Settled with the user in December 2026.

**The no-blood round is live since 2026-12-27, 19:41 (Game 3748, Lobby 3750, AFK 684), so None is the true answer for blood and gore.** Going back to an older version of a place makes it untrue again.

## What the answers are

| Section | Answer |
| --- | --- |
| Violence | Yes, against humans and non-humans: fantastical, pixelated, reactions unrealistic (bodies break into toy bricks), often from a distance, rarely close up |
| **Blood and gore** | **None** (with the line above), and no blood apart from violence either |
| Fear | Scary, very often; never horrifying |
| Crude humor | Only a burp, the Animal Box's; nothing else (no farts, vomit, dung or toilets) |
| Language, sexuality, gambling, drugs, alcohol, tobacco | No |
| Digital purchases | Yes, random items for Robux too; no trading between players, no cash prizes |
| Players can talk | Yes, by Roblox's own chat, with its blocking, reporting and moderation |

What "None" is worth, from the questionnaire's own preview: Europe 16 -> 7, most of the world 16+ -> 7+, the Americas Teen -> Everyone 10+, Taiwan 18+ -> 12+, Saudi Arabia 16 -> 12.

## The look that goes with it

The rule with its reasons is VFX.md 142, for paint Textures.md (its top). In short:

- **A monster breaks into dry bricks in colours seen on it.** Nothing wet leaves a body, whatever its colour: green or glowing blood is still blood to Roblox.
- **Nothing red stays on a floor**: soot with the fire's heat in it for a moment, or the cut stone glowing.
- **A solid cube with no light of its own is burnt brown, never dark red.** Fire cools gold, orange, dark.
- **A body stays whole until it bursts into bricks**: no head, limb or jaw comes off, no wound, no raw flesh, no severed part as a prop, relic, icon or cosmetic (a mask instead of a head). Bare bone is
  fine, over a dark hollow, never over red.
- **An execution is a move, not a mutilation**: the Spider Queen's cocoon (Animations.md, `ExecuteKill`) is the example.
- **No blood, gore, wound or bleeding in a word a player reads**: Red Moon, Dark Magic, SQUASH!.
- **Red is fine as a colour**: warnings, eyes, cloth, stone, wax, crystals, eggs, light, the red family's bodies.
- **It is never a censored version**: the bar is "the most satisfying and juicier it can be", with no more parts or particles than what it replaces.

## Not in the game now, and not to come back as they are

- **The green zombies** (`Assets/models/Enemies/Zombie`): the third design has its belly gone to the spine, its skull open and a shin lost, and the first two have the infection run down their shirts in
  dark streaks. The mummies and the miners are what the maps use. Before a zombie is put in again: no streaks, and the third design whole.
- **The severed zombie head** (Models.md 127), the Spider Queen's bite and the `AnimeOverkill` burst.

## Before something new ships

1. Would somebody who has never seen the game say it bleeds? Look at a still of its reddest moment, on a pale and on a dark floor.
2. `Assets/effects/noblood/audit/scorch/scan.py` finds dark red cubes and floor marks in the effect kits. It cannot see colours worked out while the game runs, nor pictures inside a map.
3. If it would change an answer above (a new kind of random item, a joke, a drink, an execution), tell the user before building it: the questionnaire has to be sent again.

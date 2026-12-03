# vs

Combat prototypes for a new fantasy RPG, built on Hollowbound's sprites. Plain JavaScript on a 2D canvas,
no build step, no dependencies.

```bash
python3 -m http.server 8300     # from the repo root, then open http://localhost:8300/
```

## Forsworn (`index.html`, the front page)
Turn-based, two heroes against a line of enemies in a hall ten paces long. The whole system is oaths:

- **An oath is a rule you bind yourself to, for power.** Stand Fast (never give ground: blows land softer),
  No Quarter (strike every turn: +3 damage), Vengeance (strike only whoever last struck you: double),
  Death Mark (that one dies within three turns: a bonus against it, and heal and act again if kept).
  One new oath a turn, three at most.
- **A broken oath ruins its owner**: every oath they hold is stripped, they are wounded for each, stunned, and
  take double damage while shamed. The more you have sworn, the stronger you are and the less you can do.
- **Enemies are sworn too, and their oath is their weakness.** A Gaoler swears on its first blow to strike
  every turn: leave it nothing in reach. A Revenant will not give ground: shove it. A Crawler is never
  touched twice in a round: touch it twice. The Executioner marks one of you for death: keep them alive.
- **Everything is open.** Each enemy's next action is written beside it and recomputed as you move, including
  "its oath will break" and a warning when ending the turn would break one of yours.

Checked with a script that looks one turn ahead: allowed to swear, it wins all three fights (14 turns, 15 and
22 life left); forbidden to swear, the same script dies in the second fight. Not played by hand.
`window.OATH` exposes the rules as plain functions on a state object.

## The Blade Remembers (`blade/`)
You are the sword; the hero holding you has a mind of their own. Four systems that feed each other:

- **The edge.** The blade follows the pointer or a finger as far as the bearer's arm allows. Damage comes from
  how fast the edge is moving when it passes through something. A blade lying between the bearer and a blow
  turns the blow; a thrown bone can be cut back at its thrower.
- **The bearer.** Each class has a temper (the Paladin holds ground, the Rogue hangs back and runs, the
  Barbarian charges, the Sorcerer keeps away) and a will. Pull past arm's reach and you drag them, as far as
  their will allows. Five kills together and a bearer grows bold.
- **Thirst.** Kills fill it. When full, `Space` takes the hand for seven seconds: the body goes where you
  point and cuts deeper, and it burns the bearer's life.
- **Engraving and rumour.** A bearer who dies holding you leaves a gift in the steel for good (ward, reach,
  bloodletting, cinders). You lie on the floor until you gleam at a passer-by. After three dead, Paladins
  refuse you; after two, Barbarians come looking. Five dead ends the run.

Checked with a script, not by hand: a pointer sweeping through the nearest foe reached wave 15 with 176 kills
over five bearers in six minutes; a blade held still lost all five bearers in wave 1. `window.BLADE` exposes
the state, the pointer and `step()`.

## Lanternfall (`lanternfall/`)
Your shadow does the fighting. Blows land on shadows, never on bodies, and a shadow is bigger the nearer
its owner stands to a flame: longer reach, harder blows. A shadow at least 1.4 times its target's height
crushes it for double.

| | |
|---|---|
| Move | `A` `D` or the arrows |
| Lantern | `E` sets it down or picks it up (hands full while carried: no striking); `F` throws it |
| Strike | `J` or `Space`: every shadow you cast swings once |
| Shutter | `Q`: no light, no shadow; nothing can hurt you and you can hurt nothing |
| Braziers | `E` beside one lights or snuffs it; two lights give everyone two shadows |

Three waves in one hall: two Bone Gaolers; three more with a Cell Crawler that runs for your flame and
puts it out; then the Tallowsteel Executioner, who carries his own brazier until enough blows knock it
from his hand. Touch buttons appear on a phone.

Balance was set with a script, not by hand: standing beside the set-down lantern and striking wins about
three times in four with little life left; standing far from it, or never setting it down, loses.
`window.LANTERN` exposes the state and `step()` for such scripts.

## Seven Worlds (`sevenworlds/`)
The earlier prototype: one fight run in seven dice-divergent copies under one input. Kept for reference.

The sprites (`hero`, `gaoler`, `crawler`, `revenant`, `boss`, `rogue`, `barbarian`, `sorcerer`) are cut from Hollowbound's art.

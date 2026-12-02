# vs

Combat prototypes for a new fantasy RPG, built on Hollowbound's sprites. Plain JavaScript on a 2D canvas,
no build step, no dependencies.

```bash
python3 -m http.server 8300     # from the repo root, then open http://localhost:8300/
```

## Lanternfall (`index.html`)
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

The sprites (`hero`, `gaoler`, `crawler`, `revenant`, `boss`) are cut from Hollowbound's art.

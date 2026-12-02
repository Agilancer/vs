# vs

**Seven Worlds**: a combat prototype. One fight runs in seven copies of the world at once, all taking the
same input, each rolling its own dice. Strike while your selves stand together; collapse onto the world
where luck went your way.

## Run
```bash
python3 -m http.server 8300     # from the repo root, then open http://localhost:8300/
```
One page, plain JavaScript on a 2D canvas, no build step and no dependencies.

## Controls
| | |
|---|---|
| Move, jump | `A` `D` or the arrows, `W` |
| Strike | `J` or `Space`: every self standing in the same spot adds to the blow |
| Gather | `E`: draws your selves back to the middle one |
| Fork | hold `Shift`: every other self walks the opposite way |
| Collapse | `1` to `7`, or click a world plate: that world becomes real for all seven |

Hover a world plate to see that world alone. Touch buttons appear on a phone.

## What is here
Three waves in one flat hall (two Bone Gaolers; a Rust Pike Revenant with two more; the Tallowsteel
Executioner, whose shout throws each self a different distance). A self that dies takes its world with it.

Not built yet: Borrow, ledges, loot graded by how many worlds a creature died in. Balance is untested by hand.

The four sprites (`hero`, `gaoler`, `revenant`, `boss`) are cut from Hollowbound's art.

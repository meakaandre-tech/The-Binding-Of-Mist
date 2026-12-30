# The Binding of Mist

A first-person open-world action RPG with factory building. This is the movement test: every move, a timed course, rideable spark pipes, a steam engine and a smelter.

Open `project.godot` in Godot 4.8 and press F5.

| File | What it does |
| --- | --- |
| `player.gd` | Movement. The numbers worth tuning are at the top |
| `world.gd` | Builds the map, course, buildings, plants, mist and times of day |
| `kit.gd` | Small modelling kit: rounded boxes, lathed shapes, tubes, rivets |
| `hud.gd` | Stamina, timer, help and settings |
| `shaders/` | The painted look |
| `tests.gd` | 28 movement checks: `godot --headless --fixed-fps 120 --path . -- test` |
| `tour.gd` | Measures frame rates and saves pictures: run a build with `-- tour` |

The font is Baloo 2, under the SIL Open Font License (`fonts/OFL.txt`).

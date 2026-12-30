# The Binding of Mist

A first-person open-world action RPG with factory building. Playable so far: every move, a timed course, rideable spark pipes, a working steam engine, and three goblin camps to fight with a hammer or a rifle.

## Install on Arch or CachyOS

Add the game's repository once:

```
printf '\n[binding-of-mist]\nSigLevel = Optional TrustAll\nServer = https://github.com/meakaandre-tech/The-Binding-Of-Mist/releases/download/latest\n' | sudo tee -a /etc/pacman.conf
sudo pacman -Syu binding-of-mist
```

It then shows up in your app launcher, and normal system updates keep it current. Packages are not signed, so you are trusting this GitHub repository. To remove it, run `sudo pacman -Rns binding-of-mist` and delete those lines from `/etc/pacman.conf`.

## Work on it

Open `project.godot` in Godot 4.8 and press F5.

| File | What it does |
| --- | --- |
| `player.gd` | Movement. The numbers worth tuning are at the top |
| `world.gd` | Builds the map, course, buildings, plants, mist and times of day |
| `kit.gd` | Small modelling kit: rounded boxes, lathed shapes, tubes, rivets |
| `hud.gd` | Stamina, timer, help and settings |
| `shaders/` | The painted look |
| `weapons.gd` | Hammer and rifle. Damage, reach and speeds are at the top |
| `goblin.gd`, `camp.gd`, `thrown_rock.gd` | Goblins, their camps and the rocks they throw |
| `sfx.gd`, `fx.gd` | Sounds made in code, and chips, puffs and tracers |
| `tests.gd`, `tests_combat.gd` | 28 movement and 21 combat checks: `godot --headless --fixed-fps 120 --path . -- test` |
| `tour.gd` | Measures frame rates and saves pictures: run a build with `-- tour` |

The font is Baloo 2, under the SIL Open Font License (`fonts/OFL.txt`).

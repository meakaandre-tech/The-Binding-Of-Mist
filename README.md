# The Binding of Mist

A first-person online RPG in the making. Playable so far: every move, a timed course, rideable pipes, and three skeleton camps to fight with a sword or a submachine gun, alone or online with up to 16 friends. The small factory from an earlier version is still there when you play alone.

## Install on Arch or CachyOS

Add the game's repository once:

```
printf '\n[binding-of-mist]\nSigLevel = Optional TrustAll\nServer = https://github.com/meakaandre-tech/The-Binding-Of-Mist/releases/download/latest\n' | sudo tee -a /etc/pacman.conf
sudo pacman -Syu binding-of-mist
```

It then shows up in your app launcher, and normal system updates keep it current. Packages are not signed, so you are trusting this GitHub repository. To remove it, run `sudo pacman -Rns binding-of-mist` and delete those lines from `/etc/pacman.conf`.

## Play online

Press Esc, type a name, then **Host a game**, or put in a friend's address and press **Join**. The host's menu shows the address to share.

- On the same wifi, that address is all you need. If joining fails, the host's firewall is probably blocking it: `sudo ufw allow 24500/udp`.
- Over the internet, the host also has to forward UDP port 24500 on their router, or both players can use a private network such as Tailscale.

To keep a world running without playing in it, run a server: `binding-of-mist --headless -- server`. Online, skeleton camps come back about 90 seconds after they are cleared, building is off, and players can't hurt each other yet. There are no accounts and nothing is saved online yet.

## Work on it

Open `project.godot` in Godot 4.8 and press F5.

| File | What it does |
| --- | --- |
| `player.gd` | Movement. The numbers worth tuning are at the top |
| `world.gd` | Builds the map, course, buildings, plants, mist and times of day |
| `kit.gd` | Small modelling kit: rounded boxes, lathed shapes, tubes, rivets |
| `hud.gd` | Stamina, timer, help and settings |
| `shaders/` | The painted look |
| `weapons.gd` | Sword and gun. Damage, reach and speeds are at the top |
| `arsenal.gd` | Every enemy weapon and attack: timing, reach, damage. The place to add or tune them |
| `skeleton.gd`, `camp.gd` | The skeletons and their camps |
| `shot.gd`, `zone.gd` | Arrows, bolts, hatchets and hexes; shockwaves, arrow rain and bone spikes |
| `factory.gd` | The factory: machines, belts, spark, recipes, costs and saving. Numbers are at the top |
| `builder.gd`, `shapes.gd` | Build mode, and the placeholder building models |
| `art/` | Blender files. `gear.py` recolours the guns. `people.py` dresses the characters. `gun_parts.py` takes all 29 guns apart into `gun_parts.blend` and `models/gun_parts.glb`, with the joining points in `models/gun_parts.json`. `smg.py` makes the older gun, no longer used |
| `arms.gd`, `gear.gd` | Your own arms in first person, moved by the library animations, and the sword and gun, put together from parts |
| `hold.gd` | Locks both hands to the hold points of the gun's parts, whatever the animation does. The points are in `models/gun_holds.json`, made by `art/holds.py` |
| `bullet.gd` | Rounds that fly from the tip of the barrel the way it points |
| `net.gd`, `avatar.gd` | Online play: the server, joining, and how other players look |
| `town.gd`, `art/town.py` | The first town, and the script that builds its houses from the village pack |
| `art/skeleton.py`, `art/fights.py` | Rigs the skeleton, readies the weapons, and animates the attacks |
| `art/people.py` | Dresses the character models and gathers the animations they use |
| `sfx.gd`, `fx.gd` | Sounds made in code, and chips, puffs and tracers |
| `tests.gd`, `tests_combat.gd`, `tests_factory.gd` | 28 movement, 56 combat and 33 factory checks: `godot --headless --fixed-fps 120 --path . -- test` |
| `tests_net.sh`, `tests_net.gd` | 24 online checks with a real server and three players: `./tests_net.sh path/to/godot` |
| `tour.gd` | Measures frame rates and saves pictures: run a build with `-- tour` |

See [CREDITS.md](CREDITS.md) for the people whose work is used here.

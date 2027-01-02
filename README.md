# The Binding of Mist

A first-person online RPG in the making. Playable so far: every move, a world of meadow, pine forest, autumn wood and desert with a town, a climbing rope and two ziplines, and three skeleton camps to fight with a sword and guns you build from parts, alone or online with up to 16 friends.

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

To keep a world running without playing in it, run a server: `binding-of-mist --headless -- server`. Online, skeleton camps come back about 90 seconds after they are cleared, and players can't hurt each other yet. There are no accounts and nothing is saved online yet.

## Work on it

Open `project.godot` in Godot 4.8 and press F5.

| File | What it does |
| --- | --- |
| `player.gd` | Every move and its rules: speeds, stamina, dashes, wall jumps, ledges. The numbers worth tuning are at the top |
| `hero.gd` | The physics that carries them out: one mass on a spring for legs, moved only by forces. Start with `-- old` for the player before it |
| `poses.gd` | The still poses your body is made from: walking, running, standing, holding a gun and dying come from a soldier animation pack |
| `art/soldier.gd` | Turns that pack into moves for our skeleton. The result, `models/soldier.res`, may not be shared, so it's in the private repository `binding-of-mist-private`, where the package build gets it. Without it the older poses are used |
| `moves.gd`, `art/hands.gd` | How the hands hold, run with, draw and load a gun, from a first person animation pack. Your real body's hands follow it and the arms are worked out from there, for everyone. The script makes `models/hands.res`, which may not be shared either, so it's in the same private repository. Without it `puppet.gd` works the hands out itself |
| `puppet.gd` | Everything between the poses, worked out each frame: stride, bounce, lean, feet on the ground, hands on the gun. The hands slide round the handle and the elbows swing so no wrist bends too far (`_settle`) |
| `stow.gd` | The weapon you aren't holding, on your back or hip, and what falls out of your hands when you die |
| `world.gd` | Builds the land, desert, trails, grass, mist and times of day |
| `nature.gd`, `art/nature.py` | Plants every tree, rock, cactus and flower, and hangs the rope and ziplines. What grows where is in `build()` |
| `wilds.tscn` | The endless land, made from a seed while you walk. Open it and press F6; G makes another land, and `-- seed=123` starts a certain one. Only for playing alone so far, without a town |
| `wilds.gd` | The shape of that land as pure numbers: height, the six kinds of land, trails and landmarks. The numbers worth tuning are at the top |
| `wilds_chunk.gd` | What grows on each 64 m of it, made on other threads. How thick the woods are is in `_wood()` |
| `wilds_world.gd` | Puts the pieces around you and clears away what you left behind. How far you can see is at the top, and so is who holds the skeleton camps and how soon they come back |
| `tests_wilds.gd` | Checks it: `godot --headless --fixed-fps 120 --path . wilds.tscn -- seed=7 wildstest` |
| `kit.gd` | Small modelling kit: rounded boxes, lathed shapes, tubes, rivets |
| `hud.gd` | Health, stamina, crosshair, help and settings |
| `shaders/` | The painted look |
| `weapons.gd` | Sword and gun. Damage, reach and speeds are at the top |
| `arsenal.gd` | Every enemy weapon and attack: timing, reach, damage. The place to add or tune them |
| `skeleton.gd`, `camp.gd` | The skeletons and their camps |
| `shot.gd`, `zone.gd` | Arrows, bolts, hatchets and hexes; shockwaves, arrow rain and bone spikes |
| `art/` | Blender files. `people.py` dresses the characters. `holds.py` works out how hands close round things. `payload.gd` holds the rockets and bombs for guns that fire those |
| `art/spark_guns.blend`, `art/spark_guns.py` | All the guns, our own, which run on spark and are loaded by hand, cell by cell. `python art/spark_guns.py hands` only works out again how the hands close round the handle. `finger` does the same for the trigger finger: along the gun, on the trigger, and pulling it. A core with a `gun_Trigger` object has a trigger that moves. The script turns the blend file into `models/spark_guns.glb`, works out where the hands go, draws their pictures for the inventory, and holds their colours. Their numbers are in `SPARK` in `guns.gd`, the loading is `_load_cells` in `weapons.gd`, and the hand that does it `_cells` in `puppet.gd` |
| `view.gd`, `debug.gd` | Third person (F5) and the lines that show what the animation works from (F3) |
| `arms.gd`, `gear.gd` | Your own arms in first person, moved by the library animations, and the sword and gun, put together from parts |
| `hold.gd` | Locks both hands to the hold points of the gun's parts, whatever the animation does. The points are in `models/spark_guns.json`, made by `art/spark_guns.py` |
| `stride.gd` | Standing upright, and running from two poses rolled along by how far you have moved (F4 switches to the old run) |
| `spring.gd` | A spring that moves the same at any frame rate. The lean in `avatar.gd` is the first thing on one |
| `ease.gd` | Makes one animation flow into the next, for you, other players and skeletons |
| `guns.gd` | Every number a gun part brings, random guns and their names. The place to tune guns |
| `bag.gd`, `inventory.gd` | What you carry, and the screen E opens: the gun pulled apart, the parts that fit along the top, its numbers, and your other guns |
| `bullet.gd` | Rounds that fly from the tip of the barrel to the crosshair |
| `net.gd`, `avatar.gd` | Online play: the server, joining, and how other players look |
| `town.gd`, `art/town.py` | The first town, and the script that builds its houses from the village pack |
| `art/skeleton.py`, `art/fights.py` | Rigs the skeleton, readies the weapons, and animates the attacks |
| `art/people.py` | Dresses the character models and gathers the animations they use |
| `sfx.gd`, `fx.gd` | Sounds made in code, and chips, puffs and tracers |
| `tests.gd`, `tests_combat.gd`, `gym.gd` | Movement, world and combat checks: `godot --headless --fixed-fps 120 --path . -- test`. The gym is a test course that only exists while they run |
| `tests_smooth.gd` | Plays a routine and lists every sudden jump of the hands, gun, body and camera: run with `--fixed-fps 60 -- testsmooth`. Add `rifle`, `female` or `outside` for the full gun, the other body, or the body as others see it |
| `tests_poses.gd` | Takes pictures of both guns on both bodies in every pose, each part of loading and changing weapons, through your eyes and from the left, right and below: run with `--fixed-fps 60 --windowed --resolution 1280x720 -- testposes`, and `only=ready,swapping` (say) for just those |
| `tests_hands.gd`, `art/touch.py` | Measures how far any finger goes into the gun or the other hand, and how far the wrists bend, through the whole loading: run with `--fixed-fps 60 --windowed -- testhands out=/tmp/hands.json`, then `python art/touch.py /tmp/hands.json` |
| `tests_twin.gd` | Compares how you look to others with how you really look, while aiming, turning, shooting and loading: run with `--fixed-fps 60 --windowed --resolution 1280x720 -- testtwin out=/tmp/twin` |
| `tests_net.sh`, `tests_net.gd` | 29 online checks with a real server and three players: `./tests_net.sh path/to/godot` |
| `tour.gd` | Measures frame rates and saves pictures: run a build with `-- tour` |

See [CREDITS.md](CREDITS.md) for the people whose work is used here.

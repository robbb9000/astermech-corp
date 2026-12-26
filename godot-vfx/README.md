# Emberclimb playtest and the Arcane VFX kit

Open `project.godot` in Godot 4.5 and press F5 to play **Emberclimb** (`game/`): a small climbing and gliding game for
computer, phone and browser. Light five braziers with any ability; each adds a spark, which lets you climb taller cliffs,
up to the summit beacon. Ash shades chase you and steal sparks, but cannot kill you.

| Key | Phone | Action |
|---|---|---|
| WASD | left thumb | walk; push into a cliff to climb |
| Space | Jump | jump, again in mid-air to hop, hold to glide |
| F, Q, C / R (or 1 to 4) | round buttons | three abilities / ultimate |
| Tab | portrait, top right | change hero |
| E | Talk | talk |
| Right-drag or arrow keys | drag on the right | turn the camera |
| P / M / F11 / Esc | pause button | pixel size / sound / full screen / pause |

| Hero | Abilities | Ultimate |
|---|---|---|
| Mage | Arcane Bolt, Seekers, Arcane Orb | Arcane Torrent |
| Rokan | Fire Punch, Flame Whip, Ember Dash | Inferno |
| Izhan | Tide Blade, Riptide, Whirlpool | Tidal Wave |
| Torren | Boulder, Stone Guard, Quake Leap | Mountain's Wrath |
| Seryth | Longshot, Fan Volley, Thorn Vault | Rain of Arrows |
| Brannoc | Hammer Throw, Shield Rush, Sanctuary | Judgement |

Where to change things:

- Heroes' looks, dialogue, ability names and cooldowns: `game/heroes.gd`. What each ability does: `game/powers.gd`.
- Movement feel: the top of `game/hiker.gd`. Shades: `game/shade.gd`. Buttons and text: `game/hud.gd`.
- The mountain's steps: `TIERS` in `game/island.gd`. Brazier places: the top of `game/hike.gd`.

Checks, each about a minute with `godot --headless --path . --fixed-fps 30 -- <check>`: `--abilities` (every ability hits
a shade and lights a brazier), `--gate` (each cliff needs the right number of sparks), `--bot` (plays it through).
Browser version: `web/build.sh <godot> <folder>`.

To see the spells on their own, open `demo/demo.tscn` and press F6. The project uses the Compatibility renderer.

---

# Arcane VFX for Godot 4

Low-poly stylized spell effects, built entirely from code and shaders, with no textures or imported models:

| Effect | Scene | What it does |
|---|---|---|
| **Arcane Bolt** | `vfx/arcane_bolt.tscn` | Fast, straight violet missile. Crystal core in a pulsing shell, three circling shards, a two-layer trail, shed sparks, a muzzle flash, and an impact with a ring, a rune mark and sparks. |
| **Arcane Seeker** | `vfx/arcane_seeker.tscn` | Slower magenta homing missile. Launches off at an angle and curves in. Three motes spiral round it, each drawing its own ribbon. Fire several for a volley. |
| **Arcane Torrent** (ultimate) | `vfx/arcane_torrent.tscn` | Channelled beam. Energy rushes into the hand behind spinning sigil rings, then a huge beam punches out. It turns slowly, so you sweep it across enemies, and it stops at the first thing it hits. Streaming energy, twisting ribbons, sparkles, and a burning impact point with sparks and a ring. |
| **Gravity Rift** | `vfx/gravity_rift.tscn` | Placed at a point. A swirling magenta vortex with a dark centre tears open on the ground, and an orb of churning energy hovers above it, pulling motes in. After a few seconds everything is sucked into the orb, which bursts and blasts the vortex outward. |
| **Arcane Orb** | `vfx/arcane_orb.tscn` | Energy spirals into the hand and forms a glassy orb with a white-hot core and cyan arcs. It floats forward trailing pink and cyan ribbons, passes through enemies (sparks on each), then implodes and detonates: a spiky flash, debris, a jagged ground ring, rising sparks, ground lightning, a ring of sparkles, smoke and a glowing ember scorch. |

Paused for later (not in the demo): the channelled Arcane Missiles stream, the Great Fireball and the Arcane Comet, in `vfx/paused/`.

Made with Godot 4.5. They should work in Godot 4.3 or newer, and in the Forward+, Mobile and Compatibility renderers.

## Try it

Open the folder in Godot and press Play. The demo scene is `demo/demo.tscn`.

- **1:** Arcane Bolt
- **2:** a volley of 3 Arcane Seekers
- **3:** Arcane Torrent. It follows the mouse slowly while it lasts.
- **4:** Gravity Rift, placed at the mouse. Run with `-- --rift` to play just the rift.
- **5:** Arcane Orb, towards the mouse. Run with `-- --orb` to play just the orb.
- Move the mouse to aim. **Space** plays the showcase.

## Use it in your game

Copy the `vfx/` folder into your project (keep the path `res://vfx/`, or update the paths at the top of the scripts).

```gdscript
const BOLT := preload("res://vfx/arcane_bolt.tscn")
const SEEKER := preload("res://vfx/arcane_seeker.tscn")
const TORRENT := preload("res://vfx/arcane_torrent.tscn")

func cast_bolt(from: Vector3, to: Vector3) -> void:
	var m := BOLT.instantiate()
	get_tree().current_scene.add_child(m)
	m.launch(from, to)                      # or m.launch(from, to, enemy) to home in on a node
	m.impacted.connect(func(pos, normal, collider): print("hit ", collider))

var torrent: Node3D

func cast_torrent(hand: Node3D, aim_point: Vector3) -> void:
	torrent = TORRENT.instantiate()
	get_tree().current_scene.add_child(torrent)
	torrent.tick.connect(func(pos, collider): print("burn ", collider))   # every tick_interval while on a target
	torrent.shake_requested.connect(my_camera.shake)
	torrent.channel(hand, aim_point)

func cast_rift(ground_point: Vector3) -> void:
	var o := preload("res://vfx/gravity_rift.tscn").instantiate()
	get_tree().current_scene.add_child(o)
	o.tick.connect(func(pos, radius): print("damage everything within ", radius))   # every tick_interval
	o.burst.connect(func(pos, radius): print("final burst"))
	o.place(ground_point)

func _process(_delta: float) -> void:
	if is_instance_valid(torrent):
		torrent.aim_at(mouse_world_point)   # the beam swings towards it at turn_rate
```

- Missiles and the Torrent stop at the first physics body in their path (`use_physics`, `collision_mask`). Set the mask so they skip the caster.
- After a hit, effects let their trails, smoke and sparks fade, then free themselves.
- **Tuning in the Inspector:** `speed`, `size`, `max_distance` and `palette_name` on the missiles; `turn_rate` and `launch_spread` on the Seeker; `duration`, `wind_up`, `max_length`, `width`, `turn_rate` and `tick_interval` on the Torrent; `radius`, `orb_size`, `hover`, `duration` and `tick_interval` on the Gravity Rift; `speed`, `travel`, `orb_radius`, `blast_radius` and `collision_mask` (the enemy layer it passes through) on the Arcane Orb. `stop()` ends the Torrent early, for example if the caster is stunned.
- **Colours:** the palettes are in `palette()` in `vfx/arcane_fx.gd` (`missile`, `fire`, `comet`, ...). Add your own, such as frost, and set `palette_name`.

## What's in the folder

- `vfx/arcane_fx.gd`: shared pieces: palettes, materials, low-poly mesh generators and a particle preset helper.
- `vfx/arcane_trail.gd`: a camera-facing ribbon trail that keeps fading after its missile is gone.
- `vfx/arcane_projectile.gd`: flight, homing and hit detection shared by both missiles.
- `vfx/arcane_burst.gd`: the arcane impact effect.
- `vfx/shaders/`: glow, trail, spark, rune, ring, beam, vortex, starburst, rock, smoke, fire and crater shaders, with shared noise.
- `demo/`: the test range.

## Rendering a preview video

Godot's Movie Maker records the showcase frame by frame:

```
godot --path . --write-movie out/frame.png --fixed-fps 30 --quit-after 275 -- --demo
```

Add `--cam=x,y,z,look_x,look_y,look_z` after `--demo` for a different camera angle.

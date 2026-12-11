# Arcane VFX for Godot 4

Three low-poly stylized spell effects, built entirely from code and shaders, with no textures or imported models:

| Effect | Scene | What it does |
|---|---|---|
| **Arcane Bolt** | `vfx/arcane_bolt.tscn` | Fast, straight violet missile. Crystal core in a pulsing shell, three circling shards, a two-layer trail, shed sparks, a muzzle flash, and an impact with a ring, a rune mark and sparks. |
| **Arcane Seeker** | `vfx/arcane_seeker.tscn` | Slower magenta homing missile. Launches off at an angle and curves in. Three motes spiral round it, each drawing its own ribbon. Fire several for a volley. |
| **Arcane Comet** | `vfx/arcane_comet.tscn` | A rune circle warns where it will land and fills up. A glowing rock then streaks down in arcane fire. The impact makes a flash, a dome of light, two shockwaves, debris, sparks and smoke, and the rock cools and sinks in the crater. |

Made with Godot 4.5. They should work in Godot 4.3 or newer, and in the Forward+, Mobile and Compatibility renderers.

## Try it

Open the folder in Godot and press Play. The demo scene is `demo/demo.tscn`.

- **1:** Arcane Bolt
- **2:** a volley of 3 Arcane Seekers
- **3:** Arcane Comet
- Move the mouse to aim. **Space** plays the showcase.

## Use it in your game

Copy the `vfx/` folder into your project (keep the path `res://vfx/`, or update the paths at the top of the scripts).

```gdscript
const BOLT := preload("res://vfx/arcane_bolt.tscn")
const SEEKER := preload("res://vfx/arcane_seeker.tscn")
const COMET := preload("res://vfx/arcane_comet.tscn")

func cast_bolt(from: Vector3, to: Vector3) -> void:
	var m := BOLT.instantiate()
	get_tree().current_scene.add_child(m)
	m.launch(from, to)                      # or m.launch(from, to, enemy) to home in on a node
	m.impacted.connect(func(pos, normal, collider): print("hit ", collider))

func cast_comet(ground_point: Vector3) -> void:
	var c := COMET.instantiate()
	get_tree().current_scene.add_child(c)
	c.impacted.connect(func(pos): print("boom at ", pos))   # deal area damage here
	c.shake_requested.connect(my_camera.shake)              # (strength, duration)
	c.strike(ground_point)
```

- Missiles stop at the first physics body on their path (`use_physics`, `collision_mask`). Set the mask so they skip the caster.
- After a hit, the missile hides, lets its trail and sparks fade, then frees itself.
- **Tuning in the Inspector:** `speed`, `size`, `max_distance` and `palette_name` on the missiles; `turn_rate` and `launch_spread` on the Seeker; `warning_time`, `fall_time`, `height`, `approach`, `rock_radius` and `impact_radius` on the Comet.
- **Colours:** the palettes are in `palette()` in `vfx/arcane_fx.gd`. Add your own, such as fire or frost, and set `palette_name`.

## What's in the folder

- `vfx/arcane_fx.gd`: shared pieces: palettes, materials, low-poly mesh generators and a particle preset helper.
- `vfx/arcane_trail.gd`: a camera-facing ribbon trail that keeps fading after its missile is gone.
- `vfx/arcane_projectile.gd`: flight, homing and hit detection shared by both missiles.
- `vfx/arcane_burst.gd`: the impact effect.
- `vfx/shaders/`: glow, trail, spark, rune, ring, rock and smoke shaders, with shared noise.
- `demo/`: the test range.

## Rendering a preview video

Godot's Movie Maker records the showcase frame by frame:

```
godot --path . --write-movie out/frame.png --fixed-fps 30 --quit-after 290 -- --demo
```

Add `--cam=x,y,z,look_x,look_y,look_z` after `--demo` for a different camera angle.

# PIP-GO rocket fitness rings

Use these six PNG layers in the current build’s Fitness shortcut. Each matched pair contains a full circular band with transparent surroundings and one right-facing rocket. The rocket artwork comes from the approved fitness sprite. The full bands let each goal take any value.

| Activity | Band (144 × 144 px) | Rocket (32 × 32 px) | Orbit radius | Band width |
| --- | --- | --- | ---: | ---: |
| Move | `move-ring.png` | `move-rocket.png` | 50.75 px | 8.5 px |
| Exercise | `exercise-ring.png` | `exercise-rocket.png` | 35.5 px | 8.8 px |
| Stand | `stand-ring.png` | `stand-rocket.png` | 20.4 px | 9.2 px |

## Draw and animate

1. Use a 144 × 144 design space with origin at the top left and center at **(72, 72)**. Scale the assembled icon uniformly to the available space. Keep each rocket’s transparent padding and its center pivot **(16, 16)**.
2. Draw the three bands faintly as tracks. For each valid activity value, reveal a full-bright copy of its band with a clockwise sector mask starting at 12 o’clock. A rounded starting cap can be included for positive progress. At zero, show only the track.
3. Let `p = clamp(current / goal, 0, 1)`. At each animation frame, use that same interpolated `p` for the mask and its rocket. Let `a = 2π × p`. Position the rocket’s pivot at `x = 72 + radius × sin(a)`, `y = 72 − radius × cos(a)`. Rotate the artwork **clockwise by 360° × p about its own pivot**. Draw the rockets above the bands. At 25% the rocket is at 3 o’clock pointing down. At 50% it is at 6 o’clock pointing left.
4. Ease between readings over about 0.4 seconds. Apply updates immediately with Reduce Motion. At or above goal, display the closed ring and its rocket at the top. Expose the actual value to accessibility. An unavailable reading or invalid goal gets a muted track and an unavailable label.

Drive each ring with its own progress from the current build. The separate motion preview uses illustrative values.

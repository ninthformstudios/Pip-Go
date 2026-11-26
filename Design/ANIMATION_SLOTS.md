# Vault Boy animation slots (0.6.0)

Every STATUS animation is chosen by `PipGoAnimationEngine` (highest priority wins) and drawn by `VaultBoyStatus`.
By default, each new animation reuses your supplied walk (`Walk0`–`Walk7`) or jump-rope (`Rope0`–`Rope3`) frames. On top of them it adds an SF Symbol prop and an original effect drawn in code. The engine never draws new character poses.

To give an animation its own art, add images to `Apps/PipGoWatch/Assets.xcassets` named `<slot>0`, `<slot>1`, …, up to 24 frames. PIP-GO detects them at runtime and plays them at the listed cadence. Custom frames are drawn in their own colours; supplied walk/rope frames are tinted phosphor green.

| Animation | Trigger | Priority | Slot | Default frames + effect |
|---|---|---|---|---|
| All rings closed | Last of Move/Exercise/Stand closes (once a day) | 850 | `RingAll` | Rope, fast · trophy · confetti |
| Move ring closed | Move goal reached (once a day) | 850 | `RingMove` | Rope · flame · ring burst |
| Exercise ring closed | Exercise goal reached (once a day) | 850 | `RingExercise` | Rope · runner · ring burst |
| Stand ring closed | Stand goal reached (once a day) | 850 | `RingStand` | Rope · standing figure · ring burst |
| Workout | PIP-GO workout running | 800 | — | per workout type (0.5.0) |
| Meditating | PIP-GO meditation timer running | 780 | `Meditate` | Still frame · leaf · breathing halo (4 s in, 6 s out) |
| Stand reminder | :50–:59 of an hour (07–21 h) with no stand that hour, ring open | 620 | `StandUp` | Walk · standing figure · pulse |
| Calendar | Opt-in event classification | 600 | — | 0.5.0 |
| Meditated | Session ended in the last 10 min (PIP-GO or Apple's Mindfulness app) | 550 | `MeditateDone` | Still frame · seal · pulse |

Celebrations last 8 s each and queue in order: Move → Exercise → Stand → All. Each one fires once per ring per calendar day. A ring that closes while PIP-GO isn't open celebrates the next time you open it that day. Low battery (900) and a manual override (1000) still win. With Reduce Motion, every animation is a still frame with no effect motion.

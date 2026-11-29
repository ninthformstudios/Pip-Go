# Your Vault Boy reference images go here

Upload images to this folder on GitHub (**Add file › Upload files**). Name each one after the animation it should show. The next build imports it into the watch app and the iPhone package.

| File name | Shown when |
|---|---|
| `allRingsClosed.png` | All three Activity rings closed |
| `moveRingClosed.png` / `exerciseRingClosed.png` / `standRingClosed.png` | That ring closed |
| `meditating.png` | PIP-GO meditation timer running |
| `meditationComplete.png` | A meditation just finished |
| `standReminder.png` | Stand nudge (:50 of an hour with no stand) |
| `walking.png` `running.png` `cycling.png` `swimming.png` `strengthTraining.png` `activeMotion.png` | Motion or the workout you started |
| `jumpRope.png` | Jump-rope timer |
| `clipboard.png` `medical.png` `celebration.png` | Calendar: work, medical, birthday |
| `resting.png` `sleeping.png` `lowBatteryWarning.png` `mapReading.png` `radioTuning.png` `idleScan.png` | Other states |

- **More than one image** for a slot plays as frames in order: `running_1.png`, `running_2.png`, … (up to 24).
- A **single image** shows still, and PIP-GO animates around it: bob, prop icon, ring burst, confetti, breathing halo or pulse.
- White or near-white backgrounds become transparent. Images are cropped, fitted to the screen size and tinted phosphor green. To keep the original colours, add a file `tint.txt` containing `none`.
- Vault Boy is the same size in every clip: each file listed under `_figure` in `slots.json` is scaled by Vault Boy himself to match the walk, not by the whole scene. `height` is his height in that file's pixels if he stood up straight (hair to feet), `box` is the part of the scene to show (`[x0, y0, x1, y1]`, his feet at the bottom; props outside it are cropped) and `centerX` is where he stands. If something must stay in view above him (a trophy held up, someone standing behind him), make the box taller and he is scaled down only as much as needed. The build log line `FIGURE SIZE` lists his size per clip as a percentage of the walk. Files without an entry, and the boot and power on/off screens, show their whole scene.
- An **animated GIF or WEBP** plays all its frames (evenly sampled to 24). Video (MP4, `.gifv`) is not read.
- PNG, JPG, WEBP or GIF. Files with names that don't match a slot are listed as skipped in the build summary.

These images are bundled only in your personal build. Don't publish builds that contain them without clearance for the artwork.

## Mapping file and rotation (slots.json)

`slots.json` maps your uploaded files to slots by file name. When a slot lists several files, they rotate: continuous states change every 30 s, and power on/off take the next one each time.

Extra slots:
- `powerOn`: launch, and returning to the clock after your On return time.
- `powerOff`: closing the terminal with the footer time.
- `idleRotation`: when nothing else is happening, STATUS rotates your original walk with these.

The build summary lists each imported file with its frame count and speed, and flags missing or unused files. Turn power animations off in the clock-screen gear › Power on/off animations. Reduce Motion skips them.

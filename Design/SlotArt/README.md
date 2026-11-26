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

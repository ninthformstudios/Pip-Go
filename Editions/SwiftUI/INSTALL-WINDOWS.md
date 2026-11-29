# Install PIP-GO on your watch from Windows (no Mac, $0)

**Status:** the package is built and checked on macOS CI. Signing it and installing it on your watch has not been tested; you'll be the first. Each step below says whether it is verified or still unverified.

## How it works

1. **[VERIFIED, CI]** A free GitHub macOS runner builds an unsigned **`PIP-GO-unsigned.ipa`**. It is an iPhone container app holding the PIP-GO watch app and its complication. CI checks the structure with `tools/check-ipa.py`: bundle-ID nesting, companion keys, and `arm64_32` code for the SE 2's S8 chip.
2. **[UNVERIFIED, community report]** On Windows, a free-account signing tool signs that `.ipa` with your Apple Account. It installs the iPhone container on your iPhone and the watch app on the paired watch. The only reported Windows route that handles Watch apps is the **Windows fork of iloader** ([AndreySemjonov/iloader](https://github.com/AndreySemjonov/iloader)). Its README says apps that contain a Watch app "are installed on the paired Apple Watch too, over USB or Wi-Fi". A user describes installing a watch app this way, on Windows only, with a free account ([HermesEnabler #54](https://github.com/pookjw/HermesEnabler/issues/54)).
3. Reported as **not** working for Watch apps with free accounts: Sideloadly (one version strips the Watch app), SideStore (the watch UDID is left out of the profile, error `0xe8008015`) and AltStore on PC (sign-in fails). These are user reports, not tested here.

## What you need

- A Windows PC, your iPhone (paired with the SE 2) and a USB cable.
- **iTunes for Windows from apple.com (not the Microsoft Store version)**, plus iCloud from apple.com. These provide Apple Mobile Device Service, the USB connection to the iPhone.
- An Apple Account for signing. **Recommendation: create a separate free Apple Account just for this.** The tool asks for that account's password and 2FA code and talks to Apple's developer service with it. A separate account keeps your main account's credentials out of third-party software. Signing doesn't need the account that's signed in on your phone.

## Which file to install

| File | Built from | Contains this pre-install polish? |
|---|---|---|
| `Testing/ci-evidence/apps/PIP-GO-health-unsigned.ipa` (40 MB) | commit 43771e8, version 0.5.0 (7), CI run 46028216599 | **No.** It predates the Crown dial menus, STATUS-first launch, QUEST picker, rocket rings and surprise gating. |
| Next CI build | the current branch, version 0.7.0 (9) | Yes, once built. |

Identifiers stay the same for re-signing: iPhone `com.ninthformstudios.pipgo`, watch `com.ninthformstudios.pipgo.watchkitapp`,
complication `com.ninthformstudios.pipgo.watchkitapp.complication`; one entitlement (HealthKit) in the Health build.
The older IPA passes every structure check (`python3 tools/check-ipa.py <ipa>`): companion delivery, arm64_32 for the S8,
watchOS 10.0 minimum, one WidgetKit complication.

**Build (the repository is public, so Actions minutes are free):** GitHub › Actions › *watchOS build and simulator evidence* ›
Run workflow › branch `claude/gallant-cannon-o6rox5`, *full* ticked. It builds, runs the unit and UI tests (including
the Crown/QUEST/ring tests and the in-app clip check), and commits the new `PIP-GO-health-unsigned.ipa` and evidence back
to `Testing/ci-evidence/` with `[skip ci]`. Check `Testing/ci-evidence/summary.md` names the new commit before installing.
With a Mac instead (the same script CI runs; needs Xcode and `brew install xcodegen`): `OUT=ci-out bash tools/ci-watch.sh`.
The IPA lands in `ci-out/PIP-GO-health-unsigned.ipa`.

## Steps

1. **Download the package.** On GitHub, open this branch: `Testing/ci-evidence/apps/PIP-GO-unsigned.ipa` › **Download raw file**. Compare its SHA-256 with `PIP-GO-unsigned.ipa.sha256` in the same folder. In PowerShell: `Get-FileHash .\PIP-GO-unsigned.ipa`.
2. **Prepare the devices.**
   - iPhone: unlock it, connect it by USB, and tap **Trust**.
   - Watch: unlock it, keep it on your wrist or nearby, and leave Wi-Fi and Bluetooth on.
   - iPhone Developer Mode: **Settings › Privacy & Security › Developer Mode** appears after the first sideload attempt. Turn it on and restart.
3. **Get the signing tool.** Download the latest Windows release from the iloader fork's **Releases** page. It is unsigned community software. Before running it, check the release notes for Watch support, and scan the download with Windows Security.
4. **Sign and install.** In iloader, sign in with the signing Apple Account and enter the 2FA code. Choose **`PIP-GO-unsigned.ipa`** and install it to your iPhone. The tool is meant to register the paired watch and push the watch app. In the reported run, watch-install progress went from 50 % to 100 %.
   - Error **7460** (certificate limit) means the free account already has development certificates. Revoke the one it lists.
   - Free accounts allow 3 sideloaded apps per device and 10 App IDs per week. PIP-GO uses 3 App IDs: iPhone container, watch app, complication.
5. **On the watch.** If PIP-GO doesn't appear, open the iPhone **Watch** app › **My Watch**. Scroll to PIP-GO under Available Apps and tap **Install**. If the watch asks, turn on **Settings › Privacy & Security › Developer Mode** on the watch and restart it.
6. **Trust the developer** if iOS asks: **iPhone Settings › General › VPN & Device Management** › your signing account › **Trust**.
7. **Set up daily use:**
   - Add the **PIP-GO** complication: touch and hold the face › Edit › Complications.
   - **Settings › General › Return to Clock › PIP-GO › Return to App.**
8. **Every 7 days**, repeat step 4 with the same `.ipa`. The free signing expires and PIP-GO stops opening until you re-sign. Your navigation and journal stay on the watch when you re-sign over the existing install.

## Known errors and fixes (from real attempts)

| Error | Meaning | Fix |
|---|---|---|
| `InvalidCompanionAppBundleIdentifier … expected "com.ninthformstudios.pipgo.<TEAMID>"` | The original iloader (nab138) was used; it has no Watch support | Use the **AndreySemjonov/iloader** fork |
| `401 Unauthorized … finishMachineProvisioning` | The anisette server is an old (pre-Oct 2026) server Apple now rejects | Settings › Anisette Server › custom: `mac-ani.jkcoxson.com` (then `ani.iloader.app`, `new.ani.sidestore.io`, `ani3.stikstore.app`), Reset Anisette State |
| `WebSocket protocol error: Connection reset` | Anisette server dropped the connection | Next server in the list; check the PC clock, VPN/antivirus |
| `503 Service Temporarily Unavailable … GsService2` | Usually **not** throttling: since about 20 Nov 2026 Apple's sign-in edge rejects the client identity that iloader/isideload (and SideStore, AltStore) send. Waiting does not fix it. | Use an iloader build with the GSA-503 fix (watch nab138/iloader PR #700 / issue #1203 and the Watch-capable fork's releases); one try with anisette `ani.jkcoxson.com` + Reset Anisette State is reported to help some users; otherwise install from a Mac with Xcode (`INSTALL.md`) |
| iTunes "library created by a newer version" | Harmless; only the iTunes driver is needed | Click OK, close iTunes |

Do not use Docker/local anisette servers: they are the old type and also get 401.

## If a step fails

Record the exact error text and step number in `Tests/Manual/DEVICE_ACCEPTANCE.md`. Fallback paths, both experimental:
- **xtool's experimental watchOS helper** ([xtool PR #350](https://github.com/xtool-org/xtool/pull/350)) pairs with the watch through the USB iPhone and installs a *signed* `.app` or `.ipa` (`watch_device.py --install`). It was validated on Windows with an Ultra 2 (watchOS 27.0.1). It is unmerged and experimental.
- Run the Mac steps in `INSTALL.md` on a borrowed Mac for one session. Re-signing after that still needs the Mac every 7 days.

## What this does not change

- **The watch face.** Apple draws it. PIP-GO lives in the app and the complication.
- **Pairing, Wallet, Find My, alarms and the side button.** watchOS keeps all of these. If PIP-GO misbehaves, delete it from the watch (touch and hold the icon in the app list) or from the iPhone Watch app. Nothing else on the watch is modified.

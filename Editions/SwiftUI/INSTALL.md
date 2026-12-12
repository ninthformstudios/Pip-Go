# PIP-GO SwiftUI edition · install on your Apple Watch SE (40 mm, 2nd gen)

This is the daily-use PIP-GO. It is a normal signed watchOS app with a watch-face complication, and it costs $0 to install.

## What you need

- A Mac that can run Xcode 26. CI built PIP-GO with Xcode 26.6 (17F113) on macOS. Xcode is free from the Mac App Store. Apple requires Xcode on a Mac to sign and install onto a watch. Windows can't do this step. If you don't own a Mac, borrow one for each install.
- Your free Apple Account (a Personal Team). No paid developer membership is needed.
- Your paired iPhone and the watch, unlocked, on the same Wi-Fi as the Mac. Connect the iPhone by cable for the first install.
- Homebrew and XcodeGen: `brew install xcodegen`.

## Steps

1. `git clone -b claude/gallant-cannon-o6rox5 https://github.com/ninthformstudios/Pip-Go && cd Pip-Go`
2. In `project.yml`, change `PIPGO_BUNDLE_PREFIX` to something only you use, for example `com.yourname.pipgo`.
3. `xcodegen generate --spec project.yml`, then `open PipGo.xcodeproj`.
4. Go to **Xcode › Settings › Accounts › +** and add your Apple Account.
5. Select the **PIP-GO** target. Under **Signing & Capabilities › Team**, choose *Your Name (Personal Team)*. Repeat for **PIP-GOComplication**.
6. Turn on Developer Mode:
   - On the iPhone: **Settings › Privacy & Security › Developer Mode**. The phone restarts.
   - On the watch: **Settings › Privacy & Security › Developer Mode**. This option appears after Xcode first sees the watch.
7. In Xcode, open **Window › Devices and Simulators** and wait until your watch shows as connected. The first time can take several minutes while Xcode copies symbols.
8. Choose scheme **PIP-GO** and select your **Apple Watch** as the run destination. Press **Run (⌘R)**.
9. If the watch says the developer is untrusted, go to **iPhone Settings › General › VPN & Device Management**, open your Apple Account and tap **Trust**. Then launch PIP-GO again.

**Free signing limit:** the install stops launching after **7 days**. Repeat step 8 to refresh it. Personal Team limits are 3 apps per device and 10 App IDs per week. PIP-GO uses two App IDs: the app and the complication.

**Optional Health build:** run `xcodegen generate --spec health-project.yml` and open `PipGoHealth.xcodeproj`. This adds Health reads and saves PIP-GO workouts to Health. If Xcode says your Personal Team can't use HealthKit, keep the default build. Its workout animations work without Health.

## Set it up for daily use

1. **Add the complication.** Touch and hold the watch face, then **Edit › Complications**. Pick a slot and choose **PIP-GO**: Terminal, STAT, INV, DATA, MAP or RADIO. Faces with several slots work best, such as Modular Compact, Infograph Modular or Utility. You can also do this in the iPhone **Watch** app under **My Faces**.
2. **Keep PIP-GO up on wrist raise.** Go to **watch Settings › General › Return to Clock**. Choose a return time, then scroll to **PIP-GO** and turn on **Return to App**.
3. **Inside PIP-GO**, open Settings and set **On return** to *Last screen*, *Boot after 2 min*, *Boot after 1 hr* or *Boot every time*. The default is *Boot after 2 min*: coming back within 2 minutes (a wrist raise) resumes the screen you left, and opening PIP-GO again after that plays the Enclave boot into STAT › STATUS. Closing the app and opening it again always plays the boot. Every terminal screen shows the time in its footer, so the time is readable whichever screen comes back.
4. **Crown.** Tap **⟲ SCR / ⟲ TAB** in the footer, or long-press the tab rail.
   - **SCR mode** (default): the Crown scrolls the screen.
   - **TAB mode**: each Crown detent moves to the next tab or section, with a haptic tick.

## How to check what you see (record these on your watch)

| Check | How |
|---|---|
| Wrist raise with PIP-GO frontmost | Lower your wrist for 10 s, then raise it. Expected: the same screen, with the time in the footer. |
| Wrist raise after leaving | Press the Crown to the face, wait past your Return to Clock time, then raise. Expected: the watch face with the PIP-GO complication. One tap opens your saved screen. |
| Restore after quitting | Swipe PIP-GO closed in the Dock (side button), then reopen it. Expected: same tab, section and selected module. |
| Return policy | Set *Clock after 2 min*, leave for more than 2 min, then reopen. Expected: the clock first. *Enter terminal* shows the saved tab. |

Write the model, OS, date and results in `Tests/Manual/DEVICE_ACCEPTANCE.md`.

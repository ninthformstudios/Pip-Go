# Application integration matrix · 0.5.0

Scope is for the native implementation targeting the SE 2. DIRECT and PARTIAL describe code paths, not hardware validation. UNAVAILABLE includes hardware exclusions and services outside this build. No system transition has been verified on the owner’s watch. The default build gates HealthKit and WeatherKit. The browser provides its own smaller set of demonstrable actions.

Since 0.9.9 every app is listed in INV, on the shelf for its tab: INV → TOOLS, STAT → AID, DATA → COMMS, MAP → NAV, RADIO → MEDIA. UNAVAILABLE apps sit in that shelf's LOCKED list with the reason below.

| # | Apple app | Tab / category | Type | Function and boundary | Permission or build | Hardware / connection |
|---:|---|---|---|---|---|---|
| 1 | Activity | STAT / ACTIVITY | PARTIAL | Read steps today (Core Motion). Health build: live Move/Exercise/Stand rings on STATUS (`HKActivitySummaryQuery`). Closing a ring plays its Vault Boy celebration once per day, and closing all three plays a bigger one. A stand nudge plays from :50 of an hour with no stand. | Motion and Fitness; Health read (rings) | Motion sensors |
| 2 | Workout | STAT / WORKOUT | PARTIAL | Start a PIP-GO workout (Walk, Run, Cycle, Strength, Swim, Other) that drives the STATUS animation and survives relaunch; the Health build records it as an HKWorkoutSession. Read workout history. Sessions running in Apple's Workout app are not observable. | Health read/write (Health build) | Motion sensors |
| 3 | Heart Rate | STAT / HEART | PARTIAL | Read timestamped heart rate. This is a stored sample. Use Heart Rate for an on-demand measurement. | Health read | Optical heart sensor |
| 4 | Sleep | STAT / SLEEP | PARTIAL | Read recorded sleep. Sleep history depends on recorded samples and read access. | Health read | — |
| 5 | Mindfulness | STAT / MIND | PARTIAL | Daily meditation check (✓ today, minutes, streak) and a PIP-GO meditation timer (1/3/5/10 min) with a breathing animation. The timer runs in a mindfulness extended-runtime session and ends with a haptic. Health build: reads sessions from Apple's Mindfulness app and saves PIP-GO sessions as Mindful Minutes. Guided sessions stay in Mindfulness. | Health read/write (Health build) | — |
| 6 | Noise | STAT / ENVIRONMENT | PARTIAL | Read recorded sound levels. Sound exposure samples require Health access. | Health read | — |
| 7 | Cycle Tracking | STAT / MEDICAL | PARTIAL | Read date of last flow entry. With Health access, PIP-GO shows the date of the last menstrual-flow entry. | Health read | — |
| 8 | Medications | STAT / MEDICAL | UNAVAILABLE | Use Medications for your schedule and dose logging. This build has no medication-data integration. | — | — |
| 9 | Vitals | STAT / VITALS | PARTIAL | Read last respiratory-rate sample. The Health build shows one dated respiratory-rate sample. Apple calculates overnight Vitals ranges. | Health read | — |
| 10 | Blood Oxygen | STAT / MEDICAL | UNAVAILABLE | The SE 2 lacks the blood oxygen sensor. | — | Blood oxygen sensor |
| 11 | ECG | STAT / MEDICAL | UNAVAILABLE | The SE 2 lacks the electrical heart sensor required to take an ECG. | — | Electrical heart sensor |
| 12 | Calculator | INV / TOOLS | DIRECT | Calculate arithmetic. Local calculator. | — | — |
| 13 | Stopwatch | INV / CHRONOMETER | DIRECT | Start, stop and reset. Elapsed time survives closing the app. | — | — |
| 14 | Timers | INV / TIMER | DIRECT | Set a countdown. The deadline is local. Alerts require notification access. | Notifications optional | — |
| 15 | Alarms | INV / ALARMS | UNAVAILABLE | Create or edit system alarms in Alarms. A PIP-GO countdown has its own notification. | — | — |
| 16 | World Clock | INV / WORLD TIME | DIRECT | Show local and selected zone time. Times use the device clock and time-zone rules. | — | — |
| 17 | Shortcuts | INV / MACROS | PARTIAL | Open the PIP-GO terminal via App Shortcuts. The Open Terminal action belongs to PIP-GO. Personal shortcut libraries stay in Shortcuts. | — | — |
| 18 | Camera Remote | INV / OPTICS | UNAVAILABLE | Use Camera Remote to control the paired iPhone camera. | — | Paired iPhone |
| 19 | Home | INV / HOME SYSTEMS | UNAVAILABLE | Use Home for accessories and scenes. This build does not request access to your home. | — | — |
| 20 | Wallet | INV / WALLET | UNAVAILABLE | Double-click the side button to use Wallet. Apple handles payment and authentication. | — | — |
| 21 | Settings | INV / CONFIGURATION | PARTIAL | Configure terminal appearance and haptics. These controls apply to PIP-GO. Use Settings for watch-wide preferences. | — | — |
| 22 | App Store | INV / SOFTWARE | UNAVAILABLE | Use App Store on your watch to install or update applications. | — | — |
| 23 | Tips | INV / MANUAL | PARTIAL | Read the PIP-GO controls guide. The field manual describes this terminal. Apple publishes its own Tips. | — | — |
| 24 | Calendar | DATA / SCHEDULE | PARTIAL | View upcoming events. Opt-in calendar animations: the current or next event (15 min lead) is classified on-device as work, medical, birthday or personal and changes the STATUS animation. | Calendar read | — |
| 25 | Reminders | DATA / QUESTS | PARTIAL | View incomplete reminders. Apple reminders are read-only here. PIP-GO quests are stored separately. | Reminders read | — |
| 26 | Notes | DATA / NOTES | DIRECT | Write and read local notes. Notes live in the PIP-GO field journal. | — | — |
| 27 | Phone | DATA / COMMS | PARTIAL | Prepare call for system confirmation. WatchKit documents tel: dispatch. Physical watch confirmation remains pending. | — | Call-capable watch connection |
| 28 | Messages | DATA / COMMS | PARTIAL | Prepare SMS recipient for system confirmation. WatchKit documents sms: dispatch. Physical watch confirmation remains pending. | — | Messaging connection |
| 29 | Mail | DATA / MAIL | UNAVAILABLE | Read and send email in Mail. This build has no verified watch mail composer. | — | — |
| 30 | Contacts | DATA / PERSONNEL | PARTIAL | Browse authorized contact names. Only contacts shared with PIP-GO can be displayed. | Contacts read | — |
| 31 | Walkie-Talkie | DATA / TRANSMITTER | UNAVAILABLE | Use Walkie-Talkie to invite a contact or transmit. | — | — |
| 32 | Voice Memos | DATA / RECORDINGS | DIRECT | Record and play local audio. Recordings are private to PIP-GO. | Microphone | Microphone |
| 33 | Stocks | DATA / MARKET DATA | UNAVAILABLE | Use Stocks for quotes and your watchlist. No market feed is configured. | — | — |
| 34 | News | DATA / BULLETINS | UNAVAILABLE | Read available publications in News. No news account or feed is connected. | — | — |
| 35 | Maps | MAP / WORLD | PARTIAL | Browse map and request Apple Maps directions. MapKit provides cartography. Apple Maps handles turn-by-turn directions; hardware verification is pending. | Location optional | GPS optional |
| 36 | Compass | MAP / COMPASS | DIRECT | Read magnetic heading. A heading requires permission, a supported sensor and a reliable reading. | Location | Compass |
| 37 | Weather | MAP / ATMOSPHERE | PARTIAL | Read local weather in Weather build. Weather requires a configured WeatherKit entitlement and an available connection. | Location, WeatherKit capability | Network |
| 38 | Find Devices | MAP / DEVICE LOCATOR | UNAVAILABLE | Use Find Devices to locate hardware associated with your Apple Account. | — | — |
| 39 | Find Items | MAP / ITEM LOCATOR | UNAVAILABLE | Open Find Items to locate a paired item. PIP-GO cannot read your Find My inventory. | — | — |
| 40 | Find People | MAP / PEOPLE LOCATOR | UNAVAILABLE | Shared people and locations are managed by Find People. | — | — |
| 41 | Tides | MAP / TIDAL DATA | UNAVAILABLE | Check a tidal station in Tides. This build includes no tide predictions. | — | — |
| 42 | Depth | MAP / DEPTH | UNAVAILABLE | The SE 2 lacks a supported depth gauge. | — | Depth gauge |
| 43 | Siren | MAP / EMERGENCY | UNAVAILABLE | The Ultra hardware Siren is unavailable on SE 2. | — | Ultra siren hardware |
| 44 | Music | RADIO / MUSIC | PARTIAL | Use system playback controls. Select Music as the active source on your watch or iPhone. | — | Audio output |
| 45 | Now Playing | RADIO / NOW PLAYING | PARTIAL | Show system Now Playing. The system chooses the active source and the controls it exposes. | — | Audio output |
| 46 | Podcasts | RADIO / BROADCASTS | PARTIAL | Control an active podcast. Choose the episode in Podcasts, then use the system playback controls. | — | Audio output |
| 47 | Audiobooks | RADIO / AUDIO ARCHIVE | PARTIAL | Control an active audiobook. Start a book in Audiobooks, then use the system playback controls. | — | Audio output |
| 48 | Music Recognition | RADIO / SIGNAL ID | UNAVAILABLE | Identify songs in Music Recognition. This build has no recognition session. | — | — |
| 49 | Photos | RADIO / IMAGE ARCHIVE | PARTIAL | View a selected photo. The system photo picker controls which image PIP-GO can display. | User-selected photo | — |
| 50 | Remote | RADIO / REMOTE CONTROL | UNAVAILABLE | Use Remote to pair with and control Apple TV. PIP-GO has no paired television session. | — | — |
| 51 | Memoji | RADIO / AVATAR | UNAVAILABLE | Apple manages Memoji creation. PIP-GO displays Vault Boy in STAT. | — | — |
| 52 | Translate | RADIO / TRANSLATOR | UNAVAILABLE | Use Translate for supported languages on your watch. No translation service is connected. | — | — |

Apple documents system-confirmed communication through WatchKit and directions through MapKit. The entries remain PARTIAL while physical testing is pending. [WKApplication.openSystemURL](https://developer.apple.com/documentation/watchkit/wkapplication/opensystemurl(_:)) · [MapKit openInMaps](https://developer.apple.com/documentation/mapkit/mkmapitem/openinmaps(launchoptions:)) · [SE 2 specifications](https://support.apple.com/en-us/111853)

## Watch-face entry points (0.5.0)

Not one of the 52 apps, but part of the daily-use path:

| Surface | Type | What it does | Verification |
|---|---|---|---|
| PIP-GO complication (6 variants: Terminal, STAT, INV, DATA, MAP, RADIO) | DIRECT | WidgetKit accessory circular/corner/rectangular/inline. One tap opens PIP-GO at the saved screen or the named tab via `pipgo://`. The face keeps drawing the time. | Built and embedded on the simulator. Adding it to a face needs your watch. |
| App Shortcut "Open PIP-GO terminal" | DIRECT | Opens the terminal (skips the clock screen) | Built; Siri phrase needs device |

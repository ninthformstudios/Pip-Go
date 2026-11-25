# PIP-GO browser preview

Open **PIP-GO Preview.html**. The first visit shows the field clock. Enter the terminal to browse STAT, INV, DATA, MAP and RADIO. The preview restores the last clock or terminal surface, tab and selected catalog entry. STAT uses Vault Boy’s eight-frame walk and switches to four rope frames when you start a jump-rope timer. Reduce Motion holds one frame.

INV starts with the twelve utility modules from the selected application catalog. My app names opens the separate wearer-maintained directory. The Modules section in each of the other four tabs lists its selected apps. Each detail identifies the scope and permissions of the watch implementation. Browser calculator, stopwatch, countdown, world clock, journal, place search and local audio operate on this computer. A browser countdown stores its deadline and shows elapsed status on return. Device notifications, HealthKit and other watch services need the native build.

Browser storage is local to this page. Select the clock in the footer to return to the time display. The Back to list command restores focus to the selected app.

For the served preview run `node Prototype/scripts/serve.mjs`. The server exposes the shared watch catalog at /module-registry.json. To rebuild the standalone HTML and Vault Boy Preview.gif, run `Prototype/scripts/export_preview.py` with Python and Pillow. The HTML embeds its catalog and animation frames. Verify with `node tools/verify.mjs`, then `node tools/test-offline-preview.cjs` and `node tools/test-offline-preview.cjs --served` with playwright-core and Edge. Both browser paths exercise the 52 catalog routes. The offline pass captures 22 screens at 324 × 394.

# Vault Boy animation catalog

The watch and browser use the Vault Boy frame sets restored from PIP-GO-Claude-Handoff-0.3.1.zip for this personal build.

| State | Presentation |
|---|---|
| STATUS opened without an activity signal | Eight-frame walk, 150 ms per frame |
| Running detected on watch | Walking cycle at 100 ms per frame |
| Jump-rope timer running | Four-frame rope cycle, 200 ms per frame |
| Low battery, stationary or cycling on watch | Held pose; cycling adds a bicycle symbol |
| Reduce Motion or inactive watch presentation | Single frame |

Stopping the rope timer restores the current activity decision. With no other signal, Vault Boy resumes walking. Native motion classification and wrist-level cadence need an Xcode build and testing on the SE 2.

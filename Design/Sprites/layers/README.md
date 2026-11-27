# Parked: fitness-rings layers (not in the app)

The owner's `fitness-rings.png` split into per-ring stroke, start cap and rocket layers, for a later pass on
animated rings. The app currently shows `fitness-rings.png` unchanged (static) in the RINGS shortcut and fitness view.

- `split-rings-sprite.py` regenerates these layers (it was written to output into the asset catalog; point it here when resuming).
- `rings-sprite.json` holds the centre, band radii and drawn rocket angles.
- First attempt looked rough at watch size (rotated 18 px rockets, extended strokes). Better input for next time:
  the three arcs and one rocket exported as separate layers at 3x.

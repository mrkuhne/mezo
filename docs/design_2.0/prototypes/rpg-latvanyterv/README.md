# RPG concept art, round 1 (`mezo-r36n9.247`, 2026-11-30)

Throwaway still pictures for a **separate** pixel-art life-RPG app next to Boop (decision #159). Boop is untouched and
nothing here is product code. All world, names, characters and art are original; every value is an invented example.

- `attekintes.png` shows all seven. `1` and `2` are the same canteen in two styles (16-bit with modern light, 220 × 478
  art pixels; chunky retro with 32 colours, 146 × 318). `3`–`7` use the 16-bit style.
- Redraw: `python3 scenes.py [name]` (Pillow only; macOS, the lettering is the system Geneva font at 10 px). A product
  would need its own licensed pixel font.
- `Viewer.swift` is a swipe-through viewer, compiled with `xcrun -sdk iphonesimulator swiftc -parse-as-library -target
  arm64-apple-ios18.0-simulator`; launch argument `-page 0…6`. Checked on the iPhone 18 Pro Max simulator only.
- Not done: motion, tapping, sound, other screen sizes, Dynamic Type, VoiceOver. Waiting for the owner's pick.

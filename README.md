# Brotato 8P+ Shared-Map Co-op (`Brotato8P-MorePlayers`)

A Brotato Steam Workshop mod that removes the 4-player co-op cap and enables **5 to 16+ players on the same shared map**, with dynamic arena size scaling, difficulty scaling, compact multi-player UI layouts, and extra keyboard / virtual player controls.

---

## Features

1. **Same-Arena 5–16+ Player Co-op**:
   - Play with up to **16 players** (default cap: **12**, configurable via **ModOptions**) on the **same shared map**.
   - 16 distinct player colors and indicators across Character Selection, Weapon Selection, In-Game HUD, Level-Up / Crate Upgrades, Co-op Shop, Pause Menu, and Co-op End Run Summary.
   - Compatible with **CouchCoop-QoL** and **Oudstand-ModOptions**.

2. **Dynamic Map & Difficulty Scaling After 4 Players**:
   - **Map Size**: Scales linearly per player beyond 4 (`+15%` width & height per extra player by default).
   - **Enemy Count**: `+25%` per extra player beyond 4 by default (plus increased max active enemy cap).
   - **Enemy HP**: `+40%` per extra player beyond 4 by default.
   - **Enemy Damage**: `+10%` per extra player beyond 4 by default.
   - All scaling multipliers and the maximum player cap can be customized live in the **ModOptions -> 8P+ Co-op** menu tab.

3. **Input Support (Controllers + Split-Keyboard + Virtual Players)**:
   - **Up to 16 Gamepads**: Supports physical gamepads `0..15` (remapping gamepads `6..15` around vanilla's reserved debug slots).
   - **Split-Keyboard Players**:
     - **Keyboard Player A (Device 8)**: `T`/`F`/`G`/`H` (Move), `Y` (Accept), `U` (Cancel)
     - **Keyboard Player B (Device 9)**: `I`/`J`/`K`/`L` (Move), `O` (Accept), `P` (Cancel)
     - **Keyboard Player C (Device 10)**: `Numpad 8`/`4`/`5`/`6` (Move), `Numpad Enter`/`0` (Accept), `Numpad +`/`.` (Cancel)
   - **Hotkeys for Extra / Virtual Players**:
     - `F5`: Add a virtual/shared player (up to Max Players).
     - `F6`: Remove the last virtual player.
     - `Tab`: Cycle which player's menu cursor Player 1's controller/keyboard is currently driving.
     - `F9`: Auto-select / Ready all remaining players in Character Selection, Weapon Selection, Difficulty Selection, or Co-op Shop.
     - During waves, virtual players added via `F5` automatically form a protective ring around Player 1 (toggleable in ModOptions) if no split-keyboard keys are pressed for them.

---

## Building & Testing Locally

Run [build_mod.py](file:///e:/Documents/Code/Brotato%208p/build_mod.py) to package [Brotato8P-MorePlayers.zip](file:///e:/Documents/Code/Brotato%208p/Brotato8P-MorePlayers.zip) and copy it into your active Workshop mod load folder:

```powershell
python "e:\Documents\Code\Brotato 8p\build_mod.py"
```

> **Note**: If `Brotato.exe` was already running when you built the mod, restart Brotato so `ModLoader` loads `Brotato8P-MorePlayers.zip`.

---

## Uploading to Steam Workshop

1. Launch `E:\SteamLibrary\steamapps\common\Brotato\GodotWorkshopUtility.exe`.
2. Select [Brotato8P-MorePlayers.zip](file:///e:/Documents/Code/Brotato%208p/Brotato8P-MorePlayers.zip) as the content archive.
3. Add a preview image, title, and description, then click **Submit**.

# LEOBOG Hi75C (`0x9B`) Support for OpenRGB

Adds native RGB support for the **LEOBOG Hi75C** wired USB keyboard (`VID: 0x258A`, `PID: 0x010C`, `model_id: 0x9B`) to OpenRGB's `SinowealthKeyboard10c` controller.

## Hardware Details (Verified on Windows 11)

| Property | Value |
| --- | --- |
| Device | LEOBOG Hi75C (75% ANSI, 81 keys + rotary knob) |
| USB VID:PID | `0x258A:0x010C` (`BY Tech` / `Gaming Keyboard`) |
| HID Interface | Interface 1 (`MI_01&Col06`), Usage Page `0xFF00`, Usage `0x0001`, 520-byte Feature Report |
| Model Query (`0x82`) | `06 82 01 00 01 00 06` → `06 82 01 00 01 00 06 00 03 00 00 00 00 9B ...` (`model_id = 0x9B`) |
| Direct RGB (`0x08`) | Identical to `SinowealthKeyboard10cController` (`06 08 00 00 01 00 7A 01` + RGB data) |
| Keymap | 100% identical to `leobog_hi75c_pro_layout` (81 keys, sparse LED indices `0–89`, right column top-to-bottom: `Del`, `End`, `PgUp`, `PgDn`, right modifiers: `RAlt`, `Fn`, `RCtrl`) |
| Rotary Knob LED | Hardware-controlled mode indicator (Office/Game mode), not addressable via `0x08` matrix (probed indices `6, 71, 75, 76, 84, 90–125`) |

## Upstream OpenRGB Submission

- **GitLab Issue:** [CalcProgrammer1/OpenRGB#6225 — `[New Device] LEOBOG Hi75C`](https://gitlab.com/CalcProgrammer1/OpenRGB/-/work_items/6225)
- **GitLab Merge Request:** [CalcProgrammer1/OpenRGB!4018 — `Add LEOBOG Hi75C (model 0x9B) layout for Sinowealth 010C`](https://gitlab.com/CalcProgrammer1/OpenRGB/-/merge_requests/4018)

## 1. Upstream Source Patch (for building OpenRGB from source)

Apply [`openrgb-upstream-leobog-hi75c.patch`](openrgb-upstream-leobog-hi75c.patch) to [`CalcProgrammer1/OpenRGB`](https://gitlab.com/CalcProgrammer1/OpenRGB):

```bash
git apply openrgb-upstream-leobog-hi75c.patch
```

This adds `{ 0x9B, { "LEOBOG Hi75C", leobog_hi75c_pro_layout }, }` to `sinowealth_10c_keyboards` in `Controllers/SinowealthController/SinowealthKeyboard10cController/SinowealthKeyboard10cDevices.cpp` while keeping `0xA3` (`LEOBOG Hi75C Pro`) intact.

## 2. Quick Local Patch for OpenRGB v1.1 (`8e16de27`, Windows x64)

If you already have **OpenRGB v1.1 (commit `8e16de27`)** installed at `C:\Program Files\OpenRGB\OpenRGB.exe` and do not want to compile OpenRGB from source:

1. Download this repository.
2. Double-click **`Install-Hi75C-OpenRGB.bat`** and accept the Administrator prompt.
   - Verifies the exact SHA-256 hash of `OpenRGB.exe` before touching anything.
   - Backs up your original executable to `C:\Program Files\OpenRGB\OpenRGB.exe.bak`.
   - Patches 4 bytes (`0xA3` → `0x9B` at `0x00187D42` and `"Pro"` → `"RGB"` at `0x00760A0D–0x00760A0F`).
   - Restarts the OpenRGB Windows service and relaunches OpenRGB.
3. To revert to the original executable at any time, run **`Restore-Original-OpenRGB.bat`**.

> **Note:** Connect the keyboard in **Wired USB mode** and close LEOBOG ONE software while using OpenRGB.

## License

The upstream patch follows OpenRGB's `GPL-2.0-or-later` license. Helper scripts are released under GPL-2.0-or-later.

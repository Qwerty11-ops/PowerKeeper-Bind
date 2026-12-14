# PowerKeeper Bind Mount (`powerkeeper_bind`)

Created for **temporary root** users who struggle with module mounting. This module **does not need any meta-module** (such as **Magic Mount** or **OverlayFS**) and is made **only for PowerKeeper**—it bind-mounts the patched `PowerKeeper.apk` over the stock APK at runtime without touching `/system` or anything else.

> **Note:** This module does **not** include any APK and does **not** work standalone. It requires Kashi's **[FPS-Limitation-Patcher](https://gitlab.com/mods-center/FPS-Limitation-Patcher)** installed on your device first.

## Tested On

- **Xiaomi Redmi 15C 4G** — HyperOS 4 (Android 17)

## How It Works

1. Copies the patched `PowerKeeper.apk` from the **FPS-Limitation-Patcher** module directory on your device.
2. Directly bind-mounts it over `/system_ext/app/PowerKeeper/PowerKeeper.apk` at boot (`post-fs-data.sh` & `service.sh`), including `zygote64`—no meta-module required.
3. Runs a lightweight background watchdog (`watchdog.sh`) every 15s to re-apply the bind if it gets stripped.

## Requirements

- Rooted Android device (**KernelSU**, or **APatch**, including temporary root setups — no Magic Mount or OverlayFS meta-module needed)
- [FPS-Limitation-Patcher](https://gitlab.com/mods-center/FPS-Limitation-Patcher) by Kashi installed + 1 reboot
- Stock PowerKeeper located at `/system_ext/app/PowerKeeper/PowerKeeper.apk`

## Installation

1. Make sure **FPS-Limitation-Patcher** is installed and you have rebooted once.
2. Flash `powerkeeper_bind` (`v1.0`) in your root manager.
3. Reboot.

## Revert / Uninstall

Disable or remove the module in your root manager and reboot to restore stock PowerKeeper immediately (`uninstall.sh` unmounts the bind on removal).

## Troubleshooting

- Check logs at: `/data/adb/modules/powerkeeper_bind/powerkeeper_bind.log`
- If your ROM stores `PowerKeeper.apk` outside `/system_ext/app`, update the `DST` path in the scripts.
- If a ROM update updates PowerKeeper, update **FPS-Limitation-Patcher** first so the patched APK matches.

## Credits

- Patched `PowerKeeper.apk`: [Kashi (Mods Center) — FPS-Limitation-Patcher](https://gitlab.com/mods-center/FPS-Limitation-Patcher)

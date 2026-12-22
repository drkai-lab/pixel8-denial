# Location notes (2026-12-23)

There was no location service on the phone at all. What was set up:

- `pacman -S geoclue` (plus `libnotify` for the demo agent).
- `/etc/geoclue/conf.d/90-pixel8-location.conf` allowing the where-am-i
  demo, Chromium and Brave, with Wi-Fi positioning via Positon, IP
  positioning via BeaconDB, and the network NMEA source disabled (it only
  produced retry log noise).
- A user unit `geoclue-agent.service` running geoclue's demo agent,
  enabled under `graphical-session.target`. geoclue itself is D-Bus
  activated, so it being inactive while idle is normal.

Measured result: `where-am-i` first returned a 25 km IP fix, then a 21 m
Wi-Fi fix. BeaconDB alone stayed at the 25 km fallback, which is why
Positon was chosen for Wi-Fi.

Caveats:

- This is not satellite GNSS. The BCM4775x GNSS chip's device-tree node is
  disabled; enabling it needs a `vendor_kernel_boot_b` write and reboot
  plus the omamobile-gnss userspace, and is still in progress.
- Wi-Fi positioning sends nearby access-point BSSIDs to the positioning
  service. Without Wi-Fi, accuracy falls back to IP level (about 25 km).
- Apps still need their own location permission (for example the site
  permission in Brave).

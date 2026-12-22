# DesktopView settings (example)

In denial's `settings.json`, the values that made DesktopView usable at
the 540x1200 logical size:

```json
{
  "apps": { "scale": 1.0 },
  "layout": {
    "workspacesEnabled": false,
    "windowFrames": true
  },
  "osk": { "resizeApps": true }
}
```

- `apps.scale` above 1.0 clips window content on the right and bottom.
- The workspace indicator overlaps the GPU pill and the punch-hole camera
  at 540 logical px wide; disabling workspaces removes the overlap (at
  the cost of workspaces themselves).
- Window frames provide a close button; without them closing a window
  needs a physical keyboard or a four-finger pinch. A three-finger
  swipe-down `closeWindow` entry in `shortcuts.json` also helps.
- See `../polkit/` for the rule that stops DesktopView's power button
  from shutting the phone down.

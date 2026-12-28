# Norm

Get to know what is normal on your Mac, and spot what is not. A macOS menu bar app for Apple
Silicon: the CPU, the GPU and the free memory, as three items.

## Build and run

Needs the Xcode Command Line Tools (`swiftc`). No Xcode project.

```sh
make run       # build, then start build/Norm.app
make install   # copy the app to ~/Applications and start it
make preview   # draw the preview pictures into .tmp/viz
```

- Start at login: `make install`, then add `~/Applications/Norm.app` in System Settings →
  General → Login Items.
- Move an item: hold ⌘ and drag it. The app remembers the place.
- Check the numbers against `top` and Activity Monitor, after a build:
  `build/Norm.app/Contents/MacOS/Norm --sample`.

## The blocks

Click a block for its menu: it starts with one sentence about what is going on.

- CPU: one column per core, the efficiency cores first (teal), then the performance cores (blue).
  A step is orange from 75% load and red from 92%. Every lit step orange: the last 30 seconds are
  2 times your usual level. Every lit step red: 4 times.
- GPU: the load of the last 30 seconds, with a dashed line at your usual level. Purple below
  2 times that level, orange from 2 times, red from 4 times.
- Memory: the free GB (Cached Files and unused memory). White: the memory pressure is normal.
  Orange: "warning". Red: "critical", and the Mac gets slow.
- The usual level: the level that the average of each minute stays under 90% of the time, over
  the last 7 days. "Learn the usual level again" in a menu starts over.

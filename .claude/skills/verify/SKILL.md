---
name: verify
description: Check a change in this app by really running it, next to my installed copy.
---

`<scratch>` is your scratchpad. `make dev` and `sh install.sh` stop my running app, which is the copy in `~/Applications`.

- `make sample` prints three readings and exits.
- A live copy: `make build/Norm`, then start `build/Norm`. Without the app bundle it has no ID, so my running app stays. It adds three more items to the menu bar.
- End it with SIGKILL within 10 minutes, so it saves nothing in my home: it saves when it quits and every 10 minutes. `CFFIXED_USER_HOME` doesn't move the settings on macOS 27.3.
- CPU: `ps -o time= -p <pid>` before and after 60 s. Compare two fresh copies: my long-running app costs about three times as much. `pmset -g batt` says if the Mac is on battery, where the app reads less often.
- The old version: `git ls-files Sources Package.swift | xargs git checkout-index --prefix=<scratch>/old/ --`, then `swift build -c release` there.
- `install.sh`: run it with `HOME=<scratch>/home` and a fake `open` first in the `PATH`. The real `open` starts the app and turns on "Start at Login".
- Menus and windows: `make preview` opens the real ones and takes pictures of them, without a click in the menu bar.

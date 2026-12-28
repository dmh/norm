---
name: verify
description: Check a change in this app by really running it, next to my installed copy.
---

`<scratch>` is your scratchpad. `make run` and `make install` stop my running app, which is the copy in `~/Applications`.

- Compile to the scratchpad: `swiftc -O -swift-version 6 -target arm64-apple-macos14 Sources/*.swift -o <scratch>/Norm`.
- `<scratch>/Norm --sample` prints three readings and exits.
- A live copy: start it with `CFFIXED_USER_HOME=<scratch>/home`, so it saves nothing in my home, and end it with SIGKILL. It adds three more items to the menu bar.
- CPU: `ps -o time= -p <pid>` before and after 90 s. Compare two fresh copies: my long-running app costs about three times as much. `pmset -g batt` says if the Mac is on battery, where the app reads less often.
- The old version: `git ls-files Sources | xargs git checkout-index --prefix=<scratch>/old/ --`.

# Jump Hangul Sync

Keep your local macOS input source aligned while switching Korean and English inside Jump Desktop.

This Hammerspoon helper exists for the common Mac-to-Mac Jump Desktop problem where `cmd + space` changes the remote Mac, but the local Mac drifts out of sync and starts treating typing like shortcuts.

## What it does

- Watches for your Hangul toggle shortcut while Jump Desktop is frontmost
- Mirrors the local input source change so local and remote stay aligned
- Shows a small menu bar status item with recovery actions
- Includes a custom rabbit icon for the menu bar item

## Current defaults

- Jump Desktop bundle ID: `com.p5sys.jump.mac.viewer`
- Input sources: `ABC` and `2-Set Korean`
- Toggle shortcut: `cmd + space`
- Menu bar icon: teal rabbit

## Files

- `hammerspoon/jump_hangul_sync.lua`: the Hammerspoon module
- `init.lua.example`: a minimal Hammerspoon config
- `assets/rabbit-runner-16.png`: menu bar icon
- `install.sh`: copies the files into `~/.hammerspoon`

## Install

1. Install [Hammerspoon](https://www.hammerspoon.org/).
2. Clone this repo.
3. Run:

```bash
./install.sh
```

4. Open Hammerspoon and reload config.
5. Grant `Accessibility` and, if needed, `Input Monitoring` permissions to Hammerspoon.

If you already have a custom `~/.hammerspoon/init.lua`, the installer will not overwrite it. It will leave you an example file to merge manually.

## Existing init.lua

If you already manage your own Hammerspoon config, merge this into your `~/.hammerspoon/init.lua`:

```lua
require("hs.ipc")

jumpHangulSync = dofile(os.getenv("HOME") .. "/.hammerspoon/jump_hangul_sync.lua")

jumpHangulSync.start({
  inputSources = {
    english = "com.apple.keylayout.ABC",
    korean = "com.apple.inputmethod.Korean.2SetKorean",
  },
  toggleTrigger = {
    mode = "keyDown",
    key = "space",
    modifiers = { "cmd" },
  },
  showMenuBar = true,
  debug = false,
})
```

## Recovery

- Use the menu bar item when the local and remote Macs drift apart
- `ctrl + alt + cmd + 0` flips only the local input source
- `ctrl + alt + cmd + 1` forces English locally and marks the pair as synced
- `ctrl + alt + cmd + 2` forces Korean locally and marks the pair as synced

## Public safety

This repo is safe to keep public as packaged here:

- no tokens
- no hostnames
- no SSH destinations
- no hardcoded username paths beyond `$HOME`

## Caveats

- This does not read the remote Mac's real input state directly
- macOS Secure Input can block key interception in some fields
- If your setup does not use `cmd + space`, adjust `init.lua.example`

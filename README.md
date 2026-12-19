# aura-notify

[Japanese](README.ja.md)

A PowerShell script that plays lighting effects written in JSON on ASUS Aura devices. It borrows control of the lighting from Armoury Crate only while the effect plays, then hands it back. It suits notifications, such as from Claude Code hooks.

## Setup

### Requirements

- Windows with Armoury Crate installed (tested with 6.7.6). The script uses the REST API of the Aura Ready Game SDK that Armoury Crate serves at `http://127.0.0.1:27339/AuraSDK` ([reference](https://www.asus.com/microsite/aurareadygamesdk/game_sdk_restful.html)).
- Windows PowerShell 5.1. No administrator rights are needed (the script only sends HTTP requests to Armoury Crate on the same PC).

### Installation

Put `aura-notify.ps1` in any folder and call it by its absolute path.

If PowerShell does not run the script because of its execution policy, allow local scripts for your user and unblock the downloaded file:

```powershell
Set-ExecutionPolicy -Scope CurrentUser RemoteSigned
Unblock-File C:\path\to\aura-notify.ps1
```

### Claude Code hooks

Register a command with absolute paths to the script and an effect file in the hooks of `~/.claude/settings.json`. For example, to play an effect on a permission prompt:

```json
{
  "hooks": {
    "Notification": [
      {
        "matcher": "permission_prompt",
        "hooks": [
          {
            "type": "command",
            "async": true,
            "command": "powershell.exe -NoProfile -File \"C:/path/to/aura-notify.ps1\" \"C:/path/to/effect.json\""
          }
        ]
      }
    ]
  }
}
```

With `"async": true`, Claude Code does not wait for the effect to finish.

## Usage

Pass an effect file you made (see the next section):

```powershell
aura-notify.ps1 effect.json
```

- You can pass several effect files; they play in the given order (`aura-notify.ps1 a.json b.json`).
- If something goes wrong, add `-Log` to write a log to `%TEMP%\aura-notify.log`.
- If a run stops midway and the lighting does not come back, run `aura-notify.ps1 -Release` to release control.

## Effect files

A JSON array of steps. Each step sets every LED to `color` and keeps it for `duration` milliseconds.

```json
[
  { "color": "#FF2000", "duration": 400 },
  { "color": "#000000", "duration": 250 },
  { "color": "#FF2000", "duration": 1500 }
]
```

| Key | Value |
|---|---|
| `color` | `#RRGGBB` |
| `duration` | Milliseconds |

- To turn the LEDs off, use `#000000` (all zero).
- Since you can pass several files, you can split effects into parts and combine them, for example a blink part twice followed by a part that holds a color.
- `duration` includes the time to send the color. To keep the length of the effect, steps that are already over are skipped.
- How long sending takes depends on the connected devices. On the developer's PC (RAM and an ARGB header), it took about 70 ms, and sometimes longer. For a smooth fade, change the color in small steps of about that length (75 ms on the developer's PC).
- ASUS's Aura SDK guide suggests controlling Aura about every 60 ms, and says ASUS's own software uses 64 ms ([reference](https://www.asus.com/microsite/aurareadydevportal/tips.html)).
- `examples/` has a few samples. Put your own effect files in `effects/`, which git ignores.

## Notes

- According to ASUS, handing the lighting back sets the devices to their "default effect" ([reference](https://www.asus.com/microsite/aurareadygamesdk/game_sdk_restful.html)).
- An effect does not start right away. On the developer's PC, it took about 4-6 seconds after running the script.
- If runs overlap, they play one after another.

## License

[MIT](LICENSE). This is an unofficial tool, not affiliated with or endorsed by ASUS. ASUS, Aura and Armoury Crate are trademarks of ASUSTeK Computer Inc.

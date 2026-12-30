# Blemmi

Focus blocker for macOS.

Pick one task, choose the apps and sites you need, and start. Open anything else and Blemmi grabs a club and buckler, snuffs out the lights, multiplies across your desktop, and summons a cathedral gargoyle and medieval bestiary monsters until you go back.

## Install

### Option 1: Download DMG (GitHub Releases)

1. Download **`Blemmi.dmg`** from [Releases](../../releases/latest).
2. Open the DMG and drag **Blemmi.app** to **Applications**.
3. First launch (unsigned build): right-click **Blemmi.app** → **Open**, or run:
   ```bash
   xattr -cr /Applications/Blemmi.app
   ```

### Option 2: Build & install locally (no Gatekeeper prompt)

```bash
git clone https://github.com/mshenfield/blemmi.git
cd blemmi
bash Scripts/install.sh
```

Requires macOS 14 (Sonoma) or later. Universal binary (Apple Silicon + Intel).

## How it works

1. **Task**: write one thing.
2. **Allowlist**: check the apps you need. Optionally list allowed domains (supports Safari, Chrome, Arc, Brave, Edge, Vivaldi, and Orion).
3. **Focus**: Blemmi hangs out quietly in the corner (writing on a scroll, spinning its club, sipping a warm cup). Wander off-task and escalation starts:
   - `1s`: Blemmi watches with club and medieval shield (`"hrrm. oi."`).
   - `5s`: Candle-snuffer Blemmi dims the lights (`"pffft."`); pointing Blemmi waves you back (`"thataway."`).
   - `12s`: Blemmyes multiply (`"blm blm."`); the Cathedral Gargoyle and bestiary monsters chime in. Clicking a figure spawns another Blemmi.
   - `22s`: Full bestiary chorus.
   - Switch back to an allowed app and they scatter; Blemmi nods with a laurel sprig (`"mhm. aye."`).

**Strict (Vow) mode** prevents ending early or quitting (`Cmd+Q`) until the timer ends (`Option+Cmd+Q` overrides in emergencies).

## Cast

- **Blemmi** — 8 continuous High Gothic poses (writing, spinning club, sipping cup, done, watching, pointing, lights out, multiplying)
- **Cathedral Gargoyle** — carved limestone, blank stone eyes
- **Sciapod** — one-legged monopod under its giant foot
- **Cynocephalus** — hound-headed medieval pilgrim with staff
- **Bestiary Wyvern** — vermilion & verdigris knotted-tail dragon
- **Cockatrice** — rooster-headed winged serpent

## Privacy

- 100% local. No network calls, no cloud sync, no accounts, no analytics, no telemetry.
- Active browser tab URLs are read in memory only during an active session (and only if you list allowed sites) and immediately discarded—never logged or saved.
- Optional local session ledger is stored with owner-only permissions (`0600`) at `~/Library/Application Support/Blemmi/history.json` and can be disabled or cleared in-app.

## Build from source

```bash
swift test
bash Scripts/bundle_app.sh
bash Scripts/create_dmg.sh
```

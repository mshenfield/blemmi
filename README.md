# Blemmi

Focus blocker for macOS.

Pick one task, choose the apps and sites you need, and start. Open anything else and Blemmi gets angry, dims the screen, calls in cathedral gargoyles, marginalia creatures, and five orders of nuns, and multiplies until you go back.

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
3. **Focus**: Blemmi sits quietly in the corner. Wander off-task and escalation starts:
   - `1s`: Blemmi squints, club and buckler out.
   - `5s`: an admonishing nun or cathedral creature arrives; the lights dim.
   - `12s`: the cast multiplies across your screen. Clicking a figure spawns another.
   - `22s`: abbey siege.
   - Switch back to an allowed app and they vanish.

**Strict (Vow) mode** prevents ending early or quitting (`Cmd+Q`) until the timer ends (`Option+Cmd+Q` overrides in emergencies).

## Cast

- **Blemmi** — headless medieval companion (calm, suspicious, furious)
- **Cathedral Gargoyle** — limestone judgement
- **Marginalia Hare** — manuscript rabbit with halberd
- **Bell Snail** — snail shell, bird feet, brass bell
- **Daughter of Charity** — starched winged cornette, blue-grey habit
- **Benedictine Sister** — starched white wimple, black veil
- **Bridgettine Sister** — white linen crown with five red dots, grey habit
- **Carmelite Sister** — brown scapular, white guimpe and mantle
- **Dominican Sister** — white tunic and scapular, black cappa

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

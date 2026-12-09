# AGENTS.md

Guidance for AI coding agents working on **Weekly Usage**.

## Project Overview

**Weekly Usage** is a minimal, zero-dependency macOS 14+ menu bar app written in SwiftUI and Swift Charts. It queries the locally installed `codex app-server` to show remaining weekly ChatGPT/Codex allowance, Monday–Friday workday pacing, reset time, and a 7-day daily token chart.

There is no Xcode project or `Package.swift` — the app compiles directly with `swiftc` via `./build.sh`.

## Repository Layout

- `Sources/WeeklyBudget.swift` — Pure `Foundation` models (`UsageWindow`, `RateLimits`, `LimitReport`, `DailyUsage`, `UsageReport`) and `WeeklyBudget` Mon–Fri workday pacing math. Keep free of `AppKit`/`SwiftUI` imports so it can be unit-tested standalone.
- `Sources/CodexClient.swift` — Locates the `codex` CLI (`PATH`, `/opt/homebrew/bin`, `/usr/local/bin`, `~/.local/bin`, `~/.nvm`), spawns `codex app-server` over stdio JSON-RPC with a 15-second timeout, and decodes `UsageSnapshot`.
- `Sources/WeeklyUsageApp.swift` — SwiftUI `MenuBarExtra(.window)` app, `UsageModel` (`@MainActor @Observable`), 5-segment 20% progress bar with pace marker, and Swift Charts daily token bar chart.
- `Sources/LoginItem.swift` — `SMAppService.mainApp` wrapper that enables Launch at Login on the first launch from `/Applications` or `~/Applications`.
- `Info.plist` — App bundle metadata (`LSUIElement = true`, `CFBundleIdentifier = local.weekly-usage`, `LSMinimumSystemVersion = 14.0`).
- `build.sh` — Compiles `Sources/*.swift` with `swiftc -O` into `build/Weekly Usage.app` and ad-hoc signs it (`codesign --force --sign -`). `build/` is gitignored.
- `install.sh` — Verifies the signature, copies `build/Weekly Usage.app` into `/Applications` (or `~/Applications` if `/Applications` is not writable) via `ditto`, terminates running `WeeklyUsage`, and opens the installed bundle.
- `docs/screenshot.png` — Screenshot referenced by `README.md`.

## Data Source & Protocol Notes

- `CodexClient` communicates with `codex app-server` using newline-delimited JSON-RPC over stdio:
  1. Request `id: 0`, `method: "initialize"` with `clientInfo`.
  2. Notification `method: "initialized"`.
  3. Requests `id: 1` (`account/rateLimits/read`) and `id: 2` (`account/usage/read`).
- Inspect the live protocol schema for the installed `codex` version with:
  ```bash
  codex app-server generate-json-schema --out /tmp/codex-schema
  ```
- `account/rateLimits/read` returns `rateLimits`, `rateLimitsByLimitId` (keyed by `limitId`, e.g. `"codex"`), `ordinaryUsageAllowed`, `rateLimitResetCredits`, and per-bucket `primary`/`secondary` windows (`usedPercent`, `windowDurationMins`, `resetsAt`), `planType`, and `credits`. Currently `LimitReport.weekly` reads the 7-day (`10080`-minute) window from `rateLimitsByLimitId?["codex"] ?? rateLimits`.
- On current OpenAI Plus/Pro/Pro Lite/Business plans, ChatGPT and Codex draw from a single shared weekly allowance pool reported under `limitId: "codex"`.
- `account/usage/read` returns account-wide `dailyUsageBuckets` and `summary` (`lifetimeTokens`, `peakDailyTokens`, `currentStreakDays`, `longestStreakDays`, `longestRunningTurnSec`).
- If local-only Codex CLI session breakdowns are ever added, Codex CLI writes `session_index.jsonl` and `sessions/**/*.jsonl` under `~/.codex` (respecting `CODEX_HOME`) with `session_meta`, `turn_context`, and cumulative `event_msg` (`payload.type == "token_count"`) records.

## Build, Verify, and Install

1. **Build:**
   ```bash
   ./build.sh
   ```
2. **Test without Xcode:**
   - Compile `Sources/WeeklyBudget.swift` (and optionally `Sources/CodexClient.swift`) with a temporary Swift test driver in `/tmp` using `swiftc -target "$(uname -m)-apple-macosx14.0" -module-cache-path build/ModuleCache`.
   - For UI changes, verify intrinsic sizing and visual output by rendering `UsagePanel` in an offscreen `NSHostingView` (`fittingSize` + `cacheDisplay`) before reinstalling.
3. **Install locally:**
   ```bash
   ./install.sh
   ```
   - Watch out when running `./install.sh` inside a filesystem sandbox: if `/Applications` is read-only, the script silently falls back to `~/Applications`, creating a duplicate app bundle instead of updating `/Applications/Weekly Usage.app`.
   - Verify with `codesign --verify --strict "/Applications/Weekly Usage.app"` and `pgrep -fl WeeklyUsage`.

## Conventions & Pitfalls

- **Zero external dependencies:** use only Apple system frameworks (`Foundation`, `AppKit`, `SwiftUI`, `Charts`, `Observation`, `ServiceManagement`).
- **macOS `MenuBarExtra(.window)` layout:** avoid `ViewThatFits(in: .vertical)` wrapping a `ScrollView` with only `maxHeight` — in macOS 14+ menu bar popovers, that collapses dynamic content height to `0`. Render a direct `VStack` with `.fixedSize(horizontal: false, vertical: true)` and keep views compact.
- **Locale-aware formatting:** Swift `.formatted(...)` respects the Mac's locale (e.g., decimal commas), so never hardcode `.` decimal separators in tests.
- **Bundle ID stability:** keep `CFBundleIdentifier` as `local.weekly-usage` so macOS Login Item approval persists across reinstalls.

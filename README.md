# Weekly Usage

A macOS menu bar app for checking your ChatGPT usage. Click the chart icon to see how much of your weekly allowance is left, when it resets, and whether your spending is on pace for a five-day workweek.

<img src="docs/screenshot.png" alt="Weekly Usage menu bar panel showing a five-segment weekly budget, a pace marker, the reset time, and a daily token chart" width="550">

## How to read the panel

- Each of the five segments represents **20%** of the weekly allowance. The fill shows actual use. The marker shows planned use at the current time.
- The plan starts at the beginning of the seven-day limit window reported by Codex. It advances on weekdays in your Mac’s local time zone and pauses on Saturdays and Sundays.
- The workday estimate expresses the remaining allowance in 20% slices. For example, 38% remaining is about 1.9 workdays at that budget.
- The daily chart shows the token counts returned for your account when daily history is available.

## Install from source

You’ll need macOS 14 or later, Apple’s Command Line Tools, and a recent [Codex CLI](https://learn.chatgpt.com/docs/codex-cli) signed in with your ChatGPT account. Run `xcode-select --install` if you need Apple’s tools, and `codex login` if you haven’t signed in to Codex yet.

```bash
git clone https://github.com/loburets/weekly-usage.git
cd weekly-usage
./build.sh
./install.sh
```

The installer opens **Weekly Usage** from `/Applications` or `~/Applications`. Look for the chart icon in the menu bar. Launch at login is enabled on the first installed launch. If macOS asks for approval, open **System Settings → General → Login Items & Extensions**. You can toggle it from the app’s **⋯** menu.

To update your build, pull the changes and run both scripts again. To uninstall, disable **Launch at Login**, quit the app, and move **Weekly Usage.app** to the Trash.

## Use it as a starting point

This was vibe-coded with Codex. I described the workflow, Codex generated the first implementation and iterated on it, and I tried it on my Mac. Fork it, change the code directly, or ask your preferred AI coding assistant to make it fit the way you work.

For example, try giving your assistant this prompt:

> Add a setting for which days count as workdays. Keep Monday through Friday as the default. Make sure partial days at the start and end of the weekly window still count correctly.

- [WeeklyBudget.swift](Sources/WeeklyBudget.swift) calculates the pace and remaining workdays.
- [WeeklyUsageApp.swift](Sources/WeeklyUsageApp.swift) contains the SwiftUI menu bar panel.
- [CodexClient.swift](Sources/CodexClient.swift) reads the account’s limit and daily token data through the locally installed [Codex App Server](https://learn.chatgpt.com/docs/app-server), using the CLI’s existing ChatGPT sign-in.
- [LoginItem.swift](Sources/LoginItem.swift) manages launch at login.

Ideas, bug reports, and pull requests are welcome, including AI-assisted changes. In a PR, describe what changed and how you checked it. If you change the panel, a screenshot helps.

## License

[MIT](LICENSE)

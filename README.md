# Notification Inbox for Omarchy

**[Try the interactive demo](https://dandiccf.github.io/omarchy-notification-inbox/)** · [Design plan (German)](PLAN.md)

Find missed notifications, search active messages and history, and control Do Not Disturb from the bar. The browser demo uses sample messages. The native plugin follows your Omarchy theme and language, with English and German translations.

[![Native Omarchy panel with sample notifications](preview.png)](https://dandiccf.github.io/omarchy-notification-inbox/)

## Install

Development release for Omarchy 4.6.3. Requires the built-in notification service, Quickshell, Python 3.13+ and the Omarchy CLI. Copying images uses wl-copy.

```sh
omarchy plugin add https://github.com/Dandiccf/omarchy-notification-inbox.git --enable
```

Open the bell or run `omarchy-shell shell toggle io.github.dandiccf.notification-inbox`. Each opening starts on Unread. Choose All to browse or search older messages. Use these shortcuts with the panel open.

| Keys | Action |
| --- | --- |
| Ctrl+1 / 2 / 3 | All / Unread / Active |
| Ctrl+G | Switch between Time and Apps outside search results |
| Ctrl+F | Search |
| Ctrl+C | Copy the selected expanded screenshot as PNG |
| Ctrl+, | Settings, with focus on the height switch |
| Up / Down | Previous / next message |
| Enter | Focus the matching app, toggle a stack or preview a screenshot |
| Right / Left | Show or hide details, enter a stack or return to its header |
| Tab / Shift+Tab | Move between controls and actions |
| Space or Enter | Activate a focused control |
| Escape | Leave settings, exit search or close the inbox |

Click or press Enter to focus the matching open window. Omarchy 4.6 does not expose per-message sender actions to third-party plugins. If no target is available, the message expands. Use the chevron or Right to read details without switching apps.

Time shows the newest arrivals first and stacks only consecutive messages from the same app and source on the same day. For the first six hours, Time shows the age of the latest arrival in each stack. Older messages show clock times. Apps groups them across intervening senders within Active and History. Searches show individual matches by time. Critical alerts stay separate. Each stack previews the newest unread message and shows how many are new. Opening a group preserves unread status. Bulk actions affect every matching notification, including collapsed groups. Undo hiding within ten seconds. Hiding an active notification lets it appear again when it closes.

## Storage

Open an omasnap message with Enter or a click to preview its saved PNG. Copy image puts the PNG on the clipboard. The plugin recognizes local `screenshot-*.png` files in `~/Pictures` and `~/Pictures/Screenshots`. Neither the file nor its path is added to the text archive.

The plugin reads Omarchy’s live and history JSON files. A local Python process maintains read and hidden keys under `$XDG_STATE_HOME/omarchy-notification-inbox` (defaults to `~/.local/state/omarchy-notification-inbox`). The gear opens settings. Toggle Full screen height to use the available monitor height or return to the compact panel. The setting persists across restarts. Optional text storage starts disabled. Enabling it retains newly closed messages for seven days and up to 500 entries by default. Click the day or count setting to cycle limits. Clearing or disabling the archive deletes the plugin’s copies after confirmation. Native history remains visible. Removing the plugin leaves local state in place.

## Update or remove

```sh
omarchy plugin update io.github.dandiccf.notification-inbox
omarchy plugin disable io.github.dandiccf.notification-inbox
omarchy plugin remove io.github.dandiccf.notification-inbox
```

Run storage tests with `python3 -B -m unittest discover -s tests`. Licensed under [MIT](LICENSE).

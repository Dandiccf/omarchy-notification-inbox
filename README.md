# Notification Inbox for Omarchy

**[Try the interactive demo](https://dandiccf.github.io/omarchy-notification-inbox/)** · [Design plan (German)](PLAN.md)

Find missed notifications, search active messages and history, and control Do Not Disturb from the bar. The browser demo uses sample messages. The native plugin follows your Omarchy theme and language, with English and German translations.

[![Native Omarchy panel with sample notifications](preview.png)](https://dandiccf.github.io/omarchy-notification-inbox/)

## Install

Development release for Omarchy 4.6.3. Requires the built-in notification service, Quickshell, Python 3.13+ and the Omarchy CLI. Copying images uses wl-copy.

```sh
omarchy plugin add https://github.com/Dandiccf/omarchy-notification-inbox.git --enable
```

Open the bell or run `omarchy-shell shell toggle io.github.dandiccf.notification-inbox`. Each opening starts on Unread. Choose All to browse older messages. Search starts across all available messages. Select a filter to narrow results. Closing search restores your previous filter. Use these shortcuts with the panel open.

| Keys | Action |
| --- | --- |
| Ctrl+1 / 2 / 3 | All / Unread / Active |
| Ctrl+G | Switch between Time and Apps outside search results |
| Ctrl+F | Search |
| Ctrl+C | Copy the selected expanded screenshot as PNG |
| Ctrl+, | Settings, with focus on the height switch |
| Home / End | First / last message |
| Page Up / Page Down | Scroll through long messages |
| H / J / K / L | Left / down / up / right while navigating the list |
| Up / Down | Previous / next message |
| Enter | Open a linked Lumi mail, focus the matching app, toggle a stack or preview a screenshot |
| Right / Left | Show or hide details, enter a stack or return to its header |
| Tab / Shift+Tab | Move between controls and actions |
| Space or Enter | Activate a focused control |
| Escape | Leave settings, exit search or close the inbox |

The bell uses the tray foreground on opaque bars and the adaptive foreground on transparent bars. It fills for unread messages and uses the theme’s urgent color for unread critical alerts.

The ↗ indicator marks a linked Lumi message or a matching open window. Click or press Enter to open the message or focus that window. If no target is available, the message expands. Use the chevron or Right to read details without switching apps.

Time shows the newest arrivals first and stacks three or more consecutive messages from the same app and source within 30 minutes on the same day. For the first six hours, Time shows the age of the latest arrival in each stack. Older messages show clock times. Apps groups two or more across intervening senders within Active and History. Searches show individual matches by time. Critical alerts stay separate. Stacks show the latest arrival in Time and prefer the latest unread message in Apps. Opening a group preserves unread status. Bulk actions affect every matching notification, including collapsed groups. Mark unread is available in message details. Undo restores all messages hidden in the last batch within ten seconds of its last action. Hidden messages stay hidden when they close.

## Storage

Lumi 0.3.12+ can open the exact mail even when Lumi is closed. For a digest, this opens the mail named in the notification. The inbox marks the entry as read and keeps it for retries under All. Without a reference it uses normal window matching, never the subject, sender or date. Only the validated 32-character reference is retained with archived text. The inbox calls Lumi directly with a fixed option and never executes a stored command. To reopen mail beyond Omarchy’s 24-hour history (up to 100 entries), enable the archive before notifications close. Lumi keeps references for up to 90 days or 10,000 entries.

Open an omasnap message with Enter or a click to preview its saved PNG. Copy image puts the PNG on the clipboard. The plugin recognizes local `screenshot-*.png` files in `~/Pictures` and `~/Pictures/Screenshots`. Neither the file nor its path is added to the text archive.

The plugin reads Omarchy’s live and history JSON files. A local Python process maintains read and hidden keys under `$XDG_STATE_HOME/omarchy-notification-inbox` (defaults to `~/.local/state/omarchy-notification-inbox`). The gear opens settings. Toggle Full screen height to use the available monitor height or return to the compact panel. The setting persists across restarts. Optional text storage starts disabled. Enabling it retains newly closed messages for seven days and up to 500 entries by default. Choose the days or count in Settings. Reducing either requires confirmation and can remove old copies permanently. Clearing or disabling the archive deletes the plugin’s copies after confirmation. Native history remains visible. Removing the plugin leaves local state in place.

## Update or remove

```sh
omarchy plugin update io.github.dandiccf.notification-inbox
omarchy plugin disable io.github.dandiccf.notification-inbox
omarchy plugin remove io.github.dandiccf.notification-inbox
```

Run storage tests with `python3 -B -m unittest discover -s tests`. Licensed under [MIT](LICENSE).

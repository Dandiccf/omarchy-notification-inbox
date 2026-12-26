# Notification Inbox for Omarchy

**[Try the interactive demo](https://dandiccf.github.io/omarchy-notification-inbox/)** · [Design plan (German)](PLAN.md)

Find missed notifications, search active messages and history, and control Do Not Disturb from the bar. The browser demo uses sample messages. The native plugin follows your Omarchy theme and language, with English and German translations.

[![Native Omarchy panel with sample notifications](preview.png)](https://dandiccf.github.io/omarchy-notification-inbox/)

## Install

Development release for Omarchy 4.6.3. Requires the built-in notification service, Quickshell, Python 3 and the Omarchy CLI.

```sh
omarchy plugin add https://github.com/Dandiccf/omarchy-notification-inbox.git --enable
```

Open the bell or run `omarchy-shell shell toggle io.github.dandiccf.notification-inbox`. Each opening starts on Unread. Choose All to browse or search older messages. Use Ctrl+F to search, arrows to navigate, Enter for details, Tab for actions and Escape to leave search or close the panel. Messages from the same app and source stack by local day within each section. Critical alerts stay separate. Each stack previews the newest unread message and shows how many are new. Opening a group preserves unread status. Bulk actions affect every matching notification, including collapsed groups. Undo hiding within ten seconds. Hiding an active notification lets it appear again when it closes.

## Storage

The plugin reads Omarchy’s live and history JSON files. A local Python process maintains read and hidden keys under `$XDG_STATE_HOME/omarchy-notification-inbox` (defaults to `~/.local/state/omarchy-notification-inbox`). The gear opens archive settings. Optional text storage starts disabled. Enabling it retains newly closed messages for seven days and up to 500 entries by default. Click the day or count setting to cycle limits. Clearing or disabling the archive deletes the plugin’s copies after confirmation. Native history remains visible. Removing the plugin leaves local state in place.

## Update or remove

```sh
omarchy plugin update io.github.dandiccf.notification-inbox
omarchy plugin disable io.github.dandiccf.notification-inbox
omarchy plugin remove io.github.dandiccf.notification-inbox
```

Run storage tests with `python3 -B -m unittest discover -s tests`. Licensed under [MIT](LICENSE).

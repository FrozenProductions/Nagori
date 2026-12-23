<p align="center">
  <img src="Resources/AppIcon.png" alt="" width="144" height="144">
</p>

<h1 align="center">Nagori</h1>

Nagori is an app uninstaller for macOS 26. Drop an app onto the window to review its related files, or move it to the Trash in Finder and Nagori will offer to clean up what’s left.

I built Nagori for personal use as an alternative to [AppCleaner](https://freemacsoft.net/appcleaner/). **Nagori won’t receive any major updates or changes.**

[Build and run](#build-and-run) · [Uninstall an app](#uninstall-an-app) · [Trash monitoring](#trash-monitoring) · [What Nagori finds](#what-nagori-finds) · [Development](#development) · [MIT license](LICENSE)

## Build and run

With Xcode 26 and Swift 6.2 or later installed, run the following command from the project folder.

```sh
make run
```

This builds **Nagori.app**, signs it locally with an ad hoc signature, and opens it.

## Uninstall an app

1. Quit the app you want to remove.
2. Drag its `.app` onto Nagori or press **⌘O** to choose it. Press **⌘L** to browse the top level of `/Applications` and `~/Applications`.
3. Use the magnifying glass to inspect each path. Deselect anything you want to keep.
4. Choose **Move to Trash** and confirm.

> **Related files are selected by default.** They can include documents or settings shared by other copies of the app.

Nagori never empties the Trash. To recover an item, choose **Put Back** in Finder if available, or move it back to its original location.

## Trash monitoring

When you move an app to the top level of the Trash in Finder, Nagori shows only the files left behind. Review the selection and choose **Move to Trash** or **Keep Files**. Restoring the app closes the review. Nagori ignores apps already in the Trash when it starts.

| To | Do this |
| --- | --- |
| Close a window and keep monitoring | Press **⌘W**. |
| Bring back the main window | Open **Nagori** from Finder or Spotlight. |
| Stop monitoring | Press **⌘Q** in Nagori. |
| Turn off launch at login | Disable Nagori in **System Settings → General → Login Items & Extensions**. |

Nagori registers to start quietly at login on first launch. With all windows closed, it stays out of the menu bar, Dock, and **⌘Tab**.

Nagori also checks for accessible Trash folders on local volumes at launch and when you connect a drive. If macOS blocks access to your home Trash, Nagori shows a warning. You can still drag an app onto the main window to review it manually.

## What Nagori finds

Nagori looks for exact matches to the app’s bundle identifier in [specific folders](Sources/Nagori/Scan.swift) under `~/Library`. It skips shared group containers and system-wide services. It can miss files in inaccessible or nonstandard locations. For apps with drivers or privileged helpers, check whether the developer provides an uninstaller.

The sizes shown are logical file sizes. The space you recover may differ.

Before moving anything, Nagori rechecks the bundle identifier and file identities. It moves the app first. If that fails, cleanup stops. Nagori reports any later failures individually.

## Development

Nagori uses SwiftUI and has no third-party dependencies, helper processes, or network services.

- Run `make test` to run the isolated Swift Testing suite.
- Run `xcrun swift-format lint --strict -r Sources Tests` to check formatting.

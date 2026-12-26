# Development

Open `MigraineTracker.xcodeproj` in Xcode 27.1 and choose the MigraineTracker scheme. Use your own
signing team for a physical device. The interface supports portrait orientation.

## Checks

`bash scripts/check` runs the checks the Check workflow runs and names any this machine
skipped. The app build and simulator tests (`bash scripts/test-ios`, which passes its options
to `xcodebuild`) need macOS with Xcode 27.1. Formatting and the MigraineTrackerCore package need Swift
6.4 and its bundled swift-format; CI uses the `swift:6.4` container, which tracks the latest 6.4
patch release, so update to it if CI's formatting check disagrees with a local run.

`bash scripts/swift-style format` applies formatting; run `check` again afterwards.

When the simulator tests fail in Check, the `native` job keeps their result bundle for 7 days
as the `check-test-results-run-<number>-attempt-<attempt>` artifact. To check whether a
simulator test is flaky, run `bash scripts/test-ios -test-iterations 20
-run-tests-until-failure -test-repetition-relaunch-enabled YES`.

## Layout

| Folder | Contents |
| --- | --- |
| `App` | The app |
| `Widgets` | The widget extension, embedded in the app |
| `AppTests` | Tests that run inside the app on a simulator |
| `Sources/MigraineTrackerCore` | Code shared by the app and widgets that also builds on Linux |
| `Tests/MigraineTrackerCoreTests` | Its tests |

Xcode includes every file in `App`, `Widgets` and `AppTests` in that folder's target, so adding a
file needs no project change.

The app and widgets share the `group.dev.traejks.migraine-tracker` App Group. Nothing is stored
yet. Data is meant to stay on the device. The app's files use complete data protection by default,
so they can't be read while the device is locked; allow for that when a widget needs stored data.

## App name

"Unnamed Migraine Tracker" is a placeholder. To rename the app, change:

- `APP_DISPLAY_NAME` in the project's build settings, which names the app and its widgets
- `name.txt` and `description.txt` in `app-store/en-US`
- `README.md`, `website` and `wiki`

The bundle identifiers, App Group and target names don't depend on it.

Release maintainers use [Publishing](Developer-Publishing).

## Editing this wiki

These pages live in the repository's
[`wiki` folder](https://github.com/lunchbox-labs/migraine-tracker/tree/main/wiki). Change them there
in a pull request; the Wiki workflow publishes the folder when the change merges to `main`, and
replaces any edit made directly on the wiki.

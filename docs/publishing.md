# Publishing

Run Publish from Actions on `main`. **Release candidate** unchecked uploads a build for internal
TestFlight only, which can never be submitted. Checked uploads a build that can be submitted, updates
the App Store listing and drafts the version's GitHub release. Publish never submits to App Review:
do that in App Store Connect, then publish the draft release once Apple approves the build it names.

## Credentials

Limit both GitHub environments to `main`. Private keys and profiles are stored as base64.

| Where | Variables | Secrets |
| --- | --- | --- |
| Repository | `APPLE_TEAM_ID`, `ASC_API_ISSUER_ID` | |
| `app-store-publish` | `ASC_DEVELOPER_API_KEY_ID` (Developer role) | `ASC_DEVELOPER_API_PRIVATE_KEY_BASE64`, `IOS_DISTRIBUTION_P12_BASE64`, `IOS_DISTRIBUTION_P12_PASSWORD`, `IOS_APP_PROFILE_BASE64`, `IOS_WIDGETS_PROFILE_BASE64` |
| `app-store-metadata` | `ASC_METADATA_API_KEY_ID` (App Manager role) | `ASC_METADATA_API_PRIVATE_KEY_BASE64` |

The distribution profiles must include what the targets' entitlements ask for, or the archive fails:

| Identifier | Capabilities |
| --- | --- |
| `dev.traejks.migraine-tracker` | App Group `group.dev.traejks.migraine-tracker`; Data Protection, Complete |
| `dev.traejks.migraine-tracker.widgets` | App Group `group.dev.traejks.migraine-tracker`; Data Protection, Complete, which is what hides the widgets while the iPhone is locked |

## App Store copy

Publish uses the files in `app-store/en-US` from the commit it builds. A missing file leaves its field
alone. The listing is skipped unless App Store Connect has an editable version with exactly the app's
marketing version, so check the job log for `SKIP`. `description.txt` is also the TestFlight
description, which test builds update too.

There is no `whats-new.txt` because App Store Connect doesn't accept release notes for an app's first
version. Add it for the second one.

## Renaming the app

The App Store name is in `app-store/en-US/name.txt`. Everywhere else uses a shorter one that fits
under the Home Screen icon: change `APP_DISPLAY_NAME` in the project's build settings,
`description.txt` in `app-store/en-US`, `README.md` and `website`. The bundle identifiers, App Group
and target names don't depend on either.

The website's address is in `site_url` in `website/zensical.toml`, and in `privacy-policy-url.txt` and
`support-url.txt` in `app-store/en-US`. The custom domain itself is set in the repository's Pages
settings.

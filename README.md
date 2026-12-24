# Contacts

A contacts app for Android 16 and up, built with Jetpack Compose and Material 3 Expressive, styled after
Google Contacts: wallpaper colours, Google Sans Flex, grouped cards and expressive shapes. It
shares its look with the [Dialtone](https://github.com/jawsh207/dialtone) phone app.

Written from scratch, it replaced the earlier Contacts app (a fork of
vayun-mathur/Modern-Apps) from version 2.0.0, with the same app id (`app.people.contacts`) and
signing keys, so it installed over that app as an update.

## Screenshots

<img src="fastlane/metadata/android/en-US/images/phoneScreenshots/1.png" width="200" alt="Contacts with favorites and A–Z groups"> <img src="fastlane/metadata/android/en-US/images/phoneScreenshots/2.png" width="200" alt="Highlights with favorites and upcoming birthdays"> <img src="fastlane/metadata/android/en-US/images/phoneScreenshots/3.png" width="200" alt="A contact">

<img src="fastlane/metadata/android/en-US/images/phoneScreenshots/4.png" width="200" alt="Editing a contact"> <img src="fastlane/metadata/android/en-US/images/phoneScreenshots/5.png" width="200" alt="Search"> <img src="fastlane/metadata/android/en-US/images/phoneScreenshots/6.png" width="200" alt="Organize: labels, fixes, import and export">

<img src="fastlane/metadata/android/en-US/images/phoneScreenshots/7.png" width="200" alt="Merge duplicates"> <img src="fastlane/metadata/android/en-US/images/phoneScreenshots/8.png" width="200" alt="Contacts in dark theme">

Taken on an emulator by the Screenshots workflow (`.github/workflows/screenshots.yml`).

## Building

GitHub Actions builds two kinds of APK, each signed with its own key:

| | When | App | Artifact |
| --- | --- | --- | --- |
| **Test build** | every push to `main`, PRs, manual runs | "Contacts Dev" (`app.people.contacts.dev`) | `contacts-dev-apk` on the run page |
| **Release** | Actions → **Build release** → Run workflow; or pushing to the `release` branch | "Contacts" (`app.people.contacts`) | attached to a GitHub Release |

A release is tagged with the version name on line 2 of `version.txt` (line 1 is the version
code, which must go up with every release), and its notes come from that version's section of
`CHANGELOG.md`. Each run's page shows the APK's signing certificate SHA-256.

To build locally (JDK 21 and the Android SDK required):

```sh
./gradlew :app:assembleDev       # test build
./gradlew :app:assembleRelease   # release
./gradlew :app:testDebugUnitTest   # unit tests
```

Every CI build runs the unit tests (`app/src/test`) and `scripts/check-docs.py` first, and
stops if either fails.

For what each part of the app does and which file it's in, see
[docs/HOW-IT-WORKS.md](docs/HOW-IT-WORKS.md).

### Signing keys

Set as repository secrets (Settings → Secrets and variables → Actions):

| Secret | Value |
| --- | --- |
| `DEV_KEYSTORE_BASE64` | base64 of the dev keystore (alias `contacts-dev`) |
| `DEV_KEYSTORE_PASSWORD` | its password (store and key) |
| `RELEASE_KEYSTORE_BASE64` | base64 of the release keystore (alias `contacts`) |
| `RELEASE_KEYSTORE_PASSWORD` | its password (store and key) |

## Zapstore

Contacts is set up for [Zapstore](https://zapstore.dev), the Nostr app store. `zapstore.yaml` is
the listing: where releases come from (each GitHub release's signed `contacts-release.apk` and its notes)
and the text the store shows.

Releases reach Zapstore through **Actions › Zapstore publish**, run from a phone after each
release. It needs a signer app that holds your Nostr key, such as Amber or nsec.app:

1. In the signer, make a bunker connection and copy its `bunker://` link.
2. Here, under **Settings › Secrets and variables › Actions**, add it as a secret named
   `SIGN_WITH`. The same link works for every app and every run.
3. Open **Actions › Zapstore publish › Run workflow**, give your `npub` and run it. Keep the
   signer open: it asks you to approve the connection, within three minutes, then each
   signature.

The first run also claims the app for your key, signing Zapstore's claim with the release key
from this repository's secrets; the key never leaves the run. A claim lasts about two years.
The run builds Zapstore's own publishing tool, zsp, with one added file
(`.github/zapstore/ci_proof_signer.go`) that does that signing. A small patch beside it
(`zsp-signer.patch`) keeps a relay that is down from blocking the request to your signer. The listing shows on zapstore.dev a few minutes
after a run. **Dry run** checks everything (listing, APK, claim) without a signer and sends
nothing.

**Zapstore claim** does the claim alone, for the **Claim this app** button on zapstore.dev:
paste the message it asks you to sign into **Actions › Zapstore claim › Run workflow**, then
copy the `signature:` and `cert:` lines from the run's summary back into the claim dialog.

## License

Apache License 2.0 (see `LICENSE`). Third-party parts are listed in `NOTICE`.

# Mobio Utility

A no-login mobility utility for Africa. Choose a country, use WhatsApp and
mobile money shortcuts, and optionally find or offer rides. Roles are independent;
driver mode can be regular or one-off. No transactions, account verification,
camera, face enrollment, biometric payment, NFC payments or Rwanda default.

## Country setup and mobile money

The chooser covers the 54 African UN member countries. The owner worksheet
contains 48 country rows; it is not part of the app. The separate carrier-sourced
catalog lists documented operator menus only where a source is recorded; see
[BioPay catalog coverage](docs/biopay.md#catalog-gaps) for the current counts
and fallback markets. No worksheet recipient or merchant shortcut ships.
Manual code entry is available in all 54 markets. A carrier menu is not a handset
or transaction test. WhatsApp uses an international phone number. No number
verification or payment PIN is requested. Android opens the user’s dialer only;
on iOS/web the user can copy the code.

## Run locally

Use Flutter 3.44.3 and the committed package lock. Android builds use JDK 17,
Gradle 8.14.8, Android Gradle plugin 8.13.2 and Kotlin 2.3.20. These versions
are within the [Kotlin Gradle plugin compatibility table](https://kotlinlang.org/docs/gradle-configure-project.html#apply-the-plugin).

    flutter pub get --enforce-lockfile
    dart analyze lib
    dart analyze test
    flutter test --no-pub
    flutter build web --no-pub

Local tools do not require server configuration. For the online ride board,
apply `supabase/utility/schema.sql` to a dedicated approved Mobio Utility staging
project and enable anonymous sign-ins there. Build with both
`MOBIO_UTILITY_SUPABASE_URL` and `MOBIO_UTILITY_SUPABASE_PUBLISHABLE_KEY` public
Dart defines; never reuse legacy consumer project configuration or service keys.
A separate storage key prevents reuse of the earlier consumer session. The
board publishes only the WhatsApp number the user elects to share, with country
and route, until departure or withdrawal. A browser profile/app uninstall can
lose the anonymous session; it does not recreate authorship of old posts.

For utility builds use `scripts/utility/build_candidate.py` with an exact approved
project reference and JSON containing only the two public Dart defines. This
command builds a candidate and does not deploy; use a fresh checkout for web.
Verify public configuration, signing, store privacy and test evidence before
publishing.

## One source of truth

This repository contains the Mobio Utility mobile app, web app and optional ride
board. The deployment boundary is described in the [cutover notes](docs/retirement.md).

The Utility pull-request workflow runs checks only; it does not deploy,
publish or use production credentials. To rerun the source and packaging
boundary tests locally:

    python3 -m unittest discover -s scripts/utility

For a build with the optional online ride board deliberately disabled, use the
candidate builder’s `--local-tools-only` mode. In-app **Privacy and device
data** explains handoffs and can clear stored setup without touching online
ride posts. See the [release gates](docs/release-readiness.md) before publishing.

### BioPay (54 African markets)

Pay or request from a selected contact with an operator-menu handoff and a user-controlled share flow. See [BioPay](docs/biopay.md) for platform limits and request-link configuration.

# Mobio Utility release gates

GitHub `main` is the maintained source, not the live app. Local and CI build
results are not evidence of a store release, live ride-board availability or
carrier transaction compatibility.

| Gate | Remaining evidence and action |
|---|---|
| **Release mode** | Choose a first release with local tools only or also with hosted rides. Build the former using `python3 scripts/utility/build_candidate.py web --local-tools-only --receipt /new/path/mobio-web.json` in a fresh clean checkout after locked dependency installation. This creates a self-contained web candidate without a backend target; it does not deploy. |
| **Android** | Confirm the highest consumed Play version code and signing lineage for `rw.mobi.app`, then sign an AAB via the approved signing process. Test both a clean installation and an update from the current Play build through an authorized test track, preserving legacy users’ data. Test the real dialer and clipboard on representative devices without placing a call, initiating a USSD session or transferring money. |
| **iOS** | Verify Apple team/app entitlement, App Store Connect identity and signing; build and test a signed TestFlight candidate on an actual supported iPhone. Check clean launch, upgrade if applicable, settings reset and clipboard handoff. |
| **Privacy and storefront** | Use the [Utility disclosure source sheet](utility-privacy-source.md). In-app device-data disclosure and local clear are implemented; neither replaces a complete published privacy policy or deletes hosted data. Publish and link an accurate policy and support route for the artifact actually being shipped; verify app disclosures, conditional hosted data, legacy coexistence, retention/deletion, and necessary store declarations. Update screenshots, reviewer steps and legacy storefront wording. |
| **Optional online ride board** | Keep off until a dedicated isolated project is approved/configured, with hosted auth/data rules and real-device behavior verified. Prove consent and visibility, duplicate and interrupted submissions, withdrawal, moderation/reporting, rate limits, retention and deletion of hosted identities and records, and an operator support process. Withdrawal is not deletion. Do not import old identities or use legacy project credentials. |
| **Web cutover and legacy support** | Qualify an isolated Utility preview and its asset caching, privacy/support URLs and rollback. The live Pages project still uses its legacy Git build command. Replace it only in an approved rollout, preserving or explicitly redirecting the exact live privacy and account-deletion URLs. Provide a deliberate retired-link page for old `/invite/*`, `/biopay/nfc` and `/biopay/pay/*` links without forwarding sensitive path values; test on old and upgraded installs. |
| **BioPay** | Verify the [contact, sharing and recipient-page checks](biopay.md), serving the HTTPS recipient page before enabling link generation for a release. No in-app or automated payment is authorized. |
| **Launch QA and operations** | Verify the cited carrier menu on representative supported mobile operators without making a financial transaction; do not claim the reference catalog is certified for all countries. Record agreed launch markets, applicable release review and human acceptance. Establish support ownership, incident response, rollout halt/forward repair and monitoring before declaring the release live. |

See [retirement and cutover](retirement.md). These gates do not authorize an
external update, a purchase or a production write.

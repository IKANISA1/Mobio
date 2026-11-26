# Mobio Utility source and cutover

Mobio Utility opens without an account. The mobile and web apps use bundled
country and carrier data. The optional ride board uses its own Supabase project
and on-device session key. The legacy Admin, booking, collector and biometric
systems have separate ownership and data.

## Publishing the Utility app

The Cloudflare Pages Git integration for the existing site uses its legacy
build command on pushes to `main`. Prefix source-only push commit messages
with `[CF-Pages-Skip]` until an approved Utility cutover.

Before switching domains or store listings, qualify the Utility preview, confirm
Android and iOS signing continuity and test an upgrade from the published app.
Preserve the existing public privacy and account-deletion URLs through the
transition. The [release gates](release-readiness.md) cover store disclosures,
device checks, ride-board isolation and rollback.

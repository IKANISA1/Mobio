# Mobio Utility privacy and storefront source sheet

Scope: the local-tools-only candidate. Use this to prepare the published
policy and store disclosures; this is not the published policy, a support
commitment, or permission to replace an existing privacy or deletion route.

| Feature | Data and destination |
|---|---|
| Device setup | The country, roles, wallet and WhatsApp shortcuts are stored in app preferences on the device. The local clear deletes saved setup on that device. It does not delete old accounts, hosted ride records, shared copies, clipboard entries or records held by another provider. Confirm platform backup behavior on the final candidate separately. |
| Contact picker | The user chooses one phone number in the OS picker. Mobio does not request broad address-book access. The number and optional display name stay in the active payment draft unless the user explicitly copies or shares data. |
| Pay or request | The user can copy details, hand a published menu to the Android dialer, or choose a share destination. A WhatsApp draft hands off the selected international number. Mobio does not collect the wallet PIN, submit a transaction or confirm settlement. |
| Shared payment link | The fragment contains the receiving wallet, country, currency and amount, not the payer's contact. The recipient page reads it in the browser, not in the directory requests. Anyone who receives the link can read the instructions. Hosting can still receive ordinary page-request metadata. Avoid claims about hosting log retention until verified. |
| Optional online rides | The local-tools candidate has no ride board or associated anonymous Supabase session. If a separate release enables rides, it needs its own disclosures covering anonymous-session data, intentionally public post fields, visibility, withdrawal, reporting and deletion. |
| Earlier Mobio versions | This source does not establish that earlier app data was removed or that older support and deletion routes can be changed. Preserve those routes until the responsible operator has checked them and approved any redirect or change. |

Before changing production: confirm the exact HTTPS policy, support and
account-deletion routes, the responsible entity/contact and retention wording,
which Android/iOS artifacts the disclosures cover, and the effective revision.
Compare those details to the actual web preview and signed builds.

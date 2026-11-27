# Mobio Utility product rules

1. The consumer app opens directly to tools. There is no login, OTP, account
   selection, phone ownership verification, face payment, face enrollment or
   default country. Supabase anonymous sessions are only for the ride board.
2. Passenger and driver are independent user-selected roles. A driver can be
   regular or one-off. Users coordinate by WhatsApp, not dispatch or in-app
   payment. Keep the existing Mobio identity and shared design tokens.
3. Users type their own WhatsApp number, mobile money number or merchant ID
   and USSD shortcut. Fields are checked for syntax only. Own MoMo details
   stay on the device. Only a deliberately published ride exposes its
   manually entered WhatsApp number. Do not imply identity is verified.
4. Only source-documented carrier menus can be displayed; do not ship raw
   worksheet recipient or merchant examples or generate direct-dial payment templates. A user-entered code can be copied or opened in the
   Android dialer; Mobio neither makes a call nor reads payment status.
5. Never enable utility anonymous access on legacy tables without evidenced
   isolation. Use the utility schema only on its dedicated approved target.
   Do not migrate identities, contact details or biometric data. Historical
   artifacts and separately operated systems remain outside this app release.

6. BioPay may use the system phone-number picker for deliberate payment drafts across the listed African countries. Keep the selected contact ephemeral. Only share when the user chooses a destination. Use documented carrier wallet menus, not synthesized phone-and-amount codes. [BioPay release controls](docs/biopay.md) apply.

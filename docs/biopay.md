# BioPay: contact payments across Africa

BioPay adds two options to Tools without changing ride coordination or existing
shortcuts. The name does not add face payment, enrollment or sign-in.

- **Pay a contact:** pick one phone number or type it, select the country and
  your wallet operator, enter the amount and review. The offline directory
  looks up the country's catalog rows; it sends only the selected provider's
  documented literal menu to the Android dialer and never calls it directly.
  On iOS, use Copy and enter the menu manually. If there is no verified catalog
  row for your operator, copy the number and amount and use the operator's own
  menu or app. There is no synthesized phone-and-amount USSD template, automatic
  transaction, PIN collection, wallet or carrier inference, or payment status.
- **Request payment:** choose the payer, set the receiving wallet and confirm the
  amount/currency. Share a draft through the system share sheet, Copy, or an
  explicit WhatsApp draft targeted at an international-format payer number.
  With a domestic-only number, use the share sheet or add the country code.
  No message is automatically sent.
- **Recipient link:** release `/momo-request/` and the two bundled directory
  JSON assets on a verified HTTPS Mobio host; then set
  `--dart-define=MOBIO_PAYMENT_REQUEST_ORIGIN=https://<verified-host>`
  (or the candidate builder's `--payment-request-origin`) in the sending app.
  Until a host is configured, senders can still share text instructions.
  The URL fragment contains a version, country, currency, receiving wallet and amount. It
  refuses a currency mismatch rather than reinterpreting the amount.
  It contains no payer contact, name, operator or executable code, and its
  values are not sent in HTTP requests. The page uses the same directory as the
  app and the payer chooses their own operator. Treat the link as shareable
  instructions, not a private invoice, tamper-proof link, checkout or receipt.
- Both OS pickers give Mobio just the selected record. The address book is
  never uploaded or saved, and no broad permission is requested. The contact
  name stays in the draft. An explicit WhatsApp draft hands the selected
  international payer number to WhatsApp; generic share lets the user choose
  the destination.

## Directory and release evidence

`payment_countries.json` covers every listed market and takes currency codes
and decimal units from [ISO 4217 List One, published 17 September
2026](https://www.six-group.com/dam/download/financial-information/data-center/iso-currrency/lists/list-one.xml).
The selected local currency is used for draft formatting; it does not establish
the operator's settlement currency, transaction limits or fees.

`operator_menus.json` is a bundled, read-only database of documented menus,
keyed by country, with one source URL per operator. Data is shared with the
recipient landing page. Missing menus are intentional; don't infer missing
coverage or use merchant-only examples as personal transfer shortcuts.
The release still requires checking the listed code and currency in the
carrier menu on a representative device without making a payment.

[Android common intents](https://developer.android.com/guide/components/intents-common.html),
[Apple Contacts picker](https://developer.apple.com/documentation/contactsui/cncontactpickerviewcontroller)
and [Apple phone URL restrictions](https://developer.apple.com/library/archive/featuredarticles/iPhoneURLScheme_Reference/PhoneLinks/PhoneLinks.html)
support these handoffs. Before release, test pick, cancel and multiple numbers,
the real share sheet (including iPad), WhatsApp draft without sending, Android
dialer without starting USSD, and the recipient link without the app.

### Catalog gaps

All 54 markets remain selectable. At this snapshot the catalog lists at least
one documented USSD menu in 47 markets (49 operator rows). The app does not
autodial in Algeria, Cabo Verde, Eritrea, Guinea, Mauritius, São Tomé and
Príncipe, or Seychelles without a current verified transfer-capable menu.
The fallback keeps the draft and copy/share tools available in those markets.

Examples of evidence deliberately not converted into a menu: [Cabo Verde
TeleVinti4 description](https://www.bcv.cv/en/Supervisao/Consumidores/Servi%C3%A7os%20ao%20P%C3%BAblico/perguntasrespostasfrequentes/redevinti4/Paginas/RedeVinti4.aspx),
[Guinea's school-payment-only code](https://scolarite.orange-guinee.com/accueil/presentation),
[Mauritius my.t app workflow](https://www.myt.mu/money/),
[2025 São Tomé and Príncipe policy diagnostic](https://migrantmoney.uncdf.org/wp-content/uploads/2025/05/Policy-Diagnostic-Sao-Tome-April2025.pdf),
and the [historical Seychelles code](https://www.cbs.sc/Downloads/publications/Annual%20Report%202016.pdf),
which needs current operator evidence. A listed menu is not a claim of all
operators, universal peer-to-peer coverage, or current device compatibility.

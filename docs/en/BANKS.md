# Connecting to banks with Enable Banking

[Versione italiana](../BANCHE.md)

Research and proposal of 30 November 2026; the code supports ING, Webank, N26 and HYPE on desktop (`DECISIONS.md` entries 41-43) and, since 18 December 2026, on Android on trial; automatic download at startup is not done yet. Sources: official documentation at enablebanking.com/docs (API reference, Control Panel, quick start, linked accounts, Italy market page).

## What the documentation says

- **Free personal use:** you register an app in the PRODUCTION environment and use "Activate by linking accounts": the app becomes active in *restricted* mode (only the linked and authorised accounts), meant for individual non-commercial use, without a contract. Costs and request limits do **not** appear in the pages read: check the Control Panel and the terms (enablebanking.com/terms, "Restriction of Use").
- **Authentication:** an RSA key (openssl, 4096 bit) and a public certificate uploaded at registration. Every request carries a JWT signed with RS256: header `kid` = app id; claims `iss` = `enablebanking.com`, `aud` = `api.enablebanking.com`, `iat`, `exp` (at most 24 hours). The app generates the JWT; the private key never leaves the device.
- **Flow:** `GET /aspsps?country=IT` (list of banks, with the maximum consent duration) → `POST /auth` (bank, `valid_until`, `redirect_url`, `state`) → the `url` opens in the browser → return to `redirect_url` with `code` → `POST /sessions` (returns `session_id` and the accounts with `uid` and IBAN; some data is shown only once and must be saved immediately) → `GET /accounts/{uid}/balances` and `/transactions` (with `date_from`, `date_to`, `continuation_key` for pages).
- **Bank movements:** `entry_reference`, `transaction_amount` (amount as decimal text), `credit_debit_indicator` (CRDT/DBIT), `status` (BOOK = booked), `booking_date`, `value_date`, `creditor`/`debtor` (name), `remittance_information` (description lines), `bank_transaction_code`.
- **Consent:** `valid_until` cannot exceed the bank's maximum (example in the reference: 180 days); the real value comes from `/aspsps`. To renew, repeat the authorisation (`/auth` + `/sessions`). History older than 90 days may need an additional consent (`transactions_extended_history`).
- **Checks on the reference (30 November), corrections to the above:** the account IBAN is in `account_id.iban`, not in its own field; the key for movements and balances is `uid`, which is valid only while the session is active and changes with each new session, while `identification_hash` stays the same (it is the link key in the app). `entry_reference` is unique per account, not across accounts; `transaction_id` can change between downloads. `transaction_amount.amount` is unsigned text: the sign comes from `credit_debit_indicator`. Movement states: `BOOK`, `PDNG`, `HOLD`, `CNCL`, `RJCT`, `SCHD`, `OTHR` (only `BOOK` is imported). `maximum_consent_validity` in `/aspsps` is in seconds. `DELETE /sessions/{id}` closes the session. Useful errors: `EXPIRED_SESSION`, `REVOKED_SESSION`, `ASPSP_RATE_LIMIT_EXCEEDED`.
- **Not verified:** daily limit of accesses without the user present, rate limit (only the 429 code exists). Ask support.api@enablebanking.com or try in the registration form.

## Coverage in Italy

| Bank | Result |
|---|---|
| **ING** | **Available** ("ING": Arancio current account, Conto Arancio, cards). Exact name to be read from `/aspsps?country=IT`. |
| Webank | **Available** ("Webank", BIC WEBNITMMXXX, individuals only, beta, maximum consent 180 days). Can be linked from the app. |
| N26 | **Available and linked** ("N26"), working since 30 November. |
| Hype | **Available and linked** ("HYPE", beta), working since 30 November. |

**N26 and HYPE.** The first tries gave an `AUTHORIZED` session with 0 accounts; after fixing the consent they have worked since 30 November. If a bank returns accounts without a `uid`, the app re-reads the session (`GET /sessions/{id}`) and, if they are still missing, shows the session state and how many accounts the bank returned without access. The return code works only once (`ALREADY_AUTHORIZED`): press «Connect bank» again. Payees: same rules as the other banks; to be tuned after the first real downloads if the descriptions are long.

**Off-budget accounts.** ING can return several accounts (for example the current account and Conto Arancio): each one is linked to an app account, which may be off budget, when connecting or with «Change app account…» in the ⋮ menu. Movements of off-budget accounts stay without a category and do not touch the budget; a transfer to an in-budget account becomes a transfer, with the category on the in-budget half (`DECISIONS.md` entry 43).

**To match.** For each bank movement with several possible hand-entered expenses (same amount, within 5 days) you see the movement (date, payee, amount, account, bank text) and the candidate expenses (date, payee, category, note, amount, days of difference) with «Match this one»; the most likely is highlighted. «New transaction» adds it as is, «Ignore» leaves it out.

**Wording and reconciliation.** Transactions created or matched from a bank movement are reconciled; on matched ones the bank text is appended to the note (`DECISIONS.md` entry 46).

**Downloaded movements.** In Banks, «See downloaded movements» lists every movement received from the banks with date, amount, payee, account, bank and outcome (matched to a hand-entered expense, to a recurring one, new transaction with category, to match, ignored). Search over the whole history by text, amount (from the first digit) and date range. Filters by outcome, bank and period; a tap opens the linked transaction, or restores an ignored one (`DECISIONS.md` entry 45).

Check of 30 November on the public list `https://enablebanking.com/api/aspsps?country=IT` (391 entries; it also includes Banco BPM, Banca Sella and illimity).

**Linking Webank:** in the Banks section press "Connect bank", choose Webank, log in with your Webank credentials and authorise, paste the code and choose the app account. With the app activated in *restricted* mode ("Activate by linking accounts") you may also need to authorise Webank from the Enable Banking Control Panel, as done for ING, if the first authorisation from the app is rejected.

## Proposed architecture

1. **Secure key.** In the system keychain (`flutter_secure_storage` library: Keystore on Android, Secret Service on Linux, Credential Manager on Windows), never in the database or in the budgets synced with Dropbox. The app id and the sessions go there too, **not** in the budget: the link is per device. The shared budget receives only the transactions. One exception, only if you turn on "Share the session between my devices" in Banks (DECISIONS entry 74): the session and `uid` of each account are also copied into `.banca` files in the shared folder (encrypted in budgets with a password, **in plain text** in the others); the Application ID and `.pem` key never are.
2. **Return from the bank.** Registered `redirect_url`: `https://bashbbq.github.io/duckysaving/callback`. It is a static page (GitHub Pages) that reads `code`, `state` and any `error` from the address and shows them with a "Copy" button, without sending or saving them. Flow: the app calls `POST /auth` with a random `state` and opens the `url` in the browser; after logging in to the bank the page shows the code; the user copies and pastes it in the app, which checks the shown `state` and calls `POST /sessions`. Works the same on Windows, Linux and Android, without a local server. The code is valid for a few minutes and only once.
3. **Isolated module.** `lib/banche/`: `enable_banking.dart` (JWT with the `cryptography`/`pointycastle` package, HTTP calls) and pure logic in `lib/core/` (amount conversion, duplicates, rules), testable without network. Amounts: the string `"12.34"` is converted to cents by moving the decimal point over the digits, never with `double` (as for spreadsheet import, entry 23).
4. **Linking accounts.** New table `collegamenti_banca` (schema version 10): existing `conto_id`, bank, bank-side account `uid`, consent expiry, date of last download. Created by choosing, for each bank account, which app account it matches. Amounts end up in the existing accounts.
5. **Duplicates.** Each downloaded movement is saved with `id_esterno` (`entry_reference`, otherwise a hash of date, amount, description and position; `transaction_id` is only used to recognise movements saved up to 0.1.30). If the id is already there, it is skipped. For transactions already present (hand-entered or from CSV) the import rule is reused: same date and amount on the account = already present; same amount and date within 3 days = matched and marked with the id, without duplicating. Only BOOK movements are imported.
6. **Automatic payee and category.** Table `regole_beneficiario` (contained text or name → category). Without a rule, the last category given to the same payee is used (as in the form, entry 35). Without rule or history: no category (stays in "To be assigned" / "No category") and appears in a "To categorise" list to create the rule with one tap. The payee is `creditor.name` for expenses and `debtor.name` for income, otherwise the first description line.
7. **When.** An "Update from the bank" button and a download when the budget opens if there is network; without network the app works as always. First time: last 90 days. Afterwards: from the date of the last download minus a few days of overlap. A warning 7 days before consent expiry and a "Renew" button.
8. **Consent expiry.** After the bank's maximum the user must log in to the bank again; the app shows "Consent expired" on the account, without losing data.
9. **Staged plan.** (a) Manual test with a script and the registered app, to read `/aspsps?country=IT` and the `redirect_url`; (b) only ING on desktop: JWT, linking, download, duplicates; (c) payee → category rules and "To categorise"; (d) Android; (e) other banks only if they appear in the list.

## For people other than the owner

The bank connection is optional, on desktop and Android (on trial). The owner's Enable Banking app is «restricted», personal use only: each user registers on Enable Banking, creates their own PRODUCTION application with redirect `https://bashbbq.github.io/duckysaving/callback`, activates it with «Activate by linking accounts», then in «Banks» saves the Application ID and imports their own `.pem` key. HYPE and Webank are in beta, tested but not guaranteed. Steps are in the guide ("Banks" section).

## What was done by hand (registration)

1. At https://enablebanking.com/sign-in/ enter your email and open the link received (creates the account).
2. In the Control Panel (https://enablebanking.com/cp/applications) press "Register", **PRODUCTION** environment, name DuckySaving. Let the browser generate the key: it downloads a `.pem` file named after the app id. **Keep it, never share it or put it in the repository.** Fill in the required fields (description, email, privacy and terms addresses: personal placeholder pages are enough).
3. The registered redirect is `https://bashbbq.github.io/duckysaving/callback` (done; app id `<ID-APP>`, PRODUCTION environment, Account Information service, activated by linking ING).
4. Press "Activate by linking accounts" and authorise ING from the app or from the ING website (log in with your ING credentials as usual).
5. Keep the **app id** (not the key). The `.pem` key is only imported into the app, locally.
6. Webank, N26 and HYPE confirmed in the `/aspsps?country=IT` list.

## Risks

- Short-lived consent: periodic re-authorisation is needed.
- The "personal" connection is for your own linked accounts only; do not use it for third parties.
- Daily limits not verified.
- The return page depends on GitHub Pages: if it does not respond, the code can still be read from the browser address bar (`?code=...`).

## Own callback

The return address can be changed in «Banks» (device keychain, https only, restorable; default is the project's callback). Page template in `docs/modello-callback/`; steps in the guide, «Using your own callback».

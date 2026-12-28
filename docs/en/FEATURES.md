# Features and screens

[Versione italiana](../FUNZIONI.md)

## The method

DuckySaving follows zero-based budgeting: the money in your accounts is assigned to categories until "To be assigned" reaches zero. Each expense reduces the available amount of its category; what is left stays in the category and carries over to the next month.

The control rule is:

> total of accounts = sum of available in categories + "To be assigned"

## Features of the first version

- **Accounts:** checking, savings, cash, credit card, each with its balance.
- **Monthly budget:** category groups with assigned, spent and available amounts; overspent categories highlighted (Spent in red beyond the assigned amount); "Fill the budget" from the "To be assigned" box (DECISIONS 39); Spent opens the transactions, newest first, and tapping one edits it (also from spending per payee in Reports); "Expected until the end of the month" adds up the recurring expenses still to be charged in the month and, when tapped, opens the list of those expenses (date, payee, account, category, amount).
- **Calculations in amount fields:** every amount field accepts a calculation (`200+50`, `12.50*3`, `(100-20)/3`); with a value already there, `+50` starts from it. In Assigned and in a transaction amount, Enter first calculates, then saves. In the payee and note of a transaction the first Enter confirms (or picks the suggestion) and the second saves. On the phone a calculator button next to the field opens an in-app keypad with the operators (`DECISIONS.md`, entry 27).
- **Goals:** amount to reach, with optional deadline and progress bar.
- **Category groups:** renamed and deleted from the group's ⋮ menu in Budget; deleting it moves its movements to a category of another group (DECISIONS 52). On desktop, dragging a category near the edge scrolls the Budget. Amount fields select all their text when focused.
- **Transactions:** expenses, income and transfers between accounts, with payee, category, note and date. The form shows «Available in category (month)», with the category and month names; «after the change», «after this expense» or «after this income» appears only if the value changes. The register is a lazy list (builds only visible rows). In expense details (payee in Reports, category in Budget) you sort by «Date» or «Amount»: a second tap reverses, «Amount» starts from the highest (DECISIONS 51).
- **Split transactions:** an expense or income is split across categories with the button next to the «Category» menu: each part has a category and amount (calculations too), parts can be added and removed, the remainder is shown and it saves only if the sum equals the total. In the register it stays one «Split» row with the parts below; in a category's expenses only its part counts. You can also split from «Downloaded movements» (the bank movement stays one). If after sync the parts do not add up (different sum, duplicate parts), Budget and Transactions show a warning with the list to fix. Transfers, opening balances and off-budget accounts cannot be split (`DECISIONS.md`, entries 60 and 61).
- **Reconciliation:** reconciled and to-be-reconciled movements are kept apart.
- **Recurring transactions:** expenses, income and transfers that repeat (from weekly to yearly); when due they enter the register on their own (including the occurrences of the days the app was closed) or, with "Insert automatically" off, the app proposes them for confirmation and, once confirmed, they enter the register. The Recurring screen groups them by account; an account register shows only its own. If the bank already downloaded the movement (same amount, within 5 days even before the due date, on the recurring account; for transfers, on the same two accounts), the recurrence links to that transaction instead of creating a duplicate (DECISIONS 53). With a variable amount you can choose «Amount = the bank's»: the bank movement (same account and sign, within 5 days of the due date) becomes that occurrence with its real amount; without a movement it stays to be confirmed (DECISIONS 72). Created from the Recurring screen or with "Repeat" in the new-transaction form or in "Edit transaction" of an existing one. They can be paused and moved to another category from the row menu; a search field filters by name, payee, category and note.
- **Reports:** where the period's income goes, by groups and categories (assigned or spent), with each one's percentage of the total; a calendar of days with the spending traffic light; spending per payee, month-by-month spending trend, income and expenses table and end-of-month net worth. Assigned is compared with income plus money already available, and in net worth opening balances are the starting point, not a gain (DECISIONS 69). Filters by accounts, categories and payees, with search in the category list (also by group) and payee list. Excel export of transactions, Budget and Income and expenses for the chosen period. Flow diagrams open full screen and can be shared or saved as PNG.
- **Balance forecast:** "Forecast" tab of the Report with the balance of the budget accounts at month end and in the following months (3, 6 or 12), from recurring transactions, items to confirm and future transactions; the lowest point account by account. In the Budget a notice says which account goes below zero by the end of next month, and when (DECISIONS 81).
- **Fingerprint unlock** (Android 9+): optional, for each password-protected budget, from its menu in "My budgets" (DECISIONS 82).
- **Notifications** (Android): optional, from More, for recurring transactions to confirm and bank consents about to expire (DECISIONS 83).
- **Export to Excel (whole budget):** from More on the phone and from the sidebar on desktop, offline, to the chosen folder: sheets Transactions, Budget by month (one row per category and month), Accounts, Categories, Recurring and Info; amounts in euro with two decimals, dates yyyy-mm-dd, no merged cells; period «All» or from date to date; payees and notes can be anonymised («Payee N», notes removed).
- **Import** from YNAB 4 export files and from spreadsheets (`.xlsx`, CSV, Google Sheets from a link): transactions, including bank statements, or the budget plan (categories with each month's amount); there is an `.xlsx` template to fill in.
- **Uncategorised expenses:** they appear separately in the «How you get to To be assigned» panel («Expenses without category (N)»), tappable to open the register filtered on the month; the register marks them with a warning icon and has the «Only without a category» chip (DECISIONS 54).
- **Management:** categories can be renamed and hidden (restored from "Hidden categories"; with active recurrences the notice «There are N active recurrences» leads to the list with the monthly total, and paused or finished ones do not prevent hiding); accounts can be closed by transferring the balance; "Closed accounts" is a scrollable list, newest first by closing date (those without date at the bottom), from which an account can be reopened, and "Reopen account" is also in the closed account's register.
- **Off-budget accounts** (investments, loans, receivables): the balance is tracked but they do not touch the budget; the "Grand total" row adds all open accounts, in and off budget.
- **Multiple budgets** on the same device, each with its own data (for example home and a business): create, open, rename and delete from "My budgets" (a shared budget, if you choose, also from the shared folder: the option appears only for shared budgets; on other devices a notice lets you delete the remaining copy). A backup is saved daily (last 14), reopened as a new budget; if the day's backup fails, a warning says so. «Budget copies» saves a manual copy (kept until deleted) and restores it over the open budget, after saving the current state. Each budget can be protected with its own password (database, backups and shared files encrypted). «New year from this budget» creates a new one from the open one, without transactions: accounts with the balance as opening balance, categories, still-open goals, recurrences, optionally the accumulated available and the assigned amounts of a model month (none by default: carry-over only).
- **Undo:** after every change the notice shows the "Undo" button, and Ctrl+Z, active throughout the app, goes back (DECISIONS 31); the notice disappears after 6 seconds, Ctrl+Z stays; the register keeps the recent changes.
- **Updates:** at each start and when it becomes visible again, the app downloads the public file `versione.json` and, if there is a newer version, shows «Version X is available» with «Download» (opens the download page) and «Later» (until the next day); without network it says nothing. Public downloads are in the releases of `BashBBQ/bashbbq.github.io` (from 0.1.2). Turned off in More with «Check for updates» (DECISIONS 30, release steps in `RELEASE.md`).
- **End-of-month reminder** in Budget (last 5 days): to be assigned and negative categories, dismissible for that month.
- **Sync light** next to the shared budget name (green, yellow pending, red error), which opens the Sync screen.
- **Sync** with Dropbox (folder on desktop, API on Android, where the folder is chosen by browsing Dropbox or typing its path) or with a shared folder; the budget name and last update date travel with the folder. Each budget's subfolder carries its name after the id (`<id>_general_test`) and follows it if the budget is renamed, once all devices have the updated app; protected budgets keep only the id. Opening a shared budget, the list shows the id next to identical names and, if a local budget with the same name already exists, a warning precedes the «(2)» copy; a window shows the search and then the download («Downloading the budget…»), with a clear error and Retry if there is no network. When a synced budget opens, grey rows replace the amounts until the first round ends; after 10 seconds, or if it fails, the saved data with a warning (DECISIONS 64).
- **Remembered window (Windows and Linux):** the app reopens with the position, size and full screen of last time; if the screen is gone, it returns to the default position.
- **Month change by swiping (phone layout):** in Budget, swiping right goes to the previous month and left to the next, with a short animation; 80 points are needed, or 30 with a quick gesture. Dragging categories and groups starts with a long press; nothing changes on desktop.
- **TOTAL row** in Budget, fixed under the header: sum of Assigned, Spent and Available of the month's visible categories (accounts excluded).
- **Banks (ING, Webank, N26 and HYPE with Enable Banking, desktop and Android, on trial on Android):** credentials in the device keychain, option "Share the session between my devices" (off by default, warning and «I understand»; `.banca` files encrypted or, without a password, in plain text; entry 74), linking in the browser with a code to paste, an update button always reachable (icon next to DuckySaving in the sidebar, top or right of the month selector in narrow windows; absent on Android) that updates all banks and shows «Updated at HH:MM, N new movements» (manual only, DECISIONS 50), download of movements into the chosen account (also off budget, changeable from the ⋮ menu) without duplicates, with a start date ("All" or from a date); hand-entered expenses with the same amount within 5 days become "confirmed by the bank" (icon in the register), doubtful cases go to "To match" (full bank movement, candidate expenses with category, note and days of difference, «Match this one» and «New transaction», the most likely highlighted), "Find duplicates" merges those already imported; «Ignore» leaves a movement out; "Downloaded movements" lists every movement with account, bank and outcome (matched by hand or to a recurrence, new with category, to match, ignored), search over the whole history (also «To match») by text (payee, description, account, bank), amount (from the first digit: «3» finds 3.50, 32 and 300, not 13) and date range, where chosen dates override the period; filters by outcome (also «Without category»: uncategorised expenses, transfers excluded), bank and period, tap to open the transaction; transfers between linked accounts merged into one transfer; category from rules or from the payee's last use, "To categorise" list; comparison of the bank balance with the account balance after the download (green «Balances match.», blue «Pending charge» or «credit», any «Difference»; N26 does not provide the balance, entry 63); still-pending movements are not imported but appear under the account as «Pending at the bank» with amount and name, updated at each successful download (entry 71); warning and "Renew" at consent expiry, «To renew» stays red even after updating and restarting, and at each «Update banks» a «Banks to renew» window lists them with the «Renew» button; a red row in Budget too leads to «Banks» and can be hidden until the next start; the Banks screen keeps the sidebar always visible on desktop and the back arrow on phones; linked accounts are reordered by dragging the handle on the left (order saved and synced; new ones go to the bottom); savings pots (HYPE) count in the balance comparison; errors in a window with "Copy"; transactions new or matched from a bank movement are reconciled and on matched ones the bank text is appended to the note (`BANKS.md`, `DECISIONS.md` entries 41-43, 45, 46).

## Excluded from the first version

- Automatic bank download at startup.

## Screens

The mockups are not in the repository.

| Screen | Platform | Content |
|---|---|---|
| Budget | Desktop | Month, "To be assigned" with its collapsible breakdown (entry 26 of `DECISIONS.md`), table of categories by group, goals |
| Transactions | Desktop | The button opens the movements of all accounts for the chosen month (month arrows, «All months», «Filter by account» menu); a single account opens from Accounts in the sidebar. Register with reconciled and to-reconcile balances, search (also by amount: «40» finds 40.00 to 40.99, «12.5» 12.50 to 12.59); tapping a row edits the transaction |
| Import from spreadsheet | Desktop and Android | Source (file, Google Sheets link, template to download), sheet, transactions or budget plan, column matching, account or month, preview with new, already present and discarded rows |
| Reports | Desktop | Income, expenses, difference; expenses by category (first mockup; the app now follows the "Monthly budget" model, see `DECISIONS.md` entry 13) |
| Recurring | Desktop and Android | Occurrences to confirm (also flagged by a notice in Budget), list of recurring transactions by account, with frequency and next date; form to create and edit them, with the "Insert automatically" switch (not in the mockups) |
| Sync | Desktop | Choice of service and folder, linked devices |
| Banks | Desktop and Android (on trial) | Application ID and `.pem` key, linked accounts with consent expiry, Update/Renew/Change account/Unlink, "Downloaded movements", "To match", "To categorise", payee → category rules, "Find duplicates" |
| Budget | Android | List of categories with available. Tap on the name: the month's expenses; tap on available: edit the category (`DECISIONS.md`, entry 58). Button to add a transaction |
| New transaction | Android | Amount (optional: without it is a reminder), type, payee, category, account, date, note; the same form is used to edit; if you change the day, the next transaction starts from that day while the app stays open |

The desktop sidebar shows the sections, the accounts with balances (dragged to reorder, and the order also applies to Recurring) and the sync status. The installed version, with build number, is at the bottom of the sidebar; on the phone it is in More, under «Check for updates».

## Appearance

- **Colours:** light grey background `#F5F6F8`, dark blue sidebar `#16202E`, a single blue accent `#1F5FD1`; orange for overspent categories.
- **Fonts:** Inter for text, Space Grotesk for titles and highlighted amounts.
- **Available states:** blue if positive, grey if zero, orange if negative.

## Sample data used in the mockups

Month of November 2026, amounts in euro. Invented data, also useful as a basis for tests.

**Accounts** (total 8,578.97):

| Account | Balance |
|---|---|
| Checking account | 2,806.37 |
| Savings account | 6,000.00 |
| Cash | 85.00 |
| Credit card | −312.40 |

**Budget** (assigned 2,115.00 · spent 1,446.03 · available 8,438.97 · to be assigned 140.00):

| Group | Category | Assigned | Spent | Available |
|---|---|---|---|---|
| Fixed costs | Rent | 750.00 | 750.00 | 0.00 |
| Fixed costs | Utilities | 140.00 | 96.40 | 43.60 |
| Fixed costs | Internet and phone | 45.00 | 44.90 | 0.10 |
| Fixed costs | Subscriptions | 30.00 | 27.98 | 2.02 |
| Daily life | Groceries | 400.00 | 268.35 | 131.65 |
| Daily life | Transport | 90.00 | 104.50 | −14.50 |
| Daily life | Restaurants and cafes | 120.00 | 87.00 | 33.00 |
| Daily life | Home and hygiene | 50.00 | 21.90 | 28.10 |
| Goals | Emergency fund | 200.00 | 0.00 | 6,200.00 |
| Goals | Summer holiday | 150.00 | 0.00 | 1,350.00 |
| Goals | Car insurance | 60.00 | 0.00 | 480.00 |
| Goals | Christmas gifts | 80.00 | 45.00 | 185.00 |

**Goals:** Emergency fund 9,000.00; Summer holiday 2,400.00 by June; Car insurance 720.00 by March.

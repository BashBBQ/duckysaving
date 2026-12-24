# Technical decisions

[Versione italiana](../DECISIONI.md)

Each entry gives the choice, the reason and the alternatives rejected.

## 1. Flutter for all platforms

**Choice:** a single code base in Flutter (Dart language) for Windows, Linux and Android.

**Reasons:**

- Flutter builds native apps for the three platforms from the same project and draws the interface itself, which is therefore identical everywhere.
- A budget app is made of tables, forms and charts, which Flutter handles well; no special native features are needed.
- Ready-made Dart libraries exist for SQLite, for Google's APIs and for reading `.xlsx` files.

**Rejected alternatives:**

- **Tauri or Electron:** good on desktop, weak or missing on Android.
- **Web app / PWA:** works everywhere, but offline use, local files and phone integration stay limited.
- **Kotlin Multiplatform:** viable, but less proven on Linux and Windows and with more surrounding work.

**Accepted drawbacks:** Dart must be learnt; on Linux the Google login goes through the browser; each desktop version must be built on its own operating system.

## 2. Local data in SQLite ("local-first")

**Choice:** each device keeps a full copy of the data in a SQLite database, managed with the Drift library.

**Reasons:** the budget must work without a network and respond instantly; the same database runs on all three platforms.

## 3. Sync through a Dropbox folder

**Choice:** devices align through a folder in the user's cloud space, with no server to run. Use on a single device without sync is also possible. The owner mainly uses **Dropbox** (17 November 2026).

**Details (17 November 2026):**

- **On Windows and Linux** a folder synced by the Dropbox client is used (it exists for both): no account inside the app. **On Android** the client does not sync ordinary folders, so the app connects directly to Dropbox with its APIs (OAuth with PKCE, no secrets in the app), in a folder reserved for the app. Desktop folder first, then Android. **Dropbox on Android done on 26 November 2026** (entry 37); local Wi‑Fi sync is still postponed.
- **The folder holds a change log per device, not the whole database.** With a single file, if two devices change the budget offline, one overwrites the other; with logs each device merges the others' changes. Each file is written by a single device, so Dropbox creates no conflicted copies. The log is appended to (25 November 2026); it is rewritten only if the file is missing or does not have the size left last time.
- **Sync per budget.** Each shared budget has its own subfolder, with its own sync id (`<folder>/<id>/`): `budget.json` (name), `<device>.jsonl` (log, one change per line) and `<device>.json` (computer name, last write). The device id is different for each budget on each computer.
- **Log with SQLite triggers** (table `sinc_registro`, outside the Drift schema): each insert records the whole row, each update every changed field, each delete the key; with the time in milliseconds and the device id. So no database method has to remember to do it. Triggers are recreated at each start, so they follow the columns added by migrations. They stay active even with sync off: when it is turned back on, the changes made meanwhile are sent.
- **Field-by-field merge, the most recent change wins** (with equal time the device id decides). Changes to different fields of the same row add up. A change's time is the computer's, but always after all those already in the log (logical clock, 25 November 2026): a change made after seeing another wins even if the clock of whoever makes it is behind.
- **Deletes win:** a deleted row does not reappear because of later changes from another device. Exception: assignments, whose key (category and month) is reused, follow time order (removing and then putting back an assignment puts it back). **Restored rows (11 December 2026):** a row reinserted by a device that knew of its deletion ("Undo", restoring a copy) is marked `*rinata` in the log and comes back on the others too; between deletion and rebirth the more recent wins. Changes made without knowing of the deletion do not bring it back.
- **Audit of 11-12 December 2026 (`AUDIT.md`):** after changes arriving from another device, and after due items created by `generaRicorrentiFuoriAnnulla`, the "Undo" log is emptied (it remembers rows by `rowid`, which new rows can reuse). `CartellaCifrata` remembers the already decrypted text of each file and reuses it if the file is identical; an incomplete read is not remembered. An unreadable line in the middle of a log is skipped (with a terminal message); only if it is the last one does it wait for the next round, because it may be half written. Dates and time zone: `PIANO_DATE.md`.
- **First connection:** when sync is turned on for a budget with data, all rows enter the log; a new computer rebuilds the budget by reading the logs ("My budgets → Open a shared budget"). **Summary (25 November 2026):** every 2000 new changes in the log, a device also writes `<device>.riassunto`: for each row only the last change of each field, the last whole row and the deletion (for a deleted row only that remains), plus the number up to which it has read each device's log. A newly connected device applies the most complete summary and reads only what follows from the logs; if the summary is unreadable it uses the logs. The `.jsonl` logs stay complete.
- **Recurring without duplicates:** transactions and due items prepared by recurrences have ids derived from the recurrence and the occurrence number (UUID version 5), so two devices that both prepare them produce the same row. **Restarted series and confirmations (11 December 2026):** changing date or frequency restarts the number from zero; if the id belongs to a row of another day, or to a deleted one, the date also goes into it (a row of the same day is not recreated). The transaction confirming a due item also has an id derived from due item and date, random only if already used.
- **Banks without duplicates (11 December 2026):** transactions, "To match" and history born from a bank movement also have ids derived from the account and the bank's id. So that a second download does not undo what has already been changed, creating a row only gives the starting values: a change to a field beats it whatever the time (not for assignments).
- **When:** when the budget opens (before preparing recurrences), every 30 seconds, 3 seconds after a change and on return to the foreground.
- **Orphan rows (25 November 2026):** others' changes are applied with foreign keys off. After each merge, a row pointing to a deleted row (not to one still to arrive) is fixed: an optional reference is removed (a category becomes "To be assigned"), assignments and due items to confirm are deleted. Typical case: the due item prepared offline for a recurrence deleted on another device. Each device does it on its own, without writing it to the log.
- **Logs from other versions (25 November 2026):** only tables and columns the app knows are applied; columns added by a newer version are ignored, so sync does not stop (those values do not arrive until the app is updated and the shared budget reopened). A change to a field that arrives before its row is reapplied when the row arrives.
- **Transactions edited on two devices (25 November 2026):** editing changes the row in place, keeping its id (entry 22), so the two edits merge field by field as for the other tables.
- **Password encryption:** done on 26 November 2026 (entry 38): the files of a protected budget are encrypted line by line.

## 4. Import from Google Sheets and Excel files

**Choice (confirmed on 16 November 2026):** the goal is both reading and writing the Google sheet. It starts read-only: in the first version the app imports, from a Google sheet or a `.xlsx` file, with column matching chosen by the user and recognition of rows already present.

**Reason:** read-only covers the main use case with much less risk; writing to the sheet will be added later without changing the architecture, which must therefore be designed with writing in mind.

**Done on 17 November 2026:** details in entry 23.

## 5. Distribution

**Choice:** for personal use, direct installation without stores.

| System | Package |
|---|---|
| Android | `.apk` file |
| Windows | folder with `.exe`, or installer |
| Linux | AppImage, or `.deb` |

**Consequences:** Windows shows a warning on first start because the app is not signed; updates are manual. Publishing to stores remains possible later without changing the code.

## 6. Name

**Choice:** repository and Dart package are called `duckysaving`, all one word and lowercase, so they match without hyphens to convert. The name shown in the app is also "DuckySaving" (confirmed on 16 November 2026): the "Busta" placeholder of the mockups is to be replaced.

## 7. Linux development system

**Choice:** the Linux development computer runs Arch Linux. Flutter is installed from the official git repository (stable branch, in `~/development/flutter`) and not from the AUR, whose package did not install; system packages come from pacman and the JDK is 21. Procedure in `SETUP.md`.

## 8. Code structure and names

**Choice (16 November 2026):**

- `lib/core/`: pure Dart logic, without Flutter or database (amounts, months, budget calculation). Tested with fast tests.
- `lib/dati/`: Drift database, which reads and writes rows and passes the data to the `core` logic.
- Domain names are in Italian (`Conto`, `Categoria`, `Transazione`, `daAssegnare`), like the documentation; only the words imposed by Flutter and Drift stay in English.
- The code generated by Drift (`*.g.dart`) is in the repository, so the project builds right after cloning. After changing the tables it must be regenerated with `dart run build_runner build`.

## 9. Database

**Choice (16 November 2026):**

- **Text UUID ids** instead of sequential numbers: with sync in view, two devices can create rows without clashing on ids.
- **Amounts** in integer columns, in cents; expenses are negative.
- **Months** stored as the number `yyyymm` (e.g. 202611); **dates** as ISO 8601 text.
- **Transfers** between accounts: two transactions, one per account, with the same `trasferimentoId`. So each account has its complete register and its reconciliation.
- **Goals** stored as columns of the category (amount and optional deadline).
- **Schema versions:** 1 initial; 2 adds `saldo_iniziale` to transactions (entry 16); 3 adds `spesa_fissa` to categories (entry 18); 4 adds the `ricorrenze` table and `ricorrenza_id` to transactions; 5 adds the `scadenze_in_attesa` table (entry 19); 6 adds `fuori_budget` to accounts (entry 20); 7 adds `automatica` to recurrences (entry 19); 8 adds `mese_successivo` to transactions and recurrences (entry 25); 9 adds `chiuso_il` to accounts; 10 to 16 banks, history, paused recurrences and indexes; 17 adds `parti_transazione` (entry 60). Migrations are in `lib/dati/database.dart` and are covered by tests.

## 10. Budget rules

**Choice (16 November 2026):**

- A transaction without a category, and not a transfer, goes into "To be assigned" (income) or reduces it (expense).
- Category available = carried over from the previous month + assigned + the month's movements.
- At month end a positive available carries over to the next month. For a negative one (overspent category) you choose category by category (request of 16 November 2026):
  - **subtract from next month's "To be assigned"** (default): the category restarts from zero;
  - **subtract from the category's available next month**: the category starts negative and "To be assigned" does not change.

  The choice applies to all months, past ones too, because the budget is recalculated from the movements. During the month the overspending stays visible in the category, in orange.
- The credit card is an account like the others with a negative balance: card expenses reduce the category's available right away and paying the card is a transfer from the checking account. There are no special categories for card payments.
- The month shown ignores income and assignments of later months (confirmed on 25 November 2026, with no extra warnings).
- Income to be assigned can count for the month after its date ("To be assigned: next month", entry 25).
- The monthly share of a goal with a deadline is (amount − available at the start of the month) divided by the months from the current one to the deadline inclusive, rounded up to the cent. With the sample data it gives exactly the amounts assigned in the mockups (150.00 and 60.00). If during the month spending ate into the carried-over amount (negative activity and available below the carry-over), the payment month closes the saving period: the share is (amount − available) divided by the months from the next one to the deadline (21 December, paid car tax).

## 11. Interface

**Choice (16 November 2026):**

- **A single adaptive app:** from 800 pixels of width up, sidebar (desktop); below, bottom bar (phone). The Budget and Transactions screens switch to the phone version below 640 pixels of their space.
- **No state library:** one `ChangeNotifier` (`StatoApp`) for month, section and open account; screens re-read the database at every change (`Osserva`).
- **Fonts bundled in the app** (Inter and Space Grotesk, OFL licence) instead of downloading them: the app must work offline.
- **Transfer** as a third type in the "New transaction" form, next to expense and income (the phone mockup had only the first two).
- **Simple reconciliation:** a single state per transaction (reconciled or not). "Reconcile" asks whether the balance matches the bank's and, if so, marks all the account's transactions as reconciled.
- **First start:** choice between an empty budget with basic groups and categories and the sample data.

## 12. Reordering and assigning from history

**Choice (16 November 2026):**

- **Reordering:** categories are dragged, also from one group to another. Groups are dragged too (request of 16 November 2026): a group moves with all its categories and goes after the group it is dropped on, or to the top if dropped above the first. The order is saved in the database.
- **"Same as last month"** assigns the amount assigned the previous month; **"Average of the last 3 months"** the average of what was assigned in the three previous months. Assigned is used, not spent.
- **Menu on assigned (11 December 2026):** "Same as spent" assigns the month's net spending (zero if refunds exceed expenses). On the phone a long press on available opens the menu: the row is dragged by the name.
- **Average:** always divided by three, counting zero for months without an assignment; rounded to the nearest cent and, halfway, towards the larger amount in absolute value.
- **Group and all categories:** the amount replaces what is already assigned in the month, after a confirmation showing the total. For a single category the two proposals fill the field, which can still be edited.

## 13. Reports

**Choice (16 November 2026):**

- **Periods:** "Single month", "Three months" and "Year to date" (from January), always ending with the month shown; the month is the same as in Budget and is changed with the arrows or the month calendar. The names say neither "this month" nor "last", because the month shown can be a past one (request of 16 November 2026).
- **Transfers** excluded: they are neither income nor expenses.
- **Opening balances** excluded (decided on 16 November 2026): the balance an account opens with goes into "To be assigned", but it is not income of the period. The transaction is marked in the database (`saldo_iniziale`, schema version 2).
- **Category expenses:** net spending of the period, that is expenses minus refunds. If refunds exceed expenses, the balance counts as income and the category does not appear.
- **Without category:** income without a category is income; an expense without a category goes into the "No category" row, always at the bottom.
- So the **difference** (income − expenses) is the change of the accounts total in the period, opening balances excluded.
- **Order:** from the category with most expenses; on a tie, in Budget order. Percentages are computed in integer thousandths and rounded.
- **Percentages (9 December 2026):** groups and categories show their share of the groups' total (assigned or spent; spent in the expense flow), with one decimal, in the bar legend, in both flows (also on mouse hover) and in "Item by item". Remainder, income and accounts have no percentage. If there is no room in the flow the name is shortened, not the figures.
- **Appearance (16 November 2026):** redone after the owner's "Monthly budget" model, with DuckySaving's light look. From the top: the three numbers (income, assigned or spent, remainder), "Income split by group" (a single block bar, remainder hatched, dashed mark), "The flow of income" (diagram income → groups → categories, with the amount on mouse hover; on the phone it scrolls sideways) and "Item by item" (one card per group, small bars on the same scale). One colour per group, the same in the three views; the first is the blue accent.
- **Assigned or spent:** chosen with a switch; it starts on "Assigned", as in the model. With "Assigned" the amounts are the assignments of the period's months and the remainder is the unassigned income; with "Spent" they are the net expenses and the remainder is what was saved. Zero categories and empty groups do not appear.
- **Order (16 November 2026):** groups and items go from largest to smallest, in the bar, the flow and the cards; on a tie the Budget order remains. A group's colour depends instead on its position in the Budget, so it does not change from one month to another.
- **Expense flow (17 November 2026):** below the income flow, a second diagram accounts → groups → categories showing which accounts the money leaves. It always uses spent, whatever the Assigned/Spent choice. It counts each category's net spending on each account (a refund received on another account does not reduce it); transfers, off-budget accounts, income without a category and opening balances are left out. Groups have the same colours as in the other charts.
- **Removed** the "Expenses by category" list of the first Report: the same figures are in the "Item by item" cards with "Spent".

- **Tabs (17 November 2026, from the classic YNAB reports shown by the owner):** at the top of the Report, under month and period, five tabs: "Where the money goes" (all the above), "Payees", "Trend", "Income and expenses" and "Net worth". On desktop they fit on one row, on the phone they wrap. The Assigned/Spent switch appears only in the first. YNAB's "Spending by category" is not there: flows and item by item already show the same. The look is DuckySaving's (light boxes, group colours), not YNAB's.
- **Periods:** "Six months" and "Twelve months" are added, always up to the month shown. The month-by-month tabs (Trend, Income and expenses, Net worth) have their own period starting at "Twelve months" (since 1 December 2026 also with "Single month"); "Where the money goes" and "Payees" start again from "Single month". In the month-by-month tabs the period starts at the month of the first transaction, if later: months when the app was not used do not lower the averages.
- **Payees:** net spending (expenses minus refunds) per payee in the period, largest first; names are merged ignoring case and surrounding spaces ("Lidl" and "lidl"). The same transactions as the Report's expenses count: no income without a category, transfers between budget accounts, opening balances, off-budget accounts or reminders without an amount. A transfer to an off-budget account appears as "Transfer to …". The first 20 are shown, with "Show all"; tapping a payee opens the list of their transactions in the period with the total.
- **Trend:** one column per month with spending split by group (colours as in the other tabs, groups in Budget order from the bottom) and the dashed average. Each month follows the Report rules (net spending per category in the month). Tapping or hovering a column shows the detail per group with each group's average; below, the list of months with an arrow against the previous one.
- **Income and expenses:** table with one column per month, then Average and Total; rows Total income, one group per row (tapping it opens the categories), Total expenses and Net (income minus expenses, blue if positive and orange if negative). The names column stays fixed and months scroll sideways, starting from the most recent, with an always visible scrollbar; on desktop they can also be dragged with the mouse. Averages are integer divisions rounded to the cent.
- **Net worth:** the sum of all account balances at month end, including off-budget accounts, opening balances and closed accounts. Above zero the accounts with positive balance, below the negative ones (cards, loans), the line is the net worth; at the top net worth, assets, debts of the chosen month and change in the period; below, the list of months with the change.

## 14. Months side by side in Budget

**Choice (16 November 2026):**

- Desktop only, 1 to 3 months; on the phone Budget always shows one month.
- The month chosen with the arrows is the **first** on the left; the others are the following months. The arrows move everything by one month.
- How many months to show is chosen in the screen; if the window is too narrow fewer are shown, and the choice applies again when widening it. The choice is not saved: it starts from one month.
- With several months the large "To be assigned" box gives way to a header per month, with the same actions.
- The goal bar under the category name refers to the first month shown.

## 15. Goals in the interface

**Choice (16 November 2026):**

- A single kind of goal, savings: a total to accumulate in the category's available, with an optional deadline expressed as a month.
- Set, changed and removed from the category window in Budget. Proposed deadlines go from the month shown to five years later.
- The monthly share (entry 10) appears next to the bar only if there is a deadline and the goal is not yet reached; with several months side by side it refers to the first month shown.

## 16. Opening balance of accounts

**Choice (16 November 2026):**

- The opening balance is a single transaction per account, marked `saldoIniziale`, without a category and reconciled. Set when the account is created and corrected from "Edit account"; setting it to zero deletes it.
- It counts as income to be assigned in the month of its date (an opening debt, for example on a credit card, reduces "To be assigned"); the Report does not count it as income.
- The date can be chosen: someone who starts using the app mid-month can put the balance on the first day of the month or another date.

## 17. Month picker and month traffic light

**Choice (16 November 2026):**

- Next to the month name, in Budget and Report, there is a button with the calendar (tapping the name opens it too). It shows one year at a time, with arrows to change year, the twelve months and "Current month". It is a single component (`lib/ui/selettore_mese.dart`).
- **Month traffic light:** each month with assigned or spending is coloured by the amount spent in categories against that month's assigned: green below 90%, yellow from 90% to 100%, red above (or if there is spending without anything assigned). The percentage also appears under the name, so the information is not carried by colour alone. Spent is net spending per category, as in Budget. Thresholds confirmed on 25 November 2026 (months: 90% and 100%; days: average and twice the average).

## 18. Fixed expenses and day calendar

**Choice (16 November 2026):**

- **Fixed expense:** a flag on the category (column `spesa_fissa`, schema version 3), turned on by tapping the category in Budget. Whoever updates an existing database or starts from scratch finds the categories of the "Fixed costs" group already flagged.
- **Day calendar** in the Report, for the last month of the period: each day shows variable spending (net expenses in non-fixed categories and expenses without a category; transfers and opening balances excluded) and is coloured against the month's daily average: green up to the average, yellow up to twice it, red above. Days without variable spending stay white; fixed expenses appear as "+ 750 fixed", without colour.
- **Average:** the month's variable spending divided by the days of the month; for the current month, by the days up to today. A future month has no colours.
- Tapping a day shows below the calendar all its transactions, including fixed expenses, income and transfers.

## 19. Recurring transactions

**Choice (16 November 2026):**

- **What repeats:** expense, income or transfer, with account (and destination account), payee, category, note and amount in cents; stored in the `ricorrenze` table (schema version 4).
- **Frequencies** (since 17 November 2026 the same as YNAB 4, at the owner's request): once only, every day, every week, every 2 weeks, twice a month, every 4 weeks, every month, every 2 months, every 3 months, every 4 months, every 6 months, every year, every 2 years. Plus a start date ("First time") and an optional end ("Until", inclusive). "Twice a month" falls on the day of the first time and 15 days later (or earlier, if the first time is after the 15th): the 10th and 25th, or the 30th and 15th, with the last day of the month in shorter months. "Once only" has a single due date; it is not offered in "Repeat" of New transaction, because it would be the transaction itself.
- **Variable amount** (17 November 2026): a recurrence may have no amount (salary, bills that change every month); it is saved with amount zero. Normally it is to be confirmed: turning on "Variable amount" turns off "Insert automatically" and in the confirmation the amount field starts empty. Leaving it empty confirms it as a reminder without amount. If instead "Insert automatically" is turned back on, at each due date it enters on its own as a reminder without amount (updated on 17 November 2026 with entry 22). "Confirm all" leaves it pending. In the list the amount appears as "Variable".
- **Calendar:** each due date is computed from the start date and its sequence number. In shorter months a day that does not exist becomes the last of the month (31 January → 28 February → 31 March); a yearly 29 February becomes the 28th in non-leap years.
- **Automatic or to confirm** (decided by the owner on 17 November 2026): each recurrence has the "Insert automatically" switch (column `automatica`, schema version 7), in the Recurring form and under "Repeat" in the new transaction. On, which is the default, at the due date the transaction enters the register directly, to be reconciled, with the repeat symbol. Off, the "to confirm" flow of the next point applies. In the list of recurrences those to confirm say so ("· to confirm").
- **Existing recurrences:** moving to version 7 they stay to be confirmed, that is they behave as before; to make them automatic, turn the switch on by editing them. Changing the switch, occurrences already pending stay to be confirmed: only later ones are treated differently.
- **To confirm** (decided by the owner on 16 November 2026; applies to recurrences with "Insert automatically" off): at the due date the app prepares a "pending due item" (table `scadenze_in_attesa`), which appears at the top of the Recurring screen under "To confirm". You confirm it (amount and date can be corrected), discard it (that occurrence does not happen) or confirm all. Once confirmed, it becomes a register transaction, to be reconciled like the others, with the repeat symbol and the recurrence's current data.
- **It does not count before confirmation** (recurrences to confirm): a pending due item is not a transaction, so it does not enter balances, Budget, Report or day calendar. So the register holds only certain movements.
- **Where it shows:** a counter next to "Recurring" in the sidebar; on the phone on the "More" icon and next to "Recurring transactions".
- **Notice in Budget** (requested on 17 November 2026): with at least one occurrence pending, Budget shows a pale blue strip, under the totals on desktop and under "To be assigned" on the phone: "2 recurring to confirm" and, below, "Pending since 03/11/2026 · they do not count in the Budget until you confirm them" (with only one: "Due on …"). Tapping it, or with "View and confirm" on desktop, opens the Recurring section, where "To confirm" is at the top. It appears in every month shown, even if the pending occurrences are from another month, because until confirmed they are missing from Budget; it disappears on its own when there are none left. There is no "Confirm all" in the notice: confirming without seeing amounts and dates would be too easy to get wrong, and variable-amount recurrences must be completed one by one anyway.
- **Expected expenses until month end** (requested on 22 November 2026): the current month's Budget shows "Expected until the end of the month", the sum of recurring expenses due after today and by month end (today's or past ones are already inserted or to confirm). Simplest choice: recurrences only, no estimate of unscheduled expenses; expenses of budget accounts and transfers to off-budget accounts with a category count; income and off-budget accounts do not; a variable amount has no figure and reads "+ N with variable amount"; in past or future months the item does not appear.
- **When they are prepared:** when the app opens, when it returns to the foreground (on the phone it can stay open for days) and right after saving a recurrence.
- **Days with the app closed:** on opening, all overdue occurrences are inserted (or prepared to confirm), each with its date, so each expense falls in the right month of the Budget. For safety no more than 1000 at a time.
- **"Repeat" in the "New transaction" form:** choosing a frequency, the saved transaction becomes the first time of a new recurrence with the same data; later occurrences enter on their own or are to be confirmed according to the "Insert automatically" switch, which appears under "Repeat". No end date: add it by editing the recurrence.
- **Future occurrences:** they appear neither in the register nor in Budget, which stay made of movements that happened (consistent with entry 10); the Recurring screen shows each one's next date.
- **Editing:** the form shows "Next time". If frequency and next time do not change, the series stays tied to the original start date; otherwise it restarts from the new date. Transactions already inserted do not change. A next time in the past inserts the overdue occurrences right away (or prepares them to confirm).
- **Deletion:** removes the recurrence and its occurrences to confirm; already confirmed transactions remain as normal transactions.
- **Sync (22 December 2026):** each field of the recurrence wins on its own (the last writer), so if A moves the next time (new `inizio`, `generate` at zero) while B generates one occurrence (`generate` ahead), after the merge the series skipped months. After a merge touching `inizio`, `frequenza` or `generate` (or the whole row) of a recurrence, if the last occurrence marked as done falls more than 5 days from today, `generate` goes back to the first occurrence not yet reached (`_riportaGenerate`). It is not done at every generation: "New year" and recurrences with the amount from the bank may have `generate` ahead. Each device does it on its own with the same result and the correction does not enter the log; occurrences already inserted are not made again (same seed). The transaction generated by B before knowing about the move stays.
- **Where:** "Recurring" entry in the sidebar on desktop, "Recurring transactions" in More on the phone.

## 20. Import from YNAB 4 and off-budget accounts

**Choice (16 November 2026):**

- **From where:** YNAB 4's two "File > Export" files: `Register.csv` (transactions) and `Budget.csv` (assigned, expenses and balance of each category month by month). The CSV is read and not `Budget.yfull`, because it contains all that is needed. The reader accepts tabs or commas, amounts like "€1234,56" or "$1,234.56", dates "dd/mm/yyyy" or "mm/dd/yyyy" (told apart by days over 12) and months in Italian or English.
- **Where:** "Import" section (on the phone in More) and, on first start, the "Import from YNAB 4" button. Choose the two files, even together (the app recognises them by their columns), see a summary and import.
- **Replaces everything:** the import removes existing accounts, categories, transactions, assignments and recurrences and replaces them; if there was data it asks for confirmation. Merging YNAB data with existing data would create duplicates. Linked banks, "To match", history and payee rules are also removed, since they point to replaced accounts and categories. Since entry 21 you can instead import into a new budget.
- **Off-budget accounts:** YNAB has them ("Off-Budget") and now so does DuckySaving (column `fuori_budget`, "Off budget" switch in New account and Edit account). The balance is tracked, but their movements do not touch categories, "To be assigned", Report, traffic light or day calendar. A transfer between a budget account and an off-budget one counts, on the budget side, as an expense or income: with a category it is spending of that category (for example savings moved to an off-budget deposit account), without one it goes to "To be assigned". In the sidebar and account list they are under "Off budget" and "Total" does not count them.
- **How they are recognised:** the CSV does not say which accounts are off budget. In YNAB 4 only rows of budget accounts have a category (also the opening balance, which goes to "Income"), so an account with no row with a category is off budget.
- **Empty accounts:** an account with only a zero opening balance (or zero rows) and zero balance is imported closed, so it does not crowd the list.
- **Categories:** groups and categories in Budget order. YNAB's hidden categories stay hidden, in their group if it still exists, otherwise in the "Hidden categories" group. "Income: Available this month" becomes income without a category, that is "To be assigned"; "Income: Available next month" becomes "To be assigned: next month" (entry 25). YNAB has no fixed expenses: flag them afterwards, from Budget.
- **Overspending:** each category's rule is derived from the budget balances. If the month after an overspending the balance carries the negative (YNAB's red arrow), the category uses "subtract from the category's available"; otherwise the default. The last month in which the category was overspent counts.
- **Transfers:** YNAB writes one row per account ("Transfer : account name"); the two halves are paired by date, accounts and amount, even when there are identical ones on the same day. Zero-amount ones are not imported; a half without a partner becomes a normal movement without a category.
- **Other:** split transactions ("Split") become one transaction per row, with the note without "(Split 1/2)"; "C" and "R" become reconciled. The account type is derived from the name (cash, credit card, otherwise checking). YNAB's scheduled transactions are not in the CSVs: they are read from `Budget.yfull` (next point).
- **Scheduled transactions** (requested on 17 November 2026): optionally also choose `Budget.yfull`, the budget file in the YNAB folder (`…/name~….ynab4/data1~…/device folder/`), which is JSON. Each non-deleted scheduled one becomes a recurrence with account, destination account, payee, category, note, amount and next date. Amounts in the JSON are decimal numbers: before reading they become text and then cents, without going through floating point.
  - **Frequencies:** all of YNAB 4's have their counterpart (entry 19). The summary lists, with the reason, only the scheduled ones that cannot be imported (for example on a missing account).
  - **Without amount:** in YNAB a zero scheduled one (salary, variable bills) is completed each time; here it becomes a variable-amount recurrence, to be confirmed by typing the amount. The others are automatic, as in YNAB.
  - **Transfers to an off-budget account with a category** (for example a monthly saving): the recurrence keeps the category and, each time, puts it on the budget half, so it counts as spending of that category as in YNAB. This also applies to recurring transfers created in the app.
- **Check:** with the owner's real files (not included in the repository) each category's available in every exported month equals YNAB's "Category Balance". Tests use invented data.

## 21. Multiple budgets on the same device

**Choice (16 November 2026, on the owner's remark):**

- **One file per budget.** Each budget is a separate SQLite database in the app data folder (`duckysaving-<id>.sqlite`), with an index `duckysaving_budget.json` holding name, id and file and remembering the last opened one. A "budget" column in every table was rejected: it would have required filtering every query and rewriting the schema, with the risk of mixing data.
- **Those updating lose nothing:** the previous database (`duckysaving.sqlite`) becomes "My budget". If the index is missing or unreadable, it is rebuilt from the files present (at most names are lost).
- **Folder (25 November 2026):** the app data folder (`getApplicationSupportDirectory`, on Linux `~/.local/share/…`, on Windows `AppData\Roaming\…`), not the documents one, which on Windows is often synced by OneDrive. On first start databases and index move from the documents folder, if the new one does not have the index yet; other files stay where they are.
- **Sync:** each budget has a stable id (it does not change when renamed), so later it can have its own folder on Drive or Dropbox and its own change log (entry 3).
- **Interface:** "My budgets" opens from the budget name under "DuckySaving" in the sidebar, from More on the phone and from the welcome screen. Tapping a budget opens it; "New budget" creates an empty one and opens it on the welcome screen (from scratch, sample data or YNAB 4); from each row's menu you rename or delete, with confirmation. The open budget cannot be deleted (open another first), nor the only remaining one. Names cannot be empty or repeated (ignoring case).
- **Switching budget:** the app closes open windows and starts again from the new one's Budget, in the current month; at startup it reopens the last used.
- **Import from YNAB 4:** if the open budget already has data, you choose between "Import into a new budget" (suggested, initial name "From YNAB 4") and "Replace the data". An empty budget is imported into directly, as before.

## 22. Transactions without an amount and editing transactions

**Choice (17 November 2026, owner's request):**

- **Without amount = reminder.** In the transaction form the amount is optional: empty means zero. A zero transaction changes no balances, Budget, Report or traffic light, but stays in the register to remember that something happened. An expense without amount may stay without a category. This applies to transfers too.
- **In the register:** on desktop the Expense and Income columns stay empty; on the phone the amount is "—". Without a category the column says "No amount".
- **Recurrences:** a variable-amount recurrence can be confirmed leaving the amount empty, or made automatic: it enters on its own as a zero reminder. With "Repeat" and an empty amount a variable-amount recurrence is born.
- **Editing:** tapping a register row (desktop and phone) opens "Edit transaction", the same form as the new one, with "Repeat" only if the transaction is not a transfer, a split or already recurring: choosing a frequency the existing transaction becomes the first time of a new recurrence (`ripetiTransazioneEsistente`, 14 December 2026). Type, amount, accounts, payee, category, date and note can be changed; so a reminder is completed with the amount. Long press and right click still delete.
- **In place (25 November 2026):** editing changes the existing rows instead of replacing them; going from expense or income to transfer only the other half is added, and vice versa one is removed.
- **What remains:** the "reconciled" state on accounts that do not change and the link to the recurrence. A transfer is edited on both accounts, and the category towards an off-budget account stays as it was (the form does not show it).
- **Opening balance:** not opened from here; changed from "Edit account" (entry 16).
- **Category available:** while editing, "after the change" removes the effect of the transaction as it was, if it was in the same category and month.

## 23. Import from spreadsheet

**Choice (17 November 2026, owner's request):**

- **From where:** a `.xlsx` file (also downloaded from Google Sheets), a CSV (also a bank statement: tab, semicolon or comma separator, UTF-8 or Latin-1 text, preamble rows before the columns) or the link of a Google sheet. `.xls` and `.ods` are not read: save them as `.xlsx`.
- **Google sheet without account:** the app downloads the `.xlsx` export Google offers for sheets shared with "Anyone with the link" or published to the web; if the sheet is not shared it says so and suggests downloading it. No Google account login for now: it would need an app registered with Google and the login, and remains the option for writing to the sheet (entry 4). It is the only point of the app that uses the network, and only on request; on Android the INTERNET permission is now also in the release version.
- **Two contents:** "Transactions" (date, amount or expenses and income in two columns, payee, category, note, account) and "Budget plan" (category, monthly amount, optional group). The app proposes type, header row and columns by reading the column names (also banks' ones, such as "Data contabile", "Addebiti", "Accrediti", "Causale"); the user can change them and sees the preview at once.
- **Budget plan** (the owner's sheet is of this kind): the planned amount becomes the **assigned of the chosen month** (by default the current one), not a goal, because in the zero-based method it is what goes into the category each month; for later months there is "Same as last month" (entry 12). Categories are matched by name, ignoring case; missing ones are created in their group or, without a group, in "Imported". A group name applies from its row until the next group and categories before the first group go into the first; amounts in the group column (subtotals) do not count. The total row, rows without amount (titles and notes) and repeated categories are skipped. The imported assigned replaces the month's, and the preview says for how many categories.
- **Categories with the same name (11 December 2026):** if the sheet names an existing group, only that group's category counts (if missing, it is created there). A group that does not exist finds another's category only if the name is unique in the budget and the sheet does not repeat it under several groups.
- **Transactions:** they are added to the existing ones, never in their place: so there is no choice between new budget and replacement as in the YNAB import (to start clean, first create a new budget from "My budgets"). Accounts and categories are matched by name ("Group: Category" or just the name); missing ones are created. Rows without an account go to the chosen account (or a new one). Without a category, that of the last transaction with the same payee is used, otherwise the row goes to "To be assigned". Without an amount the row is a reminder (entry 22). They enter to be reconciled.
- **Duplicates:** a row is "already present" if on the same account there is a transaction with the same date and amount, "perhaps already present" if the amount is equal and the date differs by at most 3 days (the expense typed by hand and then booked by the bank). Each existing transaction counts for one row only, so two identical expenses on the same day stay two. Both kinds start unselected; each row can be selected or removed, and there are "Only the new ones", "All", "None". The payee does not count, because banks write it differently.
- **Amounts and dates without floating point:** in `.xlsx` numbers are read as text and become cents by moving the decimal point over the digits (also "12.300000000000001" and scientific notation), rounding to the cent. Dates can be Excel day numbers, "dd/mm/yyyy" (or with dashes and dots, two-digit year), "yyyy-mm-dd", "3 nov 2026", with or without time; "mm/dd/yyyy" is recognised if a day exceeds 12. Amounts accept "1.234,56", "1,234.56", "€ 12,5", "(12,00)", "12,00-"; a single separator followed by three digits is a thousands separator.
- **Template to fill in:** "Download the template to fill in" saves a `.xlsx` with sheets "Budget" (Group, Category, Monthly amount), "Transactions" (Date, Account, Payee, Category, Note, Expense, Income) and "Instructions", with example rows. The headers are those the import recognises by itself. Amounts and dates are written as text, so you can see how to write them.
- **Also meant for bank statements:** column matching, duplicates and row selection also serve CSV or Excel statements; transfers between accounts in the sheet are not recognised yet and arrive as normal expenses and income.
- **Code:** `lib/importa/tabella.dart` (reading `.xlsx` and CSV, writing the template), `lib/importa/foglio.dart` (columns, rows, duplicates), `lib/importa/importa_foglio.dart` (preview and writing to the database), `lib/importa/google.dart`, `lib/ui/importa/importa_foglio.dart`. Packages added: `archive` and `xml`.

## 24. Report filters

**Choice (17 November 2026):**

- A "Filters" bar at the top of the Report, the same for all tabs, with three multiple choices: **accounts**, **categories** (by group or one by one) and **payees** (with search). "Reset filters" removes them all. Filters stay while the app is open and are not saved.
- Only transactions passing all filters count. The payee filter compares names ignoring case and spaces, like the Payees tab.
- **Categories:** with this filter income to be assigned and expenses without a category are left out, so "Where the money goes" shows only expenses (no income, no remainder, no income flow). Assigned is also limited to the chosen categories.
- **Assigned:** does not depend on accounts and payees, because money is assigned to categories, not accounts.
- **Net worth:** depends only on the account filter.
- The traffic light in the month calendar does not use filters.

## 25. Income to be assigned next month

**Choice (17 November 2026, owner's request after using YNAB):**

- **What:** income without a category can count in the month of its date ("To be assigned: this month", as before) or in the following month ("To be assigned: next month"). It serves for a salary arriving at month end: in November you spend the money received in October, and November's Budget does not stay empty until payday. It is also the first step towards living a month ahead.
- **Where chosen:** in the category menu of an income, in the transaction form (new and editing) and in the recurrence one. Under the transaction menu you read "Counts in the Budget of December 2026"; in the recurrence "Each time it counts in the Budget of the month after its date". In the register and recurrence lists the category is "To be assigned: next month"; the other case stays "To be assigned".
- **In the database:** the transaction stays without a category, with column `mese_successivo` (schema version 8); the same column in recurrences passes the flag to each inserted or confirmed occurrence, also from "Repeat". The flag is kept only for income without a category: choosing a category or switching to an expense removes it. Rejected: a special category (it would have to be excluded from Budget, Report and filters) and shifting the date (the register must show when the money arrived, for reconciliation).
- **What counts in the chosen month:** Budget's "To be assigned" and the Report's income ("Where the money goes", "Income and expenses"), in all periods and with all filters. The register, account balances, Net worth and day calendar stay on the real date, since they follow account movements.
- **Control rule:** at the end of a month, the accounts total is the sum of availables plus "To be assigned" plus income already received for the next month.
- **Month in local time:** the month is computed from the transaction date read from the database (in local time), never from a minimum or maximum computed by SQLite.
- **Transfers:** the flag applies only to the budget half of a transfer from an off-budget account, which is real income (entry 20).
- **Import from YNAB 4:** register rows with category "Income: Available next month" (or "mese prossimo"/"mese successivo") and `Budget.yfull` scheduled ones with category `Category/__DeferredIncome__` become income and recurrences for next month, so months add up as in YNAB.

## 26. "To be assigned" breakdown
- **What:** in Budget, under the month totals, the button "How you get to To be assigned" (closed by default) opens a small calculation: left over from the previous month, previous month's overspending, month's income, put into categories, and the "To be assigned" total. With several months side by side there is one per month; on the phone it is under the "To be assigned" box.
- **Formula** (`RiepilogoBudget`, `lib/core/budget.dart`, no new data): left over + overspending + income − assigned = `daAssegnare`. Left over is the previous month end's "To be assigned" before its overspending; overspending is only that of categories with the default rule (the others keep the negative in the category); income counts in the chosen month (entry 25). Opening balances (entry 16) count the same way, but have the row «Opening balances of accounts», present only in months that have them: they are not the month's income, and negative ones are not «expenses without a category», neither in the box nor in the register.
- **Choices:** income on a single row; assigned is that of all categories, hidden ones too.

## 27. Calculations in amount fields
- **Operations:** `+`, `-`, `*` `×` `x`, `/` `÷` `:` and parentheses, with the usual precedence. Numbers in Italian style as in `analizzaImporto`.
- **Integer cents:** the calculation uses exact integer fractions (no `double`); only the result is rounded to the cent, halfway away from zero. Division by zero and incomplete text are "Invalid amount".
- **Current value:** in the category's "Assigned" field a text starting with `+`, `*` or `/` starts from the current value (200 and `+50` give 250). A leading `-` remains the sign of a negative number. In other fields `+50` means 50.
- **Android (5 December 2026):** the numeric keyboard has no operators, so in the three amount fields with numeric keyboard (transaction, recurrence, confirmation of a due item) `CampoConOperatori` (`lib/ui/barra_operatori.dart`) shows, on Android only, a calculator button next to the field. Opening it shows under the figure an in-app keypad (digits, comma, + − × ÷ ( ), delete, «=») and the system keyboard stays closed (`TextInputType.none`); closing it brings back the numeric keyboard. It is not always open. The calculation reuses `calcolaImporto` (integer cents) and runs on «=» or on losing focus. Keys do not steal focus. Nothing changes on desktop. Not tested on a real phone. The other fields (Assigned, balance, goal) already use the text keyboard.
- **Where:** `calcolaImporto` replaces `analizzaImporto` in interface fields; file import keeps using `analizzaImporto`.

## 28. Recurrences grouped by account
- **General list:** one section per account, in the same order as the sidebar (budget accounts first, then off-budget); inside, the previous order. The account is the source one (for a transfer, the "from" account).
- **Per account:** in an account register the "Recurring transactions" button (right of "Add transaction") (phone: circular-arrows icon in the bar) opens `SchermataRicorrenti(nomeConto: ...)`. On desktop it stays in the content area (`StatoApp.ricorrentiDelConto`), with the sidebar always visible and the account highlighted; on the phone it is a separate screen. Bar with back button and title "Recurring · account name", only that account's recurrences and due items to confirm. "New recurrence" already starts from that account (`nomeConto` also in `apriModuloRicorrenza`).
- **Rejected:** moving recurrences into the account menu and removing the general section; the section stays to keep the overview.

## 29. Reorderable accounts in the sidebar
- **How:** on desktop the account rows in the sidebar are dragged (`ReorderableListView`); the order is saved in `Conti.ordine` (`riordinaConti`), so it stays in local data and syncs with the budget. Recurrences already follow it.
- **Off-budget accounts:** they stay at the bottom, in their section, with their own order: dragging only within the section (simplest choice, no moving between sections: change it by editing the account).
- **Phone:** there is no sidebar, no change.

## 30. Update check
- **Source (30 November 2026):** the repository is private, so GitHub's releases API does not answer without a token and the app must not contain one. The app reads the public file https://bashbbq.github.io/duckysaving/versione.json (`versione`, `pagina`, `note`) from the public repository `BashBBQ/bashbbq.github.io`; `tool/versione_json.dart` updates it at each release (`RELEASE.md`). Only that file is downloaded, no data is sent.
- **When (9 December 2026):** at startup and when the app becomes visible again, silently, downloading the file every time (no saved answer: with only one check a day a release out after the first start showed only the next day). «Check for updates» switch in More (on by default). Preferences in `aggiornamenti.json` in the app's private folder.
- **Notice:** banner on top with «Version X is available», the short notes, «Download» (opens `pagina` in the browser with `url_launcher`) and «Later» (no notice until the next day). No automatic installation.
- **Local-first:** without network, without file or with odd answers the result is "no update": no error, no block.
- **Public downloads (owner's choice, 30 November 2026):** release assets of a private repository cannot be downloaded without access, so zip, APK and Linux bundle are also published in a release of the public repository `BashBBQ/bashbbq.github.io`, tag `duckysaving-v<version>`; `pagina` points to that release.
- **Tests:** network, preferences and clock can be injected; `DuckySavingApp.controlloAggiornamento` is null in tests.

## 31. Undo
- **How:** temporary triggers (`lib/dati/annulla.dart`, created at each database opening) record for each change to a budget table the inverse SQL, in a temporary table. Not saved to disk: closing the app the stack restarts from zero.
- **Operation:** rows recorded less than 0.4 s apart are one operation; each "Undo" undoes one, so it can be repeated going back over the latest (up to 5000 log rows).
- **Interface:** after a change (0.6 s of calm) "Change saved" with "Undo" appears; on desktop Ctrl+Z does the same (inside a text field the text undo applies).
- **Excluded:** sync, automatic recurrences, sample data; operations over 400 rows (imports) cannot be undone and empty the log. Undone changes sync like any other.
- **Limit:** it does not undo switching the open budget or settings outside the database.

## 32. Renaming and hiding categories, closing accounts
- **Rename:** the name is changed from the category window (tap on the row in Budget). History follows because it points to the id.
- **Hide:** "Hide category" button in the same window. Only with zero available in the month shown and no recurrences using it; otherwise a notice explains what to do. Hidden: out of Budget and all choices, but transactions, assignments and overspending remain and count in "To be assigned" as before. Restored from "Hidden categories (N)", below Budget. When editing an old transaction its hidden category stays selected.
- **Close an account:** "Close account" in the account edit window. With zero balance confirmation is enough; otherwise choose an open account and the balance moves with a "Account closure" transfer (from it, or to it if the balance is negative). An account used by recurrences or linked to a bank is not closed (unlink first, from Banks); an already closed account receives no movements (11 December 2026).
- **Closed:** disappears from sidebar, total and choices (new transactions, reports); stays in net worth. History is seen from "Closed accounts (N)" (sidebar on desktop, Accounts list on phone), where it can also be reopened: it goes to the end of the order. It can also be reopened from the closed account's register: "Reopen account" button (desktop) or open padlock icon (phone), besides "Edit account". The list is by closing date, newest on top (column `chiusoIl`, saved on closing and removed on reopening); closed accounts without a date (closed before, or imported closed) are at the bottom, in account order. When editing an old transaction its closed account stays selected.
- **Undo and sync:** they are only changes to the `nascosta` and `chiuso` columns plus, for closing, a transfer: a single undoable operation, synced like the others.

## 33. Automatic backup

**Choice (25 November 2026, owner's request):**

- **When:** when a budget opens and on return to the foreground, once a day, before sync. The last 14 days are kept.
- **Where:** in the app data folder, `backup/<budget file>/yyyy-mm-dd.sqlite`, made with `VACUUM INTO` (consistent copy even with the database open). Deleting a budget deletes its backups too.
- **Restore:** "My budgets → budget menu → Open a backup" opens the copy as a new budget, "Name (backup of dd/mm/yyyy)", next to the others: the original does not change, and the old one is deleted by hand if no longer needed. The copy is not synced (sync log and settings emptied), so it does not mix with the budget in the shared folder.

## 34. Excel export

**Choice (25 November 2026, owner's request):**

- **Where:** "Export to Excel" button in the Report (next to the period on desktop, in the top bar on the phone). Choose where to save the file, "DuckySaving - <budget> - yyyy-mm.xlsx".
- **Content:** three sheets. "Transactions": all, of all accounts, newest first, with date, account, payee, category (as in the register), note, expense, income and reconciled. "Budget <month>": per visible category assigned, spent and available of the month shown, then totals and "To be assigned". "Income and expenses": the table of the tab of the same name for the period of the month-by-month tabs, with the Report filters.
- **Real numbers:** amounts and dates are numeric cells (two-decimal and date formats), written into the file from cents as decimal text, without floating point. The import template to fill in stays all text.

## 35. Payees in the form, Esc, custom period

**Choice (26 November 2026, owner's request):**

- **Autocomplete:** typing the payee shows up to 8 already used names (first those starting with the text, then those containing it, most used first), with the last category under the name. Names merged as in filters (case and surrounding spaces ignored); transfers and opening balances excluded.
- **Suggested category:** choosing a name from the list, the category becomes that of the last transaction with that payee that has one (if still visible). Typing a known name in full, the category is suggested only if none is chosen yet.
- **Esc** closes the transaction form without saving (on desktop it is a window); with the name list open, the first Esc closes the list.
- **Renaming a payee:** editing a transaction, if the name changes and other transactions have the old name, choose "Only this transaction" or "All (N)". "All" also renames recurrences with that payee.
- **Register:** transfers between accounts have a ⇄ icon next to the payee.
- **Net worth:** the calculation already started from the first day of the period (the first month's change is against the end of the month before), but the chart showed only month-end points. Now the line starts from the left edge with the net worth on the first day, which also appears at the top ("at the start of …") and at the bottom of "Month by month".
- **"Custom months…" period:** in the Report period menu choose first and last month; the last becomes the month shown, as for other periods. A button next to the menu changes the months. If the arrows take the month before the chosen start, the period is only the month shown.

## 36. Android release signing and first release

- **Keystore outside the repository:** `~/.duckysaving-firma/duckysaving-release.jks` (alias `duckysaving`, RSA 4096, validity 10000 days) with the password in `~/.duckysaving-firma/key.properties`. A copy of `key.properties` is in `android/key.properties`, ignored by git like `*.jks` and `*.keystore`. Without this keystore no updates installable over the existing APK can be published: keep a backup outside the PC.
- **Build without keystore:** `android/app/build.gradle.kts` uses release signing only if `android/key.properties` exists; otherwise the release is signed with debug keys, and the debug build does not change.
- **Version:** starts at `0.1.0` (`pubspec.yaml`), tag `v0.1.0`; each release bumps version and build number (e.g. `0.1.1+2`, tag `v0.1.1`). The GitHub release carries the signed APK and the compressed Linux bundle; Windows is built only on Windows (entry 1). Since 0.1.2 the same files also go into the public release `duckysaving-v<version>` of `bashbbq.github.io` (entry 30, `RELEASE.md`).

## 37. Direct Dropbox on Android

- **Same folder as the computers:** the owner's Dropbox app has "Full Dropbox" access (not "app folder"), so the phone reads `Dropbox/DuckySaving` like Windows and Linux. The file format is identical: `CartellaDropbox` implements `CartellaSinc` and the log does not change.
- **OAuth2 with PKCE, no secrets:** the app key (public, `chiaveAppPredefinita` in `lib/dati/dropbox.dart`) is already on the screen and can be replaced with another app's; no secret in the repository. While the Dropbox app is in development only those the owner enables can connect (max 50). No return address: Dropbox shows a code to paste into the app, so no custom schemes are needed in the manifest. Permissions: `files.metadata.read`, `files.content.read`, `files.content.write`; refresh token (`token_access_type=offline`).
- **Where saved:** key and refresh token in the system keychain (entry 56), outside budgets (they do not end up in backups or the log). One connection per phone, valid for all budgets.
- **In the budget** the folder is saved as `dropbox:/DuckySaving` (`sinc_info.cartella`); a normal path remains a disk folder.
- **Network traffic:** Dropbox cannot append, so the device's own log file is rewritten (one writer per file, no conflict). Revisions (`rev`) avoid re-downloading others' unchanged logs and re-reading one's own. Automatic rounds every minute (30 seconds on desktop). Expired token: renews itself; rate limits (429): retries.
- **Left out:** local Wi‑Fi.

## 38. Password-protected budgets

**Choice (26 November 2026, owner's request: a password for each budget):**

- **Optional and per budget.** Set, changed and removed from the open budget's menu in "My budgets". The password is asked at startup (unlock screen, from which another budget can also be opened) and when switching to that budget. Minimum 8 characters.
- **Random data key (256 bit) wrapped by the password.** From the password, with **Argon2id** (64 MiB, 3 passes for new protections, 2 for those written before 1 December 2026; parameters are saved in each protection; random 16-byte salt, in a separate isolate) a key is derived that encrypts the data key with **AES-256-GCM**. The result is in `<budget file>.chiave` next to the database and in the shared folder's `budget.json`. The password is never saved; a wrong password fails the GCM check. No recovery: if forgotten, the data is lost (the guide and the "Forgot password?" button say so).
- **Subkeys with HKDF-SHA256** from the data key: one for the database, one for the folder files, one for signing the protection.
- **Database:** **SQLite3MultipleCiphers** (ChaCha20-Poly1305) instead of SQLite, chosen with `hooks: user_defines: sqlite3: source: sqlite3mc` in `pubspec.yaml`; it reads unencrypted budgets normally. Encryption and decryption happen in place with `PRAGMA rekey` (journal `DELETE`: not possible in WAL). A half-way interruption is fixed on opening by looking at the file header: in clear it starts with `SQLite format 3`. `VACUUM INTO` backups stay encrypted with the same key.
- **Password change:** only the data key is re-encrypted (new salt), so database, backups and logs stay as they are. In the shared folder the protection with the most recent `modificata` wins, but only if its signature (HMAC-SHA256 with the data key) is valid: whoever can write to the folder without knowing the key cannot replace it.
- **Shared folder:** each line of each file is encrypted on its own with AES-256-GCM (`dsc1:` + base64 of nonce, text and tag), with budget and file name as authenticated data; so the log is still appended to and an incomplete line stops reading as before. `budget.json` keeps only id and protection in clear; name and the rest are encrypted.
- **Adding or removing the password on an already shared budget** restarts sharing with a new id (log rebuilt from all rows) and removes the old files from the folder, leaving a `budget.json` with `sostituito: true`: other devices stop with a notice and the budget is reopened from "Open a shared budget". In-place rewriting was rejected: each log has a single writer, and other devices' logs would remain in clear.
- **Backups:** adding or removing the password deletes the previous backups (in clear, or no longer openable) and makes a new one at once. "Open a backup" of a protected budget asks for the password, if the budget is not the open one.
- **Amounts:** unchanged, always integer cents; encryption works underneath, on the file and on text lines.
- **Interruptions and races (22 December 2026):** after the `rekey` of `proteggi` the protection file is written again (another call to `protetto()` might have deleted it while the database was still in clear). `_sistemaProtezione` does not touch the key files while a non-empty `<file>.sqlite-journal` exists: SQLite must first undo the interrupted rekey. Tested by killing the process: for `proteggi` the budget reopens without a password (400000 rows); for `togliPassword` interrupted with the first page already in clear SQLite cannot restore even with the key (file "is not a database"): so since 23 December 2026 `togliPassword` keeps a still encrypted copy next to the database (`.sqlite-cifrato`, `VACUUM INTO`) until decryption is finished. `ArchivioBudget.apri` puts it back in place of the database only if the journal is not empty, the first page is in clear and no other window is using it; this recovery can be interrupted too (`.sqlite-ripristino`). With the first page still encrypted SQLite repairs itself. It needs free space equal to the budget. Test in `test/dati/protezione_interrotta_test.dart`.

## 39. Fill the budget

- Menu in the "To be assigned" box (in place of that box's clock icon; groups and categories keep the clock). Applies to the month shown and visible categories; replaces that month's assigned, after a preview, in a single undoable operation. Categories that do not change are not touched.
- Spending = net spending of the month per category, without transfers between budget accounts; refunds beyond spending count as zero. Averages: always divided by 3 or 12 (a month without expenses counts zero) and rounded to the nearest cent, half towards the larger amount.
- "Recurring expenses": sum, per category, of all the month's due dates of recurring expenses (already inserted ones too); income, transfers and variable-amount recurrences (zero) do not count.
- "Available to zero": assigned = assigned − available; it can be negative if the category carries money over (the money goes back to "To be assigned").

## 40. After entry 39 (27 November 2026)

- **Ctrl+Z** listens to the keyboard throughout the app (no focused field needed): in text fields it undoes typing, with a window open it does nothing.
- **Month arrows** stay still: the title has the width of the longest period, also with 2 or 3 months side by side.
- **Sync:** the budget name is rewritten at once in the folder when it changes; "Which budget?" shows the last update (not for protected ones, encrypted files).
- **Report flows:** full screen rotated to portrait with pinch zoom (no page zoom); system share on Android (`share_plus`), PNG on desktop.
- **Spent:** transactions newest first; on equal date the last inserted first.
- **Grand total:** sum of all open accounts, in and off budget; appears only if there are off-budget accounts.

## 41. Bank connection (ING, Webank, Enable Banking)

**Choice (30 November 2026), plan in `BANKS.md`:**

- **Secrets in the keychain** (`flutter_secure_storage`): Application ID, `.pem` key (imported from file) and, for each linked account, session and `uid`. Values are saved in base64: on Linux the plugin breaks its JSON with a multi-line value and the app closes on reading. Never in the budget, repository or logs. Application ID and `.pem` key never leave the keychain; sessions also go to the shared folder only with the option of entry 74.
- **JWT RS256** signed locally (`pointycastle`), valid one hour. PKCS#8 or PKCS#1 key.
- **Return from the bank** with the page `https://bashbbq.github.io/duckysaving/callback`: paste the code (or the whole address); the app checks the `state`.
- **Table `collegamenti_banca`** (schema 10) in the budget, without secrets: key = the account's `identification_hash` (stable across consents; the `uid` changes at each session), app account, bank, description, consent expiry, last download. It syncs; on another device the session arrives from the shared folder only with the option of entry 74, otherwise "Renew" is needed.
- **Column `transazioni.id_esterno`:** `entry_reference`, otherwise a hash of date, amount, description and sequence number. `entry_reference` is unique only per account: comparison is on the linked account.
- **Duplicates:** same id = already downloaded; only `BOOK` movements. Amounts with `centesimiDaNumero`, sign from `credit_debit_indicator`.
- **Matching with hand-typed expenses (30 November 2026):** against the account's transactions not yet linked to the bank, including the account side of a transfer (no opening balances), same amount in cents. A movement is not matched to several entries whose sum adds up: a recurrence with a different amount (e.g. 16 + 36 against 72) stays separate and is corrected by hand. Same date: matched. Within 5 days: matched if it is the only candidate and not a candidate of other movements of the same download; otherwise the movement goes into table `movimenti_da_abbinare` (schema 11, outside the budget) and the "To match" list, where you choose "Same movement" or "New". The matched one receives the bank's id and keeps the user's date, category and notes; in the register it has the bank icon ("Confirmed by the bank", like downloaded ones).
- **Cleaning already imported duplicates:** "Find duplicates" proposes pairs of bank transaction + hand transaction (same account and amount, within 5 days, closest first); the hand entry can be one side of a transfer, which stays without a category; for the chosen pairs the hand one remains, takes the bank's id and only the fields it lacks; the other is deleted. At most 190 pairs at a time, so the operation stays undoable (Undo change or Ctrl+Z). A previously matched transaction cannot be told from a downloaded one: so each pair is confirmed.
- **Short payee:** from ING descriptions (`pulisciBeneficiario`): name after «presso» for cards, creditor after «Creditor id.» for SDDs, name after «a favore di»/«Ordinante», «Giroconto automatico» without number; all caps becomes initial caps. The whole text goes into the note. It applies only to new movements: those already saved are not rewritten.
- **Category:** rule (`regole_beneficiario`, text contained in payee or description, the longest wins), then the payee's last category, otherwise none ("To categorise", expenses only). Income stays without a category.
- **Download:** on request ("Update from the bank"); first time 90 days, then from the last download minus 5 days. **Start date** (schema 12, `collegamenti_banca.data_inizio` and `inizio_scelto`): before each account's first download it asks "All" or "From dd/mm/yyyy"; changed from the account menu ("Start date…"), and then the download restarts from there. Movements before the date are not imported. Automatic download on opening is postponed.
- **More banks (30 November 2026):** "Connect bank" asks for the bank among ING, Webank, N26 and HYPE (names from the `/aspsps` list for Italy). One consent per bank: accounts of the same bank share the session, which is closed only when the last account using it is unlinked. Each bank account goes into an app account.
- **Transfers between own accounts:** after each download, an expense on a linked account and an income of the same amount on another linked account, within 3 days, with at least one of the two just downloaded, become a transfer (same `trasferimentoId`, no category). Only if the pair has no alternatives; otherwise they stay as they are.
- **Short payee, Webank:** besides ING's rules, name after «C/O» or «Esercente» (without «Carta …», «ore …», «del …»), after «Creditore», «Benef.» and «Ord.». Rules written without real Webank movements: to be corrected at the first download.
- **Errors in the Banks screen:** in a window that stays open until closed, with selectable text and «Copy», and in the terminal (`debugPrint`, without keys or tokens). The download summary too, if an account had problems. Outcome messages stay short.
- **Code:** `lib/core/movimenti_banca.dart`, `lib/banche/enable_banking.dart`, `lib/banche/portachiavi.dart`, `lib/ui/banche/schermata_banche.dart`.
- **Stable movement id (decided on 22, done on 23 December 2026).** `transaction_id` can change between downloads (BANKS), so it is not a stable id. The id is `entry_reference`, otherwise the hash of date, amount and description with a counter; the fallback to `transaction_id` is gone. Transition: `MovimentoBanca` also carries the `transaction_id` (`idTransazione`), and a movement whose `transaction_id` is already saved as `id_esterno` (in the history too) counts as already downloaded. Known risk: a device with the old version, facing a movement saved with the hash, downloads it again and creates a duplicate; all devices must be updated before downloading.
- **Payee chosen by hand (decided on 22, done on 23 December 2026).** `_accorciaBeneficiari` is removed, without changing the schema or migrating: it rewrote «Bar presso Stazione» as «Stazione» at every download, because it cannot tell a name written by hand from a long one from the bank. New movements already arrive shortened (`pulisciBeneficiario`); only those downloaded before shortening existed and never downloaded again stay as they were (small problem, not worth a migration).

## 42. Banks: device, return page, N26 and HYPE (30 November 2026)

- **Connection per device:** Application ID and `.pem` key are only in the device keychain, never in the budget or on Dropbox: import them again on another device. Sessions are in the keychain and, with the option "Share the session between my devices" (entry 74), also in the shared folder; without the option use "Renew" on another device.
- **Public repository `bashbbq.github.io`:** hosts the return page `/duckysaving/callback`, static, which shows `code` and `state` without sending or saving them; since 30 November 2026 also `duckysaving/versione.json` and the public releases with the files to download (entry 30). Nothing else goes in that repository.
- **N26 and HYPE:** the first attempts gave 0 accounts with the session `AUTHORIZED`; on 30 November, after fixing the consent, they work like ING and Webank. Payees taken from `creditor`/`debtor` or the description, as for other banks; specific shortening rules only if needed after the first real downloads.
- **Android:** connection not supported until 18 December 2026; enabled for trial since then (entry 75).

## 43. Banks: off-budget accounts and «To match» (30 November 2026)

- **Off-budget accounts can be linked:** in the account choice when connecting and in «Change app account…» (⋮ menu of the linked account) all open accounts appear, off-budget ones with «(off budget)». Changing account, already downloaded transactions stay where they are and the next download asks for the start date again.
- **Off-budget movements:** without a category (rules do not apply), outside «To categorise», no effect on Assigned/Available. Matching with hand-typed expenses, «To match» and «Find duplicates» work as for other accounts.
- **Transfer between a budget and an off-budget account:** becomes a transfer like the others; the budget half keeps the category (counts as expense or income, the point on off-budget transfers) and, if it has none, goes to «To categorise». Between two budget or two off-budget accounts, neither half has a category.
- **«To match»:** each entry shows the bank movement (date, payee, amount, account, bank text) and below the candidate expenses (date, payee, category, note, amount, days of difference), each with «Match this one»; «New transaction» adds it as is. The candidate with a word in common with the bank text is highlighted as «Most likely», then the closest by date.

## 45. History of downloaded movements (1 December 2026)

- **Table `storico_banca`** (schema 13): one row per downloaded movement (account + bank id), with bank, date, amount, payee, bank text, outcome and linked transaction. It has no constraints towards accounts and transactions: a transaction deleted after download appears as «Deleted transaction».
- **Outcomes:** matched to a hand entry, matched to a recurrence (the transaction has `ricorrenzaId`), new transaction, to match, ignored. Updated at download, in «To match» and in «Find duplicates».
- **Ignore:** in «To match» leaves the movement out of the register; it does not come back with later downloads. From history it can be restored (back to «To match», or new if there are no candidates).
- **What is in history does not come back (11 December 2026):** even a deleted transaction or one moved to another account is not recreated by later downloads; if needed, type it again by hand.
- **Euro only (11 December 2026):** movements in another currency are not imported and the download says so.
- **Migration:** movements already in the register become «Already in the register» (unknown whether new or matched), or «matched to a recurrence» if the transaction comes from one; pending ones stay «to match».

## 44. Shared folders with the budget name (30 November 2026)

- **Name:** a shared budget's subfolder becomes `<id>_<name>` (e.g. `1111aaaa-…_general_test`): lowercase, accents removed, every other character as `_`, at most 40 characters; without useful characters only the id remains. Code in `lib/dati/cartelle_budget.dart`.
- **The id remains the identifier:** the folder is found by the UUID prefix, never by name. If there are two folders for the same id, the one with `budget.json` wins, then the one with the name.
- **Rename only with all devices updated:** each device writes `"cartelle": 1` in its `<device>.json`; the folder is renamed only if all `<device>.json` have it. An old app would look for the folder with only the id, recreate it and the budget would split. An old device never updated keeps the folder with only the id.
- **When:** at the end of each write to the folder; renaming the budget also renames the folder. The rename is a single operation (rename on disk, `move_v2` on Dropbox), without overwriting: if it fails (file in use on Windows, network) it retries next round. A device writing into the old folder during the rename rewrites its log next round (size differs from expected).
- **Protected budgets:** the folder keeps only the id, because the name would end up in clear.
- **Left out:** local files (`duckysaving-<id>.sqlite`, `backup/…`) are not renamed: they are files open by the app and the name is already in the index.

## 46. Bank movements: wording in note and reconciled (1 December 2026)

- **Reconciled:** a transaction linked to a bank movement (new, matched at download, in «To match» or with «Find duplicates») is reconciled: the bank confirms amount and date. Consistent with «Simple reconciliation»: reconciled means it matches the bank. Unmatched hand expenses stay to be reconciled.
- **Wording in note:** for new ones the bank text goes into the note (as before). For matched ones the hand-written note stays and the bank description (or, if missing, its payee) is appended after « · »; not added if already in the note or equal to the payee (`notaConDicitura`).
- **Migration (schema 14):** transactions with a bank id become reconciled; those matched in history receive the wording in the note with the same rules.

## 47. Remembered window on desktop (1 December 2026)

- **In the runners' native code**, without packages: `window_manager` 0.7 compiles a C++ library also for Android, too much for this feature.
- **Linux:** `~/.config/duckysaving/finestra.ini` (size, full screen, position). On Wayland the compositor decides the position: only size and full screen are remembered. Saved when the window closes.
- **Windows:** `WINDOWPLACEMENT` in the registry, `HKCU\Software\DuckySaving\Finestra`, saved on close.
- **Disconnected screen:** if the saved point does not fall on a connected screen, the window opens where the system puts it, with the saved size (Linux) or default (Windows).

## 48. Paused recurrences and categories to hide (1 December 2026)

- **Pause:** column `ricorrenze.in_pausa` (schema 15). A paused recurrence prepares no due items and does not count in «Expected until the end of the month» nor in «Fill the budget» with recurrences. On resuming, occurrences before today are skipped (they do not enter the register); today's does.
- **Hiding a category:** only active recurrences block it (neither paused nor finished). The notice says «There are N active recurrences» and «See recurrences» opens the category's list.
- **Recurrence name:** there is no dedicated field; the name is the title already used (payee, or «Transfer to …»). Search looks at title, payee, category and note.
- **Monthly total:** sum of active ones converted to monthly in integer cents (yearly €120 = €10, weekly × 52 / 12, every two years / 24), rounded to the cent; income reduces it.

## 49. Schema migrations (1 December 2026)

- **Historical schemas:** `test/dati/schemi/vN.sql` is the real schema of each version (tables and indexes, without undo). At each new version add `vN.sql` with the schema of a new database and raise `versioneCorrente` in `test/dati/migrazioni_test.dart`; the test reminds you.
- **The test:** from each version, with account, group, category, assignment, transactions and recurrence, one reaches the current one with data intact and columns, keys and defaults equal to a new database.
- **Repeatable:** each step must be redoable (interrupted migration). Columns only with the `aggiungi` function of `onUpgrade`, which adds them if missing; tables with `createTable` (already `IF NOT EXISTS`).

## 50. Manual bank download only (2 December 2026)

- No automatic download when the app opens: some banks allow only few operations a day. The manual button remains.

## 51. Performance, sorting and banks button (2 December 2026)

- **Lazy register:** transaction lists (phone and desktop) and expense details build only visible rows.
- **`Osserva`:** groups close changes (80 ms wait, at most 1 s) into one reload.
- **Indexes and SQL (schema 16):** indexes on transactions and assignments; calendar and category expenses filter in SQL, payees are counted with `GROUP BY`. Measurement: `test/prestazioni/benchmark_test.dart`.
- **Sorting of details:** «Date» or «Amount» with the shared header `ordine_spese.dart`; a second tap reverses, «Amount» starts from the highest expense.
- **Banks button:** one tap updates all banks (`AggiornatoreBanche`, shared with the Banks screen), only with linked banks; still manual (entry 50).

## 52. Rename and delete groups (3 December 2026)

**Choice:** in Budget the group menu (⋮) has «Rename group» (non-empty name, `rinominaGruppo`) and «Delete group» (`eliminaGruppo`). If the group has movements, a visible category of another group is chosen: transactions, recurrences and payee rules move to it, assignments are added month by month to existing ones. All in one database transaction, amounts in cents; then categories and group are deleted. A group without movements is deleted without destination. Pending due items follow the recurrence.

**Reason:** foreign keys have no ON DELETE, so without moving there would be orphan references. «To be assigned» is not a category (expenses without a category would be ambiguous), so the destination is always a category. Single categories are not deleted (they are hidden, entry 48).

## 53. Recurrences and already downloaded movements (3 December 2026)

When a recurrence creates a transaction (automatic or confirmed), it looks on the account for a transaction already downloaded from the bank, not linked to recurrences or transfers, with the same amount in cents and date within 5 days (same rule as `confrontaMovimenti`, `scaricataPerRicorrenza`). If found it links it to the recurrence (`ricorrenzaId`; recurrence category only if missing) and creates no row. Does not apply to zero amounts. Movements in "To match" are left out.

**Transfers and early movements (24 December 2026):**

- A recurring transfer links to the bank transfer already arrived if its two halves are joined in a transfer on the same two accounts, with the same amount. Not with only one half downloaded: it could be any expense of the same amount. If a duplicate comes from that, "Find duplicates" finds it.
- Linking does not wait for the due date: after the download and when the app opens, `legaRicorrentiArrivate` looks at the occurrences to confirm and those of the next 5 days. If the movement is already there, the occurrence is done: it leaves the list or the series moves to the next one, and in "Downloaded transactions" the outcome becomes "Matched to recurring". Before, until the due date, the forecast (entry 81) counted the same expense twice.

## 54. Uncategorised expenses highlighted (3 December 2026)

**Choice:** in the «How you get to To be assigned» box expenses without a category are on their own row, «Expenses without category (N)» with the negative amount, in dark orange with warning icon; «Income of <month>» shows only income. Tapping the row opens the register of all accounts with the filter «No category · <month>» (uncategorised expenses counting in that month, transfers excluded). The filter is a chip in the register (`soloSenzaCategoria` in `StatoApp`), can be turned off; in the register uncategorised expenses have a warning icon and orange text in table and list, with spoken label «Uncategorised expense».

**Reason:** `entrateMese` is the signed sum of movements without a category, so it became negative and incomprehensible. The To be assigned calculation does not change: `entrateSole + usciteSenzaCategoria = entrateMese`.

**Simplifications:** the filter concerns only expenses (income without a category is the normal «To be assigned»); there is no general category filter; the filter stays while the app is open.

## 55. Android release signing and backup (4 December 2026)

- **Signing:** without `android/key.properties` the release build fails; `-PaccettaFirmaDebug=true` is only for tests. The APK is checked with `apksigner` before uploading (`RELEASE.md`).
- **Automatic backup:** the Dropbox connection, secrets and (in cloud backup) budgets are excluded. In a direct transfer to a new phone (Android 12+) budgets are copied; up to Android 11 the rules are single, so budgets are not copied. To recover them: sync or export.

## 56. Dropbox token and .xlsx file limits (4 December 2026)

- **Token:** in the keychain (`ArchivioDropbox`); if it does not respond, in `dropbox.json` with 600 permissions (on Windows the user folder permissions). The old file is moved at first read and deleted only after reading the value back from the keychain.
- **.xlsx:** at most 100 MB file, 200 MB uncompressed, 2000 entries (`LimitiXlsx`), checked on the archive index before opening and again while reading.

## 57. Deletion from the shared folder and migration 13 history (4 December 2026)

- **Deletion:** unchecked option in the confirmation, only if the budget is shared. Folder first, then device: if the folder does not respond the budget stays. A `budget.json` without data (`sostituito` and `eliminato`) stays in the subfolder: removing everything, other devices would recreate it from their copy. The mark is written first, so an interruption completes by repeating. Previous app versions stop with the replaced-budget message.
- **On other devices (8 December 2026):** the local copy stays; the notice in Budget and Sync has «Delete from this device», with confirmation. Another budget opens (preferably without password) or, if it was the only one, a new empty one.
- **Protected budgets:** not open, it is unknown whether shared: the option is always there and asks for the password.
- **Migration 13:** the rebuilt history has a derived id (UUID v5) from account and bank id and skips movements already present. The table is not emptied: it would also hold outcomes written by the app, which cannot be rebuilt.

## 58. Budget on the phone: name and available (5 December 2026)

- **Choice:** in Budget on Android tapping the category name opens its expenses of the month (`mostraSpeseCategoria`); tapping available opens the category edit (`mostraAzioniCategoria`). Before, the whole row opened editing, and spent was not visible from the phone. Nothing changes on desktop.

## 59. Protected screen and auto lock (5 December 2026)

- **Only for password budgets, Android only.** No switch: turns on by itself with the password.
- **Protected screen:** `FLAG_SECURE` on `MainActivity` (channel `io.github.bashbbq.duckysaving/schermo`, service `SchermoProtetto` with a fake version for tests). Active while a protected budget is open; removed when switching to one without password, removing the password or closing the app. Recent-apps preview and screenshots stay black.
- **Auto lock:** if the app stays in the background 5 minutes or more (`attesaBlocco`), on return to the foreground the password is asked again in a window covering everything that cannot be dismissed. The budget does not close: underneath it stays as is. The value is fixed, there is no setting. Budgets without password do not change.

## 60. Transactions split across categories (5 December 2026)

- **Data:** table `parti_transazione` (transaction, category, amount in cents, note), schema 17. A transaction is split if it has parts: null category, at least two parts, none zero, same sign as total, sum equal to total. Transfers, opening balances and off-budget accounts are not split; a split does not apply to "next month". Positive parts (refunds) go into their categories, not into "To be assigned".
- **Single reading:** Budget, Report, trend, payees, calendar, category lists and exports read categories from `importiPerCategoria` (`ripartisci` in `core/budget.dart`). The null category of a split is never "To be assigned" or "No category". If parts do not add up (concurrent changes), the difference stays without category, so accounts total = availables + "To be assigned".
- **Register:** a split transaction stays one row, with category «Split: …»; filtering by category only its share counts (`RigaRegistro.importo`). Exports have one row per part.
- **Editing:** the split remains if amount and category do not change; changing the amount requires new parts; giving a category or making it a transfer removes it. Parts are deleted with the transaction (cascading foreign key, check deferred for Undo).
- **Sync:** triggers cover the new table even with sync off; parts of a transaction deleted elsewhere are removed; after upgrading to schema 17 the parts the previous version skipped are re-read; summaries written with an older schema are not used.
- **Limit:** phases 2 (form, register, Undo) and 3 (split from «Downloaded movements», sum check after sync) are released together.

## 61. Split transactions interface (5 December 2026)

- **Form:** parts with unsigned amounts (the type applies, expense or income); to save the sum must equal the total; a split has no «Repeat». A part's note is kept but not edited.
- **Splits that do not add up:** no automatic repair (there is no way to know which parts are right). `divisioniDaControllare` computes them from the database and Budget and Transactions show a warning with the list; fix them by reopening.
- **Banks:** from «Downloaded movements» you split the linked transaction; movement and match do not change. Movements still «To match» are split after choosing.

## 62. Android: Banks in «More» and «No category» filter (5 December 2026)

- **Banks:** the «Banks» entry in «More» did not appear on Android; it does since 18 December 2026 (entry 75).
- **«No category» filter in «Downloaded movements»:** same rule as entry 54, for expenses linked to a transaction without a category; transfers stay excluded. The filter does not change the figures.

## 63. Bank balance comparison (6 December 2026)

- **Balance:** after the download `GET /accounts/{uid}/balances` is read (booked or available) and compared with the balance of the linked account in DuckySaving, in cents (`lib/core/saldo_banca.dart`).
- **Where it stays:** the bank balance is in the device keychain; it does not enter budget or sync.
- **Difference:** shown in «Banks» without fixing anything automatically.
- **Booked and available:** if the booked balance does not match but the available does (committed savings, as in HYPE), the available is compared and the text says so.
- **N26:** does not provide the balance through Enable Banking: no comparison.
- **Pending charge (7 December 2026):** account transactions not linked to the bank or reconciled, from the last 15 days or future, that explain the difference are shown as «Pending charge» (or «credit») in blue, not as a warning; any rest stays «Difference».
- **Savings pots (9 December 2026):** if at the bank a savings pot sits within the same account (HYPE and «Bombardini 2027»), in DuckySaving it is a separate account and the comparison marked its figure as a difference. Menu of the linked account → «Savings pot accounts…»: flag the app accounts to add. The comparison uses linked account + flagged ones and says so («Including pots: …»). The choice is in the device keychain (like balances), without changing the database: set it on each PC.
- **Colours (7 December 2026):** green if balances match, blue for what is pending; red for expired or expiring consent, missing key and «Problem with the bank».

## 64. Data arriving on opening (7 December 2026)

- **Cause of old amounts:** the local budget showed at once, while the first sync round (after the day's backup) arrived later.
- **On opening**, only for synced budgets, Budget shows grey rows without amounts (and the sidebar a spinner instead of balances) until the round ends.
- **10-second limit:** then the saved data is shown with a warning, because the app must work without network. If the round fails, the warning says it is the device's data.
- **Return to foreground:** on the phone amounts stay visible, with a thin progress bar, not to interrupt use.

## 65. New year from this budget (8 December 2026)

- **Where:** menu of the open budget in «My budgets». Creates a new budget and opens it on the starting month; the old one does not change.
- **Start:** a chosen month (by default January of the following year). **Model month:** optional; by default none, so only carry-over goes and «To be assigned» stays that of the old budget (a model also commits the salary not yet received).
- **Copied:** open accounts, groups, categories (hidden too), goals neither expired nor reached, recurrences still active from the start (paused ones included) and payee rules. **Not:** transactions, due items to confirm, linked banks, sharing.
- **Balances:** opening balance (entry 16) dated at the start, equal to transactions up to the day before.
- **Assigned:** only in the starting month, as in the model month; not in later months, because you assign the money you have. Hidden categories do not receive the model amount.
- **Carry-over** (on by default): accumulated available is added to the starting month's assigned. So «Same as last month» in the following month would also copy the carry-over.
- **Password:** a protected budget gives a protected budget with the same password.

## 66. Shared budget already on the device (8 December 2026)

- **«Open a shared budget»** creates no copies: if the device already has a budget with the same sync id, it opens that one (turning sync back on in the chosen folder, if off). Among several copies the open one wins.
- **Subfolder name:** the shared one (in `budget.json`), not the local budget name, which may be «Home (2)».

## 67. Deleted folder: duplicates and re-sharing (8 December 2026)

- If another budget on the device uses the same shared folder, deleting does not offer «Also delete from the shared folder». Protected budgets not open cannot be checked.
- The notice of a budget deleted elsewhere has «Share again»: it restarts with a new id and all local data.

## 68. Browsing Dropbox folders (8 December 2026)

- **Where:** «Browse Dropbox» next to the path field, in Sync and in «Open a shared budget» (Android). The path can always be typed by hand.
- **Highlight:** a folder is marked if it has subfolders named like a budget id (also the placeholder of a deleted budget). The first 60 in the list are checked one at a time, one level down only.
- **Permissions:** the default Dropbox app has "Full Dropbox" access (entry 37), so everything is visible. With your own "App folder" key only the app's folder would be visible, which computers keep in `Dropbox/Apps/<app name>`.

## 69. Starting money in the Report (8 December 2026)

- **Net worth:** opening balances (entry 16) are not a change. Those of the period's first month are in «at the start of …»; those of accounts added in later months have a separate number, «opening balances of added accounts».
- **Where the money goes, Assigned:** the comparison is with income plus money already available, so the remainder is Budget's «To be assigned» in the last month of the period. If money already available is zero, the screen is the usual one.
- **Unchanged:** Spent (still compared with income only), reports with a filter (available money cannot be split by account, category or payee), Payees, Trend and Income and expenses (already exclude opening balances).

## 70. «Transactions» shows all accounts (9 December 2026)

- **Choice:** the «Transactions» button opens the register of all accounts for the chosen month (`registroPerMese` in `StatoApp`), with «Filter by account» menu and «All months». A single account stays reachable from the sidebar and Accounts.
- **Phone:** the account filter exists only in the all-accounts register (from Accounts, «Total»).

## 71. Movements pending at the bank (9 December 2026)

- **Choice:** `PDNG` and `HOLD` movements are not imported (amount and identifier can change), but «Banks» lists them under the account as «Pending at the bank» with amount and name. HYPE sends them without date.
- **Where they are:** only on the device (keychain), like balances; updated at each successful download.

## 72. Recurrence with amount taken from the bank (14 December 2026)

- **Choice:** column `importo_da_banca` on recurrences (schema 19, `v19.sql`), valid only with variable amount (zero) and not for transfers. «Amount = the bank's» switch in the form, under «Variable amount»; in the list «amount from the bank».
- **Generation:** it never enters on its own nor as a zero reminder (regardless of «Insert automatically»): the occurrence is a due item to confirm. If an already downloaded movement (same account, same sign, without recurrence, within 5 days of the due date, the closest) exists, the transaction links to the recurrence and keeps its amount.
- **Download:** a «new» movement with the same account and sign within 5 days of a pending due item, or of the next one not yet prepared (which is prepared then), becomes the recurrence's transaction: bank amount, date and text, recurrence category and note, reconciled; outcome «Matched to a recurrence», no «New transaction without category». Matches to hand transactions and doubtful ones take precedence.
- **Known limit:** only account, sign and date are checked; for a variable expense another payment near the due date could be chosen instead of the bill.
- **Sync:** the field travels like any column (entry 47); apps not updated ignore it and treat the recurrence as variable to confirm.

## 73. Selectable appearances (16 December 2026)

- **Choice:** four appearances (Classic, the default, Duckling, Night, Mist) with their own style, navigation and layout of Budget and Transactions; features and data are identical, Classic stays as it was. The guide and README show only Classic.
- **How:** each appearance is a `Palette` in `lib/ui/tema.dart`, with colours named by role; the screens read `Colori.x`. On a change everything is rebuilt and repainted, without losing state. The choice is in `aspetto.json`, outside the budgets.
- **Layout:** decided by `Palette.disposizione` (`classica`, `alta` = Mist, `icone` = Night, `carte` = Duckling). Night's panels apply only with a single month on screen.
- **Rule:** no hand-written colours in the screens; a new colour is a role in `Palette`, with its pair in `test/ui/aspetto_test.dart`.

## Custom return address (17 December 2026)

- **Why:** anyone hosting their own return page does not depend on the project's site.
- **How:** `SegretiBanca.indirizzoRitorno()` (keychain, never in the budget or sync); default `indirizzoRitorno`; https only; `avviaAutorizzazione(redirect:)` uses it in `POST /auth`. Page template: `docs/modello-callback/callback.html`. Bank sessions and sync unchanged.

## 74. Bank session shared between devices (17 December 2026)

- **Why:** a new consent (N26, HYPE, Webank…) on one device invalidates the others'.
- **Option "Share the session between my devices"** in "Banks": off by default, per budget (applies to all its devices); needs sync with a folder. Turning it on shows a warning and needs an explicit "I understand"; it can be turned off at any time, after a confirmation, and deletes every `.banca` file and the marker. Warning in the confirmation: turning it off deletes the files, but Dropbox may keep earlier versions for a while; if the folder was exposed, revoke the consent at the bank.
- **Where:** in the budget folder, `condivisione.banca` (marker) and one `<device>.banca` per device, written only by that device (no conflicts). Per account (`identification_hash`): `sessione`, `uid`, `banca`, `scadenza`, `creata`. Not in the database or backups.
- **Encryption:** budget with password, file encrypted with the data key (`CartellaCifrata`). Budget without password: file in **plain text**, with a harsher warning and the confirmation "I understand: the session will be written in plain text". Changing the budget's protection creates a new budget in the folder and retires the old files: the option must be turned on again by hand.
- **Which session:** per account the most recent non-expired `creata` wins; if newer than the keychain one it is copied there (`SessioneCondivisa.adotta`, before each download). Linking and renewing publish theirs at once; disconnecting removes the account from the device's own file.
- **REVOKED_SESSION:** the folder is read again and, if a newer session is there, one retry; only if missing or failing again "Renew" is proposed.
- **Limits:** a folder error never blocks banks (offline the local session is used). Application ID and `.pem` key stay only in the keychain. Code: `lib/banche/sessione_condivisa.dart`.

## 75. Banks on Android, on trial (18 December 2026)

- **Choice:** the Android blocks on "Banks" in "More", on the update button and on the consent notice were removed. Entries 42 and 62 stay for the record.
- **How it works:** same flow as desktop: credentials in the Keystore (`flutter_secure_storage`), `.pem` chosen with the file picker, linking in the browser and code pasted from the return page. No new permissions.
- **Status:** not tried on a real phone; the test APK goes through the owner before merging into `main`.

## 76. Dates as calendar days, schema 20 (18 December 2026)

- **Why:** dates were saved as midnight with the device's time zone (`2027-01-01T00:00:00.000 +01:00`); read in a zone further west they slipped to the previous day, month or year (point 2 of `AUDIT.md`).
- **Days:** day columns are `YYYY-MM-DD` text, with no time or zone: `transazioni.data`, `ricorrenze.inizio` and `fine`, `scadenze_in_attesa.data`, `movimenti_da_abbinare.data`, `storico_banca.data`, `collegamenti_banca.data_inizio`. `ConvertitoreGiorno` (`lib/dati/giorno.dart`) writes the day and reads the first 10 characters, so it also accepts the old format; it returns a local `DateTime(y, m, d)`. Single list: `DatabaseDuckySaving.colonneGiorno`.
- **Instants unchanged:** `conti.chiuso_il`, `collegamenti_banca.scadenza_consenso` and `ultimo_scarico`, `storico_banca.scaricato_il` stay dates with time and zone.
- **Comparisons:** they are on text, only `>=` from the first day (`dalGiorno`) and `<` from the day after the last (`primaDelGiorno`): this way old rows too, which have the time after the day, fall on the right side. No `<=`, `=` or SQLite date functions on day columns. In Dart days are counted with `DateTime(y, m, d ± n)`, not with `Duration`.
- **Migration 20:** `UPDATE … SET c = substr(c, 1, 10) WHERE length(c) > 10` on every day column, in one transaction, with the sync triggers stopped (`applica` in `sinc_info`, like `_applica`): each device converts on its own and nothing enters `sinc_registro`. It can be repeated. Before that, a copy of the file in `backup/<file>/prima-dello-schema-20.sqlite`, verified (`quick_check`, version, rows) before touching the data; if the check fails the migration stops and the database stays at version 19. A protected budget migrates after unlocking and the copy stays encrypted with the same key.
- **Sync:** the triggers write `YYYY-MM-DD`. Rows in the old format (logs and summaries from before schema 20, devices not updated) are normalised to the first 10 characters in `_applicaUna`: whole row, change to one field and changes reapplied after the `INSERT`. The log keeps the text as it arrived. `_schemaMinimoRiassunto` stays 17.
- **Devices not updated:** they read `2027-01-01` as midnight UTC, with no errors and with the same day; outside the Italian time zone they can still be wrong as before. All of them must be updated.
- **Tests:** `test/dati/date_giorni_test.dart`, `migrazione_giorni_test.dart`, `sincronizzazione_giorni_test.dart`, to be run with `TZ=America/New_York` and `TZ=Asia/Tokyo` too.

## 77. A budget from a newer version does not open (18 December 2026)

- **Why:** Drift calls `onUpgrade` also when the file's `user_version` is higher than `schemaVersion`, and writes the new `user_version` (the old one) after the migration: an old version of the app opened a newer version's file and took it back. With schema 20 the risk is real (day columns, entry 76).
- **Where:** in the `onUpgrade` of `DatabaseDuckySaving` (`if (da > a) throw BudgetDaVersionePiuNuova(da, a)`). Tested: Drift writes `user_version` only after `beforeOpen`, so the exception leaves the file identical (same hash, test in `test/dati/versione_piu_nuova_test.dart`; without the line the tests fail). Chosen instead of the `setup` of `NativeDatabase` because it applies to every opening (tests and working copies too) without repeating it, and works the same with the key: with the wrong key SQLite fails first (`file is not a database`), with the right one the version is read.
- **Error:** `BudgetDaVersionePiuNuova(versioneDelFile, versioneDelProgramma)`; the text is `budgetDaVersionePiuNuova` in `app_it.arb` and `app_en.arb`, translated with `testo(l)`. Opening it anyway is not offered.
- **Real opening:** `ArchivioBudget.apriConChiave` does a read at once (`SELECT 1`) and closes the database if it fails: before, Drift opened the file only at the first read, and a budget that did not open gave a screen full of read errors.
- **Places:** startup (`main.dart`: if the last budget does not open, `SbloccoAvvio` shows the error and lets you choose another budget, for any error, not only the version); unlocking at startup with the right password (version error, not "wrong password"); "My budgets" (the previous budget stays open, error at the bottom of the list); "Open a backup" (no budget created, backup file intact); restoring a copy (the safety copy just made is removed, nothing changes); deleting the open budget (skips budgets that are too new). A shared budget is downloaded into a new file, so it cannot be newer; if the linked local budget is the one that is too new, `riprendiCondiviso` skips it like any budget that does not open.
- **Limit:** it protects from future versions; 0.1.28 and earlier do not have the check.

## 78. The log on Dropbox grows forever (19 December 2026; B and then A on 23 December)

**Owner's choice: A as well, done on 23 December 2026.** The log is in segments:

- **Names:** the first is still `<device>.jsonl`; past 256 KB (`RegistroSinc.sogliaSegmento`, about 550 changes) the next is `<device>.<n>.jsonl`, where n is the number of the last change in the files before it. Closed files never change again. A log that is already long is closed at the first change after the update: no conversion.
- **The writer** keeps the segments' starting points in `sinc_info.segmenti`. The new file is written before it is recorded: if the app stops in between, the next round rewrites it with the same name. A closed segment missing from the folder is rewritten at the first change; one that is closed but altered goes unnoticed.
- **The reader** keeps one number per file in `sinc_letti`, so a segment that arrives late is still read; closed segments already read are not downloaded again, not even after a restart. While one is missing the device does not write the summary, which would mark it as read.
- **Old versions** read the segments as other devices, losing nothing; after the update they carry on from where they were. Updating all devices is still advisable.
- **Measurement**, KB for one change in the worst case (segment almost full; on average about half): the writer goes from 826 to 240 at 1 year, from 4,063 to 240 at 5 years, from 8,118 to 241 at 10 years; the reader about 1.
- **Old segments are not deleted** after a summary: they no longer slow anything down, and a device left behind would miss changes.

**Before that, B:** `ConnessioneDropbox.scaricaCoda` asks with `Range` for the bytes after those already known, starting 1 KB earlier: if that KB does not match, or the response is not a valid 206 (200, 416), the whole file is used. Only for `.jsonl` files already read since the app was opened: the first read is still whole. In the measurement the reader goes from 8,118 KB to about 1 KB per change at 10 years. `Range` appears in Dropbox's documentation (a single range, 206 response) and in its Java SDK, and was **tried with a real Dropbox** on 23 December 2026: 206 with the tail only (about 1 KB out of 79), 416 if the file got shorter, `dropbox-api-result` present in the 206 too. If one day it did not work, the app downloads the whole file, with one extra request at most. On desktop with the local folder nothing changes.

Below, the analysis of 19 December (measurements from before A and B).

- **Problem:** Dropbox cannot append. `CartellaDropbox.aggiungi` re-uploads the whole file (`<device>.jsonl`) at every send, and the other devices download it whole again at every change of `rev` (`RegistroSinc.ricevi` → `leggi`). The file never gets shorter: `scriviRiassunto` only serves new devices.
- **Measurement** (`test/prestazioni/dropbox_registro_test.dart`, fake in-memory Dropbox counting bytes; 5 movements a day, one log record per movement, ~455 bytes each; kilobytes for **one** change made after N years of history):

  | Years | Movements | Log | Summary | A uploads | B downloads |
  |---|---|---|---|---|---|
  | 0 | 1 | 18 | 0 | 18 | 18 |
  | 1 | 1,826 | 826 | 0 | 826 | 826 |
  | 2 | 3,651 | 1,635 | 1,791 | 1,635 | 1,635 |
  | 5 | 9,126 | 4,063 | 4,448 | 4,063 | 4,063 |
  | 10 | 18,251 | 8,118 | 8,886 | 8,118 | 8,118 |

  The cost per change is linear in the history, and the writer pays as much as the reader. With 5 changes a day, after 5 years that is ~20 MB a day uploaded by the writer and ~20 MB downloaded by every other device; on a phone on mobile data it matters. It is an estimate on synthetic data: the real file depends on how many columns are changed (a field change weighs less than a whole row) and on real use.
- **The summary shortens nothing in this case:** it keeps the last change of every field, so for movements never edited it is as big as the log (8.9 MB against 8.1 MB at 10 years). It is rewritten every 2000 records and costs another whole upload. Just "write the summary and start again with a new file" is therefore useful only if the summary stays out of the round of every change (only new devices download it, as today).
- **Proposal A (recommended): log in segments.** Past a threshold (for example 500 records, ~230 KB) the device closes the segment and opens a new one `<device>.<k>.jsonl` (increasing k). Closed segments never change again: the others read them only once and remember them (`sinc_letti` with the number of the last record per device, already there). At every change only the open segment is uploaded and downloaded: at most ~230 KB, whatever the budget's age. The summary stays for new devices, and could allow old segments to be deleted (next step, to be decided separately).
- **Proposal B (intermediate step, no format change): reading in pieces.** The reader downloads only the new bytes (`Range` header of `files/download`, if Dropbox accepts it: **to be checked with a real test**) starting from the point already read, and downloads everything again if the size drops or the file is no longer an extension. The writer keeps uploading the whole file. It halves total traffic and does not touch the formats; the writer's upload stays linear.
- **Compatibility with 0.1.28 and earlier** (read in the 0.1.28 code: `ricevi` takes every file ending in `.jsonl` and gets the device from the **file name**, not from the rows):
  1. With A, the segments `<device>.<k>.jsonl` are different "devices" (`<device>.<k>`) for an old version: the rows are applied all the same (the merge is by time, not by device) and nothing breaks, but `sinc_registro` and `sinc_letti` fill up with pseudo-devices, and the summary's vector has odd keys. If instead the segments had a different extension, the old version would not see them and **would silently stop receiving**: to be avoided.
  2. A device that has read only the old file (the first, `<device>.jsonl`) and does not see the new segments (Dropbox not synced yet) stays behind until they arrive: same behaviour as today for a file on its way, it catches up at the next round. A newly linked device starts from the summary and then reads the segments from the vector.
  3. A device that goes back to an earlier version after writing segments re-reads its own segments as if they were another's (rows already known, applied again without harm, only a bigger `sinc_registro`).
  4. With B there is no compatibility problem: the format does not change.
- **Risks:** rotation interrupted halfway (segment k is closed but k+1 is not written yet: the new one must be written first, then appending to the old one stops); a closed segment changed by mistake (checked with the size already saved in `inviate_byte`); protected budgets (the encrypted names of the segment files go through `CartellaCifrata`, to be tried); `.riassunto` must not be broken. Tests are needed with two devices on a fake folder, with a simulated "old" device (today's code without segment reading).
- **Questions for the owner:** 1) do A, B, or first B and then A; 2) segment threshold; 3) accept the pseudo-devices on devices not updated, or wait until all are updated before using segments (as for schema 20); 4) whether old segments should be deleted after a summary.

## 79. Splitting `lib/dati/database.dart` (19 December 2026, done on 23 December)

**Done** (point 10 of `AUDIT.md`), a single move-only commit. Differences from the proposal: `migration` stays in the class (an extension cannot override), `database_migrazioni.dart` has only the schema 20 steps; private static members became private library functions; whoever calls the methods must import `database.dart` (seven files fixed). A new method goes in the extension of its section; a public static member in the class, called with `DatabaseDuckySaving.`. `sincronizzazione.dart` is not split.

Below, the proposal of 19 December.

- **As it was:** 4905 lines, 132 public methods in a single class `DatabaseDuckySaving` (lines 779–4880), after 355 lines of tables and 375 of types and data classes. All methods are already grouped by headings: migrations (791–1035), "Creation" (1035–1492, 457 lines), "Split transactions" (1492–2187, 695), "Recurring transactions" (2187–2916, 729), "Reads" (2916–3719, 803), "Banks" (3720–4880, 1160). 113 files import `database.dart`; 16 commits in the last 14 days touched it.
- **Proposal:** `part` + `extension` on the same type, so nothing changes for callers (`db.method()` stays the same) and private members (`_regoleBudget`, `_uuid`, …) stay visible because the library is a single one:
  1. `database.dart` keeps the class, the tables in `@DriftDatabase`, `schemaVersion`, `migration`, the shared private members and the `part` lines.
  2. `database_tabelle.dart` (the 13 `Table` classes and the enums): ~355 lines.
  3. `database_tipi.dart` (exceptions, `RigaRegistro`, `Dati*`, `SaldoConto`): ~375 lines.
  4. `database_migrazioni.dart`: ~245 lines.
  5. `database_scritture.dart` (creation and editing), `database_divise.dart`, `database_ricorrenti.dart`, `database_letture.dart`, `database_banche.dart`: each `part of 'database.dart'` with `extension … on DatabaseDuckySaving`.
- **Files touched:** 1 changed (`database.dart`, reduced to ~400 lines), 8 new, `database.g.dart` regenerated with `dart run build_runner build` (the tables do not change, but the file is versioned); the 113 files importing `database.dart` **do not change**. Tests: none to rewrite; the proof is a green `tool/verifica.sh` and the same list of members before and after (`flutter analyze` with the same number of symbols; `git diff --color-moved` on the move alone).
- **Limits:** a method of an `extension` cannot be overridden or called with `super` (today nobody does: to be checked with `grep`), and a method with the same name in two extensions is ambiguous (the compiler reports it). Drift must be tried: the generator has to read the tables from the `part` files.
- **Conflicts with open branches:** today there are no other open work branches besides this one; any branch touching `database.dart` after the move must be redone by hand on different files. So it is done in a window with no other work, with a single move-only commit, merged at once.
- **Questions for the owner:** 1) do it or leave it; 2) if yes, when (with no open branches); 3) whether to split `sincronizzazione.dart` (1,630 lines) too, with the same method.

## 80. Remaining performance points: what was done and what was not (23 December 2026)

Points left out of the reviews of 2 December (P4, P6, P7) and 4 December (I2). Measured in debug on the Linux PC, 19,200 movements (`test/prestazioni/benchmark_test.dart`).

- **P6, monthly snapshot of the Budget: not done, same result reached another way.** A saved snapshot can stay wrong after a change to a past month. Instead `budgetDeiMesi` lets SQL add up, per month, the expenses that have a category and reads one by one only the rows with other rules (no category, transfers, splits). Three months of budget: from 105 to 16 ms (target 60). A test on random data compares it with the previous calculation.
- **P4, pagination of the register: no.** With the lazy list (P1) the screen builds only the visible rows; reading all 19,200 movements takes 93 ms. Search and totals need all the rows anyway.
- **P7 and I2 (the same point: pruning the change log): no.** From 1,000 to 100,000 changes a write stays under 1 ms and the Budget does not change; an idle round goes from 3 to 6 ms. With the segments (entry 78) traffic no longer grows either. What remains is disk space (about 60 MB at 100,000 changes) and the first link of a device without a summary (13 s): little, against the risk of losing changes.

## 81. Balance forecast (24 December 2026)

- **What counts:** today's balance of the open accounts in the budget, plus transactions already in the register with a future date, items to confirm and future occurrences of recurring transactions that are not paused. No estimate of unscheduled expenses: it would be an invented number, and the screen says so. Off-budget and closed accounts are excluded.
- **Variable amount:** average of the last three times with an amount (`volteDaMediare`); with no previous times it does not count and the screen lists which. Counting it as zero would trigger the notice for anyone with a variable salary.
- **By day, not by month:** the balance is taken at the end of each day, so an account that drops below zero mid-month and then recovers is seen. Income and expenses of the same day are added together. An overdue item counts as if it were today.
- **Notice:** below zero means less than 0.00. Credit cards are in the total but do not trigger it. In the Budget the notice looks up to the end of next month and is silent for accounts already below zero today; closing it lasts until the next launch.
- **Where:** sixth tab of the Report, without month, period, filters or export, because it always starts from today. On the phone the notice opens the same view in its own screen.
- **Transactions counted:** tapping an account shows the transactions added up, with their origin (in the register, to confirm, recurring) and the balance after each; the day of the lowest point is highlighted. Without it an unexpected figure could not be checked.
- **Code:** calculation in `lib/core/previsione.dart`, reading in `previsioneSaldo` (`database_ricorrenti.dart`). No schema change.

## 82. Fingerprint unlock (24 December 2026)

- **Optional, per budget and per phone,** only Android 9 (API 28) and later. It is turned on by typing the password even with the budget open, so whoever finds the phone unlocked cannot add their own fingerprint.
- **How it works:** the data key (entry 38) is encrypted with AES-256-GCM using a Keystore key that requires the fingerprint at every use; `BiometricPrompt` unlocks that very `Cipher` (`CryptoObject`), so bypassing a "yes" in the interface is not enough. Before the fingerprint only `init` is called on the `Cipher`: `updateAAD` uses the key too and the Keystore refuses it. Only strong biometrics are accepted, not the phone's PIN. The result is in the "impronta" `SharedPreferences`, already excluded from backup.
- **It turns off** if the phone's fingerprints change, if the password is removed or the budget is deleted. On reading, the key is checked with the signature of the protection: if it belongs to another protection it is discarded and the password is asked. Changing the password does not turn it off, because the data key stays the same.
- **The password is always possible;** it is still needed to remove or change the password and to delete a protected budget from the shared folder.
- **`local_auth` rejected:** it only gives a yes or no, requires `FlutterFragmentActivity` and adds a dependency. The code is in `SbloccoImpronta.kt` and `lib/ui/impronta.dart`.

## 83. Notifications (24 December 2026)

- **What:** recurring transactions to confirm (one notification a day, with the names) and a bank consent, 7 days before it expires and on the day. At 9 in the morning. With the amount from the bank the notification comes 5 days after the due date, that is, only if the bank did not bring the transaction.
- **Android only, off by default,** per phone: switch in More. On computers the app cannot show anything when closed and, when open, it already has the notices in the Budget.
- **No background work:** a budget with a password cannot be read with the app closed. The app hands the phone the reminders of the next 60 days when it opens a budget, when it returns to the foreground and when it leaves it. If an item is confirmed elsewhere (another device), the notification can still arrive until the phone reopens the app.
- **Budgets with a password:** the texts give no names of recurring transactions or banks, because they can be read without opening the budget. Never amounts, in any case. The plan is in the `SharedPreferences` "notifiche", excluded from the backup.
- **Inexact alarm** (`setAndAllowWhileIdle`): it can be a few minutes late but does not ask for the exact alarm permission. It is set again after a restart, an app update and a change of time or time zone.
- **`flutter_local_notifications` rejected:** a few native lines are enough, with no extra dependency. Code in `Notifiche.kt`, `lib/ui/notifiche.dart` and `lib/core/promemoria.dart`.

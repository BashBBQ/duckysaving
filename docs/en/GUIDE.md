# DuckySaving user guide

A short guide to get started. The pictures use the made-up sample data of November 2026; they are regenerated with `GUIDA_LINGUA=en flutter test test_schermate/schermate_guida_test.dart`. The Italian guide is [GUIDA.md](../GUIDA.md).

The app speaks Italian and English. By default it follows the system language (Italian if the system is Italian, English otherwise); you can change it at the bottom of the sidebar (**Language**), or in **More** on the phone.

## What's new

1. **Sync with Dropbox** on Windows, Linux and Android: share a budget from **Sync**, open it on the other devices with **Open a shared budget**; on Android **Browse Dropbox** picks the folder. If another device deletes the budget from the folder, **Share again** puts it back. See [Syncing between devices](#syncing-between-devices).
2. **New year from this budget**, also with **No month (carry-over only)**: you start again with a clean budget, bringing along accounts, categories and what is available. See [Several budgets](#several-budgets).
3. **Banks** (ING, Webank, N26, HYPE; Windows, Linux and Android): transactions downloaded automatically and **consents to renew**, with the "To renew" notice. See [Banks](#banks).
4. **Password-protected budgets** and daily safety copies. See [Several budgets](#several-budgets).

## First steps

Three moves to get going with a budget of your own.

1. **Create the budget.** At first launch choose **Start from scratch**, then with **"+"** next to ACCOUNTS add your account (name, type and **opening balance**: what you have today).
2. **Assign the money.** The opening balance shows up in **To be assigned**, at the top of the Budget. Tap **Assign**, choose a category (rent, groceries…) and the amount; repeat until **To be assigned** reaches **zero**.
3. **Record an expense.** With **Add transaction** choose **Expense**, enter the amount, the payee and the category, then save. The category's **Available** goes down: what is left is what you can still spend.

To try it out safely, choose **Try with sample data** at first launch: made-up accounts and expenses.

## The method in two lines

DuckySaving follows **zero-based budgeting**: every euro you have in your accounts gets a job. You assign it to a category (rent, groceries, holidays…) until **"To be assigned" reaches zero**. When you spend, the expense reduces the available amount of its category; what is left stays there and carries over to the next month.

The rule that holds everything together:

> total of the accounts = available in the categories + "To be assigned"

You only assign money you already have: next month's salary is assigned when it arrives.

## Installing

Files are downloaded from the releases page (the **Download** button in the app, or <https://github.com/BashBBQ/bashbbq.github.io/releases>). No version is signed by a known publisher, so the systems show warnings: they are normal.

### Windows

The executable is not signed, so Windows may show the SmartScreen warning. The easiest way to avoid it:

1. Before extracting the zip (`duckysaving-<version>-windows-x64.zip`), right-click the file and choose **Properties**.
2. Tick **Unblock** and press **Apply**.
3. Extract the zip into a folder and run `duckysaving.exe`.

If the warning still appears ("Windows protected your PC"), press **More info** and then **Run anyway**.

### Linux

1. Download `duckysaving-<version>-linux-x64.tar.gz`.
2. Extract it into a folder, for example `tar -xzf duckysaving-<version>-linux-x64.tar.gz -C ~/DuckySaving`.
3. Run `./duckysaving` from the folder (if it doesn't start, `chmod +x duckysaving`).

There is no security warning; the app is not installed in the system, deleting the folder removes it.

### Android

1. Download `duckysaving-<version>-android.apk` on the phone.
2. Open it: Android asks you to **allow installing unknown apps** for the browser (or file manager) that downloaded it. Turn the permission on, go back and confirm **Install**.
3. If the **Play Protect** warning appears ("Unverified app" or "Block install"), tap **Details** and then **Install anyway**: the app is not on the Play Store.
4. When done, you can turn the permission off again for the browser in the settings.

Updates are not automatic: see [Updates](#updates).

## First launch

![The welcome screen](guide/benvenuto.png)

At first launch you choose between:

- **Start from scratch:** creates basic groups and categories; then you add your accounts.
- **Try with sample data:** made-up accounts and expenses, useful to look around.
- **Import from YNAB 4:** brings accounts, categories, transactions and assigned amounts from YNAB classic (see [Importing data](#importing-data)).

Your data stays on the device: the app works without a network.

## On desktop and on the phone

On **desktop** (Windows, Linux) the sidebar on the left has the sections (Budget, Reports, Transactions, Recurring, Sync, Banks, Import), the list of accounts with their balances and the Total. The right edge of the sidebar can be dragged to widen it; a double click brings it back.

On the **phone** (Android) the sections are in the bottom bar: Budget, Accounts, Reports and More. In More you find My budgets, Recurring transactions, Import, Sync and Language.

Where this guide says "right-click", on the phone use **long press**.

## Several budgets

Every budget has its own accounts, categories and transactions: for example the home one and one for a business. From **"My budgets"** (the budget name at the top of the sidebar, or More on the phone) you create a new one, open, rename or delete the ones you have. At launch the last one used reopens. Every day the app saves a copy of the budget (the last 14 are kept): from the budget menu, **Open a backup** reopens it as a new budget, without touching the current one. If the copy fails, a message shows the error (and says it clearly when the disk is full), which is also noted in the `errori.log` file in the app's data folder.

**New year from this budget** (menu of the open budget in "My budgets"): creates a clean budget to start over. Choose the name, the **starting month** (usually next January) and, if you want, a month to copy the assigned amounts from. By default it is "No month (carry-over only)": you assign when the salary arrives. Open accounts (with the balance as opening balance), categories, goals still to be reached and recurring transactions are copied; transactions are not. With **Carry over what is available** what has accumulated in the categories is added to the first month's assigned amount: for the following month, check the amounts before using "Same as last month". **Banks must be connected again** and sharing turned on again. It is best to create it with the accounts settled: if you later record more transactions in the old budget, fix the balances from "Edit account". The old budget stays as it is.

![The "New year from this budget" window](guide/nuovo_anno.png)

**Budget copies** (menu of the open budget, or More on the phone): **Save a copy now** before a big change; **Restore** brings the open budget back as it was in that copy, after saving a copy of how it is now. Copies stay until you delete them; if the budget is shared, the restore reaches the other devices like any change. Ctrl+Z does not undo a restore: you go back from the copy made before.

### Appearance

From the sidebar (More on the phone), **Appearance** changes the app's colours, navigation and the layout of Budget and Transactions. The choice applies to this device.

1. **Classic:** the default look.
2. **Duckling:** warm backgrounds, duckling yellow and a sidebar on the left.

   ![Duckling appearance](../immagini/aspetto_paperella.png)
3. **Night:** dark theme.

   ![Night appearance](../immagini/aspetto_notte.png)
4. **Mist:** light tones and green, with navigation along the top.

   ![Mist appearance](../immagini/aspetto_nebbia.png)

### Protecting a budget with a password

From the menu of the open budget, in "My budgets", **Protect with password** encrypts the budget: from then on it opens only by typing the password, at launch or when you switch to that budget. Each budget has its own password; the others stay as they are. The password must have at least 8 characters.

- **Change password** asks for the current one and the new one. The data does not change, and the new password reaches by itself the other devices sharing the budget.
- **Remove password** asks for the current one and makes the budget readable again. It needs free space equal to the size of the budget; if the app closes halfway, the budget reopens with the password and you can try again.
- **Backups:** those of a protected budget are encrypted with the same key and reopen with the budget's password. When you set or remove the password, the earlier backups and copies, including those saved by hand, are deleted and a new one is made right away.
- **Shared budget:** the files in the Dropbox folder are encrypted, the budget name too. When you set or remove the password of an already shared budget, the shared folder is rebuilt from scratch and the earlier files are deleted: on the other devices the budget must be reopened from **Open a shared budget** (which asks for the password), and meanwhile syncing there stops with a notice.
- **On the phone** (Android) a protected budget does not show a preview in recent apps nor in screenshots. If the app stays in the background for 5 minutes or more, the password is asked again on return.
- **Fingerprint** (Android 9 and later): in "My budgets", from the menu of the protected budget, **Unlock with fingerprint**; you turn it on by typing the password. From then on the app asks for the fingerprint at launch, when you switch to that budget and after the automatic lock; **Use the password** is always possible. It applies only to that phone and that budget. If you add or remove fingerprints on the phone it turns off: type the password and turn it on again. Still remember the password: the fingerprint does not replace it.

> **If you forget the password, the budget's data is lost.** It is not saved anywhere, not even in the app, and there is no way to recover or reset it. Choose one you will remember, or keep it in a password manager.

## Accounts

With the **"+"** button next to ACCOUNTS in the sidebar you create a **New account**: name, type (checking account, savings account, cash, credit card), **opening balance** and the date it applies to. The opening balance goes into "To be assigned" of that date's month; for a credit card with a debt, write it with a minus.

- **Off budget:** for investments, loans and credits. The balance is tracked, but the account does not count in the Total, the Budget and the Reports (except the Net worth tab).
- A **closed** account no longer appears among the accounts you can pick when editing a transaction (the one already used stays, if the transaction is on it); its history stays visible.
- To change an account's name, type or opening balance use **"Edit account"** in Transactions, or right-click the account in the sidebar.
- Tapping **Total** under the accounts opens the register of all accounts together. If off-budget accounts exist, below them there is also **Grand total**: the sum of all open accounts, on and off budget (closed ones are excluded).

## The Budget

![The Budget on desktop](guide/budget.png)

At the top is the month, with the arrows (fixed in place even with 2 or 3 months side by side) to move and the calendar to pick it. Groups are in bold; Spent turns red if it exceeds the month's assigned amount. Hidden categories open under the Budget. On desktop the column headers stay still while scrolling. Next to it, **"To be assigned"**: the money that came in and that you have not yet put into a category. Below, the categories divided into groups, with three columns:

- **Assigned:** how much you put in the category this month;
- **Spent:** the month's expenses (tapping the figure shows the transactions, most recent first; on the same date the last entered first; tapping an expense opens it for editing);
- **Available:** what is left, including what was left over from earlier months. Blue if positive, grey at zero, orange if you went over.

On the phone, tapping a category's name opens its expenses of the month; tapping the available amount opens the category's editing.

### Assigning

- The **"Assign"** button next to "To be assigned" asks for the category and the amount to add.
- Tapping a category opens its window: there you change the month's assigned amount. In the field, **Enter** does the calculation (`100 + 100` becomes 200.00; `+50` starts from the assigned amount) and a second Enter saves; without calculations Enter saves right away.
- The clock icon assigns **"Same as last month"** or the **"Average of the last 3 months"**, for one category, for a group or for all (with confirmation).
- **End-of-month reminder:** in the last 5 days of the current month a notice in the Budget says how much is left to assign and how many categories are negative; the **×** closes it for that month, on that device.
- **Menu on the assigned amount** (right-click the "Assigned" figure of a category or a group; on the phone long press on the available amount): **Same as spent**, **Same as last month**, **Average of the last 3 months**, **Reset**. For a category it applies at once, for a group it asks for confirmation. "Same as spent" is there only if something was spent in the month, and is also in the category's window.
- The wand icon, in the "To be assigned" box, is **"Fill the budget"**: it fills the month's assigned amount for all categories. Choose between: same as last month, equal to last month's spending, average spending of the last 3 months or of the last year, recurring expenses scheduled in the month, available to zero, reset everything. Before applying you see the preview (what changes and the new "To be assigned"); afterwards, **"Undo change"** brings everything back.
- **Ctrl+Z** undoes the last change in the whole app (in text fields it undoes typing; with a window open it does nothing).
- On desktop, with **"Months"** next to the title you see 2 or 3 months side by side, each with its own "To be assigned".

### The category window

![A category's window](guide/categoria.png)

Besides the assigned amount, here you choose:

- **If the category ends the month negative:** the overspending is subtracted from the next month's "To be assigned" (by default) or from the category's own available amount the month after. In the second case a small arrow appears next to the name and, on the left, next to Available.
- **Fixed expense:** rent, instalments, utilities; they stay out of the traffic-light colours in the Reports.
- **Savings goal:** a total to reach, with an optional deadline. The app tells you how much is needed each month and the Budget shows the progress bar.
- **Expenses (…):** the list of the month's transactions in that category.

### Categories and groups

- **"New category"** at the bottom of the Budget creates a category in an existing group or in a new group.
- Categories and groups are **reordered by dragging** (handle on the left on desktop, long press on the phone). A category left under another group moves to that group.

## Transactions

![An account's register](guide/transazioni.png)

Tapping an account in the sidebar opens its register, with the **reconciled** balance and the one **to reconcile**, the search (by payee, category, note or amount: "40" finds from 40.00 to 40.99 €, "12.5" from 12.50 to 12.59 €) and the transactions. On desktop you sort by tapping a column header (a second tap reverses the order); on the phone there is the "Sort" menu.

### Adding a transaction

![New transaction on the phone](guide/nuova_transazione_telefono.png)

With the **"Add transaction"** button choose **Expense**, **Income** or **Transfer**, then amount, payee, category, account, date and an optional note. For an expense the form shows the category's available amount before and after the expense.

- **Enter in the amount:** the first Enter does the calculation (`12.50 * 3` becomes 37.50), the second saves the transaction; without calculations Enter saves right away. In the note and the payee the first Enter confirms the text (in the payee it picks the highlighted suggestion, if any) and a second Enter, with no other changes, saves the transaction.
- **Without amount:** leaving the amount empty makes the transaction a reminder that does not count in the balances (in the register "Without amount").
- **Income:** as category choose **"To be assigned: this month"** or **"To be assigned: next month"**. With the second, the end-of-month salary goes into the following month's Budget; under the menu you read which month it counts in.
- **Transfer:** from one account to another. Between two budget accounts it is not an expense; to an off-budget account it counts as an expense.
- **Repeat:** turns the transaction into the first of a recurring series (see below). It is also in **"Edit transaction"**, for an expense already recorded (not for transfers, split transactions and those already part of a recurring one): choose the frequency and save.

### Splitting across categories

The button next to the **Category** menu splits the transaction: for each part choose a category and an amount (also with a calculation). Below you read the **remainder to assign**; **Add part** proposes the remainder and the arrow in an empty field puts it there. It saves only if the sum of the parts equals the total: if you change the total, fix the parts too. **Don't split** (or removing parts down to one) goes back to one category. In the register the row says **Split**, with the parts below. A bank transaction can also be split, from **Downloaded transactions**. If you edit the same split on two devices and the parts don't add up, a notice in Budget and Transactions opens the list to fix.

### Editing and deleting

Tap a register row to open **"Edit transaction"**. Right-clicking a row deletes it (a transfer disappears from both accounts).

### Reconciling

Reconciling is for checking that the register matches the account at the bank.

- A row's status icon marks it as **reconciled** when you find it in the bank statement.
- The **"Reconcile"** button asks whether the balance given by the bank is the one shown: if yes, all the account's transactions become reconciled. If not, first check those to reconcile.

## Recurring transactions

![Recurring transactions](guide/ricorrenti.png)

Salary, rent, subscriptions: in **Recurring** (on the phone in More) with **"New recurring"** you create an expense, income or transfer that repeats, from a single time to every day, week, month, up to every 2 years. Choose the first time and, if you want, an end date.

- **Enter automatically** (on by default): when due, the transaction goes into the register by itself, also the occurrences of the days the app was closed.
- Turned off, the transaction ends up **"To confirm"**: at the top of Recurring (next to the menu entry the number appears) you confirm it (correcting amount and date if needed), discard it or use "Confirm all". Until it is confirmed it does not count in the balances and the Budget; the Budget shows an "N recurring to confirm" notice that leads to Recurring.
- **Variable amount:** for utilities or a changing salary. The amount is entered at confirmation; if the recurring one enters by itself, it enters as a reminder without amount to complete.
- **Amount = the bank's:** with a variable amount, for salaries and bills linked to a bank. When due, no zero reminder is created: when the download brings a transaction of the same account and the same sign (income or expense) within 5 days of the due date, the transaction takes the bank's real amount and date, without duplicates, and in "Downloaded transactions" it shows as "Matched to recurring". If the bank doesn't bring the transaction, that occurrence stays among those to confirm. Note: only account, sign and date count, so for an expense the transaction closest to the due date might not be the right one; it is meant for income (salary) and for accounts with few payments.
- **If the bank comes first:** when the download brings a transaction of the same amount within 5 days of the due date, that occurrence is done and the recurring one moves to the next. It also applies to a transfer between two linked accounts, once both the outgoing and the incoming side have arrived.
- **Notifications** (Android only): turn them on in **More**. The phone tells you at 9 on the day a recurring transaction needs confirming, and 7 days before (and on the day) a bank consent expires. With a password-protected budget the text gives no names. Reminders are updated when you open the app and last 60 days.
- **Search:** the field at the top filters by name, payee, category and note.
- **Pause** (⋮ menu of the recurring one): while paused it does not enter the register and does not count in forecasts; with **Resume** it restarts from the next time, without catching up on those skipped. From the same menu, **Move to another category**.

## Importing data

![The Import section](guide/importa.png)

In the **Import** section (on the phone in More) there are two ways.

### From YNAB 4 (YNAB classic)

1. In YNAB 4 choose File > Export: it creates `Register.csv` (the transactions) and `Budget.csv` (the assigned amounts).
2. In DuckySaving tap **"Choose the files…"** and select the two files. Also add **`Budget.yfull`** (found in YNAB's budget folder) if you want the scheduled transactions: they become recurring.
3. Look at the summary and confirm.

Accounts (also off-budget ones), groups and categories, transactions, transfers and assigned amounts month by month are imported. If the open budget already has data you can import into a **new budget** or replace the existing data.

### From a spreadsheet

With **"From a spreadsheet"** you read an Excel file (`.xlsx`), a CSV (also the bank's statement) or the link of a **Google Sheets** spreadsheet shared with "Anyone with the link". Then:

1. choose the sheet and whether it contains **Transactions** or the **Budget plan**;
2. check the proposed columns (date, payee, amount, category…), whose names are recognised in Italian and in English;
3. look at the preview: new, already present and discarded rows.

Transactions already in the register are recognised and not duplicated. The budget plan (one row per category with the monthly amount, groups in a column) creates the missing categories and assigns the amounts in the chosen month.

**"Download the template to fill in"** saves an `.xlsx` with the Budget and Transactions sheets ready: fill it in and import it.

## Reports

![The Reports](guide/report.png)

The Report covers the period ending in the chosen month: **Single month**, **Three months**, **Six months**, **Year to date** or **Twelve months**. The tabs:

- **Where the money goes:** income, expenses and difference; the income bar divided by groups; the flow diagrams of income (towards groups and categories) and of expenses (from accounts to categories), with **Full screen** (on the phone rotated to portrait, with two-finger zoom) and **Share image** (phone) or **Save image** (desktop, PNG); the categories line by line: tapping a category shows its transactions for the period. The **Assigned/Spent** switch changes the measure. With Assigned, **spent in categories** is shown at the top too, to compare the two figures. With Assigned, without filters, money **already available** (left over from earlier months and opening balances) also counts and the rest is the Budget's "To be assigned".
- **Payees:** who the money goes to; tapping a payee shows the transactions.
- **Trend:** spending month by month in columns divided by group, with the average.
- **Income and expenses:** table month by month with average, total and net; groups open into categories.
- **Net worth:** the sum of all accounts at month end, also off budget. Opening balances are money that was already there: they don't count as a change.
- **Forecast** (picture below): how much will be in the budget accounts at month end and in the following months (three, six or twelve), counting only what is already scheduled: recurring transactions, items to confirm and transactions with a future date. Everyday expenses are not included, so the real balance will usually be lower. For each account you see the lowest point and when it gets there. A recurring transaction with a **variable amount** counts with the average of the last three times; with no previous times it does not count, and a note at the bottom says which. Month, period and filters are not used here: it always starts from today.
- **Where the figure comes from:** in the Forecast, tap an account to see each transaction counted (already in the register, to confirm or recurring) with the balance it leaves. The day of the lowest point is highlighted.
- **"Goes below zero" notice:** if an account drops below zero by the end of next month, the Budget says so with the day and the amount; tapping the notice opens the Forecast. Credit cards do not trigger the notice. The **×** hides it until the next launch.

![The Forecast](guide/previsione.png)

With the **Filters** bar at the top you choose accounts, categories and payees: they apply to all tabs.

The **Accounts**, **Categories** and **Payees** filters limit the Report to the chosen items; in categories and payees the **Search** field filters the list as you type (for categories also by group name).

The **Export to Excel** button (the down arrow next to the period; on the phone at the top right) saves an `.xlsx` file with three sheets: all transactions, the Budget of each month in the period and the Income and expenses table of the same period, with the filters. The period is the one chosen in the open tab: with "Year to date" in November the sheets go from January to November and the averages are divided by 11. Amounts and dates are real numbers and dates: in Excel they can be summed and sorted.

### Exporting the whole budget

**Export to Excel** (sidebar on desktop, More on the phone) saves the whole budget in an `.xlsx`, also handy to let another program read it: transactions, budget by month, accounts, categories, recurring and an information page. Choose the period (**All** or from one date to another) and, if you want, **Anonymise payees and notes**: payees become "Payee 1", "Payee 2"… and notes disappear. The file is saved in the folder you choose, without a network.

### The traffic light

- In the **month calendar** (the button with the calendar next to the month) each month is green, yellow or red according to spending versus assigned, with the percentage.
- In the Report, the **day-by-day calendar** colours each day according to variable spending against the month's average: green up to the average, yellow up to double, red beyond. Categories marked as fixed expense don't count. Tapping a day shows its transactions.

## On the phone

![The Budget on the phone](guide/budget_telefono.png)

On the phone the Budget shows the single month with "To be assigned" at the top and the categories with their available amount; the button at the bottom adds a transaction. Everything else works as on desktop.

## Syncing between devices

Syncing goes through **Dropbox** and works on **Windows, Linux and Android**. All devices use the same Dropbox folder, for example `Dropbox/DuckySaving`. Each device keeps its own data and also works **without a network**.

![The Sync screen with a shared budget](guide/sincronizzazione.png)

### On Windows and Linux

The Dropbox program must be installed.

**On the first computer:**

1. Open the budget to share and go to **Sync**.
2. Tap **Sync "…"** and choose a folder inside Dropbox, for example `Dropbox/DuckySaving` (create it if it isn't there).

**On the other computers:**

1. Wait for Dropbox to download the folder.
2. Open **My budgets → Open a shared budget** and choose the same folder. The budget appears with all its data. If it is already on this device, that one opens, without making a copy.

### On Android

On the phone there is no Dropbox folder to choose: DuckySaving connects to Dropbox with your permission, never asking for your password. DuckySaving's Dropbox app key is already in the app: just tap **Connect Dropbox** (while the Dropbox app is in development, only the owner or the users they enable in Settings → Enable additional users, up to 50, can connect).

Only if you want to use **your own** Dropbox app, register it once (free):

1. From a computer or the phone open <https://www.dropbox.com/developers/apps> and sign in with your account.
2. Tap **Create app**, choose **Scoped access**, then **Full Dropbox**, give the app a name (it must be unique, for example "Mary's DuckySaving") and confirm.
3. In the **Permissions** tab turn on `files.metadata.read`, `files.content.read` and `files.content.write`, then **Submit**.
4. In the **Settings** tab copy the **App key** (the "App secret" is not needed and must not be given to anyone).

Then in the app:

To indicate the folder (in **Sync** or in **Open a shared budget**) tap **Browse Dropbox**: go into the folders and tap **Choose this folder**. Those containing shared budgets are highlighted. It needs the network; without it, you can type the path by hand.

![Sync on the phone](guide/sincronizzazione_telefono.png)
![Browse Dropbox on the phone](guide/sfoglia_dropbox_telefono.png)

1. Go to **Sync** (if you use your own app, replace the key) and tap **Connect Dropbox**.
2. In the browser tap **Allow**, copy the code Dropbox shows, go back to DuckySaving, paste it and tap **Confirm**.
3. Type the folder name (usually `DuckySaving`, the same as on the computers) and tap **Sync "…"**. To open on the phone a budget already shared from a computer, use **Open an already shared budget**.

The phone keeps the Dropbox key and permission in a private file of the app. **Disconnect Dropbox** deletes them (the budgets stay on the phone).

A password-protected budget opens on another device the same way: among the folder's budgets it appears as "Password-protected budget" and, once the password is typed, takes its name.

### How it works

Each device writes its changes into the folder and reads those of the others at launch, every half minute on computers (every minute on the phone) and shortly after every change. At launch the Budget of a shared budget shows "Updating data…" instead of the amounts until the others' changes have arrived; after 10 seconds, or without a network, it shows the data saved on the device with a notice. A renamed budget writes the new name into the folder at once; "Which budget?" also shows the last update (not for protected budgets). When opening a shared budget the folder search shows "Looking for budgets in the folder…", with "Try again" if it fails. If you change the same thing on two devices before they have aligned, the most recent change wins; a deleted transaction stays deleted.

**Folder names:** inside the shared folder each budget lives in a subfolder carrying its name after the id (for example `…_dress_rehearsal`) and following it if you rename it. This happens only when **all devices** have the updated app: **update the app on every device first**, otherwise an old one won't find the folder and the budget splits. Password-protected budgets keep only the id.

Next to the budget name (sidebar; on the phone in **More**) a dot tells you how a shared budget is doing: **green** up to date, **yellow** waiting to upload or download, **red** error. Tapping it opens the Sync screen.

In the Sync screen you see when the last alignment happened and the other connected devices; **Sync now** forces a round, **Stop syncing** disconnects the budget (the data stays on the device).

**Deleting a shared budget:** in "My budgets", when deleting a shared one (not open) you can tick **Also delete from the shared folder**; by default the box is empty. The budget's data is deleted from the folder (only a placeholder without data remains) and the other devices stop syncing it, keeping the copy they already have. It can't be undone from the app; Dropbox may however keep deleted files for a while. If the folder can't be reached, the budget stays and you can try again. For a protected budget the box always appears and asks for the password.

**Closing the app on the computer:** pressing the X writes the latest changes to the folder before closing. If writing fails, **Changes not synced** appears: **Cancel** leaves the app open, **Close anyway** closes (the changes stay on the computer and are retried at the next launch). Uploading to Dropbox is done by the Dropbox program: leave it running.

> Don't copy the budget's `.sqlite` files by hand between devices: use syncing, which merges the changes instead of overwriting them.

## Banks

Connecting to banks is **optional**: the app works perfectly without it, writing transactions by hand or importing them from files. With the **Banks** section the app can download by itself the transactions of **ING**, **Webank**, **N26** and **HYPE** through Enable Banking, on Windows, Linux and Android. **HYPE, Webank, N26 and ING are tried and working.** **Other banks** depend on Enable Banking and are **not verified** (see "Trying another bank" below).

**What you need (once, free for personal use).** The DuckySaving app has no shared access to banks: everyone uses their own, because the project's Enable Banking app is in "restricted" mode, for its owner's personal use only. So:

1. Register at [enablebanking.com](https://enablebanking.com/sign-in/) with your email.
2. In the Control Panel (Applications) press **Register**: **PRODUCTION** environment, any name. As the return address (redirect URL) enter `https://bashbbq.github.io/duckysaving/callback`, the same the app uses. After this the browser downloads a `.pem` file named like the **Application ID**: it is your private key, **don't share it** and don't put it in any repository.
3. Press **Activate by linking accounts** and connect one of your banks: the app stays active only for your own accounts.
4. In DuckySaving, **Banks** section, type the **Application ID** and press **Save**, then **Import .pem key** and choose the downloaded file (if the file is named like the Application ID, the app reads it by itself). After importing, the `.pem` file can be removed from the computer.

1. **Credentials:** step 4 above (Application ID and `.pem` key). They stay in this computer's keychain, not in the budget nor on Dropbox: on another computer they must be entered again. To avoid renewing consent on every computer, in **Banks** you can turn on **Share the session between my devices** (off by default, applies to all devices of the budget, needs sync): the session of each account goes into a file in the shared folder, encrypted if the budget has a password, **in plain text** if it has none (the app warns you and asks for «I understand»). Turning it off deletes the files.
2. **Connect bank:** choose the bank; the browser opens, sign in and authorise. A DuckySaving page shows a code: copy it and paste it in the app (the whole address is fine too; it works only once, if it was already used press "Connect bank" again). Then choose which app account each bank account corresponds to; an off-budget account is fine too, and the link can be changed later from "Change app account…" in the account's menu.
3. **Update from the bank:** downloads the booked transactions. Before the first download choose **Everything** or **From** a date; the date is changed from the account's menu ("Start date…"). A transaction already downloaded is not repeated. The same download, for all banks together, starts from the refresh icon next to the DuckySaving name (on the phone, in the top bar): when done, "Updated at 9:40, 3 new transactions" appears, which opens "Downloaded transactions".
4. **Expenses written by hand:** a transaction with the same amount as one of your expenses, on the same day or within 5 days, confirms it instead of duplicating it (bank icon in the register). If there is more than one candidate, the transaction goes to **To match**, which shows the transaction and the candidates with all details: choose "Same transaction" or "New", or **Ignore** to leave it out. Transactions arriving from the bank, new or matched, are already **reconciled**; in matched ones the bank's text is added at the end of your note. **Find duplicates** proposes the pairs already imported twice: you confirm each pair and can undo. **See downloaded transactions** shows every bank transaction and where it ended up: matched to one of your expenses or to a recurring one, added as new (with the category), to match or ignored; tap a row to open the transaction. A transaction deleted or moved to another account is not recreated by later downloads: if needed, write it again by hand. Transactions in a currency other than the euro are not imported.

![Banks: a link "To renew"](guide/banche.png)
5. **Transfers:** an expense on a linked account and an equal income on another, within 3 days, become a transfer.
6. **Categories:** rules ("if the text contains … then category …") or the last category given to the same payee. Expenses without a category are in **To categorise**; income stays in "To be assigned".
7. **Consent:** valid for about 180 days. A week before, the app flags it and shows **Renew**; in the Budget a red notice appears that leads to "Banks" and that the ✕ hides until the next launch. **Disconnect** removes the link; linked accounts are reordered by hand by dragging the handle on the left of each row; the transactions stay. To close a linked account it must be disconnected first.
8. **Errors:** they open in a window that stays open, with selectable text and **Copy**.

9. **Balance comparison:** after the download "Banks" compares the bank's balance with the account's in DuckySaving and shows the difference, without correcting anything. If the booked balance doesn't match but the available one does (committed savings, as in HYPE), it compares the available one and says so. N26 doesn't provide the balance: for N26 there is no comparison. The bank's balance stays only on this computer. Under the account, "Pending at the bank" lists the transactions the bank has not booked yet: they are not imported until they are.

Without a network the app works as always: only the download needs the connection.

### Trying another bank

For a bank not listed above, not verified:

1. Connect it with **Connect bank**.
2. Read balance and transactions with **Update from the bank**.
3. Check amounts, dates and payees against the bank's own app or website.
4. When the consent expires, renew the session with **Renew**.
5. Report the outcome with an issue on [GitHub](https://github.com/BashBBQ/duckysaving/issues).

### Using your own callback (optional)

By default the app uses the page hosted by the project. If you prefer your own page (or redirect):

1. **Host the page.** Copy `docs/modello-callback/callback.html` (no dependencies) to GitHub Pages or any static https hosting: the final address, for example `https://yourname.github.io/callback.html`, is your redirect.
2. **Register it in Enable Banking**, in your application, as the redirect URL: it must match **exactly** the one the app will use.
3. **Enter it in the app:** «Banks», «Return address», then **Save**. **Restore default** goes back to the project's. Only `https://` is accepted; it stays on this device, not in the budget or on Dropbox.

Alternatively any https redirect that can show you the address works: after signing in to the bank copy the **whole** address from the browser bar (it contains `?code=…`) and paste it in the app instead of the code.

## Data and privacy

1. **Your data stays on your device.** Each budget is a file on the device; the app works without a network and has no server of its own nor an account. No statistics or telemetry.
2. **What goes through Dropbox** (only if you share a budget): the budget's changes, in a folder of *your* Dropbox. On Android the app obtains the permission with Dropbox's authorisation, without knowing your password. With **Protect with password** the files in the folder are encrypted, the name too. If you share nothing, Dropbox is not involved.
3. **What goes through banks** (only if you use **Banks**): the transactions and balances of the accounts you connect come from your bank through Enable Banking and end up in the device's budget. The key and sessions stay in the computer's keychain, not in the budget nor on Dropbox (sessions go to the shared folder only if you turn on «Share the session», see above). When disconnecting, the transactions already downloaded stay.
4. **Updates:** the app reads only a small public file with the latest version number and sends no data.
5. **Backups:** every day the app saves a copy of the budget (the last 14), and with **Save a copy now** you make one yourself. They are on the same device: to protect yourself from a failure or theft also keep a copy elsewhere, with **Export to Excel** or by sharing the budget with a second device.
6. **Exporting and deleting:** **Export to Excel** takes all the data out (with **Anonymise** if you need to show it). Deleting a budget from "My budgets" removes it from the device.

## Updates

At launch and when you come back to the app, DuckySaving checks whether a new version is out. If so, "Version … is available" appears at the top with two buttons:

- **Download** opens the release page in the browser, from which you download the zip for Windows (see [Installing](#installing)), the APK for Android or the package for Linux. The app doesn't install itself.
- **Later** hides the notice until the next day.

Without a network no message appears. To skip the check, in **More** turn off **Check for updates**; there you also see the installed version. The app reads only a small public file with the latest version number and sends no data.

## Frequently asked questions

1. **After sharing a budget I have two identical copies on the same device, or doubles in the folder.** Usually a budget shared twice (from two devices, or redone after a deletion). Keep the right one (usually the most recent): in **My budgets** delete the other **without** ticking "Also delete from the shared folder", so the folder doesn't change. Then, on the other devices, use **Open a shared budget**: if the budget is already there, that one opens, without making another copy.
2. **I deleted a budget and on the other device "deleted from the shared folder" appeared.** With **Also delete from the shared folder** ticked the data disappears from the folder and the other devices stop syncing it, keeping the copy they have. If you didn't want that: from the device with the right copy tap **Share again** (from one device only, to avoid doubles) and on the others reopen the budget with **Open a shared budget**. If you instead want to get rid of the copy, **Delete from this device**. Deleting from the folder can't be undone from the app.
   ![The notice on the phone with "Share again"](guide/eliminato_altrove.png)
   ![The deletion window with the "Also delete from the shared folder" box](guide/elimina_budget.png)
3. **I want to remove a budget from one device but keep it on the others.** Delete it from "My budgets" leaving the box **empty** (it is by default): the shared folder is not touched.
4. **Syncing seems stuck.** Check the network, then in **Sync** press **Sync now** and look at the time of the last alignment. If you set or removed the password of a shared budget, on the other devices it must be reopened from **Open a shared budget**. Don't copy the budget files by hand between devices.
5. **An updated app and an old one can't find each other any more.** Update the app on **all** devices before continuing to use the shared budget and downloading from the banks, otherwise some movements may appear twice (see folder names in [Syncing](#how-it-works)).
6. **Banks: "To renew" or "Consent expired" appears.** The consent with the bank lasts about 180 days; on another computer the session is missing and must be redone. Open **Banks** and press **Renew**: sign in to the bank again, the transactions already downloaded don't change.
7. **Banks: the key is missing or "Problem with the bank" appears.** The `.pem` key and the Application ID stay on each computer: on a new one they must be imported again. The error text can be copied from the window and helps find the reason.
8. **A bank transaction appears twice.** Open **Banks** and use **Find duplicates**: you confirm each pair and can undo.
9. **I forgot a budget's password.** It can't be recovered: see [Protecting a budget with a password](#protecting-a-budget-with-a-password). If you have another unprotected copy of the budget (synced or exported), start again from that.
10. **I made a big mistake.** **Ctrl+Z** undoes the last change; for bigger ones, **Restore** from a budget copy (also the automatic ones, every day).

## Coming soon

- Connecting to banks on Android and automatic download at launch.

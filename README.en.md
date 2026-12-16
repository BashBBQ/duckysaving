# DuckySaving

Personal zero-based budgeting app (the envelope method): every euro you have gets assigned to a category before it is spent. [Italiano](README.md)

- **Platforms:** Windows, Linux, Android, from a single codebase.
- **Technology:** Flutter (Dart) with a local SQLite database.
- **Languages:** Italian and English (the app follows the system language; it can be changed in the app).
- **Data:** local on each device, synced through a Dropbox folder.
- **Import:** transactions and budget from Google Sheets and `.xlsx` files, and from YNAB 4.

## Screenshots

<table>
<tr>
<td align="center"><img src="docs/immagini/en/budget.png" alt="Screenshot: Budget" width="420"><br>Budget</td>
<td align="center"><img src="docs/immagini/en/transazioni.png" alt="Screenshot: Transactions" width="420"><br>Transactions</td>
</tr>
<tr>
<td align="center"><img src="docs/immagini/en/report.png" alt="Screenshot: Reports" width="420"><br>Reports</td>
<td align="center"><img src="docs/immagini/en/ricorrenti.png" alt="Screenshot: Recurring" width="420"><br>Recurring</td>
</tr>
<tr>
<td colspan="2" align="center"><img src="docs/immagini/en/budget_telefono.png" alt="Screenshot: Budget on the phone" width="220"><br>Budget on the phone</td>
</tr>
</table>

## Status

Current version: **0.1.25**, for Windows, Linux and Android.

The Flutter project contains the core (amounts in cents, local database, budget logic) and the Budget, Transactions, Reports, Recurring and Import (from YNAB 4 and from spreadsheets) screens, with automated tests. Dropbox sync and the bank connection (desktop) work.

## Installing on Windows

The executable is not signed, so Windows may show the SmartScreen warning. The easiest way to avoid it:

1. Before extracting the zip, right-click the file and choose **Properties**.
2. Tick **Unblock** and press **Apply**.
3. Extract the zip into a folder and run `duckysaving.exe`.

If the warning still appears, press **More info** and then **Run anyway**.

## Connecting banks (optional)

The app works without connecting any bank. On Windows and Linux you can download the transactions of ING, Webank, N26 and HYPE through Enable Banking; **HYPE** and **Webank** are in beta, tried but not guaranteed. **Banks are not supported on Android.**

The project's Enable Banking app is "restricted", for its owner's personal use only, so everyone uses their own:

1. Sign up at [enablebanking.com](https://enablebanking.com/sign-in/) (free for personal use).
2. Create your own application in the PRODUCTION environment, with redirect `https://bashbbq.github.io/duckysaving/callback`, and download the `.pem` key you are given.
3. Activate the application with "Activate by linking accounts".
4. In DuckySaving, **Banks** section, enter the Application ID and press **Import .pem key**.

The key stays in your computer's keychain. Details in the [guide](docs/en/GUIDE.md#banks).

## How to use it

The [user guide](docs/en/GUIDE.md) briefly explains the zero-based method and the app's screens.

## Documentation

| File | Content |
|---|---|
| [docs/en/GUIDE.md](docs/en/GUIDE.md) | User guide, with pictures |
| [docs/GUIDA.md](docs/GUIDA.md) | The same guide in Italian |
| [docs/DECISIONI.md](docs/DECISIONI.md) | Technical choices and reasons (Italian) |
| [docs/en/FEATURES.md](docs/en/FEATURES.md) | Planned features, screens and sample data |
| [docs/en/SETUP.md](docs/en/SETUP.md) | What to install to build on Windows, Linux and Android |
| [docs/en/BANKS.md](docs/en/BANKS.md) | Bank connection with Enable Banking |
| [docs/en/RELEASE.md](docs/en/RELEASE.md) | How releases are published |

## License

DuckySaving is free software, distributed under the [GNU GPL version 3](LICENSE) (version 3 only). Dependency licenses are listed in [docs/LICENZE_DIPENDENZE.md](docs/LICENZE_DIPENDENZE.md); the Inter and Space Grotesk fonts are under the SIL Open Font License (`assets/fonts/OFL-*.txt`). To contribute see [CONTRIBUTING.en.md](CONTRIBUTING.en.md).

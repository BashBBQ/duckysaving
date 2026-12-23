# How to contribute

[Versione italiana](CONTRIBUTING.md)

Reports and suggestions are welcome, through the repository issues.

For a code change:

1. Set up the environment as in [docs/en/SETUP.md](docs/en/SETUP.md).
2. Read [docs/en/DECISIONS.md](docs/en/DECISIONS.md): it contains the choices already made and the project rules (amounts in whole cents, local data with no network requirement, original look).
3. Before opening a pull request run `dart format lib test`, `flutter analyze` and `flutter test`: they must pass without errors.
4. If you change the tables in `lib/dati/database_tabelle.dart`, run `dart run build_runner build`.
5. In tests and examples use invented data only: never real names, amounts, IBANs, cards, emails or keys.

By submitting a change you agree that it is distributed under the project's licence, GPL-3.0 or later.

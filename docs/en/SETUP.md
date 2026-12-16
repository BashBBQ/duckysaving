# Setting up computers to build

[Versione italiana](../SETUP.md)

You need the Flutter SDK on both computers, plus each system's specific tools. It is all free. Package names and required versions change over time: when in doubt, the official guide at <https://docs.flutter.dev> and what `flutter doctor` says take precedence.

Each desktop version is built on its own system: Windows on Windows, Linux on Linux. The Android version can be built on either.

## Windows

- **Flutter SDK**, which includes Dart.
- **Git for Windows.**
- **Visual Studio 2022 Community** with the "Desktop development with C++" workload. It is the full IDE, not Visual Studio Code: it is needed for its compiler.

## Linux (Arch Linux)

Procedure tested on 16 November 2026 with Flutter stable 3.50.0. The AUR `flutter` package did not install, so the SDK is taken from the official git repository.

1. **System packages** for desktop builds, from the official repositories:

   ```
   sudo pacman -S --needed base-devel clang cmake ninja pkgconf gtk3 xz git curl unzip which
   ```

2. **Flutter SDK**, cloned from the stable branch into `~/development/flutter`:

   ```
   mkdir -p ~/development
   git clone https://github.com/flutter/flutter.git -b stable ~/development/flutter
   ```

   No administrator permissions needed; update with `flutter upgrade`.

3. **PATH.** Add the following line to `~/.zshrc` (or `~/.bashrc`), then open a new terminal:

   ```
   export PATH="$HOME/development/flutter/bin:$PATH"
   ```

   Flutter's folder must come *before* the rest: if a separate Dart is installed (for example in `/opt/dart-sdk`), it would otherwise be used, with a different version from Flutter's. Check with `which flutter dart` that both point to `~/development/flutter/bin`.

4. **JDK for Android:** `sudo pacman -S jdk21-openjdk`. If several JDKs are installed, choose 21 with `sudo archlinux-java set java-21-openjdk`.

5. **Check:** `flutter doctor`. For the Linux version the "Linux toolchain" entry must be fine.

- **Optional:** `google-chrome` or `chromium`, only if the web version is ever needed; this project does not need it.

## Android (on only one of the two computers)

- **Android Studio**, which brings the Android SDK. On Arch install it from the AUR (`yay -S android-studio`) or with the official archive; then, from the "SDK Manager" window, install the "Command-line Tools" and accept the licences with `flutter doctor --android-licenses`. You also need `jdk21-openjdk` (see the Linux section) and, for USB debugging, `android-udev` (`yay -S android-udev`, or `sudo pacman -S android-udev`) with your user in the `adbusers` group.
- **An Android phone with USB debugging on**, to try the app on a real device.

## Editor

Visual Studio Code with the Flutter extension works the same on Windows and Linux.

## Check

```
flutter doctor
```

The command checks the installation and says what is missing. The environment is ready when it reports no problems for the platforms you care about.

## Useful commands

```
flutter pub get                    # download the libraries
dart run build_runner build        # regenerate the database code after changing tables
flutter analyze                    # static analysis
flutter test                       # automated tests
flutter build windows
flutter build linux
flutter build apk
```

## After installing

1. Clone the repository: `git clone https://github.com/BashBBQ/duckysaving`.
2. Enter the folder and run `flutter pub get`.
3. Start the app with `flutter run -d linux` (or `-d windows`) and run the tests with `flutter test`.

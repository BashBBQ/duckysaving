# Preparare i computer per compilare

[English version](en/SETUP.md)

Serve il Flutter SDK su entrambi i computer, più gli strumenti specifici di ciascun sistema. È tutto gratuito. Nomi dei pacchetti e versioni richieste cambiano nel tempo: in caso di dubbio vale la guida ufficiale su <https://docs.flutter.dev> e quello che dice `flutter doctor`.

Ogni versione desktop si compila sul proprio sistema: quella Windows su Windows, quella Linux su Linux. La versione Android si compila da uno qualsiasi dei due.

## Windows

- **Flutter SDK**, che include Dart.
- **Git per Windows.**
- **Visual Studio 2022 Community** con il componente "Sviluppo di applicazioni desktop con C++". È l'IDE completo, non Visual Studio Code: serve per il suo compilatore.

## Linux (Arch Linux)

Procedura provata il 16 novembre 2026 con Flutter stabile 3.50.0. Il pacchetto `flutter` dell'AUR non si è installato, quindi l'SDK si prende dal repository git ufficiale.

1. **Pacchetti di sistema** per la compilazione desktop, dai repository ufficiali:

   ```
   sudo pacman -S --needed base-devel clang cmake ninja pkgconf gtk3 xz git curl unzip which
   ```

2. **Flutter SDK**, clonato dal ramo stabile in `~/development/flutter`:

   ```
   mkdir -p ~/development
   git clone https://github.com/flutter/flutter.git -b stable ~/development/flutter
   ```

   Non servono permessi di amministratore; si aggiorna con `flutter upgrade`.

3. **PATH.** Aggiungere la riga seguente a `~/.zshrc` (o `~/.bashrc`), poi aprire un nuovo terminale:

   ```
   export PATH="$HOME/development/flutter/bin:$PATH"
   ```

   La cartella di Flutter va messa *davanti* al resto: se è installato un Dart separato (per esempio in `/opt/dart-sdk`), altrimenti verrebbe usato quello, di versione diversa da quella di Flutter. Con `which flutter dart` si controlla che entrambi puntino a `~/development/flutter/bin`.

4. **JDK per Android:** `sudo pacman -S jdk21-openjdk`. Se ci sono più JDK installati, scegliere il 21 con `sudo archlinux-java set java-21-openjdk`.

5. **Verifica:** `flutter doctor`. Per la versione Linux deve risultare a posto la voce "Linux toolchain".

- **Facoltativo:** `google-chrome` o `chromium`, solo se un giorno servirà la versione web; per questo progetto non è necessario.

## Android (su uno solo dei due computer)

- **Android Studio**, che porta con sé l'Android SDK. Su Arch si installa dall'AUR (`yay -S android-studio`) oppure con l'archivio ufficiale; poi, dalla finestra "SDK Manager", installare le "Command-line Tools" e accettare le licenze con `flutter doctor --android-licenses`. Servono anche `jdk21-openjdk` (vedi la sezione Linux) e, per il debug USB, `android-udev` (`yay -S android-udev`, oppure `sudo pacman -S android-udev`) con il proprio utente nel gruppo `adbusers`.
- **Un telefono Android con il debug USB attivo**, per provare l'app sul dispositivo reale.

## Editor

Visual Studio Code con l'estensione Flutter funziona allo stesso modo su Windows e Linux.

## Verifica

```
flutter doctor
```

Il comando controlla l'installazione e indica cosa manca. L'ambiente è pronto quando non segnala problemi per le piattaforme che interessano.

## Verifiche prima del push (facoltativo)

`tool/verifica.sh` lancia format, analyze e test. Per farlo partire da solo a ogni `git push`, dalla radice del repository:

```
ln -s ../../tool/hook-pre-push.sh .git/hooks/pre-push
```

Non si installa da sé. Per saltarlo una volta: `git push --no-verify`.

## Comandi utili

```
flutter pub get                    # scarica le librerie
dart run build_runner build        # rigenera il codice del database dopo aver cambiato le tabelle
flutter analyze                    # controllo statico
flutter test                       # test automatici
flutter build windows
flutter build linux
flutter build apk
```

## Dopo l'installazione

1. Clonare il repository: `git clone https://github.com/BashBBQ/duckysaving`.
2. Entrare nella cartella ed eseguire `flutter pub get`.
3. Avviare l'app con `flutter run -d linux` (o `-d windows`) ed eseguire i test con `flutter test`.

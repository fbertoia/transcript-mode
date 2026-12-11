# Transcript Mode

Let transcription apps hear **both your voice and your Mac's sound** (calls, video meetings, videos) while you keep listening in your headphones or on the Mac's speakers — and switch it on or off with one key.

[Version française plus bas](#français)

```
 Call / video audio
        │
 [Transcript Output]  ← Mac output (multi-output device)
    │          │
 Headphones  BlackHole
 (your ears)    │
                ▼
 Your voice → [Transcript Input] → transcription app
 (headphone mic)  ← Mac input (aggregate device)
```

macOS has no built-in way to record what your Mac plays. Transcript Mode uses the free [BlackHole](https://github.com/ExistentialAudio/BlackHole) loopback driver and builds the two virtual devices above for you. Turning the mode on makes them the system output and input; turning it off goes back to your headphones (or the Mac's own speakers and microphone if they are disconnected).

**With or without headphones:** the capture devices follow what is connected. Plug in or connect your headphones and the sound moves to them; disconnect them and it moves to the Mac's speakers — without interrupting the transcription app.

## Screenshots

| Off | On |
|---|---|
| <img src="docs/menubar-off.png" alt="Menu bar icon, transcript mode off" width="336"> | <img src="docs/menubar-on.png" alt="Menu bar icon, transcript mode on" width="336"> |

<img src="docs/menu.png" alt="Transcript Mode menu" width="488">

## Features

- **Menu bar app** — red icon when on. Left click toggles, right click opens the menu. Opening the app from Spotlight or Launchpad shows the menu too.
- **fn + F8** toggles from anywhere (F8 alone stays play/pause).
- **Audio apps list** — shows which apps' sound is captured and flags those that bypass it (⚠️), e.g. a call app sending audio straight to your headphones.
- **Test Capture** — plays a sound and checks that it reaches BlackHole.
- **Follows your headphones** — connect or disconnect them while the mode is on and the sound moves between them and the Mac's speakers, capture included.
- **Restore Mode Automatically** — turns the mode back on when macOS switches the output away (headphones reconnecting…).
- **Output / Input pickers** and shortcuts to Sound settings and Audio MIDI Setup.
- **`transcript-mode` CLI** for scripts, Shortcuts or a hotkey tool of your choice.
- English and French.

## Requirements

- macOS 14 or later
- [BlackHole 2ch](https://github.com/ExistentialAudio/BlackHole): `brew install blackhole-2ch`
- Xcode command line tools (to build)

## Install

```sh
git clone https://github.com/fbertoia/transcript-mode.git
cd transcript-mode
make install            # CLI in ~/.local/bin, app in ~/Applications
```

Then create the capture devices, optionally naming your headphones (they do not need to be connected right now):

```sh
transcript-mode devices                 # find your headphones' exact name
transcript-mode setup "AirPods Pro"     # optional 2nd argument: another microphone
transcript-mode setup                   # no headphones: Mac speakers and microphone only
```

You can also do this from the app: right click the icon → **Preferred Headphones**.

To start the app at login: System Settings → General → Login Items → add **Transcript Mode**.

## Usage

```sh
transcript-mode            # toggle
transcript-mode on|off
transcript-mode status
transcript-mode config                       # show settings
transcript-mode config captureOutput "My Multi-Output"   # use devices you made yourself
transcript-mode teardown                     # remove the capture devices
```

Settings: `headphones`, `microphone`, `captureOutput`, `captureInput`, `loopback`.

## Good to know

- **In call apps (Zoom, Meet, Teams, WhatsApp…) pick your real microphone**, not *Transcript Input*, or the other people will hear themselves echoed back.
- Some call apps send audio straight to your headphones instead of the system output, so it is not captured. The menu flags them with ⚠️: set their speaker to *Transcript Output*.
- With a multi-output device the volume keys do not work; set the volume in the app playing the sound.
- Using a Bluetooth headset's microphone lowers its playback quality (macOS switches to the "headset" profile). The Mac's built-in microphone avoids that: `transcript-mode setup "AirPods Pro" "MacBook Pro Microphone"`.
- Without headphones the Mac's microphone also hears its speakers, so the other side of a call may appear twice in the transcript.
- If the menu bar icon does not appear, it is probably hidden behind the notch: ⌘-drag other icons to make room.

## Uninstall

```sh
transcript-mode teardown
make uninstall
```

## License

MIT — see [LICENSE](LICENSE). BlackHole is a separate project by Existential Audio, under its own license; this tool is not affiliated with it.

---

## Français

Permet aux applications de transcription d'entendre **votre voix et le son du Mac** (appels, visios, vidéos) tout en continuant à écouter dans votre casque, avec une touche pour activer ou désactiver.

**Installation**

```sh
brew install blackhole-2ch
git clone https://github.com/fbertoia/transcript-mode.git && cd transcript-mode
make install
transcript-mode setup "AirPods Pro"     # le nom exact est donné par : transcript-mode devices (ou setup seul, sans casque)
```

**Utilisation**

| Désactivé | Activé |
|---|---|
| <img src="docs/menubar-off.png" alt="Icône désactivée" width="336"> | <img src="docs/menubar-on.png" alt="Icône activée" width="336"> |

- Icône dans la barre des menus : clic gauche pour basculer, clic droit pour le menu. Rouge = mode transcription activé.
- **fn + F8** depuis n'importe où (F8 seule reste lecture/pause).
- Le menu liste les applications audio et signale (⚠️) celles dont le son n'est pas capté.
- **Tester la capture** vérifie que le son arrive bien dans BlackHole.

**À savoir**
- Dans les applications de visio, choisissez votre vrai micro, pas *Transcript Input*, sinon vos interlocuteurs entendront de l'écho.
- Avec une sortie multiple, les touches de volume ne fonctionnent pas : réglez le volume dans l'application.
- Le micro d'un casque Bluetooth dégrade la qualité d'écoute ; le micro du Mac l'évite.
- **Avec ou sans casque** : quand le casque est déconnecté, le son passe par les haut-parleurs du Mac et reste capté ; il revient dans le casque à sa reconnexion.
- Sans casque, le micro du Mac entend aussi les haut-parleurs : la transcription peut contenir la voix de vos interlocuteurs en double.

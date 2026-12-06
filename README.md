<p align="center">
  <img src="assets/images/app_icon.png" alt="MUSICO logo" width="120">
</p>

<h1 align="center">MUSICO</h1>

<p align="center">
  A YouTube Music style audio player for Android, built with Flutter.<br>
  Search songs, build playlists, play the music on your phone, and keep listening in the background.
</p>

<p align="center">
  <a href="https://github.com/robin-karmakar/musico/releases/latest/download/MUSICO.apk"><b>⬇ Download the latest APK</b></a>
  &nbsp;·&nbsp;
  <a href="https://github.com/robin-karmakar/musico/releases/latest">All releases</a>
</p>

<p align="center">
  <img alt="Platform" src="https://img.shields.io/badge/platform-Android-3DDC84">
  <img alt="Flutter" src="https://img.shields.io/badge/Flutter-Dart%203-02569B">
  <img alt="Release" src="https://img.shields.io/github/v/release/robin-karmakar/musico?color=7C4DFF">
</p>

---

## Screenshots

<table>
  <tr>
    <td align="center"><img src="docs/screenshots/home.png" width="220"><br><sub>Home</sub></td>
    <td align="center"><img src="docs/screenshots/now-playing.png" width="220"><br><sub>Now playing</sub></td>
    <td align="center"><img src="docs/screenshots/search.png" width="220"><br><sub>Search</sub></td>
  </tr>
  <tr>
    <td align="center"><img src="docs/screenshots/library.png" width="220"><br><sub>Library</sub></td>
    <td align="center"><img src="docs/screenshots/device.png" width="220"><br><sub>Music on your phone</sub></td>
    <td align="center"><img src="docs/screenshots/queue.png" width="220"><br><sub>Queue</sub></td>
  </tr>
</table>

---

## Features

**Listening**

- Search YouTube with live suggestions and play the audio of any result
- Background playback with a media notification: previous, play/pause, next and a close button
- Lock screen and headset controls (1 click = play/pause, 2 = next, 3 = previous)
- Queue with **Play next** and **Add to queue**, drag to reorder, remove songs
- Shuffle, repeat (off / all / one) and a **sleep timer** with fade-out
- **Preloads the next song** for fast switching
- Resumes where you left off: the queue and position are restored after the app is closed
- "More like this" suggestions and autoplay of similar songs
- Share a YouTube link from any app to play it in MUSICO

**Library**

- Favorites and unlimited playlists with drag-to-reorder
- Playback from a playlist stays inside that playlist
- **Import a YouTube playlist** (or Mix) by pasting its link
- Play history of the last 100 songs, grouped by day
- **Backup & restore** of playlists, favorites, history and search history to a file

**Music on your phone**

- Scans the music stored on the device (songs, albums, artists) with album art
- Search, play, shuffle, and arrange your own order
- Works together with favorites, playlists and the queue

**Design**

- Dark, YouTube Music inspired interface
- Home with Quick picks, Listen again, mood chips and genre sections
- Artist pages, album-art tinted player screen

---

## Download and install

1. Open the [latest release](https://github.com/robin-karmakar/musico/releases/latest) and download `MUSICO.apk`.
2. Open the downloaded APK file on your Android phone.
3. If Android asks, allow your browser or file manager to install apps from this source. Review any security warnings before proceeding.
4. Open MUSICO. To play music stored on your phone, open **Library → Device** and allow access when asked.

## **Requirements:** Android 5.0 or newer and an internet connection for YouTube songs. Tested on Android 12.

## Build from source

**Requirements:** [Flutter SDK](https://docs.flutter.dev/get-started/install) (stable channel, Dart 3), Android Studio or the Android SDK, JDK 17, and a phone with USB debugging (or an emulator).

```bash
git clone https://github.com/robin-karmakar/musico.git
cd musico
flutter pub get
flutter run --release
```

Build an installable APK:

```bash
flutter build apk --release
```

The file is created at `build/app/outputs/flutter-apk/app-release.apk`.

> Use `flutter run` (debug) while developing: hot reload works and the console shows `[mm]` log lines.
> Use `--release` to judge speed and to test the notification buttons.

---

## Project structure

```
lib/
├── main.dart                 App start-up and theme
├── app_state.dart            Shared objects (player, library, history ...)
├── models/                   Song and Playlist
├── controllers/              Playback queue, library, history, local music,
│                             search, home feed, sleep timer, playlist import
├── services/                 Notification/headset handler, shared links, backup
├── data/                     Mood chips and Home sections
├── pages/                    Home, Search, Library, Playlist, Device,
│                             History, Now playing, Artist, Mood
└── widgets/                  Song tiles, mini player, queue and other sheets

android/app/src/main/
├── kotlin/.../MainActivity.kt   Native code: phone music (MediaStore), file
│                                save/open for backups, shared links, close button
└── res/raw/keep.xml             Keeps the notification button icons in release builds
```

---

## How it works

- **Playback:** `just_audio` plays the stream. `youtube_explode_dart` finds the stream link for a video, and `audio_service` provides the notification and lock screen controls.
- **Queue:** songs you add yourself are always played right after the current song. A song tapped from a list plays alone; Favorites, playlists and "Play all" play their list in order.
- **Storage:** favorites, playlists, history and the saved session are kept in `shared_preferences` on the phone.
- **Phone music:** native Kotlin code reads Android's media database, so no extra plugin is needed.

---

## Permissions

| Permission                                                             | Why                                                                                |
| ---------------------------------------------------------------------- | ---------------------------------------------------------------------------------- |
| `INTERNET`                                                             | Search and stream from YouTube                                                     |
| `FOREGROUND_SERVICE`, `FOREGROUND_SERVICE_MEDIA_PLAYBACK`, `WAKE_LOCK` | Keep playing in the background                                                     |
| `READ_MEDIA_AUDIO` / `READ_EXTERNAL_STORAGE` (up to Android 12)        | Read the music files on your phone (asked only when you open **Library → Device**) |

---

## Backup and restore

All data is stored only on your phone, so it is **lost if you uninstall the app**.

1. Open **Library**, tap the **☁ backup icon**, then **Save backup file** and choose a place (Downloads or Google Drive).
2. After reinstalling, open the same screen and tap **Restore from backup file**.

Restoring only adds data; nothing that is already in the app is removed.

---

## Troubleshooting

| Problem                                        | What to do                                                                                              |
| ---------------------------------------------- | ------------------------------------------------------------------------------------------------------- |
| Songs stop loading                             | YouTube changes often. Run `flutter pub upgrade youtube_explode_dart`, rebuild, and try again           |
| Notification has no buttons in a release build | Make sure `android/app/src/main/res/raw/keep.xml` exists, then run `flutter clean` and rebuild          |
| Imported playlist is incomplete                | Normal playlists import the first ~100 songs through the page fallback, Mixes about 25                  |
| Music on the phone is missing                  | Only files marked as music and longer than 30 seconds are listed. Pull down in **Device** to scan again |
| Notification does not go away                  | Pause the song and tap the ✕ button (it also closes the app window)                                     |

---

## Known limitations

- Android only
- Relies on unofficial access to YouTube, which can break at any time
- No offline downloads
- Songs from your phone have no "More like this" suggestions and stop when the list ends

---

## Disclaimer

MUSICO is an independent personal and educational project. It is **not affiliated with, endorsed by, or connected to YouTube, Google, or any music rights holder**.

The app does not host, store or distribute any media. It plays content that is publicly available on YouTube using unofficial methods, which may conflict with YouTube's Terms of Service. Use it at your own risk and only for content you are allowed to access. It is not intended for distribution through app stores.

---

## Built with

[Flutter](https://flutter.dev) · [just_audio](https://pub.dev/packages/just_audio) · [audio_service](https://pub.dev/packages/audio_service) · [youtube_explode_dart](https://pub.dev/packages/youtube_explode_dart) · [shared_preferences](https://pub.dev/packages/shared_preferences) · [cached_network_image](https://pub.dev/packages/cached_network_image)

## License

No license has been specified yet. All rights reserved.

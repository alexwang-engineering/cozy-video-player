# Cozy Video Player

A Mac video player for the videos you already have, with a painted room around
the screen. When a video plays, the lights in the room go down and the wall
around the screen takes the colour of the picture, like a television in a dark
living room. When you come back, it shows what you were watching and how much
is left.

It only opens video files that are already on your Mac. It does not download,
upload or connect to anything.

![An episode playing: the room is dimmed and the wall glows amber, the colour of the picture](docs/playing.png)

| Subtitles found next to the video | Continue watching |
|---|---|
| ![A clip playing with Chinese subtitles read from an .srt file next to it; the wall glows pink](docs/subtitles.png) | ![The start screen with two videos to carry on with, each with a picture, a progress line and the time left](docs/shelf.png) |

The pictures above are screenshots of the app playing three test clips made with
ffmpeg. The room is drawn in code (`Sources/Scene.swift`); there are no picture
files in the app.

## What it does

- **The room watches with you.** Pressing play dims the room; pausing brings the
  lights back. Four times a second the player reads the colour at the left and
  right edges of the picture and the wall around the screen glows with it. Both
  can be turned off in the View menu. In Dark Mode the room is in evening light.
- **Continue watching.** The start screen shows up to four videos you stopped
  part-way through, each with a frame from where you stopped, a progress line
  and the time left ("23 min left"). Click one to carry on. Right-click to
  remove it. A video you finish is taken off the list.
- **Next episode.** When a video ends, a small card offers the next video in the
  same folder, in Finder's name order (so E2 comes before E10). It starts by
  itself after 8 seconds unless you press Not now; Playback > Play Next Episode
  Automatically turns that off.
- **Subtitles without setup.** An `.srt` or `.vtt` file next to the video with
  the same name is used by itself. Files in UTF-8, UTF-16, GB18030 (common for
  Chinese subtitles) and Windows-1252 are read correctly. You can also drop a
  subtitle file on a playing video, or choose one from the Subtitles menu, and
  make the text bigger or smaller.
- While a video plays, the words around the screen and the pointer fade away
  after 2.5 seconds without mouse movement.
- Keyboard: Space plays or pauses, Left and Right skip 10 seconds, Up and Down
  change the volume, Command-Right opens the next video in the folder. Speed can
  be set from 0.5× to 2× in the Playback menu. Full screen and picture in
  picture work.
- Says plainly when a file cannot be played, and why.

## Which files play

MP4, MOV and M4V play reliably. AVI, MKV and WEBM files open only when macOS can
read what is inside them, because the player uses the video support built into
macOS and adds none of its own. When it cannot, the player says so. If you need
every format, [IINA](https://iina.io) or [VLC](https://www.videolan.org) will
play more files than this player does.

## Build it

You need a Mac with the Command Line Tools (`xcode-select --install`). Xcode is
not needed.

```sh
./build.sh            # builds build/Cozy Video Player.app and runs the self-test
./build.sh --install  # also copies the app into ~/Applications
```

The app is not signed with a developer certificate, so the first time you open
it macOS may ask you to confirm: right-click the app and choose Open.

## How it is checked

- `Sources/Library.swift` holds the plain logic: file types, time formatting,
  the "time left" wording, where to carry on from, the order of Continue
  watching, finding the next episode, and reading subtitle files.
  `--self-test` checks it, and `build.sh` stops if any check fails.
- GitHub Actions builds the app on a Mac, runs the self-test and draws both
  rooms on every push.
- Dimming, the wall colour, Continue watching, the next-episode card,
  automatic subtitles (English and Chinese) and switching videos were checked by
  hand on macOS 27 with three test clips.

## Files

| File | What is in it |
|---|---|
| `Sources/main.swift` | The app, its menus and the two command-line modes |
| `Sources/PlayerView.swift` | The window: the room's lights, opening files, subtitles, playback commands, drag and drop |
| `Sources/Ambient.swift` | Reads the colour at the edges of the picture |
| `Sources/Shelf.swift` | Continue watching, its thumbnails, and the next-episode card |
| `Sources/Scene.swift` | The painted room, its day and evening colours, and the glow on the wall |
| `Sources/Library.swift` | Plain logic that the self-test covers |
| `Sources/SelfTest.swift` | The self-test |
| `scripts/MakeIcon.swift` | Draws the app icon |
| `PRODUCT.md` | Who the player is for and what it will and will not do |

## Limits

- Formats are limited to what macOS can play (see above).
- Subtitles inside the video file itself are shown by the standard player
  controls only when macOS can read them; styled subtitle formats (ASS/SSA) are
  not read.
- Remembered positions are stored by file path, so a file that is moved or
  renamed starts from the beginning.

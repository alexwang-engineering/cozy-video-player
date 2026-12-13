# Tonight

*(Called Cozy Video Player until December 2026.)*

A Mac video player for the videos you already have, made for the evening.

When you open it, it draws the rest of your evening as a line. Every video you
stopped part-way through is a bar that starts at "now" and is as long as the
time it has left, with the clock time it would end. You can see at a glance
what you can still finish before bed.

When a video plays, there is nothing around it but its own light: a soft, live
copy of the picture fills the window, so a green park scene lights the window
green and a sunset lights it amber.

It only opens video files that are already on your Mac. It does not download,
upload or connect to anything.

![The start screen: four unfinished videos as bars from "Now", each as long as its time left, with the clock time it ends; a dashed bar shows the next video in the folder](docs/tonight.png)

| Playing | Paused |
|---|---|
| ![A film playing with a subtitle; the window around the picture glows green, the colour of the scene](docs/playing.png) | ![The same film paused: the light dims and the title, time left and end time come back](docs/paused.png) |

These are screenshots of the app on macOS 27 (taken in the afternoon, so the
heading says "This afternoon"; after 5 pm it says "Tonight"). The test videos
were made from stills of the Blender Foundation's open films, used under
Creative Commons licences:
[Tears of Steel](https://commons.wikimedia.org/wiki/File:Tears_of_Steel_frame_01_2a.jpg)
(© Blender Foundation | mango.blender.org, CC BY 3.0),
[Sintel](https://commons.wikimedia.org/wiki/File:Sintel-screenshot-1.jpg)
(© Blender Foundation | www.sintel.org, CC BY 3.0),
[Big Buck Bunny](https://commons.wikimedia.org/wiki/File:Big.Buck.Bunny.-.Frank.Rinky.Gimera.png)
(© Blender Foundation | www.bigbuckbunny.org, CC BY 3.0) and
[Elephants Dream](https://commons.wikimedia.org/wiki/File:Elephants_Dream_s5_both.jpg)
(Ton Roosendaal et al., CC BY 2.5). The subtitle lines are made up for the test.

## What it does

- **Tonight.** The start screen lists the videos you stopped part-way through,
  newest first, each with the frame where you stopped. Bars are drawn to scale
  on a clock with half-hour marks. Click a row (or press Return) to carry on;
  right-click to remove it. The clock and end times move on while the window is
  open.
- **The picture's light.** While playing, the window around the picture is a
  blurred copy of the frame, updated four times a second. Pausing dims it and
  brings back the title, the time left and when it would end. It can be turned
  off in the View menu.
- **Next episode.** When a video ends, a card offers the next video in the same
  folder, in Finder's name order (so E2 comes before E10). It starts by itself
  after 8 seconds unless you press Not now. Playback > Play Next Episode
  Automatically turns that off.
- **Subtitles without setup.** An `.srt` or `.vtt` file next to the video with
  the same name is used by itself. Files in UTF-8, UTF-16, GB18030 (common for
  Chinese subtitles) and Windows-1252 are read correctly. You can also drop a
  subtitle file on a playing video, choose one from the Subtitles menu, and make
  the text bigger or smaller.
- Carries on exactly where you stopped, even when the same file is reached
  through a different path (for example `/tmp` and `/private/tmp`).
- Words around the picture and the pointer fade after 2.5 seconds without mouse
  movement. Keyboard: Space plays or pauses, Left and Right skip 10 seconds, Up
  and Down change the volume, Command-Right opens the next video in the folder,
  Command-Delete goes back to Tonight. Speed can be set from 0.5× to 2×. Full
  screen and picture in picture work.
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
./build.sh            # builds build/Tonight.app and runs the self-test
./build.sh --install  # also copies the app into ~/Applications
```

The app is not signed with a developer certificate, so the first time you open
it macOS may ask you to confirm: right-click the app and choose Open.

## How it is checked

- `Sources/Library.swift` holds the plain logic: file types, time formatting,
  "time left", where to carry on from (including linked folders), the order of
  the Tonight list, the scale of its bars and its half-hour marks, the heading
  for the time of day, finding the next episode, and reading subtitle files.
  `--self-test` checks it, and `build.sh` stops if any check fails.
- GitHub Actions builds the app on a Mac, runs the self-test and draws the
  start screen on every push.
- The Tonight screen, carrying on, the picture's light while playing and
  paused, subtitles, the next-episode card and its countdown were checked by
  hand on macOS 27 with four test videos.

## Files

| File | What is in it |
|---|---|
| `Sources/main.swift` | The app, its window, menus and the two command-line modes |
| `Sources/PlayerView.swift` | The window's two states, opening files, subtitles, playback commands, drag and drop |
| `Sources/TonightView.swift` | The Tonight screen, its rows and thumbnails, and the next-episode card |
| `Sources/Ambient.swift` | Takes the soft copy of the picture and shows it around the video |
| `Sources/Theme.swift` | Colours, type and the evening sky |
| `Sources/Library.swift` | Plain logic that the self-test covers |
| `Sources/SelfTest.swift` | The self-test |
| `scripts/MakeIcon.swift` | Draws the app icon (the Tonight screen in miniature) into AppIcon.iconset |
| `PRODUCT.md` | Who the player is for and what it will and will not do |
| `docs/design/` | How this design was chosen, with the three directions that were shown |

## Limits

- Formats are limited to what macOS can play (see above).
- Styled subtitle formats (ASS/SSA) are not read.
- A file that is moved or renamed starts from the beginning.

## Licence

The code is under the [MIT licence](LICENSE). The film stills in `docs/` belong
to their makers and stay under the Creative Commons licences named above.

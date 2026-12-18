# Tonight

[![Build and self-test](https://github.com/alexwang-engineering/tonight-video-player/actions/workflows/ci.yml/badge.svg)](https://github.com/alexwang-engineering/tonight-video-player/actions/workflows/ci.yml)
[![License: MIT](https://img.shields.io/badge/License-MIT-blue.svg)](LICENSE)
![macOS 13 or later](https://img.shields.io/badge/macOS-13%2B-lightgrey.svg)
![Swift, AppKit, AVFoundation](https://img.shields.io/badge/Swift-AppKit%20%C2%B7%20AVFoundation-orange.svg)

<img src="AppIcon.iconset/icon_256x256@2x.png" width="128" align="right" alt="Tonight's icon: an evening sky with an amber line and three bars">

A Mac video player for the videos you already have, made for the evening.

When you open it, it draws the rest of your evening as a line. Every video you
stopped part-way through (at least 5 seconds in, with at least 15 seconds to
go) is a bar that starts at "now" and is as long as the
time it has left, with the clock time it would end, so you can see at a glance
what you can still finish before bed. When a video plays, there is nothing
around it but its own light.

It only opens video files that are already on your Mac. It does not download,
upload or connect to anything.

*(Called Cozy Video Player until December 2026.)*

![The Tonight screen at 17:27: four unfinished videos as bars from "Now", each as long as its time left, with the time it ends; dashed bars show the next video in each folder](docs/screenshots/tonight.jpg)

## Build it

There is no download yet; you build it on your own Mac in about a minute. You
need the Command Line Tools (`xcode-select --install`). Xcode is not needed.

```bash
git clone https://github.com/alexwang-engineering/tonight-video-player.git
cd tonight-video-player
./build.sh --install     # builds Tonight.app, runs the self-test, copies it to ~/Applications
open ~/Applications/Tonight.app
```

A build made on your own Mac opens without the "unidentified developer"
warning. To update later: `git pull && ./build.sh --install`.

## Highlights

- **The evening as a line.** The start screen answers the question you have at
  night: what can I still finish? Bars are drawn to scale on a clock with
  half-hour marks, and the clock and end times move on while the window is open.
- **The picture's own light.** While playing, a soft live copy of the frame
  fills the window around the picture, so a park scene lights the window green
  and a sunset lights it amber.
- **Carries on to the second**, even when the same file is reached through a
  different path (for example `/tmp` and `/private/tmp`).
- **Next episode** from the same folder, in Finder's order (E2 before E10),
  after an 8-second countdown you can stop.
- **Subtitles without setup**: `.srt` and `.vtt` next to the video load by
  themselves, in UTF-8, UTF-16, GB18030 or Windows-1252, so Chinese subtitles
  show correctly.
- **Gets out of the way**: the words around the picture and the pointer fade
  after 2.5 seconds without mouse movement.
- **Plain errors**: when macOS cannot read a file, it says which kind of file
  works instead.
- **No network**: no accounts, no analytics, no update checks.
- Native AppKit and AVFoundation, about 1,900 lines of Swift, built with
  `swiftc` alone, with a self-test that `build.sh` runs on every build.

## How it works

### The Tonight screen

The start screen ([`Sources/TonightView.swift`](Sources/TonightView.swift))
lists the videos you stopped part-way through, newest first, with the frame
where you stopped (cached in Application Support).

- **Bar length is time left.** The scale is 14 points per minute, shrunk only
  when the longest bar would not fit
  ([`Tonight.pointsPerMinute`](Sources/Library.swift)).
- **End times are clock times** in your Mac's own format (17:34 or 5:34 PM).
- **Next in folder.** If the folder has a next video, its length is read in the
  background and drawn as a dashed bar after the first, with the time both
  would be finished by.
- **The heading follows the time of day**: "This morning", "This afternoon",
  then "Tonight" from 5 pm until early morning.
- Click a row or press Return to carry on; right-click to remove it.

When nothing is half-watched, the screen says so and offers one button:

![The start screen with nothing to carry on with: "Nothing half-watched", a short hint and a Choose a video button](docs/screenshots/nothing-half-watched.jpg)

### The picture's light

Four times a second [`AmbientSampler`](Sources/Ambient.swift) takes the newest
frame from an `AVPlayerItemVideoOutput`, shrinks it to 96 × 54 pixels, blurs it
with Core Image, lifts its saturation a little, and hands it to the window's
background layer. Stretched over the whole window with smooth scaling, that tiny
copy becomes a soft field of the picture's own colours. A cross-fade of 0.6 s
keeps cuts from flashing, and a light shade at the top and bottom keeps the
title and controls readable.

The same window, four scenes:

![Four screenshots of the same window: a misty factory gives a grey glow, orange rooftops an amber glow, a blue scrapyard a blue glow, a sunny meadow a green glow](docs/screenshots/light-four-scenes.jpg)

It can be turned off in **View → Fill the Window with the Picture's Light**
(left: off, right: on):

![The same frame with the light off, on a plain dark background, and on, with the window glowing in the scene's colours](docs/screenshots/light-off-and-on.jpg)

### Playing and paused

The picture keeps its own shape and sits in the middle of the window. The
standard macOS playback controls appear when you move the mouse. Pausing dims
the light and brings back the title, the time left and when it would end:

![Paused: the light dims; at the top, "Tears of Steel" and "Paused · 7 min left · ends 17:34"](docs/screenshots/paused.jpg)

![Playing: orange rooftops, an amber glow around the picture, a subtitle line and a short note after skipping forward](docs/screenshots/playing.jpg)

Keyboard: Space plays or pauses, Left and Right skip 10 seconds, Up and Down
change the volume, Command-Right opens the next video in the folder,
Command-Delete goes back to Tonight. Speed goes from 0.5× to 2×. Full screen and
picture in picture work. Command-O opens a video (File › Open Recent keeps the
last 8), Shift-Command-S chooses a subtitle file, Shift-Command-+ and
Shift-Command-− resize the subtitles, and Control-Command-F is full screen.

### Next episode

When a video ends, a card offers the next video in the same folder and starts
it after 8 seconds unless you press Not now (Return plays now, Esc stays). It
sits at the top right so it never covers the playback bar.
**Playback → Play Next Episode Automatically** turns the countdown off.

![At the end of Elephants Dream, a card at the top right: "Up next in this folder: Sintel. Starts in 5 seconds", with Play now and Not now](docs/screenshots/next-episode.jpg)

### Subtitles

[`Subtitles`](Sources/Library.swift) reads SRT and WebVTT: it strips styling
tags such as `<i>` and `{\an8}`, finds the line for the current time by binary
search, and tries UTF-8, UTF-16 (by its byte-order mark), GB18030 and
Windows-1252 in turn. A file next to the video with the same name loads by
itself; you can also drop one on a playing video or choose one from the
Subtitles menu, and make the text bigger or smaller.

![A Sintel scene with a Chinese subtitle line read from the .srt file next to the video](docs/screenshots/subtitles-chinese.jpg)

### When a file cannot be played

Tonight uses the video support built into macOS and adds no decoders. MP4, MOV
and M4V play reliably; AVI, MKV and WEBM play only when macOS can read what is
inside them. When it cannot, the player says so and what to try instead:

![The start screen with the message "This video could not be played: macOS cannot read what is inside this MKV file. MP4, MOV and M4V files work best."](docs/screenshots/cannot-play.jpg)

If you need every format, [IINA](https://iina.io) or
[VLC](https://www.videolan.org) will play more files than this player does.

## How the design was chosen

Three directions were drafted, each with its start screen and its playing
screen: a small cinema, a window made only of light, and the evening drawn as a
line. The build takes the start screen from the third and the playing screen
from the second. The drafts, the brief and the polish notes are in
[`docs/design/`](docs/design/).

| A · Little cinema | B · Only light | C · Tonight |
|---|---|---|
| ![Draft A: velvet curtains, a marquee and ticket stubs](docs/design/redesign-2026-12/a-cinema.jpg) | ![Draft B: the window takes the colour of the picture](docs/design/redesign-2026-12/b-light.jpg) | ![Draft C: unfinished videos as bars on a clock](docs/design/redesign-2026-12/c-tonight.jpg) |

## How it is checked

- `Sources/Library.swift` holds the plain logic: file types, time formatting,
  "time left", where to carry on from (including linked folders), the order of
  the Tonight list, the scale of its bars and its half-hour marks, the heading
  for the time of day, finding the next episode, and reading subtitle files.
  `--self-test` checks it, and `build.sh` stops if any check fails.
- GitHub Actions builds the app on a Mac, runs the self-test and draws the
  start screen on every push.
- Every screenshot in this README is of the app running on macOS 27.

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
| `docs/design/` | How the design was chosen, with the three drafts |

## Limits

- Formats are limited to what macOS can play (see above).
- Styled subtitle formats (ASS/SSA) are not read.
- A file that is moved or renamed starts from the beginning.

## Credits and licence

The code is under the [MIT licence](LICENSE).

The test videos in the screenshots were made from stills of the Blender
Foundation's open films, used under Creative Commons licences:
[Tears of Steel](https://commons.wikimedia.org/wiki/File:Tears_of_Steel_frame_01_2a.jpg)
(© Blender Foundation | mango.blender.org, CC BY 3.0),
[Sintel](https://commons.wikimedia.org/wiki/File:Sintel-screenshot-1.jpg)
(© Blender Foundation | www.sintel.org, CC BY 3.0),
[Big Buck Bunny](https://commons.wikimedia.org/wiki/File:Big.Buck.Bunny.-.Frank.Rinky.Gimera.png)
(© Blender Foundation | www.bigbuckbunny.org, CC BY 3.0) and
[Elephants Dream](https://commons.wikimedia.org/wiki/File:Elephants_Dream_s5_both.jpg)
(Ton Roosendaal et al., CC BY 2.5). The subtitle lines are made up for the
test. These stills belong to their makers and stay under those licences.

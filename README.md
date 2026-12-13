# Cozy Video Player

A small Mac video player with a painted room around it: a window with hills,
a hanging lamp, a plant and a mug. In the daytime the room is light; when the
Mac is in Dark Mode it becomes evening, the lamp glows and the moon comes out.

It only opens video files that are already on your Mac. It does not download,
upload or connect to anything.

| Daytime | Evening |
|---|---|
| ![The player in its daytime room, with nothing loaded](docs/room-day.png) | ![The player in its evening room, with nothing loaded](docs/room-evening.png) |

![The player playing a sample clip in the evening room](docs/playing.jpg)

The room is drawn in code (`Sources/Scene.swift`); there are no picture files.
The two room pictures above are drawn by the app itself with `--snapshot`, and
the third is a screenshot of it playing a test clip.

## What it does

- Opens a video by drag and drop, from the Open button, from File > Open Recent,
  or from Finder with Open With.
- Carries on where you stopped. If you close a video part-way through, it starts
  from that point the next time. A video you finished starts from the beginning.
- Keyboard: Space plays or pauses, Left and Right skip 10 seconds, Up and Down
  change the volume. Speed can be set from 0.5× to 2× in the Playback menu.
- Full screen and picture in picture.
- Says plainly when a file cannot be played, and why.

## Which files play

MP4, MOV and M4V play reliably. AVI, MKV and WEBM files open only when macOS can
read what is inside them, because the player uses the video support built into
macOS and adds none of its own. When it cannot, the player says so.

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

- `Sources/Library.swift` holds the plain logic (file types, time formatting,
  skipping, volume steps, where to carry on from, the recent list).
  `--self-test` runs 25 checks on it, and `build.sh` stops if any of them fails.
- GitHub Actions builds the app on a Mac, runs the self-test and draws both
  rooms on every push.
- Playing, pausing, skipping, speed, carrying on after a restart and the
  message for an unplayable file were checked by hand on macOS 27.

## Files

| File | What is in it |
|---|---|
| `Sources/main.swift` | The app, its menus and the two command-line modes |
| `Sources/PlayerView.swift` | The window: layout, opening files, playback commands, drag and drop |
| `Sources/Scene.swift` | The painted room and its day and evening colours |
| `Sources/Library.swift` | Plain logic that the self-test covers |
| `Sources/SelfTest.swift` | The self-test |
| `scripts/MakeIcon.swift` | Draws the app icon |

## Limits

- No subtitles from separate `.srt` files.
- No playlist: one video at a time.
- Remembered positions are stored by file path, so a file that is moved or
  renamed starts from the beginning.

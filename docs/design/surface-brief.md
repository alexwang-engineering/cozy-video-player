# Surface brief: the player window

Scope: the one window of the app: start screen, watching, end of a video, errors.
Mode: Experience while watching (the picture leads, chrome recedes);
Operate on the start screen (find and resume a video fast).
Audience and scene: one person, evening, laptop on a sofa or desk, often in a dim room.
Job: resume or open a video in seconds, then disappear.
Constraints: native AppKit, no network, no image files for the room, macOS 13+.

## Direction contract
- THESIS: The window is a room you watch in, not a control panel. Refuses the
  category default of a black box with a toolbar.
- OWN-WORLD: The existing painted room (wall, window with hills, hanging lamp,
  plant, mug) in two lights, day and evening. A dark frame holds the screen.
  Serif for names and headings, system sans for everything else. Colour comes
  from the room and, while playing, from the video itself.
- STORY: I open it, see the frame where I stopped, click it, and the room goes
  quiet around the picture. When the episode ends the next one is offered.
- FIRST VIEWPORT: The room with the dark frame in the middle. Inside the frame,
  "Continue watching" with up to four cards (still frame, name, time left), and
  one way to open something else. First run: one line and one button instead.
- FORM: seed: none (pinned), "Cozy Video Player" (the product name and the
  existing room the user asked to improve, not replace).
- FINISH: "unreviewed and undocumented is unfinished; this build ends with the
  finish review, the verdict, DESIGN.md, and every shipping raster carrying its
  provenance"

Signature interaction: room lights dim on play and the wall glows with the
picture's colour; both come back on pause.

# Polish log — room, glow, Continue watching (December 2026)

Checked against impeccable's craft floor by looking at screenshots of the
running app on macOS 27, evening light, window about 1630×1180 pt.

## Round 1

1. The wall glow was invisible. A radial gradient centred on the frame faded to
   nothing before it reached the strip of wall the frame leaves uncovered.
   Fixed: the glow is now a shadow of the frame's own rounded rectangle
   (radius 70), so the light hugs the frame edges like a real spill.
2. After switching videos, the last subtitle line of the previous video stayed
   on screen. Fixed: loading a video and going back to Continue watching both
   clear the subtitle.
3. The words around the screen stayed readable over the dimmed room: they switch
   to the evening ink while the room is dark, then fade out after 2.5 s idle.
   No change needed.

## Round 2

- Glow takes amber, pink and teal correctly from three test clips.
- Continue watching: picture, progress line and "Under a minute left" are
  correct; finished videos leave the list.
- Next-up card: "Starts in 1 second" (singular is right), Play now and Not now
  reachable by keyboard (Return, Esc).
- Chinese subtitles from an `.srt` render with a shadow and stay inside the
  picture.

Nothing left worth changing at this size.

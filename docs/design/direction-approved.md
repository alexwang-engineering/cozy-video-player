# Direction approved — full UI redesign (13 December 2026)

The user asked: "可以 继续设计 把整个ui从头开始" (go on designing, redo the whole UI from scratch).

Shown: three direction drafts, each with the start screen and the playing screen
(`redesign-2026-12/a-cinema.jpg`, `b-light.jpg`, `c-tonight.jpg`; how they were
derived is in `redesign-2026-12/directions.md`).

- A · Little cinema — velvet curtains, marquee, ticket stubs, house lights.
- B · Only light — no room; the window is made of the picture's light.
- C · Tonight — the evening drawn as a line; bar length = time left.

User's choice, in her words: first "混合" (mix), then "C 首页 + B 播放"
(C's start screen + B's playing screen).

So the build is:
- **Start screen = Tonight.** Every unfinished video is a bar starting at "now",
  as long as its time left, with the clock time it would end; the most recent
  one is highlighted; the next video in the folder shows as a dashed extension.
- **Playing = Only light.** No painted room. The picture sits in the window and
  its own light (a blurred, live copy of the frame) fills everything around it.
  Words around it fade while watching.
- The old painted room (window, lamp, plant, mug) is retired.

(Earlier round, 13 December 2026, morning: card 1 "room + Continue watching",
chosen by Claude under the user's delegation "你自己设计"; superseded by this.)

## Name (13 December 2026)

Asked "把名字改改" (change the name). Offered Tonight, Afterglow, Nightlight and
Bedtime (Dusk and Aurora were left out because Mac video players already use
them). Her choice: **Tonight**. The icon was redrawn to match: the Tonight
screen in miniature, an evening sky with the amber Now line and three bars.

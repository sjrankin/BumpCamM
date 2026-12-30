# BumpCamM

A Swift port of BumpCamG for iOS 26 and macOS 26: a live camera feed, a video or a still image drawn
as a grid of lit 3D shapes. SwiftUI interface, Metal rendering, no third-party code.

## Run

Open `BumpCamM.xcodeproj` and run the `BumpCamM` scheme on My Mac or an iOS device. The iOS
Simulator has no camera, so it shows the demo pattern, an image or a
video.

## How it works

1. The `pixellate` compute kernel averages the source down to one pixel per grid cell.
2. Instanced vertex shaders read that cell's color, scale the shape and lift it by the chosen
   channel (brightness, red, green, blue, saturation, colorfulness or hue).

The "None" shape shows the image or video itself, unaltered and fitted to the window.

"Size from" varies each shape's size by one of the same channels, and "Size mode" sets the
direction. "Reduce" runs from 20% of "Shape size" at a value of 0 to 100% at a value of 1;
"Enlarge" runs from 100% to 200%, so large shapes overlap their neighbors. In the two wireframes it instead marks each node with a dot
sized this way. It is an addition to BumpCamG and is saved with the other settings.

## Controls

| Action | Mac | iPhone and iPad |
| --- | --- | --- |
| Rotate | drag | drag |
| Move the image | Command-drag, right or middle drag, trackpad scroll | two-finger drag |
| Zoom | mouse wheel, pinch | pinch |
| Reset view | double-click, Command-0 | double-tap |

On the Mac, `H` shows or hides the controls, Command-O opens an image or video, Command-S saves the
picture and Command-T starts the tour. Images and videos can also be
dropped on the picture.

## Images and videos

The "Input" menu lists the sources and has "Load Image…" and "Load Video…" (on iOS also "Choose
from Photos…"). A video plays in a loop, silent until unmuted, and is drawn like the live camera, except that
"Mirror camera" does not apply to it.

While a video is shown, a floating bar at the bottom has play and pause (Space), skip back and
forward 10 seconds, a scrubber with the elapsed and total time, and mute.

## Differences from BumpCamG

- The tour heads for detail instead of visiting every part of the picture equally: at each turn
  it tries courses and takes the one with most to see. It also turns a little more tightly.
- The controls are a native inspector (a sheet on iPhone) with a toolbar button, not an overlay.
- Videos can be loaded, and iOS can also load from Photos.
- The last opened image and video are copied into the app's Application Support folder, so they can be
  restored by the sandboxed app.

## Test options

    BumpCamM.app/Contents/MacOS/BumpCamM --image=PATH --shape=Stars --height=Hue --size=Red --size-mode=Enlarge \
        --columns=96 --mode=Grayscale --invert-height --orbit=20,-15 --delay=2 --shot=out.png [--shot-ui]

Debug builds on the Mac are not sandboxed, so these paths work. Release builds are sandboxed.
`--shot-ui` is Mac only.

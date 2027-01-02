# BumpCamM
Stuart Rankin\
December 2026

## Summary
A Swift port of BumpCamG for iOS 26 and macOS 26: a live camera feed, a video or a still image drawn
as a grid of lit 3D shapes. SwiftUI interface, Metal rendering, no third-party code. Ported via Claude.

Functionality between the Godot version and this version was preserved as best possible. Some new functionality was added to this version. Graphics are very similar but given the different engines involved, there will be some differences. Performance is roughly equal.

Metal was used extensively for this version.

Please refer to the [BumpCamG](https://github.com/sjrankin/BumpCamG) README  for information on the general usage and what to expect.

The user interface for BumpCamM is very different from BumpCamG - BumpCamM makes use of standard macOS and iOS frameworks. BumpCamG uses Godot's built-in framework.

### High-Level Delta between BumpCamM and BumpCamG
1. BumpCamM supports video files (which can be read in via the Finder or dragging and dropping). BumpCamG does not have the functionality.
2. When playing videos, BumpCamM provides a video player control. Since BumpCamG does not support external video files, the player control is not present. The play control is also not visible during live-views.
3. The user interface of BumpCamG is perfectly functional but really small. It also doesn't look inviting. BumpCamM uses standard Apple controls/views and is easier to use and maintain.
4. BumpCamM adds a size option that changes the size of individual nodes depending on criteria selected by the user. So, if the user enables the option and selects "Brightness", bright (as per HSB) nodes will be enlarged (or reduced, depending on another setting).
5. BumpCamM supports display of pictures/videos without any processing. I'm not sure if this is useful, but here it is.

### Screen Capture (macOS only)
Choose **Screen Capture…** from the Input menu or the File menu (Shift-Command-C), then pick
another application's window, or a display, from the list. The first time, macOS asks you to
allow screen recording; turn BumpCamM on in System Settings and reopen it. A display is shown
without BumpCamM's own windows. The picture follows the window as it
changes and is resized. **Show pointer** includes the mouse pointer. No audio is captured.
A capture is not reopened at the next launch; choose it again.

Video of BumpCamM capturing the output of [Celebrate](https://github.com/sjrankin/Celebrate) and rendering in 3D blocks.

https://github.com/user-attachments/assets/953bf0a6-af9b-434c-955b-f3fb8bdd1cbc


### Targets
The point of BumpCamM is to have an Apple-native version of BumpCamG. Therefore, this app will not work on anything other than macOS, iOS, and iPadOS (all version 27 or higher).

#### macOS
BumpCamM works best on macOS - Macintoshes generally are more conducive to heavy-duty graphics processing. On my Mac Mini M2 Pro with 32GB RAM, BumpCamM gets a consistent 60 frames/second most of the time (>95%). Newer systems should match that.

Video of BumpCamM processing a still image.

https://github.com/user-attachments/assets/b116b503-db0f-423b-af29-8817d11bfbdf

Video of BumpCamM processing a live view. (The video turns around and looks at itself on the Mac.)

https://github.com/user-attachments/assets/16534ba3-8fd3-4a31-9ce1-98e695fceb82

Video of BumpCamM processing a public domain video.

https://github.com/user-attachments/assets/55f5cc47-f1a4-4783-bcbe-6bbacb858005

And, because I like it, the Tour mode is still present. Here is Hokusai's Great Wave off Kanagawa toured in 3D. (You can run the Tour mode with live videos and dropped videos, but it can be a little disorienting...)

https://github.com/user-attachments/assets/fa467f00-d810-4457-bd26-4d2656b7c64f

#### iOS/iPadOS
(I only captured videos on my phone but do not expect an iPad to be slower or worse than what you see here.)

BumpCamM works fine on iPhones but the user interface overlaps the view when it is enabled. This is by design and expected given the size constraints involved. I used an iPhone 14 Pro Max for my testing and in relatively simple scenes, got 60 frames/second. More complex scenes drove the frames/second down to 20 momentarily. More recent phones should perform better.

Video of BumpCamM running on an iPhone 14.

https://github.com/user-attachments/assets/0785dcc8-e879-4ff4-91ec-c8ff9c5d932c










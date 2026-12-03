# 60-second demo: airplane mode

One continuous screen recording, no editing, one take. The point is to show that the on-device path summarizes and categorizes with no network at all.

## Before you record

- [ ] Phone has Gemini Nano and the app is installed with `flutter run -d <device-id> --release` (or a debug build).
- [ ] While online, open the app once. The first line reads `path: on-device`.
- [ ] Cloud fallback switch is off.
- [ ] Do not build with the key file. The cloud path is not part of this demo.
- [ ] Prepare a paragraph of 4 to 6 sentences on the phone's clipboard. Use plain, non-private text, for example a short work update.
- [ ] Notifications off (Do Not Disturb) so nothing covers the screen.
- [ ] Close the app from the recent apps list.
- [ ] Start the phone's screen recorder.

## Take (about 60 seconds)

| Time | Do | Say or show |
| --- | --- | --- |
| 0:00 | Swipe down the quick settings. Turn airplane mode on. Leave the panel open for a moment. | Airplane icon on, no Wi-Fi, no mobile data. |
| 0:08 | Open the app. | Fresh start. |
| 0:12 | Point at the first line and hold on it for a few seconds. | `path: on-device`. This is the picked path. |
| 0:20 | Point at the Cloud fallback switch. | It is off. |
| 0:25 | Tap the text box and paste. | The text is on screen. |
| 0:35 | Tap Summarize. | The spinner shows. |
| 0:40 | Wait for the card. Hold on it. | A summary and a category chip. |
| 0:50 | Swipe down the status bar once more. | Still in airplane mode. |
| 0:55 | Stop the recording. | Done. |

## If it goes wrong

Do not edit or splice. Stop and record again from the top.

- First line shows the unsupported message: the model is not ready on this phone. Turn airplane mode off, wait for the system model download to finish, reopen the app and check again before re-recording.
- An error with Retry: tap Retry once on camera if it is a one-off. If it repeats, stop and record again.

## After

- [ ] Watch the file once. Airplane mode, the path line, the switch and the result must all be visible.
- [ ] Turn airplane mode off.

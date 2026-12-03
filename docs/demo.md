# 60-second demo: cloud take

One continuous screen recording, no editing, one take. The device has no on-device model, the cloud switch is on, and the summary comes back from Gemini.

## Before you record

Run one live Summarize. Record only if that run returns a summary and a category. If it comes back overloaded, stop. Do not record a 503, and do not try again in the same sitting. Every failed call still spends free-tier quota.

- [ ] The app was started with `--dart-define-from-file=config/gemini.local.json`, and the banner reads `Cloud fallback`.
- [ ] A short work note, nothing private, is on the clipboard. Four to six plain sentences is enough.
- [ ] Notifications are off, so nothing covers the screen.
- [ ] The one live Summarize already returned a summary.

## Take (about 60 seconds)

Cold open on the home screen. The banner is already `Cloud fallback`.

![Cloud fallback banner](demo/cloud-fallback-banner.png)

| Time | Do | Say |
| --- | --- | --- |
| 0:00 | Hold on the banner. | "Cloud fallback. This note is sent to Google's Gemini API." |
| 0:10 | Tap the text box and paste. | "A short work note. Nothing private." |
| 0:20 | Tap Summarize. | "One tap." |
| 0:28 | Hold on the result card. | "A one-line summary, and a category." |
| 0:42 | Turn the cloud switch off. Hold while the banner flips. | "Switch it off. Not available on this device. Nothing is sent." |
| 0:52 | Leave the banner up. | "On a Pixel 8, a Galaxy S24, or newer, the same flow runs on the phone. No key, and no network." |
| 0:60 | Stop the recording. | |

The privacy beat looks like this. The banner has flipped to `Not available on this device`, and the switch is off. The error card under the note is the overload from the shot below, still on screen.

![Cloud switch off](demo/cloud-switch-off.png)

## Same script, on device

The identical script is the on-device take later. The lines do not change. The only difference is the banner text: `On this phone` instead of `Cloud fallback`.

## What an overload looks like

An overloaded reply (HTTP 503) is tried once more on its own. During that wait the loading card says `Retrying`. This still is the screen after that retry also failed: the error names status 503, and Retry is there for a later tap. It is the overload behavior, kept on purpose.

![Overloaded cloud summary](demo/cloud-summarize-503.png)

## Unsupported

With the switch off and no on-device model, the banner stays `Not available on this device` and Summarize cannot run. Nothing is sent.

![Emulator, cloud switch off](demo/emulator-unavailable.png)

## After one green run

The result-card still is not in this folder yet. After a single live Summarize returns a summary, add that screenshot, commit it on its own, and then record. Record only if that run returned a summary.

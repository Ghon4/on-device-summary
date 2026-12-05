# On-device summary

[![tests](https://github.com/Ghon4/on-device-summary/actions/workflows/tests.yml/badge.svg)](https://github.com/Ghon4/on-device-summary/actions/workflows/tests.yml)

Write-up: https://ghon4.github.io/ai-projects/work/on-device-summary/

Paste a note, get a one-line summary and a category (work, personal, idea or other). On a supported Android phone this runs on the phone itself, with no network, so it works in airplane mode. A cloud fallback exists, but it is off by default and only runs if you turn it on.

## Demo

![Cloud fallback on an emulator: a note is pasted, one tap summarizes it, and the switch is turned off](docs/demo.gif)

The cloud path on an emulator, one take: the banner says `Cloud fallback`, one tap gives a summary and a category, and switching it off turns the banner to `Not available on this device` and sends nothing. The full-speed take is on the write-up page.

## How it decides

The status at the top of the screen shows where a summary runs. The choice is made from two facts: whether this phone can run the on-device model right now, and whether the cloud switch is on.

| On-device model ready | Cloud switch | Path | What you see |
| --- | --- | --- | --- |
| Yes | Off | On-device | `On this phone`. The summary runs here. The text never leaves this phone. |
| Yes | On | On-device | `On this phone`. The switch does not override a working phone. |
| No | On | Cloud fallback | `Cloud fallback`. The summary is sent to Google's Gemini API. |
| No | Off | Unsupported | `Not available on this device`. On-device is not available here, and cloud fallback is off. Nothing is sent. |

"Ready" means Android reports both ML Kit GenAI features as `available`. Only then does a summary run on-device. The other three states still count as not ready for that choice, but the screen treats them differently:

| Model status | What the screen offers |
| --- | --- |
| `available` | `On this phone`. Summarize works. |
| `downloadable` | A "Download the on-device model" card with a Download button. The banner says `Model not downloaded yet` (unless the cloud switch is on, then it says `Cloud fallback`). |
| `downloading` | The same card shows progress, and Summarize is disabled. The status is re-read every couple of seconds while the screen is in front, and the banner flips to `On this phone` by itself when the model is ready. |
| `unavailable` | The phone has no on-device model to offer. `Not available on this device`, unchanged. |

A successful download turns a downloadable phone into an on-device one. It does not change the decision order above.

If the phone is offline, the card says so and does not start a download. One tap starts one download attempt for both features (summarization and the prompt model). If it fails, the card shows an error with a Retry button. Nothing is retried in the background.

## Architecture

```mermaid
flowchart TD
  ui[Home screen] --> ctrl[Summary controller]
  ctrl --> cap[Capability service]
  cap --> probe[ML Kit status probe]
  probe --> chan[Platform channel ondevice_ai/genai]
  chan --> kotlin[GenAiChannel.kt]
  kotlin --> nano[On-device model, Gemini Nano via AICore]
  ctrl -->|path is on-device| od[On-device summarizer]
  od --> chan
  ctrl -->|path is cloud, switch on| guard{Cloud guard}
  guard -->|switch on| cloud[Cloud summarizer]
  guard -->|switch off| blocked[Unavailable message]
  cloud --> http[HTTP POST to Gemini API]
  ctrl -->|path is unsupported| blocked
```

![Container view: the home screen and summary controller call a capability service, which picks the on-device path through the ondevice_ai/genai platform channel to GenAiChannel.kt and Gemini Nano on AICore, or the cloud summarizer, which posts to the Gemini API](docs/architecture.png)

Container view. Solid lines are in-process calls; the dashed blue line is the cloud path, taken only when the switch is on and the model is not available.

- `lib/src/capability` asks the platform for the model status (available, downloadable, downloading or unavailable), starts the download, and keeps the status fresh while a download runs.
- `lib/src/summarizer` holds the two summarizers and the controller that runs one summary at a time.
- `lib/src/providers.dart` wires them together. `httpPostProvider` is the only place the app can send anything over the network.
- `android/.../GenAiChannel.kt` answers the `ondevice_ai/genai` channel using the ML Kit GenAI summarization and text generation libraries. The summary is one English bullet. The category comes from the text generation model, asked for one word from the fixed set. If the category call fails, the summary is still shown and the category is `other`.

### The no-network guarantee

On the on-device path nothing is sent over the network:

- The on-device summarizer only talks to a platform channel. It has no HTTP client.
- The cloud summarizer is read only when the chosen path is cloud. The provider that builds it refuses to build while the switch is off, so a stray read cannot produce an object that can send.
- The cloud switch starts off on every launch and is not saved.
- The model download is started through the ML Kit GenAI download calls and carried out by the system. The app adds no HTTP code for it. The only extra platform call is a local check of whether the phone has a network, which needs the `ACCESS_NETWORK_STATE` permission and sends nothing.

`test/offline_path_test.dart` checks all of this: with the switch off, or on-device working, the cloud summarizer is never built and no request is made.

## Setup

You need the Flutter SDK (Dart 3.13 or newer) and, to run the on-device path, an Android phone with Gemini Nano (see known limits).

```
flutter pub get
flutter test
flutter analyze
flutter run -d <device-id>
```

`flutter devices` lists device ids. The app builds with Android minSdk 26 and compile and target SDK 36.

On a computer or a phone without the on-device model the app still runs and shows the unsupported message. For example, `flutter run -d windows` opens the desktop window.

### Optional: cloud fallback key

The cloud path needs a free-tier Gemini API key. The key is read from a local file that git ignores:

```
copy config\gemini.local.json.example config\gemini.local.json
```

Put the key in `GEMINI_API_KEY`, then run:

```
flutter run -d <device-id> --dart-define-from-file=config/gemini.local.json
```

Without the file the key is empty. If the switch is on and the key is empty, the screen says so and sends nothing. The key goes out in a request header and is never logged. The model name is one constant in `lib/src/summarizer/cloud_summarizer.dart`.

## Check offline mode on a phone

Use a phone where the status reads `On this phone` while online.

1. Install and open the app once with a connection. Confirm the status reads `On this phone`, and the cloud fallback switch is off.
2. Turn on airplane mode. Turn Wi-Fi off too if it switched itself back on.
3. Close the app from the recent apps list and open it again.
4. The status must still read `On this phone`.
5. Paste a few sentences and tap Summarize. A summary and a category chip appear.
6. Optional: run `adb shell dumpsys connectivity` before and after to confirm there is no active network, or watch the phone's data-usage counter for the app stay at zero.

If step 1 shows a "Download the on-device model" card instead, tap Download with a connection and wait until the status reads `On this phone`. If step 4 shows `Not available on this device`, this phone has no on-device model to offer.

The 60-second script is [docs/demo.md](docs/demo.md), written as the cloud take. For this check, use the same script. Only the banner text differs: `On this phone` instead of `Cloud fallback`.

## Tradeoffs

On-device:

- The text never leaves the phone. No account, no key, no connection needed once the model is on the phone.
- It costs nothing per use and works in airplane mode.
- It only runs on phones that have Google's on-device model, which today means recent flagship phones. The model is a multi-gigabyte system download managed by Android, not by this app.
- The model is small. It handles short and medium text and gives short, plain summaries. Quality is below a large cloud model.

Cloud fallback (Gemini free tier):

- Works on any phone with a connection, with a larger model and longer input.
- The text is sent to Google. On the free tier, Google may use the content to improve its products, so do not paste anything private. That is why the path is opt-in and off by default.
- Free-tier request limits apply, and it needs a connection.
- An overloaded reply (HTTP 503) is tried once more after about 3 seconds. The loading card says Retrying during that wait. If the second try also fails, the error card offers a manual Retry, and that tap runs the same two tries again. Other errors are not retried. The cloud-take script and the emulator screenshots, including that overload, are in [docs/demo.md](docs/demo.md).
- The key is compiled into the build and can be extracted from a shipped app. That is fine for a personal demo, not for a public app. A real product would put a small server in front of it.

## Known limits

- **Device support.** Android only. Needs a phone with AICore and Gemini Nano. Other platforms report not supported.
- **Model availability.** Only a model already `available` runs a summary. A phone that supports the model but does not have it yet (`downloadable`) offers the download in the app: one tap starts the system download for both features, and the screen follows it until the model is ready. The download is large, needs a connection, and is done by Android through ML Kit, not by this app. A phone with no on-device model at all (`unavailable`) still shows the unsupported message. Both the summarization and the text generation features must be ready.
- **Fallback behaviour.** The cloud path is used only when on-device is not ready and the switch is on. It never overrides a working on-device path. If you are offline on a phone without the model, the cloud call fails with a connection message, and nothing is retried in the background.
- **Input.** English only. Very long text may be truncated or refused by the model, and the app does not split it.
- **Categories.** One of work, personal, idea or other. Anything the model returns outside that set becomes `other`. Parsing tolerates case, quotes and extra words.
- **Persistence.** Nothing is saved. The switch, the text and the results are lost when the app closes.
- **Beta libraries.** The ML Kit GenAI libraries are pre-release, and their behaviour can change between versions.

## Screen states

The screen follows the phone's light or dark theme.

- Idle: a text box with the hint "Paste a note to summarize", and a Summarize button that stays disabled until there is text. The status at the top names where a summary would run. Under it, the cloud fallback row reads "Off: text never leaves this phone. On: text is sent to Google's Gemini API."
- Download: when the model is not on the phone yet, a card between the status and the cloud row. It offers the download, says so when the phone is offline, shows progress while downloading (Summarize is disabled), confirms when done, and shows an error with Retry if the download fails.
- Loading: a card labeled "Summarizing" with a progress bar. While an overloaded cloud call waits for its one retry, the card also says "Retrying".
- Result: a card with the summary and a category chip. The card fades and slides in. Tapping Summarize also gives a short haptic tap.
- Error: the same card treatment, with the message and a Retry button that runs the same text again.
- Unavailable: the same card treatment, with the message and no Retry, when no path can run. Nothing is called.

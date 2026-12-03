# On-device summary

A single screen that summarizes pasted text and files it under one category (work, personal, idea or other). It decides how to run: on-device, cloud fallback, or unsupported. The cloud path runs only if you turn the switch on.

## Run

```
flutter pub get
flutter test
flutter run
```

`flutter run` asks for a device. On this machine, `flutter run -d windows` opens the desktop window.

The first line on the screen is the decision. Cloud fallback starts off and lives only in memory, so a fresh start is off again. With the switch off, nothing leaves the phone.

## Cloud key

The cloud fallback reads its key from a local file that git ignores:

```
copy config\gemini.local.json.example config\gemini.local.json
```

Put your free-tier Gemini key in `GEMINI_API_KEY`, then run:

```
flutter run -d <device> --dart-define-from-file=config/gemini.local.json
```

Without the file the key is empty. If the switch is on and the key is empty, the screen says so instead of calling anything. The key goes out in a request header and is never logged. The model name is one constant in `lib/src/summarizer/cloud_summarizer.dart`.

## Screen states

- Idle: text box and a Summarize button, disabled while the box is empty.
- Loading: a spinner while a summary runs.
- Result: a card with the summary and a category chip.
- Error: a message and a Retry button that runs the same text again.
- Unavailable: a plain message when no path can run. Nothing is called.

The category is requested from a fixed set. The answer is parsed defensively (case, quotes and extra words are tolerated), and anything unrecognized becomes `other`.

## Privacy and size: on-device against a backend

On-device:

- The text never leaves the phone. No account, no key, no network needed once the model is on the phone.
- It is free per use and works in airplane mode.
- It only runs on phones that have Google's on-device model (Gemini Nano through Android's AICore), which today means recent flagship phones. The model is a large system download, a few gigabytes, shared by apps and managed by the system, not by this app.
- The model is small. It handles short and medium text and gives short, plain summaries. Long input is truncated or refused, and quality is below a large cloud model.

Cloud (Gemini free tier):

- Works on any phone with a connection, with a much larger model and longer input.
- Your text is sent to Google. On the free tier, Google may use the content to improve its products, so do not paste anything private. That is why this path is opt-in and off by default.
- Free-tier limits apply (requests per minute and per day), and it needs a connection.
- The key lives in the app build. A key shipped to many users can be extracted, so this is fine for a personal demo and not for a public app. A real product would put a small backend in front of it.

The app prefers on-device whenever it is available, even with the switch on.

## How on-device works

Android code in `GenAiChannel.kt` answers the platform channel `ondevice_ai/genai` using the ML Kit GenAI libraries (`genai-summarization` and `genai-prompt`). The summary is one English bullet from the summarization feature. The category comes from the prompt model, which is asked for one word from the fixed set. If the category call fails, the summary is still shown and the category is `other`.

The capability probe asks for the status of both features. Only `available` counts as supported. If the model still has to be downloaded, is downloading, or is not offered on the phone, the probe says not supported and the app follows the usual order: cloud if the switch is on, otherwise the unavailable message. Downloading the model from inside the app is not built.

Only Android has this code. Other platforms report not supported.

## Decision

Checked in this order:

| Order | What is checked | What happens |
| --- | --- | --- |
| 1 | On-device GenAI. The capability service asks whether this device supports ML Kit GenAI. | If yes, the path is on-device. A cloud opt-in does not override a supported device. |
| 2 | Cloud opt-in, only when step 1 said no. The switch starts off. | If the switch is on, the path is cloud fallback. This step does not call the cloud. |
| 3 | Neither of the above. | The path is unsupported. The screen shows a clear message. The app does not crash. |

Unsupported message:

`path: unsupported. On-device GenAI is not available on this device, and cloud fallback is off.`

The other lines are `path: on-device` and `path: cloud fallback`.

Tests cover all three outcomes with a fake probe, and `flutter test` does not load a model or open a socket.

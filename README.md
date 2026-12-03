# On-device summary

A single screen that decides how a later summary would run: on-device, cloud fallback, or unsupported. This step does not summarize text and does not call a server.

## Run

```
flutter pub get
flutter test
flutter run
```

`flutter run` asks for a device. On this machine, `flutter run -d windows` opens the desktop window.

The first line on the screen is the decision. Cloud fallback starts off and lives only in memory, so a fresh start is off again. Turn the switch on to see the cloud line. Nothing is sent anywhere.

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

The probe shipped in this build does not query ML Kit, so it reports the feature as unavailable. A supported phone still takes the unsupported or cloud branch until a later step wires the model check. Tests cover all three outcomes with a fake probe, and `flutter test` does not load a model or open a socket.

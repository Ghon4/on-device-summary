import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ondevice_ai/src/domain/note_category.dart';
import 'package:ondevice_ai/src/summarizer/on_device_summarizer.dart';
import 'package:ondevice_ai/src/summarizer/summarizer.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const channel = MethodChannel(onDeviceChannelName);
  final messenger = TestWidgetsFlutterBinding.instance.defaultBinaryMessenger;

  tearDown(() {
    messenger.setMockMethodCallHandler(channel, null);
  });

  void mock(Future<Object?> Function(MethodCall call) handler) {
    messenger.setMockMethodCallHandler(channel, handler);
  }

  test('returns summary and category from the platform side', () async {
    MethodCall? seen;
    mock((call) async {
      seen = call;
      return {'summary': 'Short version.', 'category': 'Personal'};
    });

    final result = await OnDeviceSummarizer().summarize('a long note');

    expect(seen?.method, 'summarize');
    expect(seen?.arguments, {'text': 'a long note'});
    expect(result.summary, 'Short version.');
    expect(result.category, NoteCategory.personal);
  });

  test('an unparseable category becomes other', () async {
    mock((call) async => {'summary': 'Short version.', 'category': 'zzz'});

    final result = await OnDeviceSummarizer().summarize('note');

    expect(result.category, NoteCategory.other);
  });

  test('a missing category becomes other', () async {
    mock((call) async => {'summary': 'Short version.'});

    final result = await OnDeviceSummarizer().summarize('note');

    expect(result.category, NoteCategory.other);
  });

  test('an empty summary is an error', () async {
    mock((call) async => {'summary': '', 'category': 'work'});

    expect(
      OnDeviceSummarizer().summarize('note'),
      throwsA(isA<SummarizerException>()),
    );
  });

  test('a reply of the wrong shape is an error', () async {
    mock((call) async => 'not a map');

    expect(
      OnDeviceSummarizer().summarize('note'),
      throwsA(isA<SummarizerException>()),
    );
  });

  test('a platform failure is an error', () async {
    mock((call) async => throw PlatformException(code: 'boom'));

    expect(
      OnDeviceSummarizer().summarize('note'),
      throwsA(isA<SummarizerException>()),
    );
  });

  test('a platform side that reports no model is unavailable', () async {
    mock((call) async => throw PlatformException(code: 'unavailable'));

    expect(
      OnDeviceSummarizer().summarize('note'),
      throwsA(isA<SummarizerUnavailableException>()),
    );
  });

  test('no platform handler at all is unavailable, not a crash', () async {
    expect(
      OnDeviceSummarizer().summarize('note'),
      throwsA(isA<SummarizerUnavailableException>()),
    );
  });
}

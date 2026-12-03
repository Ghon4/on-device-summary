import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:ondevice_ai/src/domain/note_category.dart';
import 'package:ondevice_ai/src/summarizer/cloud_summarizer.dart';
import 'package:ondevice_ai/src/summarizer/summarizer.dart';

const _fakeKey = 'test-key-not-real';

String _geminiBody(String modelText) => jsonEncode({
  'candidates': [
    {
      'content': {
        'parts': [
          {'text': modelText},
        ],
      },
    },
  ],
});

class _Recorder {
  _Recorder(this.response);

  final Future<HttpReply> Function() response;
  Uri? url;
  Map<String, String>? headers;
  String? body;
  int calls = 0;

  Future<HttpReply> call(Uri url, Map<String, String> headers, String body) {
    calls++;
    this.url = url;
    this.headers = headers;
    this.body = body;
    return response();
  }
}

CloudSummarizer _summarizer(_Recorder recorder, {String apiKey = _fakeKey}) =>
    CloudSummarizer(apiKey: apiKey, post: recorder.call);

void main() {
  group('CloudSummarizer', () {
    test('parses summary and category from the model JSON', () async {
      final recorder = _Recorder(
        () async => HttpReply(
          200,
          _geminiBody('{"summary":"Ship the report.","category":"work"}'),
        ),
      );

      final result = await _summarizer(recorder).summarize('long note text');

      expect(result.summary, 'Ship the report.');
      expect(result.category, NoteCategory.work);
    });

    test('accepts JSON wrapped in a code fence', () async {
      final recorder = _Recorder(
        () async => HttpReply(
          200,
          _geminiBody('```json\n{"summary":"A thing.","category":"idea"}\n```'),
        ),
      );

      final result = await _summarizer(recorder).summarize('note');

      expect(result.category, NoteCategory.idea);
    });

    test('an unparseable category becomes other', () async {
      final recorder = _Recorder(
        () async => HttpReply(
          200,
          _geminiBody('{"summary":"A thing.","category":"banana"}'),
        ),
      );

      final result = await _summarizer(recorder).summarize('note');

      expect(result.category, NoteCategory.other);
    });

    test('a missing category becomes other', () async {
      final recorder = _Recorder(
        () async => HttpReply(200, _geminiBody('{"summary":"A thing."}')),
      );

      final result = await _summarizer(recorder).summarize('note');

      expect(result.category, NoteCategory.other);
    });

    test('a missing or empty summary is an error', () async {
      for (final text in ['{"category":"work"}', '{"summary":"  "}']) {
        final recorder = _Recorder(
          () async => HttpReply(200, _geminiBody(text)),
        );
        expect(
          _summarizer(recorder).summarize('note'),
          throwsA(isA<SummarizerException>()),
        );
      }
    });

    test('non-JSON model output is an error', () async {
      final recorder = _Recorder(
        () async => HttpReply(200, _geminiBody('Sure! Here is a summary.')),
      );

      expect(
        _summarizer(recorder).summarize('note'),
        throwsA(isA<SummarizerException>()),
      );
    });

    test('a response with no candidates is an error', () async {
      final recorder = _Recorder(
        () async => HttpReply(200, jsonEncode({'candidates': []})),
      );

      expect(
        _summarizer(recorder).summarize('note'),
        throwsA(isA<SummarizerException>()),
      );
    });

    test('an HTTP error is an error that does not leak the body', () async {
      final recorder = _Recorder(
        () async => HttpReply(500, 'secret server detail'),
      );

      await expectLater(
        _summarizer(recorder).summarize('note'),
        throwsA(
          isA<SummarizerException>().having(
            (e) => e.message,
            'message',
            isNot(contains('secret server detail')),
          ),
        ),
      );
    });

    test('a rate limit is an error with its own message', () async {
      final recorder = _Recorder(() async => HttpReply(429, '{}'));

      await expectLater(
        _summarizer(recorder).summarize('note'),
        throwsA(
          isA<SummarizerException>().having(
            (e) => e.message.toLowerCase(),
            'message',
            contains('limit'),
          ),
        ),
      );
    });

    test('a network failure is an error', () async {
      final recorder = _Recorder(
        () async => throw const SocketException('no route'),
      );

      expect(
        _summarizer(recorder).summarize('note'),
        throwsA(isA<SummarizerException>()),
      );
    });

    test('sends the key in a header, never in the URL', () async {
      final recorder = _Recorder(
        () async => HttpReply(
          200,
          _geminiBody('{"summary":"A thing.","category":"work"}'),
        ),
      );

      await _summarizer(recorder).summarize('my note');

      expect(recorder.url.toString(), isNot(contains(_fakeKey)));
      expect(recorder.headers?['x-goog-api-key'], _fakeKey);
      expect(recorder.body, contains('my note'));
    });

    test('with no key it is unavailable and sends nothing', () async {
      final recorder = _Recorder(() async => HttpReply(200, '{}'));

      await expectLater(
        _summarizer(recorder, apiKey: '').summarize('note'),
        throwsA(isA<SummarizerUnavailableException>()),
      );
      expect(recorder.calls, 0);
    });
  });
}

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import '../domain/note_category.dart';
import '../domain/summary_result.dart';
import 'summarizer.dart';

/// Gemini model used by the cloud fallback. Change it here only.
const geminiModel = 'gemini-3.8-flash';

/// Status and body of an HTTP reply.
class HttpReply {
  const HttpReply(this.statusCode, this.body);

  final int statusCode;
  final String body;
}

/// Sends one POST. Kept as a function so tests never open a socket.
typedef HttpPost =
    Future<HttpReply> Function(
      Uri url,
      Map<String, String> headers,
      String body,
    );

/// Summarizes by sending the text to the Gemini API.
///
/// Only built into the flow when the user turned the cloud fallback on. The
/// key is sent in a header and is never written into a URL, a message or a
/// log line.
class CloudSummarizer implements Summarizer {
  CloudSummarizer({
    required this._apiKey,
    required this._post,
    this._model = geminiModel,
  });

  final String _apiKey;
  final HttpPost _post;
  final String _model;

  @override
  Future<SummaryResult> summarize(String text) async {
    if (_apiKey.trim().isEmpty) {
      throw const SummarizerUnavailableException(
        'Cloud fallback is on, but no API key is set. Add one to '
        'config/gemini.local.json and run with --dart-define-from-file.',
      );
    }

    final url = Uri.https(
      'generativelanguage.googleapis.com',
      '/v1beta/models/$_model:generateContent',
    );
    final body = jsonEncode({
      'contents': [
        {
          'parts': [
            {'text': _prompt(text)},
          ],
        },
      ],
      'generationConfig': {
        'responseMimeType': 'application/json',
        'temperature': 0.2,
      },
    });

    final HttpReply reply;
    try {
      reply = await _post(url, {
        'content-type': 'application/json',
        'x-goog-api-key': _apiKey,
      }, body);
    } on SocketException {
      throw const SummarizerException(
        'Could not reach the cloud service. Check the connection.',
      );
    } on HttpException {
      throw const SummarizerException(
        'Could not reach the cloud service. Check the connection.',
      );
    } on TimeoutException {
      throw const SummarizerException('The cloud service took too long.');
    }

    if (reply.statusCode == 429) {
      throw const SummarizerException(
        'The free tier limit was reached. Try again in a minute.',
      );
    }
    if (reply.statusCode != 200) {
      throw SummarizerException(
        'The cloud service returned an error (status ${reply.statusCode}).',
      );
    }

    return _parse(reply.body);
  }

  String _prompt(String text) =>
      'Summarize the note below in one or two short sentences, and pick '
      'exactly one category from: work, personal, idea, other. Answer with '
      'JSON only, in the form {"summary": "...", "category": "..."}.\n\n'
      'Note:\n$text';

  SummaryResult _parse(String responseBody) {
    const unreadable = SummarizerException(
      'The cloud service returned an answer that could not be read.',
    );
    try {
      final decoded = jsonDecode(responseBody);
      final candidates = decoded is Map ? decoded['candidates'] : null;
      if (candidates is! List || candidates.isEmpty) throw unreadable;
      final content = (candidates.first as Map)['content'];
      final parts = (content as Map)['parts'];
      final modelText = (parts as List).map((p) => (p as Map)['text']).join();

      final answer = jsonDecode(_stripFence(modelText));
      if (answer is! Map) throw unreadable;
      final summary = answer['summary'];
      if (summary is! String || summary.trim().isEmpty) {
        throw const SummarizerException(
          'The cloud service returned no summary.',
        );
      }
      final category = answer['category'];
      return SummaryResult(
        summary: summary.trim(),
        category: parseCategory(category is String ? category : null),
      );
    } on SummarizerException {
      rethrow;
    } on FormatException {
      throw unreadable;
    } on TypeError {
      throw unreadable;
    }
  }

  String _stripFence(String text) {
    var out = text.trim();
    if (out.startsWith('```')) {
      out = out.replaceFirst(RegExp(r'^```[a-zA-Z]*\s*'), '');
      out = out.replaceFirst(RegExp(r'\s*```$'), '');
    }
    return out.trim();
  }
}

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'cloud_summarizer.dart';

/// Real [HttpPost] built on dart:io. Used only by the running app.
Future<HttpReply> ioHttpPost(
  Uri url,
  Map<String, String> headers,
  String body,
) async {
  final client = HttpClient()
    ..connectionTimeout = const Duration(seconds: 15);
  try {
    final request = await client.postUrl(url);
    headers.forEach(request.headers.set);
    request.add(utf8.encode(body));
    final response = await request.close().timeout(
      const Duration(seconds: 45),
    );
    final text = await response
        .transform(utf8.decoder)
        .join()
        .timeout(const Duration(seconds: 45));
    return HttpReply(response.statusCode, text);
  } finally {
    client.close(force: true);
  }
}

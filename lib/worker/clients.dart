import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:ollama_dart/ollama_dart.dart' as llama;
import '../main.dart';

import 'servers.dart';

class OllamaHttpOverrides extends HttpOverrides {
  @override
  HttpClient createHttpClient(SecurityContext? context) {
    final client = super.createHttpClient(context);
    // Opt-in for self-signed local servers (Settings toggle). Accepting any
    // certificate globally is a MITM risk, so it is off by default.
    if (prefs?.getBool("allowInsecureTls") ?? false) {
      client.badCertificateCallback = (_, __, ___) => true;
    }
    return client;
  }
}

final httpClient = http.Client();

/// Client for the native API of the Ollama [server].
llama.OllamaClient ollamaClientFor(LlmServer server) => llama.OllamaClient(
  headers: server.authHeaders,
  baseUrl: "${server.baseUrl}/api",
  client: httpClient,
);

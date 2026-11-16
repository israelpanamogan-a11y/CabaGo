/// Translates backend ApiException payloads into human copy.
library;

import "package:flutter/foundation.dart" show kDebugMode;

import "../../core/network/api_client.dart";

String friendlyMessage(Object error) {
  if (error is ApiException) {
    // Some endpoints put the message straight, others give field maps.
    if (error.fieldErrors.isNotEmpty) {
      final first = error.fieldErrors.values.first;
      if (first is List && first.isNotEmpty) return first.first.toString();
      if (first is String) return first;
    }
    return error.message;
  }
  if (error is FormatException) return "Something looked off — please try again.";
  // A raw error the client did not expect. A generic message here hides
  // real bugs, so in debug mode show what actually happened.
  final text = error.toString();
  if (kDebugMode) {
    return text.length > 200 ? "${text.substring(0, 200)}…" : text;
  }
  return "Something went wrong on our side. Please try again.";
}

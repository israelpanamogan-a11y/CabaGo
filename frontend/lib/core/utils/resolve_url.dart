/// Resolves image URLs coming from the API (relative /uploads paths).
library;

import "../network/api_endpoints.dart" show ApiConfig;

String? resolveUrl(String? url) {
  if (url == null || url.isEmpty) return null;
  if (url.startsWith("http://") || url.startsWith("https://")) return url;
  if (url.startsWith("/")) return "${ApiConfig.serverUrl}$url";
  return url;
}

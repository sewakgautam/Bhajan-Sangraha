/// The URL a mandali QR encodes.
///
/// It must be an ordinary https link, because the point is that a plain
/// camera app can read it. Android App Links then hand it to this app when
/// it is installed; without the app the same URL is a web page offering the
/// Play Store, so the QR is never a dead end.
library;

const mandaliLinkHost = 'bhajansangraha.org';

/// Where QRs printed before December 2026 point. That host now 301s to
/// [mandaliLinkHost]; [parseMandaliCode] reads either, because it only looks
/// at the path.
const legacyMandaliLinkHost = 'bhajansangraha.pahadilabs.dev';

String mandaliLink(String id) => 'https://$mandaliLinkHost/m/$id';

/// Pulls a mandali code out of a scanned string.
///
/// Accepts the full link, a bare code, or the link with extra query
/// parameters, since QR scanners sometimes append their own.
String? parseMandaliCode(String raw) {
  final s = raw.trim();
  if (s.isEmpty) return null;

  // 4 to 8 characters, not 8. New codes are 4 (MandaliService.codeLength),
  // but every group created before that has an 8-character id and its
  // printed QR must keep scanning forever.
  final bare = RegExp(r'^[A-Z0-9]{4,8}$');
  if (bare.hasMatch(s.toUpperCase())) return s.toUpperCase();

  final uri = Uri.tryParse(s);
  if (uri == null) return null;
  final segments = uri.pathSegments;
  final i = segments.indexOf('m');
  if (i != -1 && i + 1 < segments.length) {
    final code = segments[i + 1].toUpperCase();
    return bare.hasMatch(code) ? code : null;
  }
  return null;
}

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

/// A place where a file can be uploaded and shared with a link.
class LinkProvider {
  const LinkProvider({
    required this.name,
    required this.uploadUrl,
    required this.icon,
    required this.hosts,
  });

  final String name;

  /// Opens the site where the file is uploaded.
  final String uploadUrl;
  final IconData icon;

  /// Web addresses that links of this provider start with.
  final List<String> hosts;
}

const linkProviders = [
  LinkProvider(
    name: 'Google Drive',
    uploadUrl: 'https://drive.google.com/drive/my-drive',
    icon: Icons.add_to_drive_outlined,
    hosts: ['drive.google.com', 'docs.google.com'],
  ),
  LinkProvider(
    name: 'Dropbox',
    uploadUrl: 'https://www.dropbox.com/home',
    icon: Icons.cloud_outlined,
    hosts: ['dropbox.com'],
  ),
  LinkProvider(
    name: 'OneDrive',
    uploadUrl: 'https://onedrive.live.com/',
    icon: Icons.cloud_queue,
    hosts: ['onedrive.live.com', '1drv.ms', 'onedrive.com', 'sharepoint.com'],
  ),
];

/// "drive.google.com/x" -> "https://drive.google.com/x".
/// Null if the text is not a web link.
String? normalizeLink(String raw) {
  var text = raw.trim();
  if (text.isEmpty || RegExp(r'\s').hasMatch(text)) return null;
  final lower = text.toLowerCase();
  if (lower.startsWith('http://')) {
    text = 'https://${text.substring(7)}';
  } else if (!lower.startsWith('https://')) {
    if (text.contains('://')) return null;
    text = 'https://$text';
  }
  final uri = Uri.tryParse(text);
  if (uri == null || uri.host.isEmpty || !uri.host.contains('.')) return null;
  return uri.toString();
}

/// Which accepted provider a link belongs to (null if none).
LinkProvider? providerOf(String link) {
  final host = Uri.tryParse(link)?.host.toLowerCase() ?? '';
  for (final p in linkProviders) {
    for (final h in p.hosts) {
      if (host == h || host.endsWith('.$h')) return p;
    }
  }
  return null;
}

/// Form validator for a link to a file.
String? validateFileLink(String? value, {bool required = true}) {
  final raw = (value ?? '').trim();
  if (raw.isEmpty) return required ? 'Paste the link to your file.' : null;
  final link = normalizeLink(raw);
  if (link == null) return 'This does not look like a web link.';
  if (providerOf(link) == null) {
    return 'Use a Google Drive, Dropbox or OneDrive link.';
  }
  if (link.length > 500) return 'This link is too long.';
  return null;
}

/// Opens [url] in the browser or the matching app. If that is not possible
/// the link is copied, so the user can paste it into a browser.
Future<void> openLink(BuildContext context, String url) async {
  final messenger = ScaffoldMessenger.of(context);
  var opened = false;
  try {
    opened = await launchUrl(
      Uri.parse(url),
      mode: LaunchMode.externalApplication,
    );
  } catch (_) {}
  if (opened) return;
  await Clipboard.setData(ClipboardData(text: url));
  messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(
      const SnackBar(
        content: Text("Couldn't open the link, so it was copied. Paste it into your browser."),
      ),
    );
}
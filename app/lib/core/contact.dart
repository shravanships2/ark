import 'package:url_launcher/url_launcher.dart';

/// Opening other apps: the phone's dialer, WhatsApp with the message filled in, and Maps. Each returns
/// false when nothing on this device can open it (a PC without WhatsApp, say), so the screen can show the
/// number or the text to copy instead.

/// The last ten digits of an Indian mobile number, or null when there are fewer.
String? tenDigits(String phone) {
  final d = phone.replaceAll(RegExp(r'\D'), '');
  return d.length < 10 ? null : d.substring(d.length - 10);
}

/// A number as people read it: 98370 10015.
String spacedPhone(String phone) {
  final d = tenDigits(phone);
  return d == null ? phone : '${d.substring(0, 5)} ${d.substring(5)}';
}

/// The dialer with the number typed in. On Android the person still taps the green button, so nothing is
/// dialled by mistake. Calls that Arka should track go through CallTracker.dial instead.
Future<bool> openDialer(String phone) async {
  final d = tenDigits(phone);
  if (d == null) return false;
  try {
    return await launchUrl(Uri(scheme: 'tel', path: '+91$d'));
  } catch (_) {
    return false;
  }
}

/// WhatsApp (or WhatsApp Business, whichever the phone opens) on the chat with this number, with [text]
/// filled in. Nothing is sent until the person taps Send there.
Future<bool> openWhatsApp(String phone, {String? text}) async {
  final d = tenDigits(phone);
  if (d == null) return false;
  final uri = Uri.https('wa.me', '/91$d', {if (text != null && text.isNotEmpty) 'text': text});
  try {
    return await launchUrl(uri, mode: LaunchMode.externalApplication);
  } catch (_) {
    return false;
  }
}

/// Maps with the route to a pin (on the phone from where he is; Build 16, F3), or searching for an
/// address when there is no pin. [see] shows the pin itself, without a route.
Future<bool> openMaps({double? lat, double? lng, String? query, bool see = false}) async {
  final Uri uri;
  if (lat != null && lng != null) {
    uri = see
        ? Uri.https('www.google.com', '/maps/search/', {'api': '1', 'query': '$lat,$lng'})
        : Uri.https('www.google.com', '/maps/dir/', {'api': '1', 'destination': '$lat,$lng'});
  } else if (query != null && query.trim().isNotEmpty) {
    uri = Uri.https('www.google.com', '/maps/search/', {'api': '1', 'query': query.trim()});
  } else {
    return false;
  }
  try {
    return await launchUrl(uri, mode: LaunchMode.externalApplication);
  } catch (_) {
    return false;
  }
}

/// Fills a message template from Settings: `{name}` and the other keys in [values] are replaced; a key
/// with no value is left out with the space before it.
String fillTemplate(String template, Map<String, String?> values) {
  var out = template;
  values.forEach((k, v) {
    out = out.replaceAll(v == null || v.isEmpty ? RegExp(' ?\\{$k\\}') : RegExp('\\{$k\\}'), v ?? '');
  });
  return out.trim();
}

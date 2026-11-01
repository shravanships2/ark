import 'package:flutter_test/flutter_test.dart';

// The address cleaning in Env, tried on the ways a URL gets pasted.
String clean(String raw) {
  final uri = Uri.tryParse(raw.trim());
  return (uri == null || !(uri.isScheme('https') || uri.isScheme('http')) || uri.host.isEmpty) ? '' : uri.origin;
}

void main() {
  test('a pasted address is cut back to the project address', () {
    expect(clean('https://abc.supabase.co'), 'https://abc.supabase.co');
    expect(clean('https://abc.supabase.co/'), 'https://abc.supabase.co');
    expect(clean('https://abc.supabase.co/rest/v1/'), 'https://abc.supabase.co');
    expect(clean(' https://abc.supabase.co '), 'https://abc.supabase.co');
    expect(clean(''), '');
    expect(clean('abc.supabase.co'), '');
  });
}

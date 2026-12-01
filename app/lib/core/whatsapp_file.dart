import 'dart:ffi';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/services.dart';

/// A file and its message to one WhatsApp number, as far as each platform allows (request R73, note 102: "when we
/// send through WhatsApp it sends the PDF attached with the text").
///
/// Android: the customer's chat opens in WhatsApp Business, else WhatsApp, with the file attached and the message as
/// its caption, even when his number is not saved on the phone (Arka's own channel `arka/whatsapp`, written into
/// MainActivity by tool/platforms.sh). Windows: WhatsApp takes no file from a link, so the file goes on the clipboard
/// as a file, as Explorer's Copy does, and the chat opens with the message typed in: Ctrl+V attaches the PDF with the
/// message, Enter sends. The Windows way is Quote Maker v2.4's (reference/quote-maker, src/main/main.js; by Shravan
/// Chaudhary, used with his licence).
class WhatsAppFile {
  WhatsAppFile._();

  static const _channel = MethodChannel('arka/whatsapp');

  /// Android: opens [phone]'s chat ([phone] as digits with 91 in front) with the file at [path] attached and [text]
  /// as its caption. `business` or `whatsapp` when a chat opened, `no_whatsapp` when neither app is on the phone,
  /// `failed` when the phone said no or this Arka has no channel.
  static Future<String> androidSend({required String path, required String text, required String phone, String mime = 'application/pdf'}) async {
    try {
      return await _channel.invokeMethod<String>('sendFile', {'path': path, 'text': text, 'phone': phone, 'mime': mime}) ?? 'failed';
    } on MissingPluginException {
      return 'failed';
    } on PlatformException {
      return 'failed';
    }
  }

  /// Windows: puts the file at [path] on the clipboard as a file, so Ctrl+V in a WhatsApp chat attaches it. Straight
  /// through Windows first; if that fails, PowerShell, as Quote Maker does. False when neither worked.
  static Future<bool> windowsCopyFile(String path) async {
    if (!Platform.isWindows) return false;
    if (_copyHdrop(path)) return true;
    const ps = r'try { Set-Clipboard -LiteralPath $env:ARKA_FILE -ErrorAction Stop } catch { Add-Type -AssemblyName '
        r'System.Windows.Forms; $c = New-Object System.Collections.Specialized.StringCollection; [void]$c.Add($env:ARKA_FILE); '
        r'[System.Windows.Forms.Clipboard]::SetFileDropList($c) }';
    try {
      final r = await Process.run('powershell.exe', ['-NoProfile', '-NonInteractive', '-STA', '-ExecutionPolicy', 'Bypass', '-Command', ps],
          environment: {'ARKA_FILE': path});
      return r.exitCode == 0;
    } catch (_) {
      return false;
    }
  }

  /// The file on the clipboard as CF_HDROP: a DROPFILES head (20 bytes: where the names start, a point, two flags,
  /// the last one saying the names are UTF-16), the path, and two zeros.
  static bool _copyHdrop(String path) {
    try {
      final user32 = DynamicLibrary.open('user32.dll'), kernel32 = DynamicLibrary.open('kernel32.dll');
      final openClipboard = user32.lookupFunction<Int32 Function(IntPtr), int Function(int)>('OpenClipboard');
      final emptyClipboard = user32.lookupFunction<Int32 Function(), int Function()>('EmptyClipboard');
      final closeClipboard = user32.lookupFunction<Int32 Function(), int Function()>('CloseClipboard');
      final setClipboardData = user32.lookupFunction<IntPtr Function(Uint32, IntPtr), int Function(int, int)>('SetClipboardData');
      final globalAlloc = kernel32.lookupFunction<IntPtr Function(Uint32, IntPtr), int Function(int, int)>('GlobalAlloc');
      final globalLock = kernel32.lookupFunction<Pointer<Uint8> Function(IntPtr), Pointer<Uint8> Function(int)>('GlobalLock');
      final globalUnlock = kernel32.lookupFunction<Int32 Function(IntPtr), int Function(int)>('GlobalUnlock');
      final globalFree = kernel32.lookupFunction<IntPtr Function(IntPtr), int Function(int)>('GlobalFree');
      const cfHdrop = 15, moveableZeroed = 0x0042;
      final units = path.codeUnits;
      final size = 20 + (units.length + 2) * 2;
      final mem = globalAlloc(moveableZeroed, size);
      if (mem == 0) return false;
      final p = globalLock(mem);
      if (p.address == 0) {
        globalFree(mem);
        return false;
      }
      final b = ByteData.sublistView(p.asTypedList(size));
      b.setUint32(0, 20, Endian.little);
      b.setUint32(16, 1, Endian.little);
      for (var i = 0; i < units.length; i++) {
        b.setUint16(20 + i * 2, units[i], Endian.little);
      }
      globalUnlock(mem);
      // another app may hold the clipboard for a moment
      var open = false;
      for (var i = 0; i < 5 && !open; i++) {
        open = openClipboard(0) != 0;
        if (!open) sleep(const Duration(milliseconds: 40));
      }
      if (!open) {
        globalFree(mem);
        return false;
      }
      emptyClipboard();
      final done = setClipboardData(cfHdrop, mem) != 0;
      closeClipboard();
      if (!done) globalFree(mem);
      return done;
    } catch (_) {
      return false;
    }
  }
}

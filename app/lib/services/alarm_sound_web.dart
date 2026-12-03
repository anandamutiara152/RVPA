import 'package:web/web.dart' as web;

/// Tiga kali "beep" pendek lewat Web Audio API (tanpa file suara).
///
/// Browser hanya mengizinkan suara setelah pengguna pernah mengklik halaman,
/// dan itu sudah terjadi saat login / membuat alarm.
void playAlarmBeep() {
  try {
    final ctx = web.AudioContext();
    ctx.resume();
    final start = ctx.currentTime + 0.05;
    for (var i = 0; i < 3; i++) {
      final t = start + i * 0.4;
      final osc = ctx.createOscillator();
      final gain = ctx.createGain();
      osc.type = 'sine';
      osc.frequency.value = 880;
      gain.gain.setValueAtTime(0.0001, t);
      gain.gain.exponentialRampToValueAtTime(0.35, t + 0.02);
      gain.gain.exponentialRampToValueAtTime(0.0001, t + 0.3);
      osc.connect(gain);
      gain.connect(ctx.destination);
      osc.start(t);
      osc.stop(t + 0.32);
    }
  } catch (_) {
    // Browser menolak memutar suara: pesan alarm tetap tampil tanpa bunyi.
  }
}

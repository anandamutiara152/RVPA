// Bunyi alarm singkat. Di web memakai Web Audio (beep), di platform lain
// tidak melakukan apa-apa karena bunyi berasal dari notifikasi sistem HP.
export 'alarm_sound_stub.dart' if (dart.library.js_interop) 'alarm_sound_web.dart';

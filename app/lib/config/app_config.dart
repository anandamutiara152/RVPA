/// Konfigurasi koneksi Supabase.
///
/// Nilai diisi saat menjalankan aplikasi, bukan ditulis di kode, supaya
/// kunci tidak ikut masuk repository:
///
///   flutter run --dart-define-from-file=env.json
///
/// dengan env.json berisi (lihat env.example.json):
///   {"SUPABASE_URL": "https://xxxx.supabase.co",
///    "SUPABASE_ANON_KEY": "eyJ..."}
///
/// Jika kosong, aplikasi berjalan dalam mode demo dengan data contoh.
/// Jangan pernah memakai service_role key di aplikasi.
class AppConfig {
  static const String supabaseUrl = String.fromEnvironment('SUPABASE_URL');
  static const String supabaseAnonKey = String.fromEnvironment('SUPABASE_ANON_KEY');

  static bool get useSupabase => supabaseUrl.isNotEmpty && supabaseAnonKey.isNotEmpty;
}

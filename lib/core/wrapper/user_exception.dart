/// * Pesan yang sudah diterjemahkan dan boleh ditampilkan ke pengguna
class UserException implements Exception {
  final String message;

  const UserException(this.message);

  @override
  String toString() => message;
}

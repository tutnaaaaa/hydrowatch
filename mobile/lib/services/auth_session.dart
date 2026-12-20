class AuthSession {
  static String? token;
  static String? userId;
  static String? nama;
  static String? email;

  static bool get isLoggedIn => token != null && token!.isNotEmpty;

  static void setSession({
    required String newToken,
    required String newUserId,
    required String newNama,
    required String newEmail,
  }) {
    token = newToken;
    userId = newUserId;
    nama = newNama;
    email = newEmail;
  }

  static void clear() {
    token = null;
    userId = null;
    nama = null;
    email = null;
  }

  static Map<String, String> authHeaders({bool jsonContent = false}) {
    final headers = <String, String>{};
    if (jsonContent) {
      headers['Content-Type'] = 'application/json';
    }
    if (token != null && token!.isNotEmpty) {
      headers['Authorization'] = 'Bearer $token';
    }
    return headers;
  }
}
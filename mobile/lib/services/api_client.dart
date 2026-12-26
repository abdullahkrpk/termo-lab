import 'dart:convert';

import 'package:http/http.dart' as http;

import '../config/app_config.dart';
import '../models/models.dart';
import 'session_storage.dart';

class ApiException implements Exception {
  const ApiException({
    required this.statusCode,
    required this.code,
    required this.message,
    this.details = const {},
    this.retryAfterSeconds,
  });

  final int statusCode;
  final String code;
  final String message;
  final Map<String, dynamic> details;
  final int? retryAfterSeconds;

  int? get remainingAttempts {
    final v = details['remaining_attempts'];
    if (v is num) return v.toInt();
    return null;
  }

  @override
  String toString() => 'ApiException($statusCode, $code): $message';
}

/// V2 HTTP client using `ik_session` cookie (no Bearer header, backend untouched).
class ApiClient {
  static const Duration requestTimeout = Duration(seconds: 20);

  ApiClient({
    String? baseUrl,
    required SessionStorage storage,
    http.Client? httpClient,
    this.onUnauthorized,
  }) : baseUrl = AppConfig.validateApiBaseUrl(baseUrl ?? AppConfig.apiBaseUrl),
       _storage = storage,
       _http = httpClient ?? http.Client();

  final String baseUrl;
  final SessionStorage _storage;
  final http.Client _http;
  void Function()? onUnauthorized;

  /// Extracts `ik_session` value from `Set-Cookie` header.
  /// Returns `null` if `ik_session` is absent; returns `''` if cleared.
  static String? extractSessionCookie(String? setCookieHeader) {
    if (setCookieHeader == null || setCookieHeader.isEmpty) return null;
    final match = RegExp(
      r'(?:^|,\s*)ik_session=([^;]*)',
      caseSensitive: false,
    ).firstMatch(setCookieHeader);
    if (match == null) return null;
    return (match.group(1) ?? '').trim();
  }

  Future<void> _handleSetCookie(Map<String, String> headers) async {
    String? raw;
    for (final entry in headers.entries) {
      if (entry.key.toLowerCase() == 'set-cookie') {
        raw = entry.value;
        break;
      }
    }
    final token = extractSessionCookie(raw);
    if (token == null) return;
    if (token.isEmpty) {
      await _storage.deleteToken();
    } else {
      await _storage.writeToken(token);
    }
  }

  Future<Map<String, String>> _buildHeaders({bool jsonBody = true}) async {
    final headers = <String, String>{'Accept': 'application/json'};
    if (jsonBody) {
      headers['Content-Type'] = 'application/json; charset=utf-8';
    }
    final token = await _storage.readToken();
    if (token != null && token.isNotEmpty) {
      headers['Cookie'] = 'ik_session=$token';
    }
    return headers;
  }

  Future<Map<String, dynamic>> _request(
    String method,
    String path, {
    Map<String, dynamic>? body,
    Map<String, String>? query,
    bool clearSessionOnSuccess = false,
    bool rawBody = false,
  }) async {
    final uri = Uri.parse('$baseUrl$path').replace(
      queryParameters: (query != null && query.isNotEmpty) ? query : null,
    );
    final headers = await _buildHeaders(jsonBody: body != null);
    if (rawBody) {
      headers['Accept'] = 'text/html, application/json;q=0.9, */*;q=0.8';
    }
    final encoded = body != null ? jsonEncode(body) : null;

    http.Response response;
    try {
      final req = http.Request(method, uri)
        ..followRedirects = false
        ..headers.addAll(headers);
      if (encoded != null) req.bodyBytes = utf8.encode(encoded);
      final streamed = await _http.send(req).timeout(requestTimeout);
      response = await http.Response.fromStream(
        streamed,
      ).timeout(requestTimeout);
    } on ApiException {
      rethrow;
    } catch (_) {
      throw const ApiException(
        statusCode: 0,
        code: 'NETWORK_ERROR',
        message: 'Sunucuya ulaşılamadı. Bağlantını kontrol edip tekrar dene.',
      );
    }

    if (response.statusCode >= 200 && response.statusCode < 300) {
      await _handleSetCookie(response.headers);
    } else if (response.statusCode >= 300 && response.statusCode < 400) {
      throw ApiException(
        statusCode: response.statusCode,
        code: 'UNEXPECTED_REDIRECT',
        message:
            'Sunucu adresi değişti. Bağlantı güvenlik nedeniyle durduruldu.',
      );
    } else if (response.statusCode == 401) {
      await _storage.deleteToken();
      onUnauthorized?.call();
    }

    final text = utf8.decode(response.bodyBytes, allowMalformed: true);
    if (rawBody && response.statusCode >= 200 && response.statusCode < 300) {
      if (clearSessionOnSuccess) {
        await _storage.deleteToken();
      }
      return {'raw_body': text};
    }

    Map<String, dynamic> decoded = const {};
    if (text.trim().isNotEmpty) {
      try {
        final raw = jsonDecode(text);
        if (raw is Map<String, dynamic>) {
          decoded = raw;
        }
      } catch (_) {}
    }

    if (response.statusCode >= 200 && response.statusCode < 300) {
      if (clearSessionOnSuccess) {
        await _storage.deleteToken();
      }
      return decoded;
    }

    final errObj = decoded['error'] as Map<String, dynamic>? ?? const {};
    final details = errObj['details'] as Map<String, dynamic>? ?? const {};
    int? retryAfter;
    final headerRetry = response.headers['retry-after'];
    if (headerRetry != null) {
      retryAfter = int.tryParse(headerRetry.trim());
    }
    if (retryAfter == null && details['retry_after_seconds'] is num) {
      retryAfter = (details['retry_after_seconds'] as num).toInt();
    }

    throw ApiException(
      statusCode: response.statusCode,
      code: (errObj['code'] as String?) ?? 'HTTP_${response.statusCode}',
      message:
          (errObj['message'] as String?) ??
          'İşlem tamamlanamadı (${response.statusCode}).',
      details: details,
      retryAfterSeconds: retryAfter,
    );
  }

  // ------------------------------ AUTH ----------------------------------
  Future<UserProfile> getMe() async {
    final data = await _request('GET', '/api/v2/auth/me');
    return UserProfile.fromJson(data);
  }

  Future<Map<String, dynamic>> register({
    required String email,
    required String password,
    required bool termsAccepted,
    String termsVersion = AppConfig.activeTermsVersion,
    bool emailMarketingOptIn = false,
  }) {
    return _request(
      'POST',
      '/api/v2/auth/register',
      body: {
        'email': email.trim(),
        'password': password,
        'terms_accepted': termsAccepted,
        'terms_version': termsVersion,
        'email_marketing_opt_in': emailMarketingOptIn,
      },
    );
  }

  Future<Map<String, dynamic>> verifyEmail(String email, String code) {
    return _request(
      'POST',
      '/api/v2/auth/verify-email',
      body: {'email': email.trim(), 'code': code.trim()},
    );
  }

  Future<Map<String, dynamic>> resendCode(String email, String purpose) {
    return _request(
      'POST',
      '/api/v2/auth/resend-code',
      body: {'email': email.trim(), 'purpose': purpose},
    );
  }

  Future<Map<String, dynamic>> login(String email, String password) {
    return _request(
      'POST',
      '/api/v2/auth/login',
      body: {'email': email.trim(), 'password': password},
    );
  }

  Future<Map<String, dynamic>> verifyLoginOtp(
    String challengeToken,
    String code,
  ) {
    return _request(
      'POST',
      '/api/v2/auth/login/verify-otp',
      body: {'challenge_token': challengeToken, 'code': code.trim()},
    );
  }

  Future<Map<String, dynamic>> forgotPassword(String email) {
    return _request(
      'POST',
      '/api/v2/auth/forgot-password',
      body: {'email': email.trim()},
    );
  }

  Future<Map<String, dynamic>> verifyForgotCode(String email, String code) {
    return _request(
      'POST',
      '/api/v2/auth/forgot-password/verify-code',
      body: {'email': email.trim(), 'code': code.trim()},
    );
  }

  Future<Map<String, dynamic>> resetPassword(
    String resetToken,
    String newPassword,
  ) {
    return _request(
      'POST',
      '/api/v2/auth/reset-password',
      body: {'reset_token': resetToken, 'new_password': newPassword},
      clearSessionOnSuccess: true,
    );
  }

  Future<Map<String, dynamic>> checkGoogleStart(String mode) async {
    final uri = Uri.parse(
      '$baseUrl/api/v2/auth/google/start',
    ).replace(queryParameters: {'mode': mode});
    final headers = await _buildHeaders(jsonBody: false);
    final req = http.Request('GET', uri)
      ..followRedirects = false
      ..headers.addAll(headers);

    http.Response response;
    try {
      final streamed = await _http.send(req).timeout(requestTimeout);
      response = await http.Response.fromStream(
        streamed,
      ).timeout(requestTimeout);
    } on ApiException {
      rethrow;
    } catch (_) {
      throw const ApiException(
        statusCode: 0,
        code: 'NETWORK_ERROR',
        message: 'Sunucuya ulaşılamadı. Bağlantını kontrol edip tekrar dene.',
      );
    }

    const redirectCodes = {301, 302, 303, 307, 308};
    if (redirectCodes.contains(response.statusCode)) {
      throw ApiException(
        statusCode: response.statusCode,
        code: 'GOOGLE_OAUTH_BROWSER_REQUIRED',
        message: AppConfig.googleUnavailable,
      );
    }

    final text = utf8.decode(response.bodyBytes, allowMalformed: true);
    Map<String, dynamic> decoded = const {};
    var isJson = false;
    if (text.trim().isNotEmpty) {
      try {
        final raw = jsonDecode(text);
        if (raw is Map<String, dynamic>) {
          decoded = raw;
          isJson = true;
        }
      } catch (_) {}
    }

    if (response.statusCode >= 200 && response.statusCode < 300) {
      if (!isJson) {
        throw ApiException(
          statusCode: response.statusCode,
          code: 'GOOGLE_OAUTH_BROWSER_REQUIRED',
          message: AppConfig.googleUnavailable,
        );
      }
      return decoded;
    }

    final errObj = decoded['error'] as Map<String, dynamic>? ?? const {};
    final details = errObj['details'] as Map<String, dynamic>? ?? const {};
    throw ApiException(
      statusCode: response.statusCode,
      code: (errObj['code'] as String?) ?? 'HTTP_${response.statusCode}',
      message:
          (errObj['message'] as String?) ??
          'İşlem tamamlanamadı (${response.statusCode}).',
      details: details,
    );
  }

  Future<void> logout() async {
    try {
      await _request(
        'POST',
        '/api/v2/auth/logout',
        clearSessionOnSuccess: true,
      );
    } finally {
      await _storage.deleteToken();
    }
  }

  Future<Map<String, dynamic>> logoutAll() {
    return _request(
      'POST',
      '/api/v2/auth/logout-all',
      clearSessionOnSuccess: true,
    );
  }

  // ------------------------- ONBOARDING & PROFILE -----------------------
  Future<UserProfile> saveProfile({
    required String fullName,
    required String usageType,
    required String professionGroup,
  }) async {
    final data = await _request(
      'PUT',
      '/api/v2/profile',
      body: {
        'full_name': fullName.trim(),
        'usage_type': usageType,
        'profession_group': professionGroup,
      },
    );
    return UserProfile.fromJson(data);
  }

  Future<UserProfile> updatePreferences({
    String? themePreference,
    bool? emailMarketingOptIn,
    bool? inAppNotificationsEnabled,
  }) async {
    final body = <String, dynamic>{};
    if (themePreference != null) body['theme_preference'] = themePreference;
    if (emailMarketingOptIn != null) {
      body['email_marketing_opt_in'] = emailMarketingOptIn;
    }
    if (inAppNotificationsEnabled != null) {
      body['in_app_notifications_enabled'] = inAppNotificationsEnabled;
    }
    final data = await _request(
      'PATCH',
      '/api/v2/profile/preferences',
      body: body,
    );
    return UserProfile.fromJson(data);
  }

  Future<Map<String, dynamic>> changePassword({
    required String currentPassword,
    required String newPassword,
  }) {
    return _request(
      'POST',
      '/api/v2/profile/change-password',
      body: {'current_password': currentPassword, 'new_password': newPassword},
      clearSessionOnSuccess: true,
    );
  }

  Future<Map<String, dynamic>> deleteAccount({
    required String confirmPhrase,
    String? password,
  }) {
    final body = <String, dynamic>{'confirm_phrase': confirmPhrase};
    if (password != null && password.isNotEmpty) {
      body['password'] = password;
    }
    return _request(
      'DELETE',
      '/api/v2/profile/account',
      body: body,
      clearSessionOnSuccess: true,
    );
  }

  // ------------------------------ PROJECTS ------------------------------
  Future<List<ProjectSummary>> listProjects({
    String? query,
    String? province,
    String sort = 'updated_desc',
  }) async {
    final params = <String, String>{'sort': sort};
    if (query != null && query.trim().isNotEmpty) params['q'] = query.trim();
    if (province != null && province.trim().isNotEmpty) {
      params['province'] = province.trim();
    }
    final data = await _request('GET', '/api/v2/projects', query: params);
    final items = (data['items'] as List<dynamic>? ?? const []);
    return items
        .map((e) => ProjectSummary.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<ProjectSummary> createProject(Map<String, dynamic> payload) async {
    final data = await _request('POST', '/api/v2/projects', body: payload);
    return ProjectSummary.fromJson(data);
  }

  Future<ProjectDetail> getProject(String projectId) async {
    final data = await _request('GET', '/api/v2/projects/$projectId');
    return ProjectDetail.fromJson(data);
  }

  Future<ProjectSummary> patchProject(
    String projectId,
    Map<String, dynamic> patch,
  ) async {
    final data = await _request(
      'PATCH',
      '/api/v2/projects/$projectId',
      body: patch,
    );
    return ProjectSummary.fromJson(data);
  }

  Future<ProjectSummary> duplicateProject(String projectId) async {
    final data = await _request(
      'POST',
      '/api/v2/projects/$projectId/duplicate',
    );
    return ProjectSummary.fromJson(data);
  }

  Future<void> deleteProject(String projectId) async {
    await _request('DELETE', '/api/v2/projects/$projectId');
  }

  Future<RoomModel> addRoom(
    String projectId,
    Map<String, dynamic> payload,
  ) async {
    final data = await _request(
      'POST',
      '/api/v2/projects/$projectId/rooms',
      body: payload,
    );
    return RoomModel.fromJson(data);
  }

  Future<void> deleteRoom(String projectId, String roomId) async {
    await _request('DELETE', '/api/v2/projects/$projectId/rooms/$roomId');
  }

  Future<ElementModel> addElement(
    String projectId,
    String roomId,
    Map<String, dynamic> payload,
  ) async {
    final data = await _request(
      'POST',
      '/api/v2/projects/$projectId/rooms/$roomId/elements',
      body: payload,
    );
    return ElementModel.fromJson(data);
  }

  Future<void> deleteElement(
    String projectId,
    String roomId,
    String elementId,
  ) async {
    await _request(
      'DELETE',
      '/api/v2/projects/$projectId/rooms/$roomId/elements/$elementId',
    );
  }

  Future<Map<String, dynamic>> calculateProject(
    String projectId, {
    bool confirmFlaggedSettlement = false,
    String? settlementOverrideNote,
  }) {
    final body = <String, dynamic>{
      'confirm_flagged_settlement': confirmFlaggedSettlement,
    };
    if (settlementOverrideNote != null && settlementOverrideNote.isNotEmpty) {
      body['settlement_override_note'] = settlementOverrideNote;
    }
    return _request(
      'POST',
      '/api/v2/projects/$projectId/calculate',
      body: body,
    );
  }

  Future<String> getProjectReportHtml(String projectId) async {
    final data = await _request(
      'GET',
      '/api/v2/projects/$projectId/report',
      rawBody: true,
    );
    return (data['raw_body'] as String?) ?? '';
  }

  Future<Map<String, dynamic>> runQuickTool(
    String tool,
    Map<String, dynamic> payload,
  ) {
    return _request(
      'POST',
      '/api/v2/calc/tool',
      body: {'tool': tool, 'payload': payload},
    );
  }

  // --------------------------- NOTIFICATIONS ----------------------------
  Future<NotificationsResponse> getNotifications({
    bool unreadOnly = false,
  }) async {
    final data = await _request(
      'GET',
      '/api/v2/notifications',
      query: unreadOnly ? {'unread_only': 'true'} : null,
    );
    return NotificationsResponse.fromJson(data);
  }

  Future<int> markNotificationRead(String notificationId) async {
    final data = await _request(
      'POST',
      '/api/v2/notifications/$notificationId/read',
    );
    return (data['unread_count'] as num?)?.toInt() ?? 0;
  }

  Future<void> markAllNotificationsRead() async {
    await _request('POST', '/api/v2/notifications/read-all');
  }

  // ----------------------------- SUPPORT --------------------------------
  Future<Map<String, dynamic>> createSupportTicket({
    required String category,
    required String subject,
    required String message,
  }) {
    return _request(
      'POST',
      '/api/v2/support/tickets',
      body: {
        'category': category,
        'subject': subject.trim(),
        'message': message.trim(),
      },
    );
  }

  Future<List<SupportTicket>> getMyTickets() async {
    final data = await _request('GET', '/api/v2/support/tickets/mine');
    final items = (data['items'] as List<dynamic>? ?? const []);
    return items
        .map((e) => SupportTicket.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  // ------------------------------ ADMIN ---------------------------------
  Future<Map<String, dynamic>> adminSendNotification({
    required String targetType,
    String? targetValue,
    required String title,
    required String bodyText,
    required String priority,
    String? linkUrl,
    String? expiresAt,
  }) {
    final payload = <String, dynamic>{
      'target_type': targetType,
      'title': title.trim(),
      'body': bodyText.trim(),
      'priority': priority,
    };
    if (targetValue != null && targetValue.trim().isNotEmpty) {
      payload['target_value'] = targetValue.trim();
    }
    if (linkUrl != null && linkUrl.trim().isNotEmpty) {
      payload['link_url'] = linkUrl.trim();
    }
    if (expiresAt != null && expiresAt.trim().isNotEmpty) {
      payload['expires_at'] = expiresAt.trim();
    }
    return _request('POST', '/api/v2/admin/notifications', body: payload);
  }

  Future<Map<String, dynamic>> adminSendEmail({
    required String targetType,
    String? targetValue,
    required String subject,
    required String bodyHtml,
    String? bodyText,
  }) {
    final payload = <String, dynamic>{
      'target_type': targetType,
      'subject': subject.trim(),
      'body_html': bodyHtml,
    };
    if (targetValue != null && targetValue.trim().isNotEmpty) {
      payload['target_value'] = targetValue.trim();
    }
    if (bodyText != null && bodyText.trim().isNotEmpty) {
      payload['body_text'] = bodyText.trim();
    }
    return _request('POST', '/api/v2/admin/emails/send', body: payload);
  }

  Future<List<SupportTicket>> adminGetTickets({String? status}) async {
    final data = await _request(
      'GET',
      '/api/v2/admin/tickets',
      query: (status != null && status.isNotEmpty) ? {'status': status} : null,
    );
    final items = (data['items'] as List<dynamic>? ?? const []);
    return items
        .map((e) => SupportTicket.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<SupportTicket> adminUpdateTicket(
    String ticketId, {
    String? status,
    String? adminNote,
  }) async {
    final payload = <String, dynamic>{};
    if (status != null) payload['status'] = status;
    if (adminNote != null) payload['admin_note'] = adminNote;
    final data = await _request(
      'PATCH',
      '/api/v2/admin/tickets/$ticketId',
      body: payload,
    );
    return SupportTicket.fromJson(data);
  }

  Future<List<EmailLogItem>> adminGetEmailLogs({
    String? templateKey,
    String? status,
    int limit = 50,
  }) async {
    final query = <String, String>{'limit': '$limit'};
    if (templateKey != null && templateKey.isNotEmpty) {
      query['template_key'] = templateKey;
    }
    if (status != null && status.isNotEmpty) query['status'] = status;
    final data = await _request(
      'GET',
      '/api/v2/admin/logs/emails',
      query: query,
    );
    final items = (data['items'] as List<dynamic>? ?? const []);
    return items
        .map((e) => EmailLogItem.fromJson(e as Map<String, dynamic>))
        .toList();
  }
}

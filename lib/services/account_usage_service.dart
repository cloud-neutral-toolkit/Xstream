import 'dart:convert';

import 'package:http/http.dart' as http;

class AccountUsageSummary {
  const AccountUsageSummary({
    required this.accountUuid,
    required this.totalBytes,
    required this.currentBalance,
    required this.syncDelaySeconds,
    this.usedBytes,
    this.includedQuotaBytes,
    this.unlimited = false,
    this.networkAccessState,
  });

  final String accountUuid;
  final int totalBytes;
  final double currentBalance;
  final int syncDelaySeconds;
  final int? usedBytes;
  final int? includedQuotaBytes;
  final bool unlimited;
  final String? networkAccessState;

  factory AccountUsageSummary.fromJson(Map<String, dynamic> json) {
    final currentPlan = json['currentPlan'];
    return AccountUsageSummary(
      accountUuid: json['accountUuid'] as String? ?? '',
      totalBytes: (json['totalBytes'] as num?)?.toInt() ?? 0,
      currentBalance: (json['currentBalance'] as num?)?.toDouble() ?? 0,
      syncDelaySeconds: (json['syncDelaySeconds'] as num?)?.toInt() ?? 0,
      usedBytes: (json['usedBytes'] as num?)?.toInt(),
      includedQuotaBytes: (json['includedQuotaBytes'] as num?)?.toInt() ??
          ((json['billingProfile'] is Map
                  ? json['billingProfile']['includedQuotaBytes']
                  : null) as num?)
              ?.toInt(),
      unlimited: json['temporaryUnlimited'] == true ||
          (currentPlan is Map && currentPlan['unlimited'] == true),
      networkAccessState: json['networkAccessState'] as String?,
    );
  }
}

class AccountUsageService {
  AccountUsageService({http.Client? httpClient})
      : _httpClient = httpClient ?? http.Client();

  final http.Client _httpClient;

  Future<AccountUsageSummary> fetchUsageSummary({
    required String baseUrl,
    required String sessionToken,
    String? cookie,
  }) async {
    final response = await _httpClient.get(
      Uri.parse(
        '${baseUrl.replaceAll(RegExp(r'/$'), '')}/api/account/usage/summary',
      ),
      headers: {
        'Accept': 'application/json',
        if (sessionToken.isNotEmpty) 'Authorization': 'Bearer $sessionToken',
        if (cookie != null && cookie.isNotEmpty) 'Cookie': cookie,
      },
    ).timeout(const Duration(seconds: 20));

    final payload = jsonDecode(response.body) as Map<String, dynamic>;
    if (response.statusCode != 200) {
      throw StateError(
        payload['message'] as String? ??
            payload['error'] as String? ??
            'usage summary request failed',
      );
    }

    return AccountUsageSummary.fromJson(payload);
  }

  /// Loads account usage summary and resolves monthly used bytes directly from
  /// `/api/account/usage/summary`.
  Future<(AccountUsageSummary, int)> fetchUsageOverview({
    required String baseUrl,
    required String sessionToken,
    String? cookie,
  }) async {
    final summary = await fetchUsageSummary(
      baseUrl: baseUrl,
      sessionToken: sessionToken,
      cookie: cookie,
    );
    return (summary, summary.usedBytes ?? summary.totalBytes);
  }
}

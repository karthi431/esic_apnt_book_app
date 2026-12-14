import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import '../models/appointment_models.dart';

class EsicApiException implements Exception {
  final String message;

  const EsicApiException(this.message);

  @override
  String toString() => message;
}

class EsicApiService {
  static const String liveListDetailsUrl =
      'https://gatewaystaging.esic.gov.in/API/INS_HIS_LiveLIst/HIS/LiveListDetails';

  Future<List<PatientDependent>> fetchLiveListDetails(String ipNumber) async {
    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 20);

    try {
      final uri = Uri.parse(liveListDetailsUrl);
      final request = await client.postUrl(uri);
      request.headers.set(HttpHeaders.contentTypeHeader, 'application/json');
      request.headers.set(HttpHeaders.acceptHeader, 'application/json');

      final payload = jsonEncode({'IPNumber': ipNumber});
      debugPrint('POST $liveListDetailsUrl');
      debugPrint('Request Body: $payload');

      request.add(utf8.encode(payload));

      final response = await request.close().timeout(
        const Duration(seconds: 25),
      );
      final responseBody = await response.transform(utf8.decoder).join();

      debugPrint('Status Code: ${response.statusCode}');
      debugPrint('Response Body: $responseBody');

      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw EsicApiException(
          'Server returned status ${response.statusCode}. Please try again.',
        );
      }

      return parseFamilyDetailsResponse(responseBody);
    } on TimeoutException {
      throw const EsicApiException(
        'Request timed out. Please check your internet connection.',
      );
    } on SocketException {
      throw const EsicApiException(
        'Unable to connect to ESIC server. Please check your internet connection.',
      );
    } on EsicApiException {
      rethrow;
    } catch (e) {
      throw EsicApiException('Failed to fetch IP details: $e');
    } finally {
      client.close(force: true);
    }
  }

  /// Parses `personalDetails` first, followed by `InsuredPersonFamilyDetails`,
  /// from the LiveListDetails API JSON response.
  static List<PatientDependent> parseFamilyDetailsResponse(String responseBody) {
    if (responseBody.trim().isEmpty) {
      throw const EsicApiException('Empty response received from server.');
    }

    dynamic decoded = jsonDecode(responseBody);

    // Handle double-encoded JSON string responses if returned by the gateway.
    if (decoded is String) {
      decoded = jsonDecode(decoded);
    }

    final payloadMap = _findPayloadMap(decoded);
    if (payloadMap == null) {
      throw const EsicApiException(
        'No family/dependent details found for this IP Number.',
      );
    }

    final topLevelUhid = _readTopLevelString(payloadMap, 'uhid');
    final personalList = _extractListByKey(payloadMap, 'personaldetails') ?? [];
    final familyList =
        _extractListByKey(payloadMap, 'insuredpersonfamilydetails') ?? [];

    if (personalList.isEmpty && familyList.isEmpty) {
      throw const EsicApiException(
        'No family/dependent details found for this IP Number.',
      );
    }

    final dependents = <PatientDependent>[];

    void addRecords(
      List<dynamic> items, {
      required String defaultRelationship,
      String fallbackUhid = '',
    }) {
      for (final item in items) {
        Map<String, dynamic>? record;
        if (item is Map<String, dynamic>) {
          record = item;
        } else if (item is Map) {
          record = Map<String, dynamic>.from(item);
        }
        if (record == null || _isUnavailablePlaceholder(record)) continue;

        dependents.add(
          PatientDependent.fromApiJson(
            record,
            index: dependents.length,
            defaultRelationship: defaultRelationship,
            fallbackUhid: fallbackUhid,
          ),
        );
      }
    }

    // 1. First display personalDetails records (Self / IP)
    addRecords(
      personalList,
      defaultRelationship: 'Self',
      fallbackUhid: topLevelUhid,
    );

    // 2. Then display InsuredPersonFamilyDetails records (Dependents)
    addRecords(
      familyList,
      defaultRelationship: 'Dependant',
    );

    if (dependents.isEmpty) {
      throw const EsicApiException(
        'No valid dependent records found in response.',
      );
    }

    return dependents;
  }

  static bool _isUnavailablePlaceholder(Map<String, dynamic> record) {
    String readLower(String key) {
      for (final entry in record.entries) {
        if (entry.key.toLowerCase() == key && entry.value != null) {
          final v = entry.value.toString().trim();
          if (v.isNotEmpty && v.toLowerCase() != 'null') return v.toLowerCase();
        }
      }
      return '';
    }

    final name = readLower('name');
    if (name.isNotEmpty) return false;

    final responseMsg = readLower('responsemessage');
    if (responseMsg.contains('not available')) return true;

    final uhid = readLower('uhid');
    final relation = readLower('relationship');
    final aadhaarStatus = readLower('aadhaarstatus');
    return uhid.isEmpty && relation.isEmpty && aadhaarStatus.isEmpty;
  }

  static String _readTopLevelString(Map<dynamic, dynamic> map, String lowerKey) {
    for (final entry in map.entries) {
      if (entry.key.toString().toLowerCase() == lowerKey &&
          entry.value != null) {
        final val = entry.value.toString().trim();
        if (val.isNotEmpty && val.toLowerCase() != 'null') {
          return val;
        }
      }
    }
    return '';
  }

  static List<dynamic>? _extractListByKey(
    Map<dynamic, dynamic> map,
    String lowerKey,
  ) {
    for (final entry in map.entries) {
      if (entry.key.toString().toLowerCase() == lowerKey &&
          entry.value is List) {
        return entry.value as List<dynamic>;
      }
    }
    return null;
  }

  static Map<dynamic, dynamic>? _findPayloadMap(dynamic decoded) {
    if (decoded is Map) {
      final hasRelevantKey = decoded.entries.any((entry) {
        final key = entry.key.toString().toLowerCase();
        return (key == 'personaldetails' ||
                key == 'insuredpersonfamilydetails') &&
            entry.value is List;
      });
      if (hasRelevantKey) return decoded;

      for (final entry in decoded.entries) {
        final value = entry.value;
        if (value is Map || value is List) {
          final nested = _findPayloadMap(value);
          if (nested != null) return nested;
        }
      }
    } else if (decoded is List) {
      for (final item in decoded) {
        if (item is Map || item is List) {
          final nested = _findPayloadMap(item);
          if (nested != null) return nested;
        }
      }
    }
    return null;
  }
}

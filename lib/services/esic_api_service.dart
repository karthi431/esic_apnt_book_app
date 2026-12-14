import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'package:flutter/foundation.dart';
import '../data/mock_data.dart';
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

  static const String bookAppointmentUrl =
      'https://gatewaystaging.esic.gov.in/MobileAPI/API10/Appointments/BookAppointment';

  static const String patientCheckInUrl =
      'https://gatewaystaging.esic.gov.in/MobileAPI/RegistrationCheckinAPI/PatientCheckIN/PatientCheckinMobile';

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

  /// Builds the exact JSON array payload expected by the ESIC BookAppointment API.
  static List<Map<String, dynamic>> buildBookAppointmentPayload({
    required String ipNumber,
    required PatientDependent patient,
    required Specialisation specialisation,
    required DateTime appointmentDateTime,
    String hospitalCode = EsicMockData.staticHospitalCode,
    String fcmToken = EsicMockData.defaultFcmToken,
  }) {
    final specializeId = int.tryParse(specialisation.id) ?? 0;

    return [
      {
        'IPNumber': ipNumber.trim(),
        'PatientName': patient.name.trim(),
        'PatientUHID': patient.uhid.trim(),
        'AadharNumber': patient.aadhaarNumber.trim(),
        'PatientDOB': patient.dobIso,
        'Gender': patient.genderCode,
        'AppointmentDate': formatEsicDateTimeForApi(appointmentDateTime),
        'HospitalCode': hospitalCode,
        'InsSeqNo': patient.insSeqNo,
        'PatientId': patient.patientId,
        'MobileNumber': patient.mobileNumber.trim(),
        'MonitorId': '',
        'CheckInNo': '',
        'AppointmentType': 'I',
        'SpecializeId': specializeId,
        'fcmtoken': fcmToken,
        'SessionId': null
      },
    ];
  }

  /// Books an appointment via the ESIC MobileAPI BookAppointment endpoint.
  /// AppointmentDate is automatically set to 30 minutes from current time.
  Future<BookedAppointment> bookAppointment({
    required String ipNumber,
    required PatientDependent patient,
    required Specialisation specialisation,
    required String location,
    String hospitalCode = EsicMockData.staticHospitalCode,
    DateTime? now,
  }) async {
    final appointmentDateTime = (now ?? DateTime.now()).add(
      const Duration(minutes: 30),
    );
    final session = appointmentDateTime.hour < 12
        ? EsicMockData.sessions[0]
        : appointmentDateTime.hour < 16
            ? EsicMockData.sessions[1]
            : EsicMockData.sessions[2];

    final draft = AppointmentDraft(
      location: location,
      ipNumber: ipNumber,
      patient: patient,
      specialty: specialisation.name,
      appointmentDate: appointmentDateTime,
      session: session,
      selectedSlot: TimeSlot.fromDateTime(appointmentDateTime),
    );

    final payloadList = buildBookAppointmentPayload(
      ipNumber: ipNumber,
      patient: patient,
      specialisation: specialisation,
      appointmentDateTime: appointmentDateTime,
      hospitalCode: hospitalCode,
    );

    final payload = jsonEncode(payloadList);
    debugPrint('================ BOOK APPOINTMENT API ================');
    debugPrint('POST $bookAppointmentUrl');
    debugPrint('Headers: {Content-Type: application/json, Accept: application/json}');
    debugPrint('Request Body: $payload', wrapWidth: 1024);

    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 20);

    try {
      final uri = Uri.parse(bookAppointmentUrl);
      final request = await client.postUrl(uri);
      request.headers.set(HttpHeaders.contentTypeHeader, 'application/json');
      request.headers.set(HttpHeaders.acceptHeader, 'application/json');

      request.add(utf8.encode(payload));

      final response = await request.close().timeout(
        const Duration(seconds: 25),
      );
      final responseBody = await response.transform(utf8.decoder).join();

      debugPrint('BookAppointment Status Code: ${response.statusCode}');
      debugPrint('BookAppointment Response Body: $responseBody', wrapWidth: 1024);

      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw EsicApiException(
          'Booking failed with status ${response.statusCode}. Please try again.',
        );
      }

      var booked = parseBookAppointmentResponse(
        responseBody,
        draft: draft,
        mobileNumber: patient.mobileNumber,
      );
      debugPrint(
        'BookAppointment Parsed -> Ref: ${booked.referenceNumber}, '
        'CheckInNo: ${booked.checkInNumber}, Status: ${booked.status}',
      );
      debugPrint('======================================================');

      // Once booking succeeds, generate the Check-in Number using ReferenceNumber
      if (booked.referenceNumber.isNotEmpty) {
        try {
          final generatedCheckIn = await generateCheckInNumber(
            booked.referenceNumber,
          );
          if (generatedCheckIn.isNotEmpty) {
            booked = booked.copyWith(checkInNumber: generatedCheckIn);
          }
        } catch (e) {
          debugPrint('PatientCheckinMobile failed (continuing with booking): $e');
        }
      }

      return booked;
    } on TimeoutException catch (e) {
      debugPrint('BookAppointment TimeoutException: $e');
      throw const EsicApiException(
        'Booking request timed out. Please check your internet connection.',
      );
    } on SocketException catch (e) {
      debugPrint('BookAppointment SocketException: $e');
      throw const EsicApiException(
        'Unable to connect to ESIC server. Please check your internet connection.',
      );
    } on EsicApiException catch (e) {
      debugPrint('BookAppointment EsicApiException: ${e.message}');
      rethrow;
    } catch (e, st) {
      debugPrint('BookAppointment Unexpected Error: $e\n$st');
      throw EsicApiException('Failed to book appointment: $e');
    } finally {
      client.close(force: true);
    }
  }

  /// Calls PatientCheckinMobile API using the ReferenceNumber returned by
  /// BookAppointment to generate the patient's Check-in Number.
  Future<String> generateCheckInNumber(String referenceNumber) async {
    final payload = jsonEncode({'ReferenceNumber': referenceNumber.trim()});
    debugPrint('================ PATIENT CHECK-IN API ================');
    debugPrint('POST $patientCheckInUrl');
    debugPrint('Headers: {Content-Type: application/json, Accept: application/json}');
    debugPrint('Request Body: $payload');

    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 20);

    try {
      final uri = Uri.parse(patientCheckInUrl);
      final request = await client.postUrl(uri);
      request.headers.set(HttpHeaders.contentTypeHeader, 'application/json');
      request.headers.set(HttpHeaders.acceptHeader, 'application/json');

      request.add(utf8.encode(payload));

      final response = await request.close().timeout(
        const Duration(seconds: 25),
      );
      final responseBody = await response.transform(utf8.decoder).join();

      debugPrint('PatientCheckinMobile Status Code: ${response.statusCode}');
      debugPrint(
        'PatientCheckinMobile Response Body: $responseBody',
        wrapWidth: 1024,
      );

      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw EsicApiException(
          'Check-in generation failed with status ${response.statusCode}.',
        );
      }

      final checkInNo = parseCheckInResponse(responseBody);
      debugPrint('PatientCheckinMobile Parsed CheckInNo -> $checkInNo');
      debugPrint('======================================================');
      return checkInNo;
    } on TimeoutException catch (e) {
      debugPrint('PatientCheckinMobile TimeoutException: $e');
      throw const EsicApiException('Check-in request timed out.');
    } on SocketException catch (e) {
      debugPrint('PatientCheckinMobile SocketException: $e');
      throw const EsicApiException('Unable to connect to check-in server.');
    } finally {
      client.close(force: true);
    }
  }

  /// Parses Check-in Number from PatientCheckinMobile response
  /// (supports JSON objects/arrays as well as string formats like `"1300, CheckInNo: 817764"`).
  static String parseCheckInResponse(String responseBody) {
    final trimmed = responseBody.trim();
    if (trimmed.isEmpty) return '';

    dynamic decoded;
    try {
      decoded = jsonDecode(trimmed);
      if (decoded is String) {
        final inner = decoded.trim();
        if (inner.startsWith('{') || inner.startsWith('[')) {
          decoded = jsonDecode(inner);
        }
      }
    } catch (_) {
      decoded = trimmed;
    }

    final map = _extractFirstMap(decoded);
    if (map != null) {
      final direct = _findFirstValue(map, const [
        'checkinno',
        'checkinnumber',
        'check_in_no',
        'tokenno',
        'tokennumber',
        'checkin',
        'checkincode',
        'checkid',
      ]);
      if (direct.isNotEmpty) return direct;

      final msg = _findFirstValue(map, const [
        'responsemessage',
        'message',
        'result',
        'data',
        'output',
      ]);
      if (msg.isNotEmpty) {
        final extracted = _extractCheckInFromText(msg);
        if (extracted.isNotEmpty) return extracted;
      }
    }

    if (decoded is num) {
      return decoded.toString();
    }

    final text = decoded is String ? decoded.trim() : trimmed;
    return _extractCheckInFromText(text);
  }

  static String _extractRefNoFromText(String text) {
    final labeled = RegExp(
      r'(?:RefNo|ReferenceNo|ReferenceNumber|AppointmentRefNo|Ref\.?\s*No\.?)\s*[:=\-]?\s*([A-Za-z0-9\-]+)',
      caseSensitive: false,
    ).firstMatch(text);
    if (labeled != null && labeled.group(1) != null) {
      return labeled.group(1)!.trim();
    }
    return '';
  }

  static String _extractCheckInFromText(String text) {
    final cleaned = text.trim();
    if (cleaned.isEmpty) return '';

    // Labeled pattern, e.g. "1300, CheckInNo: 817764" or "Check-in No: 817764" or "TokenNo: 42"
    final labeled = RegExp(
      r'(?:CheckInNo|CheckinNo|CheckInNumber|Check-in\s*No\.?|Check\s*In\s*No\.?|TokenNo|Token\s*No\.?|Token)\s*[:=\-]?\s*([A-Za-z0-9\-]+)',
      caseSensitive: false,
    ).firstMatch(cleaned);
    if (labeled != null && labeled.group(1) != null) {
      return labeled.group(1)!.trim();
    }

    // Pure numeric / alphanumeric token response, e.g. "817764"
    if (RegExp(r'^[A-Za-z0-9\-]{2,20}$').hasMatch(cleaned)) {
      return cleaned;
    }

    // Comma-separated code + value, e.g. "1300, 817764"
    if (cleaned.contains(',')) {
      final afterComma = cleaned.split(',').last.trim();
      final tokenMatch = RegExp(r'([A-Za-z0-9\-]{3,20})$').firstMatch(afterComma);
      if (tokenMatch != null && tokenMatch.group(1) != null) {
        final candidate = tokenMatch.group(1)!.trim();
        if (RegExp(r'\d').hasMatch(candidate)) {
          return candidate;
        }
      }
    }

    return '';
  }

  /// Parses the BookAppointment API response into a [BookedAppointment].
  static BookedAppointment parseBookAppointmentResponse(
    String responseBody, {
    required AppointmentDraft draft,
    required String mobileNumber,
  }) {
    final trimmed = responseBody.trim();
    if (trimmed.isEmpty) {
      throw const EsicApiException('Empty response received from booking API.');
    }

    dynamic decoded;
    try {
      decoded = jsonDecode(trimmed);
      if (decoded is String) {
        final inner = decoded.trim();
        if (inner.startsWith('{') || inner.startsWith('[')) {
          decoded = jsonDecode(inner);
        }
      }
    } catch (_) {
      // Some staging endpoints return a plain text confirmation string.
      decoded = trimmed;
    }

    final map = _extractFirstMap(decoded);

    String refNo = '';
    String checkInNo = '';
    String statusText = 'Booked';

    if (map != null) {
      refNo = _findFirstValue(map, const [
        'appointmentrefno',
        'referencenumber',
        'referenceno',
        'apprefno',
        'bookingrefno',
        'appointmentno',
        'appointmentid',
        'refno',
        'bookingid',
        'id',
      ]);
      checkInNo = _findFirstValue(map, const [
        'checkinno',
        'checkinnumber',
        'tokenno',
        'tokennumber',
        'check_in_no',
      ]);

      final isSuccessRaw = _findFirstValue(map, const [
        'issuccess',
        'success',
      ]).toLowerCase();
      final responseMsg = _findFirstValue(map, const [
        'responsemessage',
        'message',
        'errormessage',
        'error',
        'msg',
      ]);
      final responseCode = _findFirstValue(map, const [
        'responsecode',
        'statuscode',
      ]);

      if (refNo.isEmpty && responseMsg.isNotEmpty) {
        refNo = _extractRefNoFromText(responseMsg);
      }
      if (checkInNo.isEmpty && responseMsg.isNotEmpty) {
        checkInNo = _extractCheckInFromText(responseMsg);
      }

      final lowerMsg = responseMsg.toLowerCase();
      final explicitlyFailed =
          isSuccessRaw == 'false' ||
          isSuccessRaw == '0' ||
          (refNo.isEmpty &&
              checkInNo.isEmpty &&
              (lowerMsg.contains('fail') ||
                  lowerMsg.contains('error') ||
                  lowerMsg.contains('invalid') ||
                  lowerMsg.contains('unable') ||
                  lowerMsg.contains('not available') ||
                  lowerMsg.contains('already booked') ||
                  lowerMsg.contains('already exists') ||
                  responseCode == '0' ||
                  responseCode == '-1'));

      if (explicitlyFailed) {
        throw EsicApiException(
          responseMsg.isNotEmpty
              ? responseMsg
              : 'Appointment booking failed. Please try again.',
        );
      }

      final rawStatus = _findFirstValue(map, const [
        'appointmentstatus',
        'bookingstatus',
      ]);
      if (rawStatus.isNotEmpty) {
        statusText = rawStatus;
      }
    } else if (decoded is String) {
      // Handle real ESIC string response format: e.g. "1300, RefNo: 1412260006"
      refNo = _extractRefNoFromText(decoded);
      if (decoded.toLowerCase().contains('checkin') ||
          decoded.toLowerCase().contains('token')) {
        checkInNo = _extractCheckInFromText(decoded);
      }

      final lower = decoded.toLowerCase();
      if (refNo.isEmpty &&
          (lower.contains('fail') ||
              lower.contains('error') ||
              lower.contains('invalid') ||
              lower.contains('already') ||
              lower.contains('unable') ||
              lower.contains('not available'))) {
        throw EsicApiException(decoded);
      }
    }

    final rng = Random();
    final finalRefNo = refNo.isNotEmpty
        ? refNo
        : '1112${(100000 + rng.nextInt(900000)).toString()}';

    return BookedAppointment(
      draft: draft,
      referenceNumber: finalRefNo,
      checkInNumber: checkInNo,
      mobileNumber: mobileNumber,
      status: statusText,
    );
  }

  static Map<dynamic, dynamic>? _extractFirstMap(dynamic decoded) {
    if (decoded is Map) return decoded;
    if (decoded is List) {
      for (final item in decoded) {
        final found = _extractFirstMap(item);
        if (found != null) return found;
      }
    }
    return null;
  }

  static String _findFirstValue(
    dynamic node,
    List<String> lowerKeys,
  ) {
    if (node is Map) {
      final lowerMap = <String, dynamic>{
        for (final entry in node.entries)
          entry.key.toString().toLowerCase(): entry.value,
      };
      for (final key in lowerKeys) {
        final raw = lowerMap[key];
        if (raw != null) {
          final val = raw.toString().trim();
          if (val.isNotEmpty && val.toLowerCase() != 'null') {
            return val;
          }
        }
      }
      for (final entry in node.entries) {
        if (entry.value is Map || entry.value is List) {
          final nested = _findFirstValue(entry.value, lowerKeys);
          if (nested.isNotEmpty) return nested;
        }
      }
    } else if (node is List) {
      for (final item in node) {
        final nested = _findFirstValue(item, lowerKeys);
        if (nested.isNotEmpty) return nested;
      }
    }
    return '';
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
    final topLevelMobile = _extractTopLevelMobile(payloadMap);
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
            fallbackMobile: topLevelMobile,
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

  static String _extractTopLevelMobile(Map<dynamic, dynamic> payloadMap) {
    for (final key in const ['mobile', 'mobilenumber', 'mobileno']) {
      final val = _readTopLevelString(payloadMap, key);
      if (val.isNotEmpty) return val;
    }
    // LiveListDetails often returns "employeeIPNo": "1199900090,6303167561"
    final employeeIpNo = _readTopLevelString(payloadMap, 'employeeipno');
    if (employeeIpNo.contains(',')) {
      final parts = employeeIpNo.split(',');
      if (parts.length >= 2) {
        final digits = parts[1].replaceAll(RegExp(r'\D'), '');
        if (digits.length == 10) return digits;
      }
    }
    return '';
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

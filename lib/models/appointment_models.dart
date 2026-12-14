enum SlotStatus { available, na, booked }

class Specialisation {
  final String id;
  final String name;

  const Specialisation({
    required this.id,
    required this.name,
  });
}

class PatientDependent {
  final String id;
  final String name;
  final String relationship;
  final String uhid;
  final bool isAadhaarVerified;
  final bool isPendingApproval;
  final String aadhaarStatusLabel;
  final String gender;
  final String age;
  final String ageGender;
  final String dateOfBirth;
  final String fatherHusbandName;
  final String depPk;
  final String referenceNumber;
  final String dobIso;
  final String aadhaarNumber;
  final String mobileNumber;
  final String insSeqNo;
  final int patientId;

  const PatientDependent({
    required this.id,
    required this.name,
    required this.relationship,
    required this.uhid,
    required this.isAadhaarVerified,
    this.isPendingApproval = false,
    String? aadhaarStatusLabel,
    this.gender = '',
    this.age = '',
    required this.ageGender,
    this.dateOfBirth = '',
    this.fatherHusbandName = '',
    this.depPk = '',
    this.referenceNumber = '',
    this.dobIso = '',
    this.aadhaarNumber = '',
    this.mobileNumber = '',
    this.insSeqNo = '',
    this.patientId = 0,
  }) : aadhaarStatusLabel =
            aadhaarStatusLabel ?? (isAadhaarVerified ? 'Verified' : 'Not Verified');

  PatientDependent copyWith({
    String? id,
    String? name,
    String? relationship,
    String? uhid,
    bool? isAadhaarVerified,
    bool? isPendingApproval,
    String? aadhaarStatusLabel,
    String? gender,
    String? age,
    String? ageGender,
    String? dateOfBirth,
    String? fatherHusbandName,
    String? depPk,
    String? referenceNumber,
    String? dobIso,
    String? aadhaarNumber,
    String? mobileNumber,
    String? insSeqNo,
    int? patientId,
  }) {
    final nextVerified = isAadhaarVerified ?? this.isAadhaarVerified;
    return PatientDependent(
      id: id ?? this.id,
      name: name ?? this.name,
      relationship: relationship ?? this.relationship,
      uhid: uhid ?? this.uhid,
      isAadhaarVerified: nextVerified,
      isPendingApproval: isPendingApproval ?? this.isPendingApproval,
      aadhaarStatusLabel:
          aadhaarStatusLabel ??
          (isAadhaarVerified != null
              ? (nextVerified ? 'Verified' : 'Not Verified')
              : this.aadhaarStatusLabel),
      gender: gender ?? this.gender,
      age: age ?? this.age,
      ageGender: ageGender ?? this.ageGender,
      dateOfBirth: dateOfBirth ?? this.dateOfBirth,
      fatherHusbandName: fatherHusbandName ?? this.fatherHusbandName,
      depPk: depPk ?? this.depPk,
      referenceNumber: referenceNumber ?? this.referenceNumber,
      dobIso: dobIso ?? this.dobIso,
      aadhaarNumber: aadhaarNumber ?? this.aadhaarNumber,
      mobileNumber: mobileNumber ?? this.mobileNumber,
      insSeqNo: insSeqNo ?? this.insSeqNo,
      patientId: patientId ?? this.patientId,
    );
  }

  String get genderCode {
    final g = gender.trim().toUpperCase();
    if (g.isEmpty) return '';
    if (g.startsWith('M')) return 'M';
    if (g.startsWith('F')) return 'F';
    if (g.startsWith('O')) return 'O';
    return g.substring(0, 1);
  }

  factory PatientDependent.fromApiJson(
    Map<String, dynamic> json, {
    int index = 0,
    String defaultRelationship = 'Dependant',
    String fallbackUhid = '',
    String fallbackMobile = '',
  }) {
    String readKey(List<String> candidates) {
      for (final key in candidates) {
        if (json.containsKey(key) && json[key] != null) {
          final val = json[key].toString().trim();
          if (val.isNotEmpty && val.toLowerCase() != 'null') {
            return val;
          }
        }
      }
      // Case-insensitive fallback
      final lowerMap = <String, dynamic>{
        for (final entry in json.entries) entry.key.toLowerCase(): entry.value,
      };
      for (final key in candidates) {
        final raw = lowerMap[key.toLowerCase()];
        if (raw != null) {
          final val = raw.toString().trim();
          if (val.isNotEmpty && val.toLowerCase() != 'null') {
            return val;
          }
        }
      }
      return '';
    }

    final name = readKey(['name', 'Name', 'memberName']);
    final relation = readKey(['relation', 'Relation', 'relationship']);
    final rawGender = readKey(['gender', 'Gender', 'sex', 'Sex']);
    final rawAge = readKey(['age', 'Age']);
    final rawDob = readKey(['dob', 'DOB', 'dateOfBirth', 'DateOfBirth']);
    final itemUhid = readKey(['uHID', 'UHID', 'uhid']);
    final uhid = itemUhid.isNotEmpty ? itemUhid : fallbackUhid.trim();
    final aadhaarNumber = readKey(['aadharNo', 'aadhaarNo', 'AadharNumber']);
    final itemMobile = readKey(['mobile', 'mobileNumber', 'MobileNumber', 'mobileNo']);
    final mobileNumber = itemMobile.isNotEmpty ? itemMobile : fallbackMobile.trim();
    final insSeqNo = readKey(['insSeqNo', 'InsSeqNo']);
    final rawPatientId = readKey(['patientId', 'PatientId']);
    final patientId = int.tryParse(rawPatientId) ?? 0;
    final rawAadhaarStatus = readKey([
      'Aadhaarstatus',
      'aadhaarstatus',
      'aadhaarStatus',
      'AadhaarStatus',
    ]);
    final dateOfBirth = readKey([
      'dob',
      'DOB',
      'dateOfBirth',
      'DateOfBirth',
      'depDateofBirth',
      'iPDateOfBirth',
    ]);
    final fatherHusbandName = readKey([
      'fatherName',
      'FatherName',
      'husName',
      'husbandName',
      'fatherHusbandName',
      'FatherHusname',
      'fatherOrHusName',
    ]);
    final depPk = readKey(['depPk', 'DepPk', 'deppk', 'dep_pk', 'dependentId', 'pk']);
    final referenceNumber = readKey([
      'refnumber',
      'Refnumber',
      'referenceNumber',
      'ReferenceNumber',
    ]);

    final normalizedGender = _normalizeGender(rawGender);
    final formattedAge = rawAge.isNotEmpty
        ? _formatAge(rawAge)
        : _calculateAgeFromDob(rawDob.isNotEmpty ? rawDob : dateOfBirth);
    final dobIso = _formatDobIso(rawDob.isNotEmpty ? rawDob : dateOfBirth);
    final ageGenderParts = <String>[
      if (formattedAge.isNotEmpty) formattedAge,
      if (normalizedGender.isNotEmpty) normalizedGender,
    ];

    final isVerified = _parseAadhaarVerified(rawAadhaarStatus);
    final isPending = rawAadhaarStatus.toLowerCase().contains('pending');
    final displayAadhaarStatus = rawAadhaarStatus.isNotEmpty
        ? rawAadhaarStatus
        : 'Not Verified';

    return PatientDependent(
      id: uhid.isNotEmpty ? uhid : 'member_${index + 1}',
      name: name.isNotEmpty ? name : 'Unknown Member',
      relationship: relation.isNotEmpty ? relation : defaultRelationship,
      uhid: uhid,
      isAadhaarVerified: isVerified,
      isPendingApproval: isPending,
      aadhaarStatusLabel: displayAadhaarStatus,
      gender: normalizedGender,
      age: formattedAge,
      ageGender: ageGenderParts.join(' • '),
      dateOfBirth: dateOfBirth,
      fatherHusbandName: fatherHusbandName,
      depPk: depPk,
      referenceNumber: referenceNumber,
      dobIso: dobIso,
      aadhaarNumber: aadhaarNumber,
      mobileNumber: mobileNumber,
      insSeqNo: insSeqNo,
      patientId: patientId,
    );
  }

  static String _normalizeGender(String raw) {
    final g = raw.trim();
    if (g.isEmpty) return '';
    switch (g.toUpperCase()) {
      case 'M':
        return 'Male';
      case 'F':
        return 'Female';
      case 'O':
        return 'Other';
      default:
        return g;
    }
  }

  static String _formatAge(String raw) {
    final a = raw.trim();
    if (a.isEmpty) return '';
    final lower = a.toLowerCase();
    if (lower.contains('yr') || lower.contains('year') || lower.contains('m')) {
      return a;
    }
    return '$a Yrs';
  }

  static DateTime? _parseDobDate(String rawDob) {
    final trimmed = rawDob.trim();
    if (trimmed.isEmpty) return null;

    final datePart = trimmed.split(RegExp(r'[\sT]+')).first;
    final parts = datePart.split(RegExp(r'[-/]'));
    if (parts.length != 3) return null;

    final p0 = int.tryParse(parts[0]);
    final p1 = int.tryParse(parts[1]);
    final p2 = int.tryParse(parts[2]);
    if (p0 == null || p1 == null || p2 == null) return null;

    if (parts[0].length == 4) {
      // yyyy-MM-dd
      return DateTime(p0, p1, p2);
    } else if (parts[2].length == 4) {
      // dd-MM-yyyy
      return DateTime(p2, p1, p0);
    }
    return null;
  }

  static String _formatDobIso(String rawDob) {
    final dob = _parseDobDate(rawDob);
    if (dob == null) return '';
    final yyyy = dob.year.toString().padLeft(4, '0');
    final mm = dob.month.toString().padLeft(2, '0');
    final dd = dob.day.toString().padLeft(2, '0');
    return '$yyyy-$mm-${dd}T00:00:00';
  }

  static String _calculateAgeFromDob(String rawDob) {
    final dob = _parseDobDate(rawDob);
    if (dob == null) return '';

    final now = DateTime.now();
    if (dob.isAfter(now)) return '';

    int years = now.year - dob.year;
    if (now.month < dob.month ||
        (now.month == dob.month && now.day < dob.day)) {
      years--;
    }
    if (years > 0) return '$years Yrs';

    int months = (now.year - dob.year) * 12 + (now.month - dob.month);
    if (now.day < dob.day) months--;
    if (months > 0) return '$months Mos';
    return '< 1 Mo';
  }

  bool get isAadhaarPending =>
      !isAadhaarVerified && aadhaarStatusLabel.toLowerCase().contains('pending');

  static bool isStatusVerified(String raw) => _parseAadhaarVerified(raw);

  static bool isStatusPending(String raw) =>
      !_parseAadhaarVerified(raw) && raw.trim().toLowerCase().contains('pending');

  static bool _parseAadhaarVerified(String raw) {
    final s = raw.trim().toLowerCase();
    if (s.isEmpty) return false;
    if (s.contains('not') ||
        s.contains('unverified') ||
        s.contains('pending') ||
        s == 'n' ||
        s == 'no' ||
        s == 'false' ||
        s == '0') {
      return false;
    }
    return s.contains('verified') ||
        s.contains('seeded') ||
        s == 'y' ||
        s == 'yes' ||
        s == 'true' ||
        s == '1';
  }

  String get initials {
    final parts = name.trim().split(RegExp(r'\s+'));
    if (parts.isEmpty) return '?';
    if (parts.length == 1) return parts.first.substring(0, 1).toUpperCase();
    return '${parts.first[0]}${parts.last[0]}'.toUpperCase();
  }
}

class TimeSlot {
  final String time;
  final String period; // AM or PM
  final SlotStatus status;

  const TimeSlot({
    required this.time,
    required this.period,
    this.status = SlotStatus.available,
  });

  factory TimeSlot.fromDateTime(DateTime dateTime) {
    final period = dateTime.hour >= 12 ? 'PM' : 'AM';
    final hour12 = dateTime.hour % 12 == 0 ? 12 : dateTime.hour % 12;
    final hh = hour12.toString().padLeft(2, '0');
    final mm = dateTime.minute.toString().padLeft(2, '0');
    return TimeSlot(time: '$hh:$mm', period: period);
  }

  String get displayLabel => '$time $period';
}

class AppointmentDraft {
  final String location;
  final String ipNumber;
  final PatientDependent patient;
  final String specialty;
  final DateTime appointmentDate;
  final String session;
  final TimeSlot selectedSlot;

  const AppointmentDraft({
    required this.location,
    required this.ipNumber,
    required this.patient,
    required this.specialty,
    required this.appointmentDate,
    required this.session,
    required this.selectedSlot,
  });
}

class BookedAppointment {
  final AppointmentDraft draft;
  final String referenceNumber;
  final String checkInNumber;
  final String mobileNumber;
  final String status;

  const BookedAppointment({
    required this.draft,
    required this.referenceNumber,
    required this.checkInNumber,
    required this.mobileNumber,
    this.status = 'Booked',
  });

  BookedAppointment copyWith({
    String? status,
    String? referenceNumber,
    String? checkInNumber,
  }) {
    return BookedAppointment(
      draft: draft,
      referenceNumber: referenceNumber ?? this.referenceNumber,
      checkInNumber: checkInNumber ?? this.checkInNumber,
      mobileNumber: mobileNumber,
      status: status ?? this.status,
    );
  }
}

String formatEsicDate(DateTime date) {
  const months = <String>[
    'January',
    'February',
    'March',
    'April',
    'May',
    'June',
    'July',
    'August',
    'September',
    'October',
    'November',
    'December',
  ];
  return '${date.day} ${months[date.month - 1]} ${date.year}';
}

String formatEsicDateTimeForApi(DateTime dateTime) {
  final day = dateTime.day.toString().padLeft(2, '0');
  const months = <String>[
    'January',
    'February',
    'March',
    'April',
    'May',
    'June',
    'July',
    'August',
    'September',
    'October',
    'November',
    'December',
  ];
  final slot = TimeSlot.fromDateTime(dateTime);
  return '$day ${months[dateTime.month - 1]} ${dateTime.year} ${slot.displayLabel}';
}

String formatEsicDateWithWeekday(DateTime date) {
  const weekdays = <String>[
    'Monday',
    'Tuesday',
    'Wednesday',
    'Thursday',
    'Friday',
    'Saturday',
    'Sunday',
  ];
  return '${weekdays[date.weekday - 1]}, ${formatEsicDate(date)}';
}

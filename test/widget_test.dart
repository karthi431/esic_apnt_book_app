import 'dart:convert';
import 'package:esic_demo_app/main.dart';
import 'package:esic_demo_app/models/appointment_models.dart';
import 'package:esic_demo_app/services/esic_api_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

class _MockEsicApiService extends EsicApiService {
  String? lastRequestedIp;
  List<Map<String, dynamic>>? lastBookingPayload;

  @override
  Future<List<PatientDependent>> fetchLiveListDetails(String ipNumber) async {
    lastRequestedIp = ipNumber;
    final sampleResponse = jsonEncode({
      'employeeIPNo': '$ipNumber,8125085142',
      'InsuredPersonFamilyDetails': [
        {
          'name': 'RAJESH ROY',
          'relation': 'Self',
          'gender': 'Male',
          'age': '38',
          'dob': '05-07-1988 00:00:00',
          'uHID': 'DROH.0000004592',
          'Aadhaarstatus': 'Verified',
        },
        {
          'name': 'MEERA ROY',
          'relation': 'Dependant mother',
          'gender': 'Female',
          'age': '62',
          'dob': '05-05-1964 00:00:00',
          'uHID': 'HALA.0000002484',
          'Aadhaarstatus': 'Verified',
        },
        {
          'name': 'SURESH ROY',
          'relation': 'Dependant father',
          'gender': 'M',
          'age': '66',
          'dob': '10-12-1960 00:00:00',
          'uHID': '',
          'Aadhaarstatus': 'Not Verified',
        },
        {
          'name': 'AARNA',
          'relation': 'Dependant unmarried daughter',
          'gender': 'F',
          'age': '14',
          'dob': '17-09-2012 00:00:00',
          'uHID': 'ANDM.0000130472',
          'Aadhaarstatus': 'Verified',
        },
      ],
    });
    return EsicApiService.parseFamilyDetailsResponse(sampleResponse);
  }

  @override
  Future<BookedAppointment> bookAppointment({
    required String ipNumber,
    required PatientDependent patient,
    required Specialisation specialisation,
    required String location,
    String hospitalCode = 'ESICHSDLDEBAS0',
    DateTime? now,
  }) async {
    final appointmentDateTime = (now ?? DateTime.now()).add(
      const Duration(minutes: 30),
    );
    lastBookingPayload = EsicApiService.buildBookAppointmentPayload(
      ipNumber: ipNumber,
      patient: patient,
      specialisation: specialisation,
      appointmentDateTime: appointmentDateTime,
      hospitalCode: hospitalCode,
    );

    final draft = AppointmentDraft(
      location: location,
      ipNumber: ipNumber,
      patient: patient,
      specialty: specialisation.name,
      appointmentDate: appointmentDateTime,
      session: 'Afternoon Session 12:00 - 04:00 PM',
      selectedSlot: TimeSlot.fromDateTime(appointmentDateTime),
    );

    final mockResponse = jsonEncode('1300, RefNo: 1412260006');
    final booked = EsicApiService.parseBookAppointmentResponse(
      mockResponse,
      draft: draft,
      mobileNumber: patient.mobileNumber,
    );

    final checkInNo = EsicApiService.parseCheckInResponse(
      jsonEncode('1300, CheckInNo: 554433'),
    );

    return booked.copyWith(checkInNumber: checkInNo);
  }
}

void main() {
  test('Parses InsuredPersonFamilyDetails keys accurately', () {
    final jsonStr = jsonEncode({
      'InsuredPersonFamilyDetails': [
        {
          'name': 'MEERA ROY',
          'relation': 'Dependant mother',
          'gender': 'F',
          'age': '62',
          'uHID': 'HALA.0000002484',
          'Aadhaarstatus': 'Verified',
        },
        {
          'name': 'SURESH ROY',
          'relation': 'Dependant father',
          'gender': 'Male',
          'age': '66',
          'uHID': null,
          'Aadhaarstatus': 'Not seeded',
        },
        {
          'name': 'TEST SPOUSE',
          'relation': 'Spouse',
          'gender': 'F',
          'age': '35',
          'uHID': 'DUMM.0000000031',
          'Aadhaarstatus': 'Pending for Approval',
        },
      ],
    });

    final result = EsicApiService.parseFamilyDetailsResponse(jsonStr);
    expect(result.length, 3);
    expect(result[0].name, 'MEERA ROY');
    expect(result[0].relationship, 'Dependant mother');
    expect(result[0].ageGender, '62 Yrs • Female');
    expect(result[0].uhid, 'HALA.0000002484');
    expect(result[0].isAadhaarVerified, isTrue);
    expect(result[0].aadhaarStatusLabel, 'Verified');

    expect(result[1].name, 'SURESH ROY');
    expect(result[1].uhid, '');
    expect(result[1].isAadhaarVerified, isFalse);
    expect(result[1].aadhaarStatusLabel, 'Not seeded');

    expect(result[2].name, 'TEST SPOUSE');
    expect(result[2].isAadhaarVerified, isFalse);
    expect(result[2].isAadhaarPending, isTrue);
    expect(result[2].aadhaarStatusLabel, 'Pending for Approval');
  });

  test('Parses personalDetails first, then InsuredPersonFamilyDetails', () {
    final jsonStr = jsonEncode({
      'uHID': 'MH01.0000000001',
      'InsuredPersonFamilyDetails': [
        {
          'relationship': 'Spouse',
          'name': 'Test Spouse',
          'age': null,
          'uHID': 'DUMM.0000000031',
          'dob': '05-05-1960 00:00:00',
          'sex': 'F',
          'Aadhaarstatus': 'Pending for Approval',
        },
        {
          'relationship': 'Dependant infirm unmarried daughter',
          'name': 'Goutham Beemreddy',
          'age': null,
          'uHID': 'DUMM.0000000940',
          'dob': '10-12-1992 00:00:00',
          'sex': 'M',
          'Aadhaarstatus': 'Not seeded',
        },
      ],
      'personalDetails': [
        {
          'dateOfBirth': '03-08-1991 00:00:00',
          'name': 'Chandravanka Srinivas',
          'sex': 'Male',
          'Aadhaarstatus': 'Seeded',
        },
      ],
    });

    final result = EsicApiService.parseFamilyDetailsResponse(jsonStr);
    expect(result.length, 3);

    // First: personalDetails record
    expect(result[0].name, 'Chandravanka Srinivas');
    expect(result[0].relationship, 'Self');
    expect(result[0].uhid, 'MH01.0000000001');
    expect(result[0].gender, 'Male');
    expect(result[0].age, endsWith('Yrs'));
    expect(result[0].isAadhaarVerified, isTrue);
    expect(result[0].aadhaarStatusLabel, 'Seeded');

    // Followed by: InsuredPersonFamilyDetails records
    expect(result[1].name, 'Test Spouse');
    expect(result[1].relationship, 'Spouse');
    expect(result[1].uhid, 'DUMM.0000000031');
    expect(result[1].gender, 'Female');
    expect(result[1].isAadhaarPending, isTrue);
    expect(result[1].aadhaarStatusLabel, 'Pending for Approval');

    expect(result[2].name, 'Goutham Beemreddy');
    expect(result[2].uhid, 'DUMM.0000000940');
    expect(result[2].gender, 'Male');
    expect(result[2].isAadhaarVerified, isFalse);
    expect(result[2].aadhaarStatusLabel, 'Not seeded');
  });

  test('Builds dynamic BookAppointment API payload with +30 min time', () {
    final liveListJson = jsonEncode({
      'employeeIPNo': '1199900090,6303167561',
      'uHID': 'MH01.0000000001',
      'personalDetails': [
        {
          'dateOfBirth': '03-08-1991 00:00:00',
          'name': 'Chandravanka Srinivas',
          'sex': 'Male',
          'aadharNo': '',
          'Aadhaarstatus': 'Seeded',
        },
      ],
    });
    final patients = EsicApiService.parseFamilyDetailsResponse(liveListJson);
    final patient = patients.first;

    final now = DateTime(2026, 12, 14, 13, 38); // 01:38 PM -> +30 min = 02:08 PM
    final apptTime = now.add(const Duration(minutes: 30));
    final payload = EsicApiService.buildBookAppointmentPayload(
      ipNumber: '1199900090',
      patient: patient,
      specialisation: const Specialisation(id: '32', name: 'Biochemistry'),
      appointmentDateTime: apptTime,
    );

    expect(payload.length, 1);
    final item = payload.first;
    expect(item['IPNumber'], '1199900090');
    expect(item['PatientName'], 'Chandravanka Srinivas');
    expect(item['PatientUHID'], 'MH01.0000000001');
    expect(item['AadharNumber'], '');
    expect(item['PatientDOB'], '1991-08-03T00:00:00');
    expect(item['Gender'], 'M');
    expect(item['AppointmentDate'], '14 December 2026 02:08 PM');
    expect(item['HospitalCode'], 'ESICHSDLDEBAS0');
    expect(item['InsSeqNo'], '');
    expect(item['PatientId'], 0);
    expect(item['MobileNumber'], '6303167561');
    expect(item['MonitorId'], '');
    expect(item['CheckInNo'], '');
    expect(item['AppointmentType'], 'I');
    expect(item['SpecializeId'], 32);
    expect(item.containsKey('SessionId'), isTrue);
    expect(item['SessionId'], isNull);
    expect(item['fcmtoken'], isNotEmpty);
  });

  test('Parses BookAppointment string RefNo and PatientCheckinMobile CheckInNo', () {
    final draft = AppointmentDraft(
      location: 'Basaidarapur, DL (ESIC Model Hosp.)',
      ipNumber: '1199900090',
      patient: const PatientDependent(
        id: '1',
        name: 'Chandravanka Srinivas',
        relationship: 'Self',
        uhid: 'MH01.0000000001',
        isAadhaarVerified: true,
        ageGender: '35 Yrs • Male',
      ),
      specialty: 'Anaesthesiology',
      appointmentDate: DateTime(2026, 12, 14, 15, 0),
      session: 'Afternoon Session 12:00 - 04:00 PM',
      selectedSlot: const TimeSlot(time: '03:00', period: 'PM'),
    );

    // Real BookAppointment staging response
    final booked = EsicApiService.parseBookAppointmentResponse(
      '"1300, RefNo: 1412260006"',
      draft: draft,
      mobileNumber: '6303167561',
    );
    expect(booked.referenceNumber, '1412260006');
    expect(booked.status, 'Booked');

    // Various PatientCheckinMobile response formats
    expect(
      EsicApiService.parseCheckInResponse('"1300, CheckInNo: 817764"'),
      '817764',
    );
    expect(
      EsicApiService.parseCheckInResponse('{"CheckInNo":"904321"}'),
      '904321',
    );
    expect(
      EsicApiService.parseCheckInResponse('"817764"'),
      '817764',
    );
    expect(
      EsicApiService.parseCheckInResponse('"1300, 776655"'),
      '776655',
    );
  });

  testWidgets('Full ESIC Demo App UI booking flow smoke test', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(412, 915);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final mockApi = _MockEsicApiService();
    await tester.pumpWidget(EsicDemoApp(apiService: mockApi));

    // Screen 1: Login Screen (ESIC Logo + Welcome text, no Select Location field)
    expect(find.text('ESIC Login'), findsNothing);
    expect(find.byType(Image), findsOneWidget);
    expect(find.text('Select Location'), findsNothing);
    expect(find.text('Welcome to the'), findsOneWidget);
    expect(find.text('ESIC Hospital, Basaidarapur, DL'), findsOneWidget);
    expect(find.byType(TextField), findsOneWidget);
    expect(find.text('Enter IP Number'), findsOneWidget);
    expect(find.text('Get the Details'), findsOneWidget);

    await tester.enterText(find.byType(TextField), '1111111111');
    await tester.tap(find.text('Get the Details'));
    await tester.pumpAndSettle();

    expect(mockApi.lastRequestedIp, '1111111111');

    // Screen 2: Choose Patient populated from API response (no filter chips, all 4 visible without scrolling)
    expect(find.text('Choose Patient'), findsOneWidget);
    expect(find.text('All (4)'), findsNothing);
    expect(find.text('RAJESH ROY'), findsOneWidget);
    expect(find.text('MEERA ROY'), findsOneWidget);
    expect(find.text('SURESH ROY'), findsOneWidget);
    expect(find.text('AARNA'), findsOneWidget);
    expect(find.text('62 Yrs • Female'), findsOneWidget);
    expect(find.text('Aadhaar Seeding'), findsNothing);
    expect(find.text('Next'), findsNothing);
    expect(find.text('Verified'), findsWidgets);
    expect(find.text('Not Verified'), findsOneWidget);

    // Verify all 4 patient cards fit cleanly within viewport height without scrolling
    final fourthCardBottom = tester.getBottomRight(find.byType(InkWell).at(3)).dy;
    expect(fourthCardBottom, lessThan(740));

    await tester.tap(find.text('MEERA ROY'));
    await tester.pumpAndSettle();

    // Screen 3: Appointment Specialty Screen
    expect(find.text('Appointment'), findsOneWidget);
    expect(find.text('Specialty'), findsOneWidget);
    await tester.tap(find.byType(DropdownButtonFormField<Specialisation>));
    await tester.pumpAndSettle();
    expect(find.text('Adolescent Medicine'), findsWidgets);
    await tester.tap(find.text('Anaesthesiology').last);
    await tester.pumpAndSettle();

    // Trigger FaceRD verification sheet & simulate Face Match
    await tester.tap(find.text('Proceed'));
    await tester.pumpAndSettle();
    expect(find.text('Aadhaar FaceRD Verification'), findsOneWidget);

    await tester.tap(find.text('Face Match'));
    await tester.pump(const Duration(milliseconds: 1200));
    await tester.pump(const Duration(milliseconds: 900));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    // Verify BookAppointment API was invoked with dynamic patient & specialty fields
    expect(mockApi.lastBookingPayload, isNotNull);
    expect(mockApi.lastBookingPayload!.first['IPNumber'], '1111111111');
    expect(mockApi.lastBookingPayload!.first['PatientName'], 'MEERA ROY');
    expect(mockApi.lastBookingPayload!.first['PatientUHID'], 'HALA.0000002484');
    expect(mockApi.lastBookingPayload!.first['Gender'], 'F');
    expect(mockApi.lastBookingPayload!.first['PatientDOB'], '1964-05-05T00:00:00');
    expect(mockApi.lastBookingPayload!.first['MobileNumber'], '8125085142');
    expect(mockApi.lastBookingPayload!.first['SpecializeId'], 16);

    // Skips Select Date & Time, Review Booking, and Confirm sheet -> goes directly to Booking Successful screen
    expect(find.text('Select Date & Time'), findsNothing);
    expect(find.text('Review Booking'), findsNothing);
    expect(find.text('Booking Successful'), findsOneWidget);
    expect(find.text('Your appointment booking completed.'), findsOneWidget);
    expect(find.text('Appointment Date & Time'), findsOneWidget);
    expect(find.text('Done'), findsNothing);

    // Auto-redirects to Appointments screen after 2 seconds
    await tester.pump(const Duration(seconds: 2));
    await tester.pumpAndSettle();

    expect(find.text('Appointments'), findsOneWidget);
    expect(find.text('Upcoming'), findsNothing);
    expect(find.text('History'), findsNothing);
    expect(find.text('Reschedule'), findsNothing);
    expect(find.text('Booked'), findsOneWidget);
    expect(find.text('Reference Number'), findsOneWidget);
    expect(find.text('1412260006'), findsOneWidget);
    expect(find.text('Check-in No.'), findsOneWidget);
    expect(find.text('554433'), findsOneWidget);
    expect(find.text('Share'), findsOneWidget);
    expect(find.text('Print'), findsOneWidget);
    expect(find.text('Cancel'), findsOneWidget);

    // Clicking Share shows WhatsApp option
    await tester.tap(find.text('Share'));
    await tester.pumpAndSettle();
    expect(find.text('Share Appointment'), findsOneWidget);
    expect(find.text('WhatsApp'), findsOneWidget);
  });
}

import 'dart:math';
import 'package:flutter/material.dart';
import '../aadhaar/models/aadhaar_models.dart';
import '../aadhaar/screens/aadhaar_verification_screen.dart';
import '../aadhaar/services/aadhaar_api_service.dart';
import '../data/mock_data.dart';
import '../models/appointment_models.dart';
import '../services/facerd_service.dart';
import '../theme/app_theme.dart';
import '../widgets/app_toast.dart';
import '../widgets/esic_app_bar.dart';
import '../widgets/esic_primary_button.dart';
import '../widgets/facerd_verification_sheet.dart';
import 'booking_success_screen.dart';

class SpecialtyScreen extends StatefulWidget {
  final String ipNumber;
  final String location;
  final PatientDependent patient;
  final AadhaarApiService? aadhaarApiService;
  final FaceRDService? faceRDService;
  final ValueChanged<PatientDependent>? onPatientUpdated;

  const SpecialtyScreen({
    super.key,
    required this.ipNumber,
    required this.location,
    required this.patient,
    this.aadhaarApiService,
    this.faceRDService,
    this.onPatientUpdated,
  });

  @override
  State<SpecialtyScreen> createState() => _SpecialtyScreenState();
}

class _SpecialtyScreenState extends State<SpecialtyScreen> {
  String? _selectedSpecialty;
  late PatientDependent _patient;

  @override
  void initState() {
    super.initState();
    _patient = widget.patient;
  }

  Future<void> _openAadhaarVerification() async {
    final result = await Navigator.of(context).push<AadhaarVerificationResult>(
      MaterialPageRoute(
        builder: (_) => AadhaarVerificationScreen(
          ipNumber: widget.ipNumber,
          patient: _patient,
          aadhaarApiService: widget.aadhaarApiService,
          faceRDService: widget.faceRDService,
        ),
      ),
    );

    if (!mounted || result == null) return;

    PatientDependent updated = _patient;
    if (result.outcome == AadhaarVerificationOutcome.verified) {
      updated = _patient.copyWith(
        isAadhaarVerified: true,
        isPendingApproval: false,
        aadhaarStatusLabel: 'Verified',
        referenceNumber: result.referenceNumber,
      );
    } else if (result.outcome == AadhaarVerificationOutcome.pendingApproval) {
      updated = _patient.copyWith(
        isAadhaarVerified: false,
        isPendingApproval: true,
        aadhaarStatusLabel: 'Pending for Approval',
        referenceNumber: result.referenceNumber,
      );
    }

    setState(() => _patient = updated);
    widget.onPatientUpdated?.call(updated);
  }

  Future<void> _onProceed() async {
    if (_selectedSpecialty == null || _selectedSpecialty!.isEmpty) {
      AppToast.show(
        context,
        message: 'Please select Speciality',
        type: AppToastType.error,
      );
      return;
    }

    // Requirement 4: Verify face with Aadhaar FaceRD app and continue if face matches
    final bool isFaceMatched = await showFaceRDVerificationSheet(
      context,
      patient: _patient,
      specialty: _selectedSpecialty!,
    );

    if (!mounted) return;

    if (isFaceMatched) {
      final now = DateTime.now();
      final session = now.hour < 12
          ? EsicMockData.sessions[0]
          : now.hour < 16
              ? EsicMockData.sessions[1]
              : EsicMockData.sessions[2];

      final rng = Random();
      final referenceNumber =
          '1112${(100000 + rng.nextInt(900000)).toString()}';
      final checkInNumber = (100000 + rng.nextInt(900000)).toString();

      final bookedAppointment = BookedAppointment(
        draft: AppointmentDraft(
          location: widget.location,
          ipNumber: widget.ipNumber,
          patient: widget.patient,
          specialty: _selectedSpecialty!,
          appointmentDate: now,
          session: session,
          selectedSlot: TimeSlot.fromDateTime(now),
        ),
        referenceNumber: referenceNumber,
        checkInNumber: checkInNumber,
        mobileNumber: '',
      );

      Navigator.of(context).pushReplacement(
        MaterialPageRoute(
          builder: (_) => BookingSuccessScreen(
            bookedAppointment: bookedAppointment,
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final isVerified = _patient.isAadhaarVerified;
    final isPending = _patient.isAadhaarPending || _patient.isPendingApproval;
    final statusBg = isVerified
        ? EsicColors.verifiedBg
        : isPending
            ? EsicColors.pendingBg
            : EsicColors.notVerifiedBg;
    final statusTextColor = isVerified
        ? EsicColors.verifiedText
        : isPending
            ? EsicColors.pendingText
            : EsicColors.notVerifiedText;

    return Scaffold(
      backgroundColor: EsicColors.scaffoldBg,
      appBar: const EsicAppBar(title: 'Appointment'),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(18, 12, 18, 24),
          child: Column(
            children: [
              // Selected Patient Context Strip (read-only)
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: EsicColors.cardBg,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: EsicColors.borderLight),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: EsicColors.primaryMaroonLight,
                        borderRadius: BorderRadius.circular(11),
                      ),
                      alignment: Alignment.center,
                      child: Text(
                        _patient.initials,
                        style: const TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w700,
                          color: EsicColors.primaryMaroon,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            _patient.name,
                            style: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                              color: EsicColors.textDark,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            _patient.relationship,
                            style: const TextStyle(
                              fontSize: 12,
                              color: EsicColors.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 150),
                      child: GestureDetector(
                        onTap: isVerified ? null : _openAadhaarVerification,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 9,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: statusBg,
                            borderRadius: BorderRadius.circular(16),
                          ),
                          child: Text(
                            _patient.aadhaarStatusLabel,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: statusTextColor,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),

              // Main Card with ONLY Specialty Dropdown (matching Screen 3)
              Container(
                width: double.infinity,
                padding: const EdgeInsets.fromLTRB(20, 22, 20, 24),
                decoration: BoxDecoration(
                  color: EsicColors.cardBg,
                  borderRadius: BorderRadius.circular(18),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.04),
                      blurRadius: 16,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Specialty',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        color: EsicColors.textDark,
                      ),
                    ),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<String>(
                      initialValue: _selectedSpecialty,
                      isExpanded: true,
                      menuMaxHeight: 340,
                      borderRadius: BorderRadius.circular(14),
                      dropdownColor: Colors.white,
                      elevation: 6,
                      icon: const Icon(
                        Icons.arrow_drop_down_rounded,
                        size: 28,
                        color: EsicColors.textSecondary,
                      ),
                      hint: const Text(
                        'Please select Speciality',
                        style: TextStyle(
                          fontSize: 14.5,
                          color: EsicColors.textMuted,
                          fontWeight: FontWeight.w400,
                        ),
                      ),
                      style: const TextStyle(
                        fontFamily: 'Montserrat',
                        fontSize: 14.5,
                        fontWeight: FontWeight.w500,
                        color: EsicColors.textDark,
                      ),
                      decoration: InputDecoration(
                        filled: true,
                        fillColor: const Color(0xFFF6F6F7),
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 15,
                        ),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide.none,
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide.none,
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: const BorderSide(
                            color: EsicColors.primaryMaroon,
                            width: 1.3,
                          ),
                        ),
                      ),
                      items: [
                        const DropdownMenuItem<String>(
                          value: null,
                          enabled: false,
                          child: Text(
                            'Please select Speciality',
                            style: TextStyle(
                              fontFamily: 'Montserrat',
                              fontSize: 14.5,
                              color: EsicColors.textSecondary,
                            ),
                          ),
                        ),
                        ...EsicMockData.specialties.map(
                          (specialty) => DropdownMenuItem<String>(
                            value: specialty,
                            child: Text(
                              specialty,
                              style: const TextStyle(
                                fontFamily: 'Montserrat',
                                fontSize: 14.5,
                                color: EsicColors.textDark,
                              ),
                            ),
                          ),
                        ),
                      ],
                      onChanged: (value) {
                        setState(() => _selectedSpecialty = value);
                      },
                    ),
                    const SizedBox(height: 16),

                    // Subtle info note about FaceRD step
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        color: EsicColors.primaryMaroonSoft,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Row(
                        children: [
                          Icon(
                            Icons.face_retouching_natural_rounded,
                            size: 18,
                            color: EsicColors.primaryMaroon,
                          ),
                          SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              'Aadhaar FaceRD verification will be triggered to confirm your appointment.',
                              style: TextStyle(
                                fontSize: 11.5,
                                height: 1.4,
                                color: EsicColors.textPrimary,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 24),

                    EsicPrimaryButton(
                      label: 'Proceed',
                      onPressed: _onProceed,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

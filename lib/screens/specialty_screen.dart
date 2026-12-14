import 'package:flutter/material.dart';
import '../aadhaar/models/aadhaar_models.dart';
import '../aadhaar/screens/aadhaar_verification_screen.dart';
import '../aadhaar/services/aadhaar_api_service.dart';
import '../data/mock_data.dart';
import '../models/appointment_models.dart';
import '../services/esic_api_service.dart';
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
  final EsicApiService? apiService;
  final AadhaarApiService? aadhaarApiService;
  final FaceRDService? faceRDService;
  final ValueChanged<PatientDependent>? onPatientUpdated;

  const SpecialtyScreen({
    super.key,
    required this.ipNumber,
    required this.location,
    required this.patient,
    this.apiService,
    this.aadhaarApiService,
    this.faceRDService,
    this.onPatientUpdated,
  });

  @override
  State<SpecialtyScreen> createState() => _SpecialtyScreenState();
}

class _SpecialtyScreenState extends State<SpecialtyScreen> {
  Specialisation? _selectedSpecialisation;
  final EsicApiService _fallbackApiService = EsicApiService();
  late PatientDependent _patient;
  bool _isBooking = false;

  EsicApiService get _apiService => widget.apiService ?? _fallbackApiService;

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
    if (_isBooking) return;
    final selected = _selectedSpecialisation;
    if (selected == null) {
      AppToast.show(
        context,
        message: 'Please select Speciality',
        type: AppToastType.error,
      );
      return;
    }

    // Verify face with Aadhaar FaceRD app and book appointment on match
    final bool isFaceMatched = await showFaceRDVerificationSheet(
      context,
      patient: _patient,
      specialty: selected.name,
    );

    if (!mounted || !isFaceMatched) return;

    setState(() => _isBooking = true);

    try {
      debugPrint(
        'Calling BookAppointment API for ${_patient.name} '
        '(SpecializeId=${selected.id}, Specialty=${selected.name})',
      );
      final bookedAppointment = await _apiService.bookAppointment(
        ipNumber: widget.ipNumber,
        patient: _patient,
        specialisation: selected,
        location: widget.location,
      );
      if (!mounted) return;

      debugPrint(
        'BookAppointment succeeded -> Redirecting to BookingSuccessScreen '
        '(Ref=${bookedAppointment.referenceNumber}, '
        'CheckInNo=${bookedAppointment.checkInNumber})',
      );
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(
          builder: (_) => BookingSuccessScreen(
            bookedAppointment: bookedAppointment,
          ),
        ),
      );
    } on EsicApiException catch (e) {
      debugPrint('BookAppointment UI EsicApiException: ${e.message}');
      if (!mounted) return;
      AppToast.show(
        context,
        message: 'Booking failed',
        subtitle: e.message,
        type: AppToastType.error,
        duration: const Duration(seconds: 4),
      );
    } catch (e, st) {
      debugPrint('BookAppointment UI Error: $e\n$st');
      if (!mounted) return;
      AppToast.show(
        context,
        message: 'Unable to book appointment',
        subtitle: e.toString(),
        type: AppToastType.error,
        duration: const Duration(seconds: 4),
      );
    } finally {
      if (mounted) {
        setState(() => _isBooking = false);
      }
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
              // Selected Patient Context Strip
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

              // Main Card with Specialty Dropdown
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
                    DropdownButtonFormField<Specialisation>(
                      initialValue: _selectedSpecialisation,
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
                        const DropdownMenuItem<Specialisation>(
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
                        ...EsicMockData.specialisations.map(
                          (specialisation) => DropdownMenuItem<Specialisation>(
                            value: specialisation,
                            child: Text(
                              specialisation.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontFamily: 'Montserrat',
                                fontSize: 14.5,
                                color: EsicColors.textDark,
                              ),
                            ),
                          ),
                        ),
                      ],
                      onChanged: _isBooking
                          ? null
                          : (value) {
                              setState(() => _selectedSpecialisation = value);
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
                      isLoading: _isBooking,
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

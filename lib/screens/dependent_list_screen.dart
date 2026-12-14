import 'package:flutter/material.dart';
import '../aadhaar/models/aadhaar_models.dart';
import '../aadhaar/screens/aadhaar_verification_screen.dart';
import '../aadhaar/services/aadhaar_api_service.dart';
import '../models/appointment_models.dart';
import '../services/facerd_service.dart';
import '../theme/app_theme.dart';
import '../widgets/esic_app_bar.dart';
import 'specialty_screen.dart';

class DependentListScreen extends StatelessWidget {
  final String ipNumber;
  final String location;
  final List<PatientDependent> dependents;
  final AadhaarApiService? aadhaarApiService;
  final FaceRDService? faceRDService;

  const DependentListScreen({
    super.key,
    required this.ipNumber,
    required this.location,
    required this.dependents,
    this.aadhaarApiService,
    this.faceRDService,
  });

  @override
  State<DependentListScreen> createState() => _DependentListScreenState();
}

class _DependentListScreenState extends State<DependentListScreen> {
  _AadhaarFilter _selectedFilter = _AadhaarFilter.all;
  late List<PatientDependent> _dependents;

  @override
  void initState() {
    super.initState();
    _dependents = List<PatientDependent>.from(widget.dependents);
  }

  List<PatientDependent> get _allDependents => _dependents;

  List<PatientDependent> get _filteredDependents {
    switch (_selectedFilter) {
      case _AadhaarFilter.all:
        return _allDependents;
      case _AadhaarFilter.verified:
        return _allDependents.where((p) => p.isAadhaarVerified).toList();
      case _AadhaarFilter.notVerified:
        return _allDependents.where((p) => !p.isAadhaarVerified).toList();
    }
  }

  int get _verifiedCount =>
      _allDependents.where((p) => p.isAadhaarVerified).length;

  int get _notVerifiedCount =>
      _allDependents.where((p) => !p.isAadhaarVerified).length;

  void _updatePatient(PatientDependent updated) {
    final idx = _dependents.indexWhere((p) => p.id == updated.id);
    if (idx != -1) {
      setState(() {
        _dependents[idx] = updated;
      });
    }
  }

  Future<void> _openAadhaarVerification(PatientDependent patient) async {
    final result = await Navigator.of(context).push<AadhaarVerificationResult>(
      MaterialPageRoute(
        builder: (_) => AadhaarVerificationScreen(
          ipNumber: widget.ipNumber,
          patient: patient,
          aadhaarApiService: widget.aadhaarApiService,
          faceRDService: widget.faceRDService,
        ),
      ),
    );

    if (!mounted || result == null) return;

    if (result.outcome == AadhaarVerificationOutcome.verified) {
      _updatePatient(
        patient.copyWith(
          isAadhaarVerified: true,
          isPendingApproval: false,
          aadhaarStatusLabel: 'Verified',
          referenceNumber: result.referenceNumber,
        ),
      );
    } else if (result.outcome == AadhaarVerificationOutcome.pendingApproval) {
      _updatePatient(
        patient.copyWith(
          isAadhaarVerified: false,
          isPendingApproval: true,
          aadhaarStatusLabel: 'Pending for Approval',
          referenceNumber: result.referenceNumber,
        ),
      );
    }
  }

  void _selectPatient(PatientDependent patient) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => SpecialtyScreen(
          ipNumber: ipNumber,
          location: location,
          patient: patient,
          aadhaarApiService: widget.aadhaarApiService,
          faceRDService: widget.faceRDService,
          onPatientUpdated: _updatePatient,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: EsicColors.scaffoldBg,
      appBar: const EsicAppBar(title: 'Choose Patient'),
      body: SafeArea(
        child: Column(
          children: [
            // Compact IP & Hospital context summary header
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 2, 14, 8),
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 9,
                ),
                decoration: BoxDecoration(
                  color: EsicColors.cardBg,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: EsicColors.borderLight),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: EsicColors.primaryMaroonLight,
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(
                                Icons.badge_outlined,
                                size: 13,
                                color: EsicColors.primaryMaroon,
                              ),
                              const SizedBox(width: 5),
                              Text(
                                'IP: $ipNumber',
                                style: const TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w700,
                                  color: EsicColors.primaryMaroon,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const Spacer(),
                        Text(
                          '${dependents.length} Members',
                          style: const TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                            color: EsicColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 5),
                    Row(
                      children: [
                        const Icon(
                          Icons.local_hospital_outlined,
                          size: 14,
                          color: EsicColors.textSecondary,
                        ),
                        const SizedBox(width: 5),
                        Expanded(
                          child: Text(
                            location,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w500,
                              color: EsicColors.textPrimary,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),

            // Dependent Cards List
            Expanded(
              child: ListView.separated(
                padding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
                itemCount: dependents.length,
                separatorBuilder: (_, _) => const SizedBox(height: 8),
                itemBuilder: (context, index) {
                  final patient = dependents[index];
                  return _DependentPatientCard(
                    patient: patient,
                    onTap: () => _selectPatient(context, patient),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DependentPatientCard extends StatelessWidget {
  final PatientDependent patient;
  final VoidCallback onTap;
  final VoidCallback? onAadhaarStatusTap;

  const _DependentPatientCard({
    required this.patient,
    required this.onTap,
    this.onAadhaarStatusTap,
  });

  @override
  Widget build(BuildContext context) {
    final isVerified = patient.isAadhaarVerified;
    final isPending = patient.isAadhaarPending;
    final statusBg = isVerified
        ? EsicColors.verifiedBg
        : isPending
            ? EsicColors.pendingBg
            : EsicColors.notVerifiedBg;
    final statusBorder = isVerified
        ? EsicColors.verifiedBorder
        : isPending
            ? EsicColors.pendingBorder
            : EsicColors.notVerifiedBorder;
    final statusTextColor = isVerified
        ? EsicColors.verifiedText
        : isPending
            ? EsicColors.pendingText
            : EsicColors.notVerifiedText;
    final statusIcon = isVerified
        ? Icons.verified_rounded
        : isPending
            ? Icons.schedule_rounded
            : Icons.gpp_maybe_rounded;

    return Material(
      color: EsicColors.cardBg,
      borderRadius: BorderRadius.circular(13),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(13),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(13),
            border: Border.all(color: const Color(0xFFECECEE)),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.025),
                blurRadius: 8,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Compact Patient Name Header Row
              Row(
                children: [
                  Container(
                    width: 32,
                    height: 32,
                    decoration: BoxDecoration(
                      color: EsicColors.primaryMaroonLight,
                      borderRadius: BorderRadius.circular(9),
                    ),
                    alignment: Alignment.center,
                    child: Text(
                      patient.initials,
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: EsicColors.primaryMaroon,
                      ),
                    ),
                  ),
                  const SizedBox(width: 9),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          patient.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: EsicColors.textDark,
                            height: 1.2,
                          ),
                        ),
                        if (patient.ageGender.isNotEmpty) ...[
                          const SizedBox(height: 1),
                          Text(
                            patient.ageGender,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 11,
                              color: EsicColors.textSecondary,
                              height: 1.2,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 7),

              // Compact Relationship & UHID Grid
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    flex: 5,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Relationship',
                          style: TextStyle(
                            fontSize: 10.5,
                            color: EsicColors.textSecondary,
                            height: 1.2,
                          ),
                        ),
                        const SizedBox(height: 1),
                        Text(
                          patient.relationship,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                            color: EsicColors.textDark,
                            height: 1.25,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    flex: 6,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'UHID',
                          style: TextStyle(
                            fontSize: 10.5,
                            color: EsicColors.textSecondary,
                            height: 1.2,
                          ),
                        ),
                        const SizedBox(height: 1),
                        Text(
                          patient.uhid.isEmpty ? 'Not Assigned' : patient.uhid,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                            height: 1.25,
                            color: patient.uhid.isEmpty
                                ? EsicColors.textMuted
                                : EsicColors.textDark,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),

              const Padding(
                padding: EdgeInsets.symmetric(vertical: 6),
                child: Divider(height: 1, color: Color(0xFFF0F0F2)),
              ),

              // Single-row Aadhaar Status Badge + Arrow Icon
              Row(
                children: [
                  Expanded(
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: statusBg,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: statusBorder),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              statusIcon,
                              size: 13,
                              color: statusTextColor,
                            ),
                            const SizedBox(width: 4),
                            Flexible(
                              child: Text(
                                patient.aadhaarStatusLabel,
                                overflow: TextOverflow.ellipsis,
                                maxLines: 1,
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                  color: statusTextColor,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    width: 26,
                    height: 26,
                    decoration: BoxDecoration(
                      color: EsicColors.primaryMaroonLight,
                      borderRadius: BorderRadius.circular(13),
                    ),
                    alignment: Alignment.center,
                    child: const Icon(
                      Icons.arrow_forward_ios_rounded,
                      size: 11,
                      color: EsicColors.primaryMaroon,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

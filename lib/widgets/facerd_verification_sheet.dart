import 'package:flutter/material.dart';
import '../models/appointment_models.dart';
import '../services/facerd_service.dart';
import '../theme/app_theme.dart';
import 'esic_primary_button.dart';

enum _FaceAuthState { idle, checking, scanning, matched, failed, notInstalled }

/// Displays Aadhaar FaceRD verification workflow.
/// Launches the real UIDAI Aadhaar FaceRD app when installed on the device,
/// and provides interactive Demo Match / Mismatch controls for UI testing.
Future<bool> showFaceRDVerificationSheet(
  BuildContext context, {
  required PatientDependent patient,
  required String specialty,
}) async {
  final result = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    isDismissible: false,
    enableDrag: false,
    backgroundColor: Colors.transparent,
    builder: (context) => _FaceRDVerificationSheet(
      patient: patient,
      specialty: specialty,
    ),
  );
  return result ?? false;
}

class _FaceRDVerificationSheet extends StatefulWidget {
  final PatientDependent patient;
  final String specialty;

  const _FaceRDVerificationSheet({
    required this.patient,
    required this.specialty,
  });

  @override
  State<_FaceRDVerificationSheet> createState() =>
      _FaceRDVerificationSheetState();
}

class _FaceRDVerificationSheetState extends State<_FaceRDVerificationSheet> {
  final FaceRDService _faceRDService = FaceRDService();
  _FaceAuthState _state = _FaceAuthState.idle;
  String _statusMessage =
      'Authenticate patient face using UIDAI Aadhaar FaceRD app to proceed to slot booking.';

  Future<void> _launchRealFaceRD() async {
    setState(() {
      _state = _FaceAuthState.checking;
      _statusMessage = 'Checking Aadhaar FaceRD installation...';
    });

    final installed = await _faceRDService.isInstalled();
    if (!mounted) return;

    if (!installed) {
      setState(() {
        _state = _FaceAuthState.notInstalled;
        _statusMessage =
            'Aadhaar FaceRD app (in.gov.uidai.facerd) is not installed on this device. You can install it or use Demo Simulation below to preview the UI flow.';
      });
      return;
    }

    setState(() {
      _state = _FaceAuthState.scanning;
      _statusMessage = 'Launching Aadhaar FaceRD app for face capture...';
    });

    final result = await _faceRDService.verifyWithFaceRDApp();
    if (!mounted) return;

    if (result.matched) {
      await _handleMatched(result.message);
    } else {
      setState(() {
        _state = _FaceAuthState.failed;
        _statusMessage = result.message;
      });
    }
  }

  Future<void> _simulateDemoVerification({required bool shouldMatch}) async {
    setState(() {
      _state = _FaceAuthState.scanning;
      _statusMessage = 'Capturing & matching face via Aadhaar FaceRD (Demo)...';
    });

    await Future<void>.delayed(const Duration(milliseconds: 1100));
    if (!mounted) return;

    if (shouldMatch) {
      await _handleMatched(
        'Face matched successfully! Booking your appointment...',
      );
    } else {
      setState(() {
        _state = _FaceAuthState.failed;
        _statusMessage =
            'Face verification failed — captured face did not match Aadhaar record. Please retry.';
      });
    }
  }

  Future<void> _handleMatched(String message) async {
    setState(() {
      _state = _FaceAuthState.matched;
      _statusMessage = message;
    });

    await Future<void>.delayed(const Duration(milliseconds: 800));
    if (!mounted) return;
    Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final isBusy =
        _state == _FaceAuthState.checking || _state == _FaceAuthState.scanning;
    final isMatched = _state == _FaceAuthState.matched;
    final isFailed = _state == _FaceAuthState.failed;
    final isNotInstalled = _state == _FaceAuthState.notInstalled;

    Color iconBg = EsicColors.primaryMaroonLight;
    Color iconColor = EsicColors.primaryMaroon;
    IconData iconData = Icons.face_retouching_natural_rounded;

    if (isMatched) {
      iconBg = EsicColors.verifiedBg;
      iconColor = EsicColors.verifiedText;
      iconData = Icons.verified_user_rounded;
    } else if (isFailed) {
      iconBg = EsicColors.notVerifiedBg;
      iconColor = EsicColors.notVerifiedText;
      iconData = Icons.gpp_bad_rounded;
    } else if (isNotInstalled) {
      iconBg = const Color(0xFFFFF4E5);
      iconColor = const Color(0xFFD97706);
      iconData = Icons.phonelink_setup_rounded;
    }

    return Container(
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      padding: EdgeInsets.fromLTRB(
        22,
        14,
        22,
        MediaQuery.of(context).padding.bottom + 22,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 40,
            height: 4,
            decoration: BoxDecoration(
              color: const Color(0xFFDCDCDC),
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          const SizedBox(height: 18),
          AnimatedContainer(
            duration: const Duration(milliseconds: 250),
            width: 74,
            height: 74,
            decoration: BoxDecoration(
              color: iconBg,
              shape: BoxShape.circle,
            ),
            child: isBusy
                ? const Padding(
                    padding: EdgeInsets.all(20),
                    child: CircularProgressIndicator(
                      strokeWidth: 3,
                      color: EsicColors.primaryMaroon,
                    ),
                  )
                : Icon(iconData, color: iconColor, size: 38),
          ),
          const SizedBox(height: 16),
          Text(
            isMatched
                ? 'Face Verified!'
                : isFailed
                    ? 'Face Verification Failed'
                    : 'Aadhaar FaceRD Verification',
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w700,
              color: EsicColors.textDark,
            ),
          ),
          const SizedBox(height: 8),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: EsicColors.scaffoldBg,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: EsicColors.borderLight),
            ),
            child: Column(
              children: [
                Text(
                  widget.patient.name,
                  style: const TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                    color: EsicColors.textDark,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  '${widget.patient.relationship}  •  ${widget.specialty}',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 12,
                    color: EsicColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Text(
            _statusMessage,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 12.5,
              height: 1.45,
              color: isFailed
                  ? EsicColors.notVerifiedText
                  : isMatched
                      ? EsicColors.verifiedText
                      : EsicColors.textSecondary,
              fontWeight: isFailed || isMatched
                  ? FontWeight.w500
                  : FontWeight.w400,
            ),
          ),
          const SizedBox(height: 20),
          if (!isMatched) ...[
            EsicPrimaryButton(
              label: isFailed ? 'Retry with FaceRD App' : 'Verify with FaceRD App',
              icon: Icons.face_unlock_outlined,
              isLoading: isBusy,
              onPressed: _launchRealFaceRD,
            ),
            const SizedBox(height: 12),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: EsicColors.primaryMaroonSoft,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: EsicColors.primaryMaroonLight,
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Row(
                    children: [
                      Icon(
                        Icons.science_outlined,
                        size: 15,
                        color: EsicColors.primaryMaroon,
                      ),
                      SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          'UI Demo Controls (No API Yet)',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                            color: EsicColors.primaryMaroon,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: isBusy
                              ? null
                              : () =>
                                  _simulateDemoVerification(shouldMatch: true),
                          icon: const Icon(
                            Icons.check_circle_outline_rounded,
                            size: 16,
                          ),
                          label: const Text('Face Match'),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: EsicColors.verifiedText,
                            backgroundColor: EsicColors.verifiedBg,
                            side: const BorderSide(
                              color: EsicColors.verifiedBorder,
                            ),
                            padding: const EdgeInsets.symmetric(vertical: 10),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                            textStyle: const TextStyle(
                              fontFamily: 'Montserrat',
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: isBusy
                              ? null
                              : () =>
                                  _simulateDemoVerification(shouldMatch: false),
                          icon: const Icon(
                            Icons.cancel_outlined,
                            size: 16,
                          ),
                          label: const Text('Mismatch'),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: EsicColors.notVerifiedText,
                            backgroundColor: EsicColors.notVerifiedBg,
                            side: const BorderSide(
                              color: EsicColors.notVerifiedBorder,
                            ),
                            padding: const EdgeInsets.symmetric(vertical: 10),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                            textStyle: const TextStyle(
                              fontFamily: 'Montserrat',
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            TextButton(
              onPressed: isBusy ? null : () => Navigator.of(context).pop(false),
              style: TextButton.styleFrom(
                foregroundColor: EsicColors.textSecondary,
              ),
              child: const Text(
                'Cancel',
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

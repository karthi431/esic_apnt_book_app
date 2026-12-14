import 'dart:async';
import 'package:flutter/material.dart';
import '../models/appointment_models.dart';
import '../theme/app_theme.dart';
import 'appointments_screen.dart';

/// Booking confirmation screen displayed immediately after FaceRD verification.
/// Auto-redirects to [AppointmentsScreen] after 2 seconds.
class BookingSuccessScreen extends StatefulWidget {
  final BookedAppointment bookedAppointment;
  final Duration redirectDelay;

  const BookingSuccessScreen({
    super.key,
    required this.bookedAppointment,
    this.redirectDelay = const Duration(seconds: 2),
  });

  @override
  State<BookingSuccessScreen> createState() => _BookingSuccessScreenState();
}

class _BookingSuccessScreenState extends State<BookingSuccessScreen> {
  Timer? _redirectTimer;

  @override
  void initState() {
    super.initState();
    _redirectTimer = Timer(widget.redirectDelay, _redirectToAppointments);
  }

  @override
  void dispose() {
    _redirectTimer?.cancel();
    super.dispose();
  }

  void _redirectToAppointments() {
    if (!mounted) return;
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(
        builder: (_) => AppointmentsScreen(
          bookedAppointment: widget.bookedAppointment,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final draft = widget.bookedAppointment.draft;
    final dateStr = formatEsicDateWithWeekday(draft.appointmentDate);
    final timeStr = draft.selectedSlot.displayLabel;
    final checkInNo = widget.bookedAppointment.checkInNumber;

    return PopScope(
      canPop: false,
      child: Scaffold(
        backgroundColor: const Color(0xFFD9D9DD),
        body: SafeArea(
          child: Center(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.fromLTRB(24, 36, 24, 36),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(22),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.10),
                      blurRadius: 24,
                      offset: const Offset(0, 10),
                    ),
                  ],
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // Green check icon with soft outer ring (matching reference design)
                    Container(
                      width: 96,
                      height: 96,
                      decoration: const BoxDecoration(
                        color: Color(0xFFD9F7E4),
                        shape: BoxShape.circle,
                      ),
                      alignment: Alignment.center,
                      child: Container(
                        width: 68,
                        height: 68,
                        decoration: const BoxDecoration(
                          color: Color(0xFF00C853),
                          shape: BoxShape.circle,
                        ),
                        alignment: Alignment.center,
                        child: Container(
                          width: 26,
                          height: 26,
                          decoration: const BoxDecoration(
                            color: Colors.white,
                            shape: BoxShape.circle,
                          ),
                          alignment: Alignment.center,
                          child: const Icon(
                            Icons.check_rounded,
                            color: Color(0xFF00C853),
                            size: 18,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 26),

                    // Title
                    const Text(
                      'Booking Successful',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w700,
                        color: EsicColors.textDark,
                        letterSpacing: -0.2,
                      ),
                    ),
                    const SizedBox(height: 12),

                    // Subtitle
                    const Text(
                      'Your appointment booking completed.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w400,
                        color: EsicColors.textSecondary,
                        height: 1.4,
                      ),
                    ),
                    const SizedBox(height: 20),

                    // Appointment Date & Time
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 14,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF6F7F9),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: EsicColors.borderLight),
                      ),
                      child: Column(
                        children: [
                          const Text(
                            'Appointment Date & Time',
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w500,
                              color: EsicColors.textSecondary,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              const Icon(
                                Icons.calendar_today_outlined,
                                size: 14,
                                color: EsicColors.primaryMaroon,
                              ),
                              const SizedBox(width: 6),
                              Flexible(
                                child: Text(
                                  dateStr,
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w600,
                                    color: EsicColors.textDark,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 4),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              const Icon(
                                Icons.access_time_rounded,
                                size: 15,
                                color: EsicColors.primaryMaroon,
                              ),
                              const SizedBox(width: 6),
                              Text(
                                timeStr,
                                style: const TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w700,
                                  color: EsicColors.primaryMaroon,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    if (checkInNo.isNotEmpty) ...[
                      const SizedBox(height: 12),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: EsicColors.primaryMaroonLight,
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Text(
                              'Check-in No.: ',
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w500,
                                color: EsicColors.primaryMaroon,
                              ),
                            ),
                            Text(
                              checkInNo,
                              style: const TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w700,
                                color: EsicColors.primaryMaroon,
                                letterSpacing: 0.4,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../models/appointment_models.dart';
import '../services/appointment_actions_service.dart';
import '../theme/app_theme.dart';
import '../widgets/app_toast.dart';
import '../widgets/esic_app_bar.dart';

class AppointmentsScreen extends StatefulWidget {
  final BookedAppointment bookedAppointment;

  const AppointmentsScreen({
    super.key,
    required this.bookedAppointment,
  });

  @override
  State<AppointmentsScreen> createState() => _AppointmentsScreenState();
}

class _AppointmentsScreenState extends State<AppointmentsScreen> {
  late BookedAppointment _appointment;

  @override
  void initState() {
    super.initState();
    _appointment = widget.bookedAppointment;
  }

  void _navigateToChoosePatient() {
    Navigator.of(context).popUntil((route) {
      return route.isFirst || route.settings.name == 'dependent_list';
    });
  }

  Future<void> _handleCancel() async {
    final confirm = await showModalBottomSheet<bool>(
      context: context,
      backgroundColor: Colors.transparent,
      barrierColor: Colors.black.withValues(alpha: 0.48),
      builder: (sheetContext) {
        return Container(
          decoration: const BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
          ),
          padding: EdgeInsets.fromLTRB(
            24,
            32,
            24,
            MediaQuery.of(sheetContext).padding.bottom + 24,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'Are you sure, You want to Cancel your\nAppointment?',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 16,
                  height: 1.45,
                  fontWeight: FontWeight.w500,
                  color: EsicColors.textDark,
                ),
              ),
              const SizedBox(height: 28),
              Row(
                children: [
                  Expanded(
                    child: SizedBox(
                      height: 46,
                      child: TextButton(
                        onPressed: () => Navigator.of(sheetContext).pop(false),
                        child: const Text(
                          'No',
                          style: TextStyle(
                            fontFamily: 'Montserrat',
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                            color: EsicColors.primaryMaroon,
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: SizedBox(
                      height: 46,
                      child: ElevatedButton(
                        onPressed: () => Navigator.of(sheetContext).pop(true),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: EsicColors.primaryMaroon,
                          foregroundColor: Colors.white,
                          elevation: 0,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(24),
                          ),
                        ),
                        child: const Text(
                          'Yes',
                          style: TextStyle(
                            fontFamily: 'Montserrat',
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );

    if (confirm == true && mounted) {
      setState(() {
        _appointment = _appointment.copyWith(status: 'Cancelled');
      });
      AppToast.show(
        context,
        message: 'Appointment Cancelled',
        subtitle: 'Ref: ${_appointment.referenceNumber}',
        type: AppToastType.info,
      );
    }
  }

  Future<void> _handleShare() async {
    final shareText = AppointmentActionsService.buildShareText(_appointment);

    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      barrierColor: Colors.black.withValues(alpha: 0.45),
      builder: (sheetContext) {
        return Container(
          decoration: const BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
          ),
          padding: EdgeInsets.fromLTRB(
            20,
            14,
            20,
            MediaQuery.of(sheetContext).padding.bottom + 20,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: const Color(0xFFD9D9DD),
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  const Text(
                    'Share Appointment',
                    style: TextStyle(
                      fontSize: 16.5,
                      fontWeight: FontWeight.w700,
                      color: EsicColors.textDark,
                    ),
                  ),
                  const Spacer(),
                  IconButton(
                    icon: const Icon(
                      Icons.close_rounded,
                      color: EsicColors.textSecondary,
                      size: 22,
                    ),
                    onPressed: () => Navigator.of(sheetContext).pop(),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              // Primary WhatsApp Share Option
              _ShareOptionTile(
                icon: Icons.chat_rounded,
                iconBg: const Color(0xFF25D366),
                title: 'WhatsApp',
                subtitle: 'Share appointment details via WhatsApp',
                onTap: () async {
                  Navigator.of(sheetContext).pop();
                  final result = await AppointmentActionsService.shareOnWhatsApp(
                    _appointment,
                  );
                  if (!mounted) return;
                  AppToast.show(
                    context,
                    message: result.message,
                    type: result.success
                        ? AppToastType.success
                        : AppToastType.info,
                  );
                },
              ),
              const SizedBox(height: 10),
              // Other Apps (System Share Sheet)
              _ShareOptionTile(
                icon: Icons.ios_share_rounded,
                iconBg: EsicColors.primaryMaroon,
                title: 'More Apps',
                subtitle: 'Share via SMS, Mail, or other apps',
                onTap: () async {
                  Navigator.of(sheetContext).pop();
                  final result = await AppointmentActionsService.shareViaSystem(
                    _appointment,
                  );
                  if (!mounted) return;
                  if (!result.success) {
                    AppToast.show(
                      context,
                      message: result.message,
                      type: AppToastType.info,
                    );
                  }
                },
              ),
              const SizedBox(height: 10),
              // Copy Details
              _ShareOptionTile(
                icon: Icons.copy_rounded,
                iconBg: const Color(0xFF4B5563),
                title: 'Copy Details',
                subtitle: 'Copy booking summary to clipboard',
                onTap: () async {
                  Navigator.of(sheetContext).pop();
                  await Clipboard.setData(ClipboardData(text: shareText));
                  if (!mounted) return;
                  AppToast.show(
                    context,
                    message: 'Appointment details copied',
                    type: AppToastType.success,
                  );
                },
              ),
            ],
          ),
        );
      },
    );
  }

  Future<void> _handlePrint() async {
    final result = await AppointmentActionsService.printAppointment(
      _appointment,
    );
    if (!mounted) return;
    if (!result.success) {
      AppToast.show(
        context,
        message: 'Print Preview',
        subtitle: result.message,
        type: AppToastType.info,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) {
          _navigateToChoosePatient();
        }
      },
      child: Scaffold(
        backgroundColor: EsicColors.scaffoldBg,
        appBar: EsicAppBar(
          title: 'Appointments',
          onBack: _navigateToChoosePatient,
        ),
        body: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
            child: _AppointmentCard(
              appointment: _appointment,
              onCancel: _handleCancel,
              onShare: _handleShare,
              onPrint: _handlePrint,
            ),
          ),
        ),
      ),
    );
  }
}

class _ShareOptionTile extends StatelessWidget {
  final IconData icon;
  final Color iconBg;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  const _ShareOptionTile({
    required this.icon,
    required this.iconBg,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: const Color(0xFFF7F7F9),
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: iconBg,
                  borderRadius: BorderRadius.circular(12),
                ),
                alignment: Alignment.center,
                child: Icon(icon, color: Colors.white, size: 22),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w600,
                        color: EsicColors.textDark,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: const TextStyle(
                        fontSize: 12,
                        color: EsicColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              const Icon(
                Icons.arrow_forward_ios_rounded,
                size: 14,
                color: EsicColors.textMuted,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _AppointmentCard extends StatelessWidget {
  final BookedAppointment appointment;
  final VoidCallback onCancel;
  final VoidCallback onShare;
  final VoidCallback onPrint;

  const _AppointmentCard({
    required this.appointment,
    required this.onCancel,
    required this.onShare,
    required this.onPrint,
  });

  Color get _badgeBg {
    switch (appointment.status) {
      case 'Booked':
        return const Color(0xFFCEF9B3);
      case 'Cancelled':
        return const Color(0xFFFFADAD);
      default:
        return const Color(0xFFE0F2FE);
    }
  }

  Color get _badgeText {
    switch (appointment.status) {
      case 'Booked':
        return const Color(0xFF307208);
      case 'Cancelled':
        return const Color(0xFF7A0000);
      default:
        return const Color(0xFF0369A1);
    }
  }

  @override
  Widget build(BuildContext context) {
    final draft = appointment.draft;
    final isBooked = appointment.status == 'Booked';

    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: EsicColors.primaryMaroon,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: EsicColors.primaryMaroon.withValues(alpha: 0.22),
            blurRadius: 14,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Stack(
        children: [
          // Top-right "Booked" Status Ribbon
          Positioned(
            top: 0,
            right: 20,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
              decoration: BoxDecoration(
                color: _badgeBg,
                borderRadius: const BorderRadius.vertical(
                  bottom: Radius.circular(10),
                ),
              ),
              child: Text(
                appointment.status,
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: _badgeText,
                ),
              ),
            ),
          ),

          // Main Card Content
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 26, 18, 22),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Avatar + Patient Name & Specialty
                Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Container(
                      width: 50,
                      height: 50,
                      decoration: const BoxDecoration(
                        color: Colors.white,
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.person_rounded,
                        color: EsicColors.primaryMaroon,
                        size: 32,
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.only(right: 68),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              draft.patient.name.toUpperCase(),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w600,
                                color: Colors.white,
                                letterSpacing: 0.2,
                              ),
                            ),
                            const SizedBox(height: 5),
                            Text(
                              draft.specialty,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 14.5,
                                fontWeight: FontWeight.w400,
                                color: Colors.white.withValues(alpha: 0.88),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),

                // Date & Time Row
                Padding(
                  padding: const EdgeInsets.only(left: 64),
                  child: Wrap(
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 6,
                    runSpacing: 4,
                    children: [
                      const Icon(
                        Icons.calendar_today_outlined,
                        size: 15,
                        color: Colors.white,
                      ),
                      Text(
                        formatEsicDateWithWeekday(draft.appointmentDate),
                        style: const TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w400,
                          color: Colors.white,
                        ),
                      ),
                      Text(
                        '|',
                        style: TextStyle(
                          fontSize: 12.5,
                          color: Colors.white.withValues(alpha: 0.75),
                        ),
                      ),
                      const Icon(
                        Icons.access_time_rounded,
                        size: 15,
                        color: Colors.white,
                      ),
                      Text(
                        draft.selectedSlot.displayLabel,
                        style: const TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w500,
                          color: Colors.white,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 18),

                // Reference Number | Check-in No. Row
                Padding(
                  padding: const EdgeInsets.only(left: 64),
                  child: IntrinsicHeight(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Expanded(
                          flex: 5,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Reference Number',
                                style: TextStyle(
                                  fontSize: 11.5,
                                  color: Colors.white.withValues(alpha: 0.78),
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                appointment.referenceNumber,
                                style: const TextStyle(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w600,
                                  color: Colors.white,
                                  letterSpacing: 0.3,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Container(
                          width: 1,
                          margin: const EdgeInsets.symmetric(horizontal: 12),
                          color: Colors.white.withValues(alpha: 0.5),
                        ),
                        Expanded(
                          flex: 6,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Check-in No.',
                                style: TextStyle(
                                  fontSize: 11.5,
                                  color: Colors.white.withValues(alpha: 0.78),
                                ),
                              ),
                              const SizedBox(height: 5),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                  vertical: 5,
                                ),
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  borderRadius: BorderRadius.circular(18),
                                ),
                                child: Text(
                                  appointment.checkInNumber.isNotEmpty
                                      ? appointment.checkInNumber
                                      : 'Pending',
                                  style: const TextStyle(
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w700,
                                    color: EsicColors.primaryMaroon,
                                    letterSpacing: 0.6,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

                const SizedBox(height: 24),

                // Share & Print Action Buttons
                Row(
                  children: [
                    Expanded(
                      child: SizedBox(
                        height: 42,
                        child: ElevatedButton.icon(
                          onPressed: onShare,
                          icon: const Icon(Icons.share_rounded, size: 17),
                          label: const Text(
                            'Share',
                            style: TextStyle(
                              fontFamily: 'Montserrat',
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.white,
                            foregroundColor: EsicColors.primaryMaroon,
                            elevation: 0,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(22),
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: SizedBox(
                        height: 42,
                        child: ElevatedButton.icon(
                          onPressed: onPrint,
                          icon: const Icon(Icons.print_rounded, size: 17),
                          label: const Text(
                            'Print',
                            style: TextStyle(
                              fontFamily: 'Montserrat',
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.white,
                            foregroundColor: EsicColors.primaryMaroon,
                            elevation: 0,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(22),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),

                // Cancel Button (when Booked)
                if (isBooked) ...[
                  const SizedBox(height: 12),
                  SizedBox(
                    width: double.infinity,
                    height: 40,
                    child: OutlinedButton(
                      onPressed: onCancel,
                      style: OutlinedButton.styleFrom(
                        foregroundColor: Colors.white,
                        side: const BorderSide(
                          color: Colors.white,
                          width: 1.2,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(22),
                        ),
                      ),
                      child: const Text(
                        'Cancel',
                        style: TextStyle(
                          fontFamily: 'Montserrat',
                          fontSize: 14,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

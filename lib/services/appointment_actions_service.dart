import 'package:flutter/services.dart';
import '../models/appointment_models.dart';

class AppointmentActionResult {
  final bool success;
  final String message;

  const AppointmentActionResult({
    required this.success,
    required this.message,
  });
}

/// Bridges Flutter to native WhatsApp sharing, system share sheet, and
/// OS-level printing (AirPrint on iOS / PrintManager on Android).
class AppointmentActionsService {
  static const MethodChannel _channel = MethodChannel(
    'com.cms.esic/appointment_actions',
  );

  static String buildShareText(BookedAppointment appointment) {
    final draft = appointment.draft;
    final dateStr = formatEsicDateWithWeekday(draft.appointmentDate);
    final timeStr = draft.selectedSlot.displayLabel;

    return [
      'ESIC Hospital Appointment Confirmation',
      '--------------------------------',
      'Patient: ${draft.patient.name}',
      'IP Number: ${draft.ipNumber}',
      if (draft.patient.uhid.isNotEmpty) 'UHID: ${draft.patient.uhid}',
      'Specialty: ${draft.specialty}',
      'Hospital: ${draft.location}',
      'Date & Time: $dateStr | $timeStr',
      'Reference No.: ${appointment.referenceNumber}',
      'Check-in No.: ${appointment.checkInNumber}',
      'Status: ${appointment.status}',
    ].join('\n');
  }

  static String buildPrintableHtml(BookedAppointment appointment) {
    final draft = appointment.draft;
    final dateStr = formatEsicDateWithWeekday(draft.appointmentDate);
    final timeStr = draft.selectedSlot.displayLabel;
    final esc = _escapeHtml;

    return '''
<!DOCTYPE html>
<html>
<head>
<meta charset="utf-8" />
<style>
  body { font-family: -apple-system, Helvetica, Arial, sans-serif; color: #222; padding: 28px; }
  .header { border-bottom: 2px solid #80091B; padding-bottom: 12px; margin-bottom: 20px; }
  .title { color: #80091B; font-size: 20px; font-weight: 700; margin: 0; }
  .subtitle { color: #555; font-size: 13px; margin-top: 4px; }
  .badge { display: inline-block; background: #CEF9B3; color: #307208; font-weight: 700; padding: 4px 12px; border-radius: 12px; font-size: 12px; margin-top: 8px; }
  table { width: 100%; border-collapse: collapse; margin-top: 12px; }
  td { padding: 10px 8px; border-bottom: 1px solid #E5E5E5; font-size: 14px; }
  td.label { color: #666; width: 40%; }
  td.value { font-weight: 600; color: #111; }
  .checkin { font-size: 18px; color: #80091B; font-weight: 700; letter-spacing: 1px; }
  .footer { margin-top: 28px; font-size: 12px; color: #777; text-align: center; }
</style>
</head>
<body>
  <div class="header">
    <p class="title">ESIC Hospital Appointment Slip</p>
    <p class="subtitle">${esc(draft.location)}</p>
    <span class="badge">${esc(appointment.status)}</span>
  </div>
  <table>
    <tr><td class="label">Patient Name</td><td class="value">${esc(draft.patient.name.toUpperCase())}</td></tr>
    <tr><td class="label">IP Number</td><td class="value">${esc(draft.ipNumber)}</td></tr>
    ${draft.patient.uhid.isNotEmpty ? '<tr><td class="label">UHID</td><td class="value">${esc(draft.patient.uhid)}</td></tr>' : ''}
    <tr><td class="label">Specialty</td><td class="value">${esc(draft.specialty)}</td></tr>
    <tr><td class="label">Appointment Date</td><td class="value">${esc(dateStr)}</td></tr>
    <tr><td class="label">Appointment Time</td><td class="value">${esc(timeStr)}</td></tr>
    <tr><td class="label">Reference Number</td><td class="value">${esc(appointment.referenceNumber)}</td></tr>
    <tr><td class="label">Check-in No.</td><td class="value checkin">${esc(appointment.checkInNumber)}</td></tr>
  </table>
  <p class="footer">Please present this appointment slip at the ESIC Hospital registration desk.</p>
</body>
</html>
''';
  }

  static String _escapeHtml(String value) {
    return value
        .replaceAll('&', '&amp;')
        .replaceAll('<', '&lt;')
        .replaceAll('>', '&gt;')
        .replaceAll('"', '&quot;')
        .replaceAll("'", '&#39;');
  }

  static Future<AppointmentActionResult> shareOnWhatsApp(
    BookedAppointment appointment,
  ) async {
    final text = buildShareText(appointment);
    try {
      final opened = await _channel.invokeMethod<bool>('shareWhatsApp', {
        'text': text,
      });
      if (opened == true) {
        return const AppointmentActionResult(
          success: true,
          message: 'Opening WhatsApp...',
        );
      }
      await Clipboard.setData(ClipboardData(text: text));
      return const AppointmentActionResult(
        success: false,
        message: 'WhatsApp not installed. Appointment details copied to clipboard.',
      );
    } on MissingPluginException {
      await Clipboard.setData(ClipboardData(text: text));
      return const AppointmentActionResult(
        success: false,
        message: 'WhatsApp not available here. Details copied to clipboard.',
      );
    } on PlatformException catch (e) {
      await Clipboard.setData(ClipboardData(text: text));
      return AppointmentActionResult(
        success: false,
        message: e.message ?? 'Unable to open WhatsApp. Details copied to clipboard.',
      );
    }
  }

  static Future<AppointmentActionResult> shareViaSystem(
    BookedAppointment appointment,
  ) async {
    final text = buildShareText(appointment);
    try {
      await _channel.invokeMethod<bool>('shareText', {'text': text});
      return const AppointmentActionResult(
        success: true,
        message: 'Share sheet opened',
      );
    } catch (_) {
      await Clipboard.setData(ClipboardData(text: text));
      return const AppointmentActionResult(
        success: true,
        message: 'Appointment details copied to clipboard.',
      );
    }
  }

  static Future<AppointmentActionResult> printAppointment(
    BookedAppointment appointment,
  ) async {
    final html = buildPrintableHtml(appointment);
    final jobName = 'ESIC_Appointment_${appointment.referenceNumber}';
    try {
      final ok = await _channel.invokeMethod<bool>('printAppointment', {
        'html': html,
        'jobName': jobName,
      });
      if (ok == true) {
        return const AppointmentActionResult(
          success: true,
          message: 'Print dialog opened',
        );
      }
      return const AppointmentActionResult(
        success: false,
        message: 'Unable to open print dialog on this device.',
      );
    } on MissingPluginException {
      return const AppointmentActionResult(
        success: false,
        message: 'Printing is not supported on this platform.',
      );
    } on PlatformException catch (e) {
      return AppointmentActionResult(
        success: false,
        message: e.message ?? 'Failed to start print job.',
      );
    }
  }
}

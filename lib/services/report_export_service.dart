import 'dart:io';
import 'package:csv/csv.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import '../database/database_helper.dart';
import '../models/medicine.dart';

class ReportExportService {
  static int _daysForTimeframe(String timeframe) {
    switch (timeframe.toLowerCase()) {
      case 'daily':
        return 1;
      case 'weekly':
        return 7;
      case 'monthly':
        return 30;
      default:
        return 7;
    }
  }

  static Medicine? _findMatchingMedicine(
    String logMedName,
    List<Medicine> medicines,
  ) {
    final normalized = logMedName.trim().toLowerCase();
    if (normalized.isEmpty) return null;

    for (final med in medicines) {
      if (med.name.trim().toLowerCase() == normalized ||
          med.companyName.trim().toLowerCase() == normalized ||
          med.saltComposition.trim().toLowerCase() == normalized) {
        return med;
      }
    }

    for (final med in medicines) {
      if (med.name.toLowerCase().contains(normalized) ||
          normalized.contains(med.name.toLowerCase()) ||
          (med.companyName.isNotEmpty &&
              med.companyName.toLowerCase().contains(normalized))) {
        return med;
      }
    }

    return null;
  }

  /// Builds complete report rows covering all matching logs PLUS every active
  /// medicine in the database so no prescribed medicine is omitted.
  static Future<List<List<dynamic>>> buildDoctorReportRows({
    required String timeframe,
  }) async {
    final days = _daysForTimeframe(timeframe);
    final logs = await DatabaseHelper.instance.getLogsForDays(days);
    final List<Medicine> medicines =
        await DatabaseHelper.instance.getAllMedicines();

    final List<List<dynamic>> rows = [
      [
        'Report Timeframe',
        'Log Date/Time',
        'Medicine',
        'Company Name',
        'Salt Composition',
        'Dosage',
        'Frequency',
        'Schedule Time',
        'Status',
        'Current Stock',
      ],
    ];

    final Set<String> includedMedicineKeys = {};

    for (final log in logs) {
      final medName = (log['medicineName'] ?? '') as String;
      final matchedMed = _findMatchingMedicine(medName, medicines);

      final company = matchedMed?.companyName.isNotEmpty == true
          ? matchedMed!.companyName
          : medName;
      final salts = matchedMed?.saltComposition ?? '';
      final dosage = (log['dosage'] ?? '').toString().isNotEmpty
          ? (log['dosage'] ?? '').toString()
          : (matchedMed?.dosage ?? salts);
      final frequency = matchedMed?.frequency ?? '';
      final scheduleTime = matchedMed?.scheduleTime ?? '';
      final stock = matchedMed?.inventoryCount.toString() ?? '';

      if (matchedMed != null) {
        includedMedicineKeys.add(
          matchedMed.id?.toString() ?? matchedMed.name.toLowerCase(),
        );
      } else if (medName.trim().isNotEmpty) {
        includedMedicineKeys.add(medName.trim().toLowerCase());
      }

      rows.add([
        timeframe,
        log['dateTime'] ?? '',
        matchedMed?.name.isNotEmpty == true ? matchedMed!.name : medName,
        company,
        salts,
        dosage,
        frequency,
        scheduleTime,
        log['status'] ?? '',
        stock,
      ]);
    }

    // Ensure every medicine in the user's list is present even without logs yet
    for (final med in medicines) {
      final key = med.id?.toString() ?? med.name.toLowerCase();
      if (!includedMedicineKeys.contains(key)) {
        rows.add([
          timeframe,
          DateTime.now().toIso8601String(),
          med.name,
          med.companyName.isNotEmpty ? med.companyName : med.name,
          med.saltComposition,
          med.dosage.isNotEmpty ? med.dosage : med.saltComposition,
          med.frequency,
          med.scheduleTime,
          'Active Prescription (No logs in last $days day(s))',
          med.inventoryCount,
        ]);
      }
    }

    return rows;
  }

  static Future<void> exportDoctorReport({
    required String timeframe, // 'Daily', 'Weekly', or 'Monthly'
  }) async {
    final rows = await buildDoctorReportRows(timeframe: timeframe);
    final String csvData = const ListToCsvConverter().convert(rows);

    final Directory dir = await getTemporaryDirectory();
    final String safeLabel = timeframe.toLowerCase().replaceAll(' ', '_');
    final String filePath =
        '${dir.path}/medremind_doctor_report_$safeLabel.csv';

    final File file = File(filePath);
    await file.writeAsString(csvData);

    await Share.shareXFiles(
      [XFile(filePath)],
      subject: 'MedRemind $timeframe Adherence & Medication Report',
      text:
          'Attached is my $timeframe medication adherence report from MedRemind.',
    );
  }
}
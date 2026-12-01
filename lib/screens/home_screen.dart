import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/otc_medicine.dart';
import '../database/database_helper.dart';
import '../medicine_provider.dart';
import 'add_edit_medicine_screen.dart';
import '../models/dose_log_report_item.dart';
import 'pdf_preview_screen.dart'; // <--- PDF Preview Screen import
import '../notification_service.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    Future.microtask(() {
      if (mounted) {
        context.read<MedicineProvider>().fetchMedicines();
      }
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      context.read<MedicineProvider>().fetchMedicines();
    }
  }

  String _formatTime(DateTime? dateTime) {
    if (dateTime == null) return 'Not set';
    final hour = dateTime.hour.toString().padLeft(2, '0');
    final minute = dateTime.minute.toString().padLeft(2, '0');
    return '$hour:$minute';
  }

  /// Opens the PDF Report Preview screen for doctor consultation
  /// Opens the PDF Report Preview screen for doctor consultation
  Future<void> _openPdfPreview() async {
    final endDate = DateTime.now();
    final startDate = endDate.subtract(const Duration(days: 30));

    final rawLogs = await DatabaseHelper.instance.getLogsForDays(30);
    final medicines = await DatabaseHelper.instance.getAllMedicines();

    final List<DoseLogReportItem> reportItems = [];
    final Set<String> includedMedNames = {};

    // 1. Add all real logged doses from the last 30 days
    for (final log in rawLogs) {
      final medName = (log['medicineName'] ?? 'Unknown').toString();
      final matchedMed = medicines.where(
        (m) =>
            m.name.toLowerCase() == medName.toLowerCase() ||
            m.companyName.toLowerCase() == medName.toLowerCase(),
      );

      final med = matchedMed.isNotEmpty ? matchedMed.first : null;
      final displayTitle = med != null
          ? (med.companyName.isNotEmpty
              ? (med.saltComposition.isNotEmpty
                  ? '${med.companyName} (${med.saltComposition})'
                  : med.companyName)
              : med.name)
          : medName;

      includedMedNames.add(medName.toLowerCase());
      if (med != null) {
        includedMedNames.add(med.name.toLowerCase());
        includedMedNames.add(med.companyName.toLowerCase());
      }

      final parsedTime =
          DateTime.tryParse((log['dateTime'] ?? '').toString()) ?? endDate;
      final status = (log['status'] ?? 'Logged').toString();

      reportItems.add(
        DoseLogReportItem(
          scheduledTime: parsedTime,
          takenTime: status.toLowerCase() == 'taken' ? parsedTime : null,
          medicationName: displayTitle,
          dosage: (log['dosage'] ?? '').toString().isNotEmpty
              ? log['dosage'].toString()
              : (med?.saltComposition ?? '-'),
          status: status,
          remainingStock: med?.inventoryCount ?? 0,
          notes: med != null ? '${med.frequency} | Scheduled: ${med.scheduleTime}' : '',
        ),
      );
    }

    // 2. Include all remaining active medicines so every prescribed medicine appears
    for (final med in medicines) {
      final alreadyIncluded =
          includedMedNames.contains(med.name.toLowerCase()) ||
              (med.companyName.isNotEmpty &&
                  includedMedNames.contains(med.companyName.toLowerCase()));

      if (!alreadyIncluded) {
        final displayTitle = med.companyName.isNotEmpty
            ? (med.saltComposition.isNotEmpty
                ? '${med.companyName} (${med.saltComposition})'
                : med.companyName)
            : med.name;

        final parsedSched =
            DateTime.tryParse(med.scheduledTime ?? '') ?? endDate;

        reportItems.add(
          DoseLogReportItem(
            scheduledTime: parsedSched,
            takenTime: null,
            medicationName: displayTitle,
            dosage: med.saltComposition.isNotEmpty
                ? med.saltComposition
                : (med.dosage.isNotEmpty ? med.dosage : '-'),
            status: 'Active (${med.frequency})',
            remainingStock: med.inventoryCount,
            notes: 'Scheduled at ${med.scheduleTime}',
          ),
        );
      }
    }

    if (!mounted) return;

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => PdfPreviewScreen(
          logs: reportItems,
          startDate: startDate,
          endDate: endDate,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final medProvider = context.watch<MedicineProvider>();

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Medication Reminder',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        backgroundColor: Colors.teal,
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: () => context.read<MedicineProvider>().fetchMedicines(),
            tooltip: 'Refresh List',
          ),
        ],
      ),
      body: medProvider.isLoading
          ? const Center(child: CircularProgressIndicator())
          : SingleChildScrollView(
              padding: const EdgeInsets.only(bottom: 80),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // 0. Doctor Consultation Report Card (PDF Preview)
                  Card(
                    margin: const EdgeInsets.all(12),
                    elevation: 2,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(16.0),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Row(
                            children: [
                              Icon(Icons.medical_services, color: Colors.teal),
                              SizedBox(width: 8),
                              Text(
                                'Doctor Consultation Report',
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          const Text(
                            'Preview and export your 30-day adherence and stock report as a professional PDF for your doctor.',
                            style: TextStyle(color: Colors.grey, fontSize: 13),
                          ),
                          const SizedBox(height: 16),
                          SizedBox(
                            width: double.infinity,
                            child: ElevatedButton.icon(
                              onPressed: _openPdfPreview,
                              style: ElevatedButton.styleFrom(
                                backgroundColor: Colors.teal,
                                foregroundColor: Colors.white,
                                padding: const EdgeInsets.symmetric(vertical: 12),
                              ),
                              icon: const Icon(Icons.picture_as_pdf),
                              label: const Text(
                                'Preview Doctor Report (PDF)',
                                style: TextStyle(fontWeight: FontWeight.bold),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),

                  // 1. OTC / First Aid Stock Card
                  const OtcInventoryBox(),

                  const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 16.0, vertical: 8.0),
                    child: Text(
                      'Scheduled Alarms & Reminders',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: Colors.teal,
                      ),
                    ),
                  ),

                  // 2. Scheduled Medicines Section
                  if (medProvider.medicines.isEmpty)
                    const Padding(
                      padding: EdgeInsets.all(32.0),
                      child: Center(
                        child: Text(
                          'No reminders set yet.\nTap the + button to add one!',
                          textAlign: TextAlign.center,
                          style: TextStyle(fontSize: 16, color: Colors.grey),
                        ),
                      ),
                    )
                  else
                    ListView.builder(
  shrinkWrap: true,
  physics: const NeverScrollableScrollPhysics(),
  itemCount: medProvider.medicines.length,
  itemBuilder: (context, index) {
    final med = medProvider.medicines[index];
    final bool isLowStock = med.inventoryCount <= 3;
    final bool isOutOfStock = med.inventoryCount == 0;
    final String displayCompany =
        med.companyName.isNotEmpty ? med.companyName : med.name;
    final String displaySalts = med.saltComposition;

    return Dismissible(
      key: Key(med.id.toString()),
      direction: DismissDirection.endToStart,
      background: Container(
        color: Colors.red,
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 20),
        margin: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 8,
        ),
        child: const Icon(Icons.delete, color: Colors.white, size: 28),
      ),
      confirmDismiss: (direction) async {
        return await showDialog<bool>(
              context: context,
              builder: (ctx) => AlertDialog(
                title: const Text('Delete Medication'),
                content: Text(
                  'Are you sure you want to delete "$displayCompany"?',
                ),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.of(ctx).pop(false),
                    child: const Text('Cancel'),
                  ),
                  TextButton(
                    onPressed: () => Navigator.of(ctx).pop(true),
                    child: const Text(
                      'Delete',
                      style: TextStyle(color: Colors.red),
                    ),
                  ),
                ],
              ),
            ) ??
            false;
      },
      onDismissed: (direction) {
        if (med.id != null) {
          context.read<MedicineProvider>().deleteMedicine(med.id!);
          NotificationService().cancelNotification(med.id!);
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('$displayCompany deleted')),
          );
        }
      },
      child: Card(
        margin: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 8,
        ),
        elevation: 2,
        child: Padding(
          padding: const EdgeInsets.all(12.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ListTile(
                contentPadding: EdgeInsets.zero,
                onTap: () async {
                  await Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => AddEditMedicineScreen(
                        medicineToEdit: med,
                      ),
                    ),
                  );
                  if (mounted) {
                    context.read<MedicineProvider>().fetchMedicines();
                  }
                },
                leading: CircleAvatar(
                  backgroundColor: isLowStock ? Colors.orange : Colors.teal,
                  child: const Icon(Icons.medication, color: Colors.white),
                ),
                title: Text(
                  displayCompany,
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 18,
                  ),
                ),
                subtitle: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (displaySalts.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(
                        'Salts: $displaySalts',
                        style: TextStyle(
                          color: Colors.teal.shade800,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                    const SizedBox(height: 4),
                    Text(
                      '${med.frequency} | Time: ${_formatTime(DateTime.tryParse(med.scheduledTime ?? ''))}',
                    ),
                    const SizedBox(height: 4),
                    Text(
                      isOutOfStock
                          ? 'OUT OF STOCK'
                          : 'Stock remaining: ${med.inventoryCount}',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        color: isLowStock ? Colors.red : Colors.grey[700],
                      ),
                    ),
                  ],
                ),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
                      icon: Icon(
                        Icons.check_circle_outline,
                        color: isOutOfStock ? Colors.grey : Colors.green,
                        size: 28,
                      ),
                      tooltip: 'Take Dose',
                      onPressed: isOutOfStock || med.id == null
                          ? null
                          : () {
                              context.read<MedicineProvider>().markAsTaken(med.id!);
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text(
                                    'Took dose of $displayCompany. Remaining: ${med.inventoryCount - 1}',
                                  ),
                                  duration: const Duration(seconds: 2),
                                ),
                              );
                            },
                    ),
                    IconButton(
                      icon: const Icon(Icons.edit, color: Colors.teal),
                      tooltip: 'Edit Medication',
                      onPressed: () async {
                        await Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (context) => AddEditMedicineScreen(
                              medicineToEdit: med,
                            ),
                          ),
                        );
                        if (mounted) {
                          context.read<MedicineProvider>().fetchMedicines();
                        }
                      },
                    ),
                    IconButton(
                      icon: const Icon(
                        Icons.delete_outline,
                        color: Colors.redAccent,
                      ),
                      tooltip: 'Delete Medication',
                      onPressed: () async {
                        final confirm = await showDialog<bool>(
                              context: context,
                              builder: (ctx) => AlertDialog(
                                title: const Text('Delete Medication'),
                                content: Text(
                                  'Are you sure you want to delete "$displayCompany"?',
                                ),
                                actions: [
                                  TextButton(
                                    onPressed: () =>
                                        Navigator.of(ctx).pop(false),
                                    child: const Text('Cancel'),
                                  ),
                                  TextButton(
                                    onPressed: () =>
                                        Navigator.of(ctx).pop(true),
                                    child: const Text(
                                      'Delete',
                                      style: TextStyle(color: Colors.red),
                                    ),
                                  ),
                                ],
                              ),
                            ) ??
                            false;

                        if (confirm && med.id != null) {
                          context.read<MedicineProvider>().deleteMedicine(med.id!);
                          NotificationService().cancelNotification(med.id!);
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(content: Text('$displayCompany deleted')),
                          );
                        }
                      },
                    ),
                  ],
                ),
              ),
              if (med.skippedCount > 0) ...[
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.amber.shade100,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: Colors.amber.shade700),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.warning_amber_rounded,
                        color: Colors.amber.shade900,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Warning: ${med.skippedCount} dose(s) marked as skipped!',
                          style: TextStyle(
                            color: Colors.amber.shade900,
                            fontWeight: FontWeight.bold,
                            fontSize: 13,
                          ),
                        ),
                      ),
                      TextButton(
                        onPressed: () {
                          if (med.id != null) {
                            context
                                .read<MedicineProvider>()
                                .clearSkippedWarning(med.id!);
                          }
                        },
                        child: const Text(
                          'Dismiss',
                          style: TextStyle(
                            color: Colors.teal,
                            fontWeight: FontWeight.bold,
                          ),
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
    );
  },
)
                ],
              ),
            ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () async {
          await Navigator.push(
            context,
            MaterialPageRoute(
                builder: (context) => const AddEditMedicineScreen()),
          );
          if (mounted) {
            context.read<MedicineProvider>().fetchMedicines();
          }
        },
        backgroundColor: Colors.teal,
        icon: const Icon(Icons.add, color: Colors.white),
        label: const Text('Add Medicine', style: TextStyle(color: Colors.white)),
      ),
    );
  }
}

// -------------------------------------------------------------
// OTC INVENTORY BOX WIDGET
// -------------------------------------------------------------
class OtcInventoryBox extends StatefulWidget {
  const OtcInventoryBox({super.key});

  @override
  State<OtcInventoryBox> createState() => _OtcInventoryBoxState();
}

class _OtcInventoryBoxState extends State<OtcInventoryBox> {
  List<OtcMedicine> _otcList = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadOtcItems();
  }

  Future<void> _loadOtcItems() async {
    setState(() => _isLoading = true);
    try {
      final items = await DatabaseHelper.instance.getAllOtcMedicines();
      if (mounted) {
        setState(() {
          _otcList = items;
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  Future<void> _useOneDose(OtcMedicine med) async {
    if (med.quantity > 0) {
      final updated = OtcMedicine(
        id: med.id,
        name: med.name,
        quantity: med.quantity - 1,
        category: med.category,
        expiryDate: med.expiryDate,
      );
      await DatabaseHelper.instance.updateOtcMedicine(updated);
      if (mounted) {
        _loadOtcItems();
      }
    }
  }

  void _showAddDialog() {
    final nameController = TextEditingController();
    final qtyController = TextEditingController(text: '10');
    String selectedCategory = 'Painkiller';
    DateTime? selectedExpiry;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text('Add General Medicine'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: nameController,
                  decoration: const InputDecoration(
                    labelText: 'Medicine Name (e.g. Paracetamol)',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  initialValue: selectedCategory,
                  decoration: const InputDecoration(
                    labelText: 'Category',
                    border: OutlineInputBorder(),
                  ),
                  items: [
                    'Painkiller',
                    'Fever',
                    'Cough & Cold',
                    'First Aid',
                    'General'
                  ]
                      .map((cat) =>
                          DropdownMenuItem(value: cat, child: Text(cat)))
                      .toList(),
                  onChanged: (val) {
                    if (val != null) setDialogState(() => selectedCategory = val);
                  },
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: qtyController,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'Quantity / Count',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 12),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Expiry Date'),
                  subtitle: Text(
                    selectedExpiry == null
                        ? 'Not set'
                        : '${selectedExpiry!.year}-${selectedExpiry!.month.toString().padLeft(2, '0')}-${selectedExpiry!.day.toString().padLeft(2, '0')}',
                  ),
                  trailing: const Icon(Icons.calendar_today),
                  onTap: () async {
                    final picked = await showDatePicker(
                      context: context,
                      initialDate:
                          DateTime.now().add(const Duration(days: 180)),
                      firstDate: DateTime.now(),
                      lastDate: DateTime.now().add(const Duration(days: 3650)),
                    );
                    if (picked != null) {
                      setDialogState(() => selectedExpiry = picked);
                    }
                  },
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () async {
                if (nameController.text.trim().isNotEmpty) {
                  final newMed = OtcMedicine(
                    name: nameController.text.trim(),
                    quantity: int.tryParse(qtyController.text) ?? 10,
                    category: selectedCategory,
                    expiryDate: selectedExpiry != null
                        ? '${selectedExpiry!.year}-${selectedExpiry!.month.toString().padLeft(2, '0')}-${selectedExpiry!.day.toString().padLeft(2, '0')}'
                        : null,
                  );
                  await DatabaseHelper.instance.insertOtcMedicine(newMed);
                  if (ctx.mounted) {
                    Navigator.pop(ctx);
                  }
                  if (mounted) {
                    _loadOtcItems();
                  }
                }
              },
              style: ElevatedButton.styleFrom(backgroundColor: Colors.teal),
              child: const Text('Save Stock',
                  style: TextStyle(color: Colors.white)),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.all(12),
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: Padding(
        padding: const EdgeInsets.all(12.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Row(
                  children: [
                    Icon(Icons.medical_services_outlined, color: Colors.teal),
                    SizedBox(width: 8),
                    Text(
                      'First Aid & Daily Stock Box',
                      style:
                          TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                    ),
                  ],
                ),
                IconButton(
                  icon: const Icon(Icons.add_box, color: Colors.teal, size: 28),
                  tooltip: 'Add OTC Medicine',
                  onPressed: _showAddDialog,
                ),
              ],
            ),
            const Divider(),
            _isLoading
                ? const Center(child: CircularProgressIndicator())
                : _otcList.isEmpty
                    ? const Padding(
                        padding: EdgeInsets.symmetric(vertical: 8.0),
                        child: Text(
                          'No OTC stock added yet. Tap + to add painkillers, cough syrup, etc.',
                          style: TextStyle(color: Colors.grey, fontSize: 13),
                        ),
                      )
                    : ListView.separated(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        itemCount: _otcList.length,
                        separatorBuilder: (_, _) => const Divider(height: 1),
                        itemBuilder: (context, index) {
                          final item = _otcList[index];
                          final bool isLow = item.quantity <= 3;
                          final bool isExpired = item.expiryDate != null &&
                              DateTime.tryParse(item.expiryDate!) != null &&
                              DateTime.parse(item.expiryDate!)
                                  .isBefore(DateTime.now());

                          return ListTile(
                            dense: true,
                            contentPadding: EdgeInsets.zero,
                            title: Text(
                              '${item.name} (${item.category})',
                              style:
                                  const TextStyle(fontWeight: FontWeight.bold),
                            ),
                            subtitle: Text(
                              'Qty: ${item.quantity} | Exp: ${item.expiryDate ?? "N/A"}',
                              style: TextStyle(
                                color: isExpired
                                    ? Colors.red
                                    : (isLow
                                        ? Colors.orange
                                        : Colors.grey[700]),
                                fontWeight: (isLow || isExpired)
                                    ? FontWeight.bold
                                    : FontWeight.normal,
                              ),
                            ),
                            trailing: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                IconButton(
                                  icon: const Icon(
                                      Icons.remove_circle_outline,
                                      color: Colors.teal),
                                  tooltip: 'Use 1 Dose',
                                  onPressed: item.quantity == 0
                                      ? null
                                      : () => _useOneDose(item),
                                ),
                                IconButton(
                                  icon: const Icon(Icons.delete_outline,
                                      color: Colors.redAccent),
                                  onPressed: () async {
                                    if (item.id != null) {
                                      await DatabaseHelper.instance
                                          .deleteOtcMedicine(item.id!);
                                      if (mounted) {
                                        _loadOtcItems();
                                      }
                                    }
                                  },
                                ),
                              ],
                            ),
                          );
                        },
                      ),
          ],
        ),
      ),
    );
  }
}
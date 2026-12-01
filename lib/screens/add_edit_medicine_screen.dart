import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/medicine.dart';
import '../medicine_provider.dart';
import '../notification_service.dart';

class AddEditMedicineScreen extends StatefulWidget {
  final Medicine? medicineToEdit;

  const AddEditMedicineScreen({super.key, this.medicineToEdit});

  @override
  State<AddEditMedicineScreen> createState() => _AddEditMedicineScreenState();
}

class _AddEditMedicineScreenState extends State<AddEditMedicineScreen> {
  final _formKey = GlobalKey<FormState>();

  late TextEditingController _companyController;
  late TextEditingController _saltsController;
  late TextEditingController _countController;

  String? _selectedPresetLabel;
  String _selectedFrequency = 'Daily';
  TimeOfDay _selectedTime = TimeOfDay.now();

  bool _isAlarmMode = false;
  bool _isSaving = false;

  final List<String> _frequencies = [
    'Daily',
    'Twice Daily',
    'Weekly',
    'As Needed',
  ];

  // Preset options to help users quickly select Company Name and Salts
  final List<Map<String, String>> _medicineCatalog = [
    {
      'label': 'Cipla — Paracetamol 650mg',
      'company': 'Cipla',
      'salts': 'Paracetamol (Acetaminophen) 650 mg',
    },
    {
      'label': 'Sun Pharma — Montelukast + Levocetirizine',
      'company': 'Sun Pharmaceutical',
      'salts': 'Montelukast (10 mg) + Levocetirizine (5 mg)',
    },
    {
      'label': 'Lupin — Telmisartan + Amlodipine',
      'company': 'Lupin',
      'salts': 'Telmisartan (40 mg) + Amlodipine (5 mg)',
    },
    {
      'label': "Dr. Reddy's — Pantoprazole 40mg",
      'company': "Dr. Reddy's Laboratories",
      'salts': 'Pantoprazole Gastro-Resistant 40 mg',
    },
    {
      'label': 'Mankind — Azithromycin 500mg',
      'company': 'Mankind Pharma',
      'salts': 'Azithromycin IP 500 mg',
    },
    {
      'label': 'Abbott — Atorvastatin + Aspirin',
      'company': 'Abbott India',
      'salts': 'Atorvastatin (10 mg) + Aspirin (75 mg)',
    },
    {
      'label': 'Torrent Pharma — Losartan 50mg',
      'company': 'Torrent Pharmaceuticals',
      'salts': 'Losartan Potassium 50 mg',
    },
    {
      'label': 'Alkem — Amoxicillin + Clavulanic Acid',
      'company': 'Alkem Laboratories',
      'salts': 'Amoxicillin (500 mg) + Clavulanic Acid (125 mg)',
    },
    {
      'label': 'Zydus — Rabeprazole + Domperidone',
      'company': 'Zydus Lifesciences',
      'salts': 'Rabeprazole (20 mg) + Domperidone (30 mg)',
    },
    {
      'label': 'Glenmark — Rosuvastatin 10mg',
      'company': 'Glenmark Pharmaceuticals',
      'salts': 'Rosuvastatin 10 mg',
    },
    {
      'label': 'Intas — Metformin + Glimepiride',
      'company': 'Intas Pharmaceuticals',
      'salts': 'Metformin SR (500 mg) + Glimepiride (1 mg)',
    },
    {
      'label': 'Alembic — Cetirizine 10mg',
      'company': 'Alembic Pharmaceuticals',
      'salts': 'Cetirizine Hydrochloride 10 mg',
    },
    {
      'label': 'Sanofi — Glimepiride + Metformin',
      'company': 'Sanofi India',
      'salts': 'Glimepiride (2 mg) + Metformin SR (500 mg)',
    },
    {
      'label': 'GSK — Cefuroxime Axetil 500mg',
      'company': 'GlaxoSmithKline (GSK)',
      'salts': 'Cefuroxime Axetil 500 mg',
    },
    {
      'label': 'MacLeod — Ondansetron 4mg',
      'company': "Macleods Pharmaceuticals",
      'salts': 'Ondansetron Orally Disintegrating 4 mg',
    },
    {
      'label': 'IPCA — Hydroxychloroquine 200mg',
      'company': 'Ipca Laboratories',
      'salts': 'Hydroxychloroquine Sulfate 200 mg',
    },
  ];

  @override
  void initState() {
    super.initState();

    final existing = widget.medicineToEdit;
    final initialCompany = (existing?.companyName.isNotEmpty ?? false)
        ? existing!.companyName
        : (existing?.name ?? '');
    final initialSalts = existing?.saltComposition ?? '';

    _companyController = TextEditingController(text: initialCompany);
    _saltsController = TextEditingController(text: initialSalts);
    _countController = TextEditingController(
      text: existing?.inventoryCount.toString() ?? '10',
    );

    if (existing != null) {
      _selectedFrequency = _frequencies.contains(existing.frequency)
          ? existing.frequency
          : 'Daily';
      _isAlarmMode = existing.isAlarm;

      final matchingPreset = _medicineCatalog.where(
        (item) =>
            item['company'] == initialCompany && item['salts'] == initialSalts,
      );
      if (matchingPreset.isNotEmpty) {
        _selectedPresetLabel = matchingPreset.first['label'];
      }

      try {
        final timeStr = existing.scheduleTime;
        final parts = timeStr.split(':');
        if (parts.length >= 2) {
          final hour =
              int.tryParse(parts[0]) ?? TimeOfDay.now().hour;
          final minute = int.tryParse(
                parts[1].split(' ')[0].replaceAll(RegExp(r'[^0-9]'), ''),
              ) ??
              TimeOfDay.now().minute;
          _selectedTime = TimeOfDay(hour: hour, minute: minute);
        }
      } catch (e) {
        debugPrint('Error parsing schedule time: $e');
      }
    }
  }

  @override
  void dispose() {
    _companyController.dispose();
    _saltsController.dispose();
    _countController.dispose();
    super.dispose();
  }

  Future<void> _pickTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: _selectedTime,
    );
    if (picked != null) {
      setState(() => _selectedTime = picked);
    }
  }

  Future<void> _saveMedicine() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isSaving = true);

    try {
      final companyName = _companyController.text.trim();
      final saltComposition = _saltsController.text.trim();
      final combinedName = saltComposition.isNotEmpty
          ? '$companyName ($saltComposition)'
          : companyName;

      final frequency = _selectedFrequency;
      final inventory = int.tryParse(_countController.text.trim()) ?? 0;
      final formattedTime =
          '${_selectedTime.hour.toString().padLeft(2, '0')}:${_selectedTime.minute.toString().padLeft(2, '0')}';

      final now = DateTime.now();
      final scheduledDateTime = DateTime(
        now.year,
        now.month,
        now.day,
        _selectedTime.hour,
        _selectedTime.minute,
      );

      final newMedicine = Medicine(
        id: widget.medicineToEdit?.id,
        name: combinedName,
        companyName: companyName,
        saltComposition: saltComposition,
        dosage: saltComposition,
        frequency: frequency,
        inventoryCount: inventory,
        scheduleTime: formattedTime,
        scheduledTime: scheduledDateTime.toIso8601String(),
        skippedCount: widget.medicineToEdit?.skippedCount ?? 0,
        isAlarm: _isAlarmMode,
      );

      final provider = context.read<MedicineProvider>();

      if (widget.medicineToEdit == null) {
        await provider.addMedicine(newMedicine);
      } else {
        await provider.updateMedicine(newMedicine);
      }

      try {
        final savedMed = provider.medicines.firstWhere(
          (m) => m.name == combinedName,
          orElse: () => newMedicine,
        );

        final notificationId = savedMed.id ??
            DateTime.now().millisecondsSinceEpoch.remainder(100000);

        var notificationScheduleTime = scheduledDateTime;
        if (notificationScheduleTime.isBefore(now)) {
          notificationScheduleTime =
              notificationScheduleTime.add(const Duration(days: 1));
        }

        await NotificationService().scheduleNotification(
          id: notificationId,
          title: 'Time for $companyName',
          body: saltComposition.isNotEmpty
              ? '$saltComposition ($frequency)'
              : 'Take your scheduled dose ($frequency)',
          hour: notificationScheduleTime.hour,
          minute: notificationScheduleTime.minute,
          isAlarm: _isAlarmMode,
        );
      } catch (notifErr) {
        debugPrint('Notification warning: $notifErr');
      }

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              widget.medicineToEdit == null
                  ? '$combinedName added successfully!'
                  : '$combinedName updated successfully!',
            ),
            backgroundColor: Colors.teal,
          ),
        );
        Navigator.pop(context, true);
      }
    } catch (e) {
      debugPrint('Save error: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to save medication: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isSaving = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(
          widget.medicineToEdit == null ? 'Add Medicine' : 'Edit Medicine',
        ),
        backgroundColor: Colors.teal,
        foregroundColor: Colors.white,
      ),
      body: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Form(
          key: _formKey,
          child: ListView(
            children: [
              DropdownButtonFormField<String>(
                initialValue: _selectedPresetLabel,
                isExpanded: true,
                decoration: const InputDecoration(
                  labelText: 'Find Company & Salts (Dropdown)',
                  border: OutlineInputBorder(),
                  prefixIcon: Icon(Icons.search),
                ),
                hint: const Text('Select a preset or enter manually below'),
                items: _medicineCatalog.map((item) {
                  return DropdownMenuItem<String>(
                    value: item['label'],
                    child: Text(
                      item['label']!,
                      overflow: TextOverflow.ellipsis,
                    ),
                  );
                }).toList(),
                onChanged: (val) {
                  if (val == null) return;
                  setState(() {
                    _selectedPresetLabel = val;
                    final selectedItem = _medicineCatalog.firstWhere(
                      (element) => element['label'] == val,
                      orElse: () => {},
                    );
                    if (selectedItem.isNotEmpty) {
                      _companyController.text = selectedItem['company'] ?? '';
                      _saltsController.text = selectedItem['salts'] ?? '';
                    }
                  });
                },
              ),
              const SizedBox(height: 16),

              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: TextFormField(
                      controller: _companyController,
                      decoration: const InputDecoration(
                        labelText: 'Company Name',
                        hintText: 'e.g., Cipla',
                        border: OutlineInputBorder(),
                        prefixIcon: Icon(Icons.business),
                      ),
                      validator: (val) => val == null || val.trim().isEmpty
                          ? 'Enter company'
                          : null,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: TextFormField(
                      controller: _saltsController,
                      decoration: const InputDecoration(
                        labelText: 'Salts',
                        hintText: 'e.g., Paracetamol 650mg',
                        border: OutlineInputBorder(),
                        prefixIcon: Icon(Icons.science),
                      ),
                      validator: (val) => val == null || val.trim().isEmpty
                          ? 'Enter salts'
                          : null,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),

              DropdownButtonFormField<String>(
                initialValue: _selectedFrequency,
                decoration: const InputDecoration(
                  labelText: 'Frequency',
                  border: OutlineInputBorder(),
                  prefixIcon: Icon(Icons.repeat),
                ),
                items: _frequencies.map((freq) {
                  return DropdownMenuItem(value: freq, child: Text(freq));
                }).toList(),
                onChanged: (val) {
                  if (val != null) setState(() => _selectedFrequency = val);
                },
              ),
              const SizedBox(height: 16),

              TextFormField(
                controller: _countController,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Inventory / Stock Count',
                  border: OutlineInputBorder(),
                  prefixIcon: Icon(Icons.inventory),
                ),
                validator: (val) {
                  if (val == null || val.trim().isEmpty) {
                    return 'Please enter pill count';
                  }
                  if (int.tryParse(val.trim()) == null) {
                    return 'Enter a valid integer number';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 16),

              ListTile(
                shape: RoundedRectangleBorder(
                  side: const BorderSide(color: Colors.grey),
                  borderRadius: BorderRadius.circular(4),
                ),
                leading: const Icon(Icons.access_time, color: Colors.teal),
                title: const Text('Schedule Time'),
                subtitle: Text(_selectedTime.format(context)),
                trailing: const Icon(Icons.arrow_drop_down),
                onTap: _pickTime,
              ),
              const SizedBox(height: 16),

              Card(
                elevation: 0,
                color: Colors.grey.shade100,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                  side: BorderSide(color: Colors.grey.shade300),
                ),
                child: SwitchListTile(
                  secondary: Icon(
                    _isAlarmMode ? Icons.alarm_on : Icons.notifications_active,
                    color: _isAlarmMode ? Colors.red : Colors.teal,
                  ),
                  title: const Text(
                    'Persistent Alarm Mode',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                  subtitle: Text(
                    _isAlarmMode
                        ? 'Rings persistently until action taken (FLAG_INSISTENT)'
                        : 'Standard chime notification',
                  ),
                  value: _isAlarmMode,
                  activeThumbColor: Colors.red,
                  onChanged: (val) => setState(() => _isAlarmMode = val),
                ),
              ),
              const SizedBox(height: 24),

              ElevatedButton.icon(
                onPressed: _isSaving ? null : _saveMedicine,
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.teal,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                ),
                icon: _isSaving
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                          color: Colors.white,
                          strokeWidth: 2,
                        ),
                      )
                    : const Icon(Icons.save),
                label: Text(
                  _isSaving ? 'Saving...' : 'Save Medication',
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
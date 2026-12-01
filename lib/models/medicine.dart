class Medicine {
  final int? id;
  final String name;
  final String companyName;
  final String saltComposition;
  final String dosage;
  final String frequency;
  final int inventoryCount;
  final String scheduleTime;
  final String? scheduledTime;
  final int skippedCount;
  final bool isAlarm;

  Medicine({
    this.id,
    required this.name,
    this.companyName = '',
    this.saltComposition = '',
    required this.dosage,
    required this.frequency,
    required this.inventoryCount,
    required this.scheduleTime,
    this.scheduledTime,
    this.skippedCount = 0,
    this.isAlarm = false,
  });

  Medicine copyWith({
    int? id,
    String? name,
    String? companyName,
    String? saltComposition,
    String? dosage,
    String? frequency,
    int? inventoryCount,
    String? scheduleTime,
    String? scheduledTime,
    int? skippedCount,
    bool? isAlarm,
  }) {
    return Medicine(
      id: id ?? this.id,
      name: name ?? this.name,
      companyName: companyName ?? this.companyName,
      saltComposition: saltComposition ?? this.saltComposition,
      dosage: dosage ?? this.dosage,
      frequency: frequency ?? this.frequency,
      inventoryCount: inventoryCount ?? this.inventoryCount,
      scheduleTime: scheduleTime ?? this.scheduleTime,
      scheduledTime: scheduledTime ?? this.scheduledTime,
      skippedCount: skippedCount ?? this.skippedCount,
      isAlarm: isAlarm ?? this.isAlarm,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'name': name,
      'companyName': companyName,
      'saltComposition': saltComposition,
      'dosage': dosage,
      'frequency': frequency,
      'inventoryCount': inventoryCount,
      'scheduleTime': scheduleTime,
      'scheduledTime': scheduledTime,
      'skippedCount': skippedCount,
      'isAlarm': isAlarm ? 1 : 0,
    };
  }

  factory Medicine.fromMap(Map<String, dynamic> map) {
    final String parsedName = (map['name'] ?? '') as String;
    final String parsedCompany = (map['companyName'] ?? '') as String;
    final String parsedSalts = (map['saltComposition'] ?? '') as String;

    return Medicine(
      id: map['id'] as int?,
      name: parsedName,
      companyName: parsedCompany.isNotEmpty ? parsedCompany : parsedName,
      saltComposition: parsedSalts,
      dosage: (map['dosage'] ?? '') as String,
      frequency: (map['frequency'] ?? '') as String,
      inventoryCount: (map['inventoryCount'] ?? 0) as int,
      scheduleTime: (map['scheduleTime'] ?? '') as String,
      scheduledTime: map['scheduledTime'] as String?,
      skippedCount: (map['skippedCount'] ?? 0) as int,
      isAlarm: (map['isAlarm'] ?? 0) == 1,
    );
  }
}
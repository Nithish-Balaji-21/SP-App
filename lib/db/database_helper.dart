import 'package:sqflite/sqflite.dart';

import '../models/bill.dart';
import '../models/store_info.dart';

class DatabaseHelper {
  DatabaseHelper._();

  static final DatabaseHelper instance = DatabaseHelper._();

  static const _dbName = 'state_pharmacy.db';
  static const _dbVersion = 7;
  static const _billsTable = 'bills';
  static const _patientsTable = 'patients';
  static const _doctorsTable = 'doctors';
  static const _medicinesTable = 'medicines';

  Database? _database;

  Future<Database> get database async {
    if (_database != null) {
      return _database!;
    }
    _database = await _initDb();
    return _database!;
  }

  Future<Database> _initDb() async {
    final dbPath = await getDatabasesPath();
    final path = '$dbPath/$_dbName';

    return openDatabase(
      path,
      version: _dbVersion,
      onCreate: (db, version) async {
        await _createTables(db);
        await _seedMasterData(db);
      },
      onUpgrade: (db, oldVersion, newVersion) async {
        await _createTables(db);
        if (oldVersion < 7) {
          // Replace demo medicines with user's actual stock inventory
          await db.delete(_medicinesTable);
          for (final name in _seedMedicines) {
            await db.insert(
              _medicinesTable,
              {'name': name.trim()},
              conflictAlgorithm: ConflictAlgorithm.ignore,
            );
          }
        }
        await _seedMasterData(db);
      },
      onOpen: (db) async {
        await _createTables(db);
        await _seedMasterData(db);
      },
    );
  }

  Future<void> _createTables(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS $_billsTable (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        bill_number TEXT,
        patient_name TEXT,
        doctor_name TEXT,
        date TEXT,
        items TEXT,
        total_amount INTEGER DEFAULT 0,
        created_at TEXT,
        store_info TEXT
      )
    ''');

    // Ensure total_amount and store_info columns exist on existing tables from older versions
    final columns = await db.rawQuery('PRAGMA table_info($_billsTable)');
    final columnNames = columns
        .map((c) => (c['name'] as String? ?? '').toLowerCase())
        .toSet();
    if (!columnNames.contains('total_amount')) {
      await db.execute(
        'ALTER TABLE $_billsTable ADD COLUMN total_amount INTEGER DEFAULT 0',
      );
      if (columnNames.contains('total_paise')) {
        await db.execute(
          'UPDATE $_billsTable SET total_amount = total_paise / 100 WHERE total_amount = 0 OR total_amount IS NULL',
        );
      }
    }
    if (!columnNames.contains('store_info')) {
      await db.execute(
        'ALTER TABLE $_billsTable ADD COLUMN store_info TEXT',
      );
    }

    await db.execute('''
      CREATE TABLE IF NOT EXISTS $_patientsTable (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT UNIQUE COLLATE NOCASE,
        created_at TEXT
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS $_doctorsTable (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT UNIQUE COLLATE NOCASE,
        created_at TEXT
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS $_medicinesTable (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT UNIQUE COLLATE NOCASE
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS store_settings (
        id INTEGER PRIMARY KEY,
        shop_name TEXT,
        address TEXT,
        phone TEXT,
        dl_no TEXT
      )
    ''');
  }

  Future<void> _seedMasterData(Database db) async {
    final now = DateTime.now().toIso8601String();

    // 1. Seed Patients if empty
    final patientCount = Sqflite.firstIntValue(
      await db.rawQuery('SELECT COUNT(*) FROM $_patientsTable'),
    );
    if ((patientCount ?? 0) == 0) {
      for (final name in _seedPatients) {
        await db.insert(
          _patientsTable,
          {'name': name.trim(), 'created_at': now},
          conflictAlgorithm: ConflictAlgorithm.ignore,
        );
      }
    }

    // 2. Seed Doctors if empty
    final doctorCount = Sqflite.firstIntValue(
      await db.rawQuery('SELECT COUNT(*) FROM $_doctorsTable'),
    );
    if ((doctorCount ?? 0) == 0) {
      for (final name in _seedDoctors) {
        await db.insert(
          _doctorsTable,
          {'name': name.trim(), 'created_at': now},
          conflictAlgorithm: ConflictAlgorithm.ignore,
        );
      }
    }

    // 3. Seed Medicines if empty
    final medicineCount = Sqflite.firstIntValue(
      await db.rawQuery('SELECT COUNT(*) FROM $_medicinesTable'),
    );
    if ((medicineCount ?? 0) == 0) {
      for (final name in _seedMedicines) {
        await db.insert(
          _medicinesTable,
          {'name': name.trim()},
          conflictAlgorithm: ConflictAlgorithm.ignore,
        );
      }
    }
  }

  // ==================== BILLS ====================

  Future<int> insertBill(Bill bill) async {
    final db = await database;
    await rememberPatientName(bill.patientName);
    await rememberDoctorName(bill.doctorName);
    for (final item in bill.items) {
      await rememberMedicineName(item.name);
    }
    return db.insert(_billsTable, bill.toMap());
  }

  Future<int> updateBill(Bill bill) async {
    final db = await database;
    if (bill.id == null) {
      return 0;
    }
    await rememberPatientName(bill.patientName);
    await rememberDoctorName(bill.doctorName);
    for (final item in bill.items) {
      await rememberMedicineName(item.name);
    }
    return db.update(
      _billsTable,
      bill.toMap(),
      where: 'id = ?',
      whereArgs: [bill.id],
    );
  }

  Future<Bill?> getBillById(int id) async {
    final db = await database;
    final rows = await db.query(
      _billsTable,
      where: 'id = ?',
      whereArgs: [id],
      limit: 1,
    );
    if (rows.isEmpty) {
      return null;
    }
    return Bill.fromMap(rows.first);
  }

  Future<List<Bill>> getAllBills({
    String search = '',
    DateTime? fromDate,
    DateTime? toDate,
  }) async {
    final db = await database;
    final trimmed = search.trim();

    final whereClauses = <String>[];
    final whereArgs = <dynamic>[];

    if (trimmed.isNotEmpty) {
      whereClauses.add('(patient_name LIKE ? OR bill_number LIKE ?)');
      whereArgs.addAll(['%$trimmed%', '%$trimmed%']);
    }

    if (fromDate != null) {
      whereClauses.add('date >= ?');
      whereArgs.add(_dateToYmd(fromDate));
    }

    if (toDate != null) {
      whereClauses.add('date <= ?');
      whereArgs.add(_dateToYmd(toDate));
    }

    final rows = await db.query(
      _billsTable,
      where: whereClauses.isEmpty ? null : whereClauses.join(' AND '),
      whereArgs: whereArgs.isEmpty ? null : whereArgs,
      orderBy: 'datetime(created_at) DESC, id DESC',
    );

    return rows.map(Bill.fromMap).toList();
  }

  Future<int> deleteBill(int id) async {
    final db = await database;
    return db.delete(_billsTable, where: 'id = ?', whereArgs: [id]);
  }

  Future<int> deleteBills(List<int> ids) async {
    if (ids.isEmpty) return 0;
    final db = await database;
    final placeholders = List.filled(ids.length, '?').join(',');
    return db.delete(
      _billsTable,
      where: 'id IN ($placeholders)',
      whereArgs: ids,
    );
  }

  Future<int> getNextBillNumber() async {
    final db = await database;
    final rows = await db.query(_billsTable, columns: ['bill_number']);

    var maxValue = 0;
    for (final row in rows) {
      final raw = (row['bill_number'] as String? ?? '').trim();
      final parsed = int.tryParse(raw);
      if (parsed != null && parsed > maxValue) {
        maxValue = parsed;
      }
    }

    return maxValue + 1;
  }

  // ==================== PATIENTS ====================

  Future<List<String>> getPatients({String search = ''}) async {
    final db = await database;
    final trimmed = search.trim();
    final rows = await db.query(
      _patientsTable,
      columns: ['name'],
      where: trimmed.isEmpty ? null : 'name LIKE ?',
      whereArgs: trimmed.isEmpty ? null : ['%$trimmed%'],
      orderBy: 'name COLLATE NOCASE ASC',
      limit: 300,
    );
    return rows.map((e) => (e['name'] as String? ?? '').trim()).toList();
  }

  Future<void> rememberPatientName(String value) async {
    final name = value.trim();
    if (name.isEmpty) {
      return;
    }
    final db = await database;
    await db.insert(_patientsTable, {
      'name': name,
      'created_at': DateTime.now().toIso8601String(),
    }, conflictAlgorithm: ConflictAlgorithm.ignore);
  }

  Future<int> updatePatient(String oldName, String newName) async {
    final db = await database;
    return db.update(
      _patientsTable,
      {'name': newName.trim()},
      where: 'name = ? COLLATE NOCASE',
      whereArgs: [oldName.trim()],
    );
  }

  Future<int> deletePatient(String name) async {
    final db = await database;
    return db.delete(
      _patientsTable,
      where: 'name = ?',
      whereArgs: [name.trim()],
    );
  }

  Future<int> deletePatients(List<String> names) async {
    if (names.isEmpty) return 0;
    final db = await database;
    final placeholders = List.filled(names.length, '?').join(',');
    return db.delete(
      _patientsTable,
      where: 'name IN ($placeholders)',
      whereArgs: names.map((e) => e.trim()).toList(),
    );
  }

  // ==================== DOCTORS ====================

  Future<List<String>> getDoctors({String search = ''}) async {
    final db = await database;
    final trimmed = search.trim();
    final rows = await db.query(
      _doctorsTable,
      columns: ['name'],
      where: trimmed.isEmpty ? null : 'name LIKE ?',
      whereArgs: trimmed.isEmpty ? null : ['%$trimmed%'],
      orderBy: 'name COLLATE NOCASE ASC',
      limit: 300,
    );
    return rows.map((e) => (e['name'] as String? ?? '').trim()).toList();
  }

  Future<void> rememberDoctorName(String value) async {
    final name = value.trim();
    if (name.isEmpty) {
      return;
    }
    final db = await database;
    await db.insert(_doctorsTable, {
      'name': name,
      'created_at': DateTime.now().toIso8601String(),
    }, conflictAlgorithm: ConflictAlgorithm.ignore);
  }

  Future<int> updateDoctor(String oldName, String newName) async {
    final db = await database;
    return db.update(
      _doctorsTable,
      {'name': newName.trim()},
      where: 'name = ? COLLATE NOCASE',
      whereArgs: [oldName.trim()],
    );
  }

  Future<int> deleteDoctor(String name) async {
    final db = await database;
    return db.delete(
      _doctorsTable,
      where: 'name = ?',
      whereArgs: [name.trim()],
    );
  }

  Future<int> deleteDoctors(List<String> names) async {
    if (names.isEmpty) return 0;
    final db = await database;
    final placeholders = List.filled(names.length, '?').join(',');
    return db.delete(
      _doctorsTable,
      where: 'name IN ($placeholders)',
      whereArgs: names.map((e) => e.trim()).toList(),
    );
  }

  // ==================== MEDICINES ====================

  Future<List<String>> getMedicines({String search = ''}) async {
    final db = await database;
    final trimmed = search.trim();
    final rows = await db.query(
      _medicinesTable,
      columns: ['name'],
      where: trimmed.isEmpty ? null : 'name LIKE ?',
      whereArgs: trimmed.isEmpty ? null : ['%$trimmed%'],
      orderBy: 'name COLLATE NOCASE ASC',
      limit: 1500,
    );
    return rows.map((e) => (e['name'] as String? ?? '').trim()).toList();
  }

  Future<void> rememberMedicineName(String value) async {
    final name = value.trim();
    if (name.isEmpty) {
      return;
    }
    final db = await database;
    await db.insert(_medicinesTable, {
      'name': name,
    }, conflictAlgorithm: ConflictAlgorithm.ignore);
  }

  Future<int> updateMedicine(String oldName, String newName) async {
    final db = await database;
    return db.update(
      _medicinesTable,
      {'name': newName.trim()},
      where: 'name = ? COLLATE NOCASE',
      whereArgs: [oldName.trim()],
    );
  }

  Future<int> deleteMedicine(String name) async {
    final db = await database;
    return db.delete(
      _medicinesTable,
      where: 'name = ?',
      whereArgs: [name.trim()],
    );
  }

  Future<int> deleteMedicines(List<String> names) async {
    if (names.isEmpty) return 0;
    final db = await database;
    final placeholders = List.filled(names.length, '?').join(',');
    return db.delete(
      _medicinesTable,
      where: 'name IN ($placeholders)',
      whereArgs: names.map((e) => e.trim()).toList(),
    );
  }

  Future<int> addMedicinesBulk(List<String> names) async {
    final db = await database;
    var count = 0;
    await db.transaction((txn) async {
      for (final raw in names) {
        final name = raw.trim();
        if (name.isNotEmpty) {
          final res = await txn.insert(
            _medicinesTable,
            {'name': name},
            conflictAlgorithm: ConflictAlgorithm.ignore,
          );
          if (res > 0) count++;
        }
      }
    });
    return count;
  }

  String _dateToYmd(DateTime date) {
    final month = date.month.toString().padLeft(2, '0');
    final day = date.day.toString().padLeft(2, '0');
    return '${date.year}-$month-$day';
  }

  Future<StoreInfo> getStoreInfo() async {
    try {
      final db = await database;
      await db.execute('''
        CREATE TABLE IF NOT EXISTS store_settings (
          id INTEGER PRIMARY KEY,
          shop_name TEXT,
          address TEXT,
          phone TEXT,
          dl_no TEXT
        )
      ''');
      final rows = await db.query('store_settings', where: 'id = 1');
      if (rows.isEmpty) {
        return const StoreInfo();
      }
      return StoreInfo.fromMap(rows.first);
    } catch (_) {
      return const StoreInfo();
    }
  }

  Future<void> saveStoreInfo(StoreInfo info) async {
    final db = await database;
    await db.execute('''
      CREATE TABLE IF NOT EXISTS store_settings (
        id INTEGER PRIMARY KEY,
        shop_name TEXT,
        address TEXT,
        phone TEXT,
        dl_no TEXT
      )
    ''');
    await db.insert(
      'store_settings',
      {'id': 1, ...info.toMap()},
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  // ==================== SEED DATA ====================

  static const List<String> _seedPatients = [
    'Aakash',
    'Aarthi',
    'Abinaya',
    'Akila',
    'Akshaya',
    'Amudha',
    'Anand',
    'Anitha',
    'Aravind',
    'Arumugam',
    'Arun Kumar',
    'Ayyappan',
    'Balaji',
    'Balamurugan',
    'Banu Priya',
    'Bharathi',
    'Bhuvaneswari',
    'Boopathi',
    'Chellappa',
    'Chitra',
    'Deepa',
    'Dhanush',
    'Dinesh',
    'Divya',
    'Elango',
    'Fathima',
    'Ganesan',
    'Gayathri',
    'Geetha',
    'Gomathi',
    'Govindaraj',
    'Gowri',
    'Hariharan',
    'Hemalatha',
    'Ilamaran',
    'Indumathi',
    'Jeeva',
    'Jothi',
    'Kalaiselvi',
    'Kannan',
    'Karpagam',
    'Karthik',
    'Karuppasamy',
    'Kavitha',
    'Keerthi',
    'Kishore',
    'Kokila',
    'Kousalya',
    'Krishnan',
    'Kumar',
    'Lakshmanan',
    'Lakshmi',
    'Madhan',
    'Madhavan',
    'Mahalakshmi',
    'Malathi',
    'Manikandan',
    'Marimuthu',
    'Meena',
    'Meenakshi',
    'Menaka',
    'Mohan',
    'Murugan',
    'Muthu',
    'Nagaraj',
    'Nandhini',
    'Natarajan',
    'Naveen',
    'Nirmala',
    'Palani',
    'Pandi',
    'Pandian',
    'Parvathi',
    'Perumal',
    'Ponmalar',
    'Poongodi',
    'Prabhu',
    'Prakash',
    'Priya',
    'Radha',
    'Radhakrishnan',
    'Ragavan',
    'Rajeswari',
    'Raji',
    'Ramesh',
    'Ramar',
    'Revathi',
    'Saranya',
    'Saravanan',
    'Sathya',
    'Sekar',
    'Selvam',
    'Selvi',
    'Senthil',
    'Shalini',
    'Shanthi',
    'Shenbagam',
    'Siva',
    'Sivakumar',
    'Sowmiya',
    'Srinivasan',
    'Subhashini',
    'Subramanian',
    'Sujatha',
    'Sumathi',
    'Sundaram',
    'Suresh',
    'Tamilselvi',
    'Thangavel',
    'Thilagavathi',
    'Udhaya',
    'Uma',
    'Vasanthi',
    'Velu',
    'Vignesh',
    'Vigneshwaran',
    'Vijay',
    'Vijaya',
    'Yamuna',
  ];

  static const List<String> _seedDoctors = [
    'Dr. R. Kumar, MBBS',
    'Dr. S. Priya, MBBS',
    'Dr. A. Suresh, MD',
    'Dr. N. Karthikeyan, MBBS',
    'Dr. V. Rajesh, MBBS',
    'Dr. P. Lakshmi, MBBS',
    'Dr. M. Arul, MD',
    'Dr. T. Dinesh, MBBS',
    'Dr. B. Meena, MBBS',
    'Dr. J. Prakash, MBBS',
    'Dr. C. Devi, MBBS',
    'Dr. G. Gopinath, MD',
    'Dr. H. Rekha, MBBS',
    'Dr. K. Senthil, MBBS',
    'Dr. L. Harini, MBBS',
    'Dr. E. Ravi, MBBS',
    'Dr. F. Shankar, MBBS',
    'Dr. U. Vasanthi, MD',
    'Dr. Y. Balamurugan, MBBS',
    'Dr. Z. Nivetha, MBBS',
  ];

  static const List<String> _seedMedicines = [
    'SPASMONIL TABLET',
    'NORLUT-N TABLET',
    'OMNI SPRAY 35GM',
    'KUF-D DX TABLET',
    'CETIRIZINE TABLET',
    'LUPISULIDE-P TABLET',
    'FLOXIP-250 TABLET',
    'COBITEX TABLET',
    'AMLIP-5 TABLET',
    'AFENAX PLUS TABLET',
    'ANALYTICA PREG CARD',
    'AMELIPARA 650 TABLET',
    'DICOLD TABLET',
    'ESOMEFOL-DSR TABLET',
    'CEFOEXPRESS 500MG TABLET',
    'MOVECIC PLUS SPRAY',
    'GEOFITCH CAPSULE',
    'DICLOMIN PAIN RELIEF GEL',
    'ACECLO-SP TABLET',
    'PARACETAMOL 500MG TABLET',
    'ALKOX-DX SYRUP',
    'ALMOX 250MG CAPSULE',
    'OMEE-20 CAPSULE',
    'ACEFENAC-P TABLET',
    'CIPLADINE POWDER',
    'COFSILS LOZENGES ORANGE',
    'ACENEXT MR TABLET',
    'TURPENTINE OIL 100ML',
    'BYZYME SYRUP 200ML',
    'APPTEX 450ML',
    'BODIZ KNEE CAP EXTRA LARGE',
    'BODIZ KNEE CAP MEDIUM',
    'HYDROGEN PEROXIDE 100ML',
    'CIPZEN FORTE TABLET',
    'JMS MEDITAPE',
    'IDEAL GRIPE WATER',
    'BODIZON COLLAR MEDIUM',
    'ERYEE-250MG TABLET',
    'ROLLER BANDAGE 10CM',
    'NUBION FORTE TABLET',
    'OMEGA B COMPLEX CAPSULE',
    'CAMPICILLIN 250MG CAPSULE',
    'HANZAPLAST REGULAR',
    'OCEAN PEARLS CAPSULE',
    'GARLIC PLUS CAPSULE',
    'CHLORAMPHENICOL EYE OINTMENT',
    'SIMCOUPIN-ZYME TABLET',
    'AMELAMET CREAM 15GM',
    'SUNSHINE SOAP 75GM',
    'OMEE COOL MINT',
    'KETO-Z SOAP 75GM',
    'STIL 500 TABLET',
    'ESKUF DX 100ML',
    'NCOLO TABLET',
    'ICHTHAMMOL GLYCERIN 15GM',
    'CLOBETA-GM CREAM',
    'COLDFREE CAPSULE',
    'DICLOLAB GEL',
    'ESKUF-LS SYRUP',
    'GENTALAB EYE/EAR DROPS',
    'VITRESON FORTE TABLET',
    'DERMI CREAM',
    'MELA CREAM',
    'FUNGINIL-D CREAM',
    'C-CEN PLUS TABLET',
    'C-CEN TABLET',
    'SILDEN JELLY',
    'LONG DRIVE SPRAY',
    'DIAPER PULL UP',
    'PANTO 40 TABLET',
    'ALMOXY 250MG CAPSULE',
    'ACID-MPS GEL',
    'TRIDERM CREAM',
    'TRIDERM PLUS CREAM',
    'KETALAB APPLICATION',
    'RUMANOL DICLO OIL',
    'GELCID MPS',
    'SAIBOL OINTMENT 15GM',
    'WALAMOX CV 375 TABLET',
    'PENTAB TABLET',
    'CIPCAL 250MG TABLET',
    'ZINCOTOP DROPS 15ML',
    'LEVOFLOXPRESS 500MG TABLET',
    'TELMIZEN 20 TABLET',
    'ZEEBEE SYRUP 10ML',
    'ZENEGRA 50MG TABLET',
    'ZENEGRA 100MG TABLET',
    'FREELEX PLUS SYRUP',
    'DERMIFORD CREAM 15GM',
    'FOURDERM CREAM 5GM',
    'CIPLADINE POWDER 10GM',
    'DISPOVAN SYRINGE 3ML',
    'OMNI GEL 10GM',
    'BIOCOF MINT 100ML',
    'REXCOF DX 100ML SYRUP',
    'CORALTULSI COLD SYRUP 100ML',
    'SOTRETROID PLUS 5GM',
    'BIOCOF MINT 60ML',
    'PRES DICLOGEL 30GM',
    'MACMOL PLUS CAPSULE',
    'ROLLER BANDAGE 5CM',
    'ROLLER BANDAGE 7.5CM',
    'SANIFEX 200ML',
    'OLUFORD CREAM 30GM',
    'SKINSHINE CREAM',
    'CEFLOX EYE/EAR DROPS',
    'CEFLOX-DEX EYE/EAR DROPS',
    'VOLIZ DICLO GEL',
    'LOPOPAR CAPSULE',
    'N-FLOX B 400MG TABLET',
    'SILVEZ PLUS CREAM',
    'BIOCHEMDRYL',
    'ALKACITRAL SYRUP',
    'BIOGESIC TABLET',
  ];
}

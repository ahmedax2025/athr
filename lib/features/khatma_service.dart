import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';

class KhatmaDedicationPerson {
  const KhatmaDedicationPerson({
    required this.name,
    this.status = 'deceased', // deceased | living
  });

  final String name;
  final String status;

  bool get isLiving => status == 'living';

  Map<String, dynamic> toJson() => {
        'name': name.trim(),
        'status': isLiving ? 'living' : 'deceased',
      };

  factory KhatmaDedicationPerson.fromJson(Map<String, dynamic> map) =>
      KhatmaDedicationPerson(
        name: (map['name'] as String? ?? '').trim(),
        status: (map['status'] as String?) == 'living' ? 'living' : 'deceased',
      );
}

class KhatmaGrammarHelper {
  const KhatmaGrammarHelper._();

  static List<KhatmaDedicationPerson> parseRecipients(
    Map<String, dynamic> roomData,
  ) {
    final rawList = roomData['dedications'];
    if (rawList is List && rawList.isNotEmpty) {
      final parsed = rawList
          .whereType<Map>()
          .map((m) => KhatmaDedicationPerson.fromJson(
              Map<String, dynamic>.from(m)))
          .where((p) => p.name.isNotEmpty)
          .toList();
      if (parsed.isNotEmpty) return parsed;
    }
    final legacy = (roomData['dedicatedTo'] as String? ?? '').trim();
    if (legacy.isNotEmpty) {
      return [KhatmaDedicationPerson(name: legacy, status: 'deceased')];
    }
    return const [];
  }

  static String formatBanner(List<KhatmaDedicationPerson> list) {
    if (list.isEmpty) return 'خالصة لوجه الله تعالى';
    final deceased = list.where((p) => !p.isLiving).toList();
    final living = list.where((p) => p.isLiving).toList();
    final segments = <String>[];
    if (deceased.isNotEmpty) {
      final names = deceased.map((e) => e.name).join(' و ');
      if (deceased.length == 1) {
        segments.add('إهداء لروح: $names');
      } else if (deceased.length == 2) {
        segments.add('إهداء لروحي: $names');
      } else {
        segments.add('إهداء لأرواح: $names');
      }
    }
    if (living.isNotEmpty) {
      final names = living.map((e) => e.name).join(' و ');
      segments.add('دعاء وهدية لـ: $names');
    }
    return segments.join(' · ');
  }

  static String buildDua(List<KhatmaDedicationPerson> list) {
    if (list.isEmpty) {
      return 'اللهم تقبّل هذه التلاوة خالصةً لوجهك الكريم، واجعل القرآن العظيم نورًا للقلب وشفاءً للصدر، واغفر لنا ولوالدينا ولسائر المسلمين.';
    }
    final deceased = list.where((p) => !p.isLiving).toList();
    final living = list.where((p) => p.isLiving).toList();
    final parts = <String>[];

    if (deceased.isNotEmpty) {
      final names = deceased.map((e) => e.name).join('، و');
      if (deceased.length == 1) {
        parts.add(
          'اللهم اجعل ثواب ما قُرئ نورًا ورحمةً في ميزان حسنات $names، اللهم اغفر له وارحمه وعافِه واعفُ عنه وأكرم نزله واجعل قبره روضة من رياض الجنة.',
        );
      } else if (deceased.length == 2) {
        parts.add(
          'اللهم اجعل ثواب ما قُرئ نورًا ورحمةً في ميزان حسنات $names، اللهم اغفر لهما وارحمهما وعافِهما واعفُ عنهما وأكرم نزلهما واجعل قبريهما روضتين من رياض الجنة.',
        );
      } else {
        parts.add(
          'اللهم اجعل ثواب ما قُرئ نورًا ورحمةً في ميزان حسنات $names، اللهم اغفر لهم وارحمهم وعافِهم واعفُ عنهم وأكرم نزلهم واجعل قبورهم رياضًا من رياض الجنة.',
        );
      }
    }

    if (living.isNotEmpty) {
      final names = living.map((e) => e.name).join('، و');
      if (living.length == 1) {
        parts.add(
          'اللهم بارك لـ$names في عمره وصحته ورزقه وأهله، واشفه وعافِه واغفر له واجعل القرآن الكريم ربيع قلبه.',
        );
      } else if (living.length == 2) {
        parts.add(
          'اللهم بارك لـ$names في عمريهما وصحتهما وأهلهما، وعافِهما واغفر لهما واجعل القرآن الكريم نورًا لقلبيهما.',
        );
      } else {
        parts.add(
          'اللهم بارك لـ$names في أعمارهم وصحتهم وأهليهم، وعافِهم واغفر لهم واجعل القرآن الكريم ربيع قلوبهم ونور صدورهم.',
        );
      }
    }

    return parts.join('\n\n');
  }

  static const scholarlyNote =
      'معلومة فقهية لطيفة: أجمع العلماء على انتفاع الأحياء والأموات بالدعاء والصدقة، وذهب جمهور الفقهاء إلى وصول ثواب القراءة إذا سُئل اللهُ إيصاله؛ فجمعك بين التلاوة والدعاء للمُهدى إليه يجمع الخير كلَّه بإذن الله.';
}

class KhatmaService {
  KhatmaService._(this.auth, this.db);
  static KhatmaService? instance;

  static Future<String?> initialize() async {
    try {
      if (Firebase.apps.isEmpty) {
        await Firebase.initializeApp();
      }
      final auth = FirebaseAuth.instance;
      var user = auth.currentUser;
      if (user == null) {
        try {
          user = await auth.authStateChanges().first.timeout(
                const Duration(seconds: 2),
                onTimeout: () => auth.currentUser,
              );
        } catch (_) {}
      }
      if (user == null) {
        await auth.signInAnonymously();
      }
      instance = KhatmaService._(auth, FirebaseFirestore.instance);
      return null;
    } catch (e) {
      return 'تعذر الاتصال بالخادم السحابي للختمات حاليًا.\nتعمل قراءة القرآن والأذكار والصلاة والتسبيح كاملة دون إنترنت.\n(${friendlyFirebaseError(e)})';
    }
  }

  static String friendlyFirebaseError(Object error) {
    final raw = error.toString();
    if (raw.contains('permission-denied')) {
      return 'لا تملك صلاحية لهذا الإجراء أو لم تكتمل قواعد الخادم';
    }
    if (raw.contains('unavailable') || raw.contains('network')) {
      return 'تأكد من اتصالك بالإنترنت ثم حاول مرة أخرى';
    }
    if (raw.contains('not-found')) return 'الختمة غير موجودة أو حُذفت';
    if (raw.contains('already-exists')) return 'تم تنفيذ هذا الطلب مسبقًا';
    if (raw.contains('Bad state:')) {
      return raw.replaceFirst('Bad state: ', '').trim();
    }
    return raw.replaceFirst('Exception: ', '').trim();
  }

  final FirebaseAuth auth;
  final FirebaseFirestore db;

  String get uid => auth.currentUser!.uid;

  CollectionReference<Map<String, dynamic>> get rooms =>
      db.collection('khatmas');

  Stream<QuerySnapshot<Map<String, dynamic>>> myRooms() => rooms
      .where('memberIds', arrayContains: uid)
      .snapshots();

  Stream<QuerySnapshot<Map<String, dynamic>>> publicRooms() => rooms
      .where('privacy', isEqualTo: 'public')
      .where('closed', isEqualTo: false)
      .limit(40)
      .snapshots();

  /// Evenly distributes incomplete parts across members while respecting already
  /// completed parts and optionally locking manual assignments.
  static Map<String, String> distributeParts(
    List<String> memberIds, {
    Map<String, String> existing = const {},
    Set<int> completed = const {},
  }) {
    if (memberIds.isEmpty) return {};
    final next = <String, String>{};
    final remaining = <int>[];

    for (var part = 1; part <= 30; part++) {
      final key = '$part';
      final current = existing[key];
      if (completed.contains(part) &&
          current != null &&
          memberIds.contains(current)) {
        next[key] = current;
      } else {
        remaining.add(part);
      }
    }

    for (var i = 0; i < remaining.length; i++) {
      next['${remaining[i]}'] = memberIds[i % memberIds.length];
    }
    return next;
  }

  Future<String> create({
    required String title,
    required String name,
    String description = '',
    List<KhatmaDedicationPerson> dedications = const [],
    String dedicatedTo = '',
    required bool isPublic,
    required bool auto,
    required int capacity,
    DateTime? startDate,
    required DateTime deadline,
    bool startImmediately = true,
  }) async {
    if (title.trim().length < 3 ||
        name.trim().length < 2 ||
        capacity < 2 ||
        capacity > 30) {
      throw StateError('تحقق من اسم الختمة واسمك وعدد المشاركين (2 - 30)');
    }
    final cleanDedications = dedications
        .where((d) => d.name.trim().isNotEmpty)
        .map((d) => d.toJson())
        .toList();
    final legacyDedStr = cleanDedications.isNotEmpty
        ? cleanDedications.map((m) => m['name'] as String).join(' و ')
        : dedicatedTo.trim();

    final rnd = DateTime.now().microsecondsSinceEpoch;
    var code = '${100000 + (rnd % 900000)}';
    for (var attempt = 0; attempt < 5; attempt++) {
      final candidate = '${100000 + ((rnd + attempt * 7919) % 900000)}';
      try {
        final snap = await rooms.doc(candidate).get();
        if (!snap.exists) {
          code = candidate;
          break;
        }
      } catch (_) {
        code = candidate;
        break;
      }
    }
    final room = rooms.doc(code);
    final batch = db.batch();
    final initialParts = auto ? List.generate(30, (i) => i + 1) : <int>[];
    final initialAssignments = auto
        ? {for (var i = 1; i <= 30; i++) '$i': uid}
        : <String, String>{};
    final unassigned = auto ? <int>[] : List.generate(30, (i) => i + 1);

    batch.set(room, {
      'title': title.trim(),
      if (description.trim().isNotEmpty) 'description': description.trim(),
      if (legacyDedStr.isNotEmpty) 'dedicatedTo': legacyDedStr,
      'dedications': cleanDedications,
      'dedicationLocked': startImmediately,
      'creatorId': uid,
      'code': room.id,
      'privacy': isPublic ? 'public' : 'private',
      'distribution': auto ? 'auto' : 'manual',
      'capacity': capacity,
      'startDate': Timestamp.fromDate(startDate ?? DateTime.now()),
      'deadline': Timestamp.fromDate(deadline),
      'createdAt': FieldValue.serverTimestamp(),
      'started': startImmediately,
      'closed': false,
      'memberIds': [uid],
      'memberCount': 1,
      'assignments': initialAssignments,
      'unassignedParts': unassigned,
      'distributionRevision': 1,
      'completedParts': <int>[],
    });
    batch.set(room.collection('members').doc(uid), {
      'name': name.trim(),
      'parts': initialParts,
      'completed': <int>[],
      'slot': 0,
      'joinedAt': FieldValue.serverTimestamp(),
      'lastActiveAt': FieldValue.serverTimestamp(),
    });
    await batch.commit();
    try {
      await _logActivity(room.id, 'أنشأ ${name.trim()} الختمة الجماعية');
    } catch (_) {}
    return room.id;
  }

  /// Updates recipients ONLY before the Khatma is started. Once started,
  /// dedication is permanently locked for authenticity.
  Future<void> updateDedicationsBeforeStart(
    String code,
    List<KhatmaDedicationPerson> dedications,
  ) async {
    final room = rooms.doc(code);
    await db.runTransaction((tx) async {
      final snap = await tx.get(room);
      final data = snap.data();
      if (data == null || data['creatorId'] != uid) {
        throw StateError('مالك الختمة فقط يمكنه تعديل الإهداء');
      }
      if (data['started'] == true || data['dedicationLocked'] == true) {
        throw StateError('لا يمكن تعديل الإهداء بعد بدء الختمة');
      }
      final list = dedications
          .where((p) => p.name.trim().isNotEmpty)
          .map((p) => p.toJson())
          .toList();
      final legacy = list.map((e) => e['name'] as String).join(' و ');
      tx.update(room, {
        'dedications': list,
        'dedicatedTo': legacy,
      });
    });
  }

  Future<void> startKhatma(String code) async {
    final room = rooms.doc(code);
    await db.runTransaction((tx) async {
      final data = (await tx.get(room)).data();
      if (data == null || data['creatorId'] != uid) {
        throw StateError('مالك الختمة فقط يبدأ الختمة');
      }
      tx.update(room, {
        'started': true,
        'dedicationLocked': true,
        'startedAt': FieldValue.serverTimestamp(),
      });
    });
    await _logActivity(code, 'بدأت الختمة رسميًا وقُفل الإهداء');
  }

  /// Extracts a clean room code from either raw code or `athr://khatma/CODE` link.
  static String normalizeCode(String raw) {
    final trimmed = raw.trim();
    final match = RegExp(r'khatma/([A-Za-z0-9_-]+)').firstMatch(trimmed);
    if (match != null) return match.group(1)!;
    return trimmed;
  }

  Future<void> requestJoin(String rawCode, String name) async {
    final code = normalizeCode(rawCode);
    if (code.length < 4) throw StateError('رمز الدعوة غير صالح');
    if (name.trim().length < 2) {
      throw StateError('اكتب اسمًا من حرفين على الأقل');
    }
    final room = rooms.doc(code);
    await db.runTransaction((tx) async {
      final snap = await tx.get(room);
      final data = snap.data();
      if (data == null) throw StateError('رمز الختمة غير صحيح أو غير موجود');
      if (data['closed'] == true) {
        throw StateError('هذه الختمة مغلقة حاليًا');
      }
      final deadline = (data['deadline'] as Timestamp?)?.toDate();
      if (deadline != null && deadline.isBefore(DateTime.now())) {
        throw StateError('انتهى الموعد المستهدف لهذه الختمة');
      }
      final members = List<String>.from(data['memberIds'] as List);
      if (members.contains(uid)) {
        throw StateError('أنت مشترك في هذه الختمة بالفعل');
      }
      if (members.length >= (data['capacity'] as int)) {
        throw StateError('اكتمل عدد المشاركين في هذه الختمة');
      }
      final request = room.collection('requests').doc(uid);
      final reqSnap = await tx.get(request);
      if (reqSnap.exists && reqSnap.data()?['status'] == 'pending') {
        throw StateError('تم إرسال طلبك مسبقًا وهو بانتظار موافقة المنشئ');
      }
      tx.set(request, {
        'name': name.trim(),
        'status': 'pending',
        'requestedAt': FieldValue.serverTimestamp(),
      });
    });
  }

  Future<void> approve(String code, String applicant) async {
    final room = rooms.doc(code);
    final request = room.collection('requests').doc(applicant);
    final member = room.collection('members').doc(applicant);
    var approvedName = 'مشارك جديد';
    await db.runTransaction((tx) async {
      final roomData = (await tx.get(room)).data();
      final requestData = (await tx.get(request)).data();
      if (roomData == null ||
          roomData['creatorId'] != uid ||
          roomData['closed'] == true ||
          requestData?['status'] != 'pending') {
        throw StateError('لا يمكن قبول هذا الطلب');
      }
      approvedName = requestData!['name'] as String? ?? 'مشارك جديد';
      final members = List<String>.from(roomData['memberIds'] as List);
      if (members.length >= (roomData['capacity'] as int)) {
        throw StateError('اكتمل العدد');
      }
      if (members.contains(applicant)) {
        throw StateError('هذا الشخص مشترك بالفعل');
      }
      final assignments =
          Map<String, String>.from(roomData['assignments'] as Map);
      final auto = roomData['distribution'] == 'auto';
      final oldMembers = <String, DocumentSnapshot<Map<String, dynamic>>>{};
      if (auto) {
        for (final id in members) {
          oldMembers[id] = await tx.get(room.collection('members').doc(id));
        }
      }
      members.add(applicant);
      final balanced = auto
          ? distributeParts(
              members,
              existing: assignments,
              completed: Set<int>.from(roomData['completedParts'] as List),
            )
          : assignments;
      final unassigned = List<int>.generate(30, (i) => i + 1)
          .where((p) => balanced['$p'] == null)
          .toList();
      final rev = (roomData['distributionRevision'] as num?)?.toInt() ?? 0;

      tx.update(room, {
        'memberIds': members,
        'memberCount': members.length,
        'assignments': balanced,
        'unassignedParts': unassigned,
        'distributionRevision': rev + 1,
        'started': true,
        'dedicationLocked': true,
      });
      if (auto) {
        for (final entry in oldMembers.entries) {
          final parts = List.generate(30, (i) => i + 1)
              .where((part) => balanced['$part'] == entry.key)
              .toList();
          tx.update(entry.value.reference, {'parts': parts});
        }
      }
      final newParts = List.generate(30, (i) => i + 1)
          .where((part) => balanced['$part'] == applicant)
          .toList();
      tx.set(member, {
        'name': approvedName,
        'parts': newParts,
        'completed': <int>[],
        'slot': members.length - 1,
        'joinedAt': FieldValue.serverTimestamp(),
      });
      tx.update(request, {'status': 'approved'});
    });
    await _logActivity(code, 'انضم $approvedName إلى الختمة');
  }

  Future<void> reject(String code, String applicant) async {
    final room = rooms.doc(code);
    final data = (await room.get()).data();
    if (data?['creatorId'] != uid) {
      throw StateError('مالك الختمة فقط يرفض الطلبات');
    }
    await room
        .collection('requests')
        .doc(applicant)
        .update({'status': 'rejected'});
  }

  /// Lets any joined member volunteer to take an unassigned incomplete part.
  Future<void> volunteerForPart(String code, int part) async {
    if (part < 1 || part > 30) throw RangeError.range(part, 1, 30);
    final room = rooms.doc(code);
    final member = room.collection('members').doc(uid);
    var myName = 'مشارك';
    await db.runTransaction((tx) async {
      final data = (await tx.get(room)).data();
      final memberData = (await tx.get(member)).data();
      if (data == null || data['closed'] == true || memberData == null) {
        throw StateError('التطوع غير متاح في هذه الختمة');
      }
      myName = memberData['name'] as String? ?? 'مشارك';
      final completed = List<int>.from(data['completedParts'] as List);
      if (completed.contains(part)) {
        throw StateError('هذا الجزء مكتمل بالفعل');
      }
      final assignments = Map<String, dynamic>.from(data['assignments'] as Map);
      if (assignments['$part'] != null) {
        throw StateError('تم حجز هذا الجزء بالفعل');
      }
      assignments['$part'] = uid;
      final parts = List<int>.from(memberData['parts'] as List);
      if (!parts.contains(part)) {
        parts.add(part);
        parts.sort();
      }
      final unassigned = List<int>.generate(30, (i) => i + 1)
          .where((p) => assignments['$p'] == null)
          .toList();
      final rev = (data['distributionRevision'] as num?)?.toInt() ?? 0;

      tx.update(room, {
        'assignments': assignments,
        'unassignedParts': unassigned,
        'distributionRevision': rev + 1,
      });
      tx.update(member, {'parts': parts});
    });
    await _logActivity(code, 'تطوّع $myName لقراءة الجزء $part');
  }

  Future<void> assign(String code, String applicant, int part) async {
    if (part < 1 || part > 30) throw RangeError.range(part, 1, 30);
    final room = rooms.doc(code);
    final member = room.collection('members').doc(applicant);
    await db.runTransaction((tx) async {
      final data = (await tx.get(room)).data();
      final memberData = (await tx.get(member)).data();
      if (data == null ||
          data['creatorId'] != uid ||
          data['closed'] == true ||
          memberData == null) {
        throw StateError('التوزيع غير متاح');
      }
      final assignments = Map<String, dynamic>.from(data['assignments'] as Map);
      final previousOwner = assignments['$part'];
      if (previousOwner != null && previousOwner != applicant) {
        throw StateError('الجزء مخصص لمشارك آخر — استخدم إعادة التوزيع');
      }
      final completed = List<int>.from(data['completedParts'] as List);
      if (completed.contains(part)) {
        throw StateError('الجزء مكتمل بالفعل');
      }
      assignments['$part'] = applicant;
      final parts = List<int>.from(memberData['parts'] as List);
      if (!parts.contains(part)) {
        parts.add(part);
        parts.sort();
      }
      final unassigned = List<int>.generate(30, (i) => i + 1)
          .where((p) => assignments['$p'] == null)
          .toList();
      final rev = (data['distributionRevision'] as num?)?.toInt() ?? 0;

      tx.update(room, {
        'assignments': assignments,
        'unassignedParts': unassigned,
        'distributionRevision': rev + 1,
        'started': true,
        'dedicationLocked': true,
      });
      tx.update(member, {'parts': parts});
    });
  }

  Future<void> reassign(String code, int part, String nextUid) async {
    final room = rooms.doc(code);
    final nextMember = room.collection('members').doc(nextUid);
    await db.runTransaction((tx) async {
      final data = (await tx.get(room)).data();
      final nextData = (await tx.get(nextMember)).data();
      if (data == null ||
          data['creatorId'] != uid ||
          data['closed'] == true ||
          nextData == null) {
        throw StateError('إعادة التخصيص غير متاحة');
      }
      final completed = List<int>.from(data['completedParts'] as List);
      if (completed.contains(part)) {
        throw StateError('لا يمكن نقل جزء مكتمل');
      }
      final assignments = Map<String, dynamic>.from(data['assignments'] as Map);
      final prevUid = assignments['$part'] as String?;
      if (prevUid == nextUid) return;
      if (prevUid != null) {
        final prevDoc = room.collection('members').doc(prevUid);
        final prevData = (await tx.get(prevDoc)).data();
        if (prevData != null) {
          final prevParts = List<int>.from(prevData['parts'] as List)
            ..remove(part);
          tx.update(prevDoc, {'parts': prevParts});
        }
      }
      assignments['$part'] = nextUid;
      final nextParts = List<int>.from(nextData['parts'] as List);
      if (!nextParts.contains(part)) {
        nextParts.add(part);
        nextParts.sort();
      }
      final unassigned = List<int>.generate(30, (i) => i + 1)
          .where((p) => assignments['$p'] == null)
          .toList();
      final rev = (data['distributionRevision'] as num?)?.toInt() ?? 0;

      tx.update(room, {
        'assignments': assignments,
        'unassignedParts': unassigned,
        'distributionRevision': rev + 1,
      });
      tx.update(nextMember, {'parts': nextParts});
    });
  }

  /// Sends a part transfer request to another member with double-send prevention
  /// using deterministic document ID `part_<part>`.
  Future<void> requestPartTransfer({
    required String code,
    required int part,
    required String toUid,
    required String toName,
    required String fromName,
  }) async {
    if (toUid == uid) throw StateError('لا يمكنك تحويل الجزء لنفسك');
    final room = rooms.doc(code);
    final transferDoc = room.collection('transfers').doc('part_$part');
    var roomTitle = 'ختمة جماعية';
    await db.runTransaction((tx) async {
      final roomData = (await tx.get(room)).data();
      final existing = await tx.get(transferDoc);
      if (roomData == null || roomData['closed'] == true) {
        throw StateError('هذه الختمة مغلقة حاليًا');
      }
      roomTitle = roomData['title'] as String? ?? roomTitle;
      final completed = List<int>.from(roomData['completedParts'] as List);
      if (completed.contains(part)) {
        throw StateError('هذا الجزء مكتمل ولا يمكن تحويله');
      }
      final assignments =
          Map<String, dynamic>.from(roomData['assignments'] as Map);
      if (assignments['$part'] != uid) {
        throw StateError('أنت لست صاحب هذا الجزء حاليًا');
      }
      final memberIds = List<String>.from(roomData['memberIds'] as List);
      if (!memberIds.contains(toUid)) {
        throw StateError('المستلم غير مشترك في هذه الختمة');
      }
      if (existing.exists && existing.data()?['status'] == 'pending') {
        throw StateError('يوجد طلب تحويل معلق بالفعل لهذا الجزء');
      }
      tx.set(transferDoc, {
        'part': part,
        'fromUid': uid,
        'fromName': fromName,
        'toUid': toUid,
        'toName': toName,
        'status': 'pending',
        'createdAt': FieldValue.serverTimestamp(),
      });
    });

    // Best-effort inbox notification document for recipient
    try {
      await db
          .collection('users')
          .doc(toUid)
          .collection('khatmaNotifications')
          .add({
        'type': 'part_transfer',
        'code': code,
        'part': part,
        'title': 'طلب تحويل جزء في "$roomTitle"',
        'body': 'أرسل لك $fromName الجزء $part للقراءة.',
        'read': false,
        'createdAt': FieldValue.serverTimestamp(),
      });
    } catch (_) {}
  }

  /// Atomically accepts or declines a pending part transfer, validating live
  /// ownership and completion state to avoid conflicts.
  Future<void> respondToTransfer({
    required String code,
    required int part,
    required bool accept,
  }) async {
    final room = rooms.doc(code);
    final transferDoc = room.collection('transfers').doc('part_$part');
    var activityMsg = '';
    await db.runTransaction((tx) async {
      final roomData = (await tx.get(room)).data();
      final trData = (await tx.get(transferDoc)).data();
      if (roomData == null ||
          roomData['closed'] == true ||
          trData == null ||
          trData['status'] != 'pending' ||
          trData['toUid'] != uid) {
        throw StateError('انتهت صلاحية طلب التحويل أو لم يعد متاحًا');
      }
      if (!accept) {
        tx.update(transferDoc, {
          'status': 'declined',
          'respondedAt': FieldValue.serverTimestamp(),
        });
        return;
      }
      final fromUid = trData['fromUid'] as String;
      final completed = List<int>.from(roomData['completedParts'] as List);
      if (completed.contains(part)) {
        tx.update(transferDoc, {'status': 'invalidated_completed'});
        throw StateError('اكتمل هذا الجزء قبل قبول التحويل');
      }
      final assignments =
          Map<String, dynamic>.from(roomData['assignments'] as Map);
      if (assignments['$part'] != fromUid) {
        tx.update(transferDoc, {'status': 'invalidated_reassigned'});
        throw StateError('تغير مالك هذا الجزء قبل القبول');
      }
      final fromMember = room.collection('members').doc(fromUid);
      final toMember = room.collection('members').doc(uid);
      final fromData = (await tx.get(fromMember)).data();
      final toData = (await tx.get(toMember)).data();
      if (fromData == null || toData == null) {
        throw StateError('أحد الطرفين غادر الختمة');
      }
      final fromParts = List<int>.from(fromData['parts'] as List)..remove(part);
      final toParts = List<int>.from(toData['parts'] as List);
      if (!toParts.contains(part)) {
        toParts.add(part);
        toParts.sort();
      }
      assignments['$part'] = uid;
      final rev = (roomData['distributionRevision'] as num?)?.toInt() ?? 0;

      tx.update(fromMember, {'parts': fromParts});
      tx.update(toMember, {'parts': toParts});
      tx.update(room, {
        'assignments': assignments,
        'distributionRevision': rev + 1,
      });
      tx.update(transferDoc, {
        'status': 'accepted',
        'respondedAt': FieldValue.serverTimestamp(),
      });
      activityMsg =
          'قبل ${trData['toName'] ?? 'مشارك'} تحويل الجزء $part من ${trData['fromName'] ?? 'مشارك'}';
    });
    if (activityMsg.isNotEmpty) {
      await _logActivity(code, activityMsg);
    }
  }

  Future<void> cancelPartTransfer(String code, int part) async {
    final transferDoc =
        rooms.doc(code).collection('transfers').doc('part_$part');
    await db.runTransaction((tx) async {
      final data = (await tx.get(transferDoc)).data();
      if (data == null || data['fromUid'] != uid || data['status'] != 'pending') {
        throw StateError('لا يوجد طلب تحويل معلّق لإلغائه');
      }
      tx.update(transferDoc, {
        'status': 'cancelled',
        'respondedAt': FieldValue.serverTimestamp(),
      });
    });
  }

  Future<void> removeMember(String code, String memberUid) async {
    if (memberUid == uid) throw StateError('استخدم مغادرة الختمة للمالك');
    final room = rooms.doc(code);
    final memberDoc = room.collection('members').doc(memberUid);
    await db.runTransaction((tx) async {
      final data = (await tx.get(room)).data();
      final mData = (await tx.get(memberDoc)).data();
      if (data == null || data['creatorId'] != uid || mData == null) {
        throw StateError('تعذر إزالة المشارك');
      }
      final completed = List<int>.from(data['completedParts'] as List);
      final members = List<String>.from(data['memberIds'] as List)
        ..remove(memberUid);
      final assignments = Map<String, dynamic>.from(data['assignments'] as Map);
      for (final p in List<int>.from(mData['parts'] as List)) {
        if (!completed.contains(p)) {
          assignments.remove('$p');
        }
      }
      final unassigned = List<int>.generate(30, (i) => i + 1)
          .where((p) => assignments['$p'] == null)
          .toList();
      final rev = (data['distributionRevision'] as num?)?.toInt() ?? 0;

      tx.update(room, {
        'memberIds': members,
        'memberCount': members.length,
        'assignments': assignments,
        'unassignedParts': unassigned,
        'distributionRevision': rev + 1,
      });
      tx.delete(memberDoc);
    });
  }

  Future<void> leaveKhatma(String code) async {
    final room = rooms.doc(code);
    final memberDoc = room.collection('members').doc(uid);
    await db.runTransaction((tx) async {
      final data = (await tx.get(room)).data();
      final mData = (await tx.get(memberDoc)).data();
      if (data == null || mData == null) return;
      if (data['creatorId'] == uid) {
        throw StateError('لا يمكن لمالك الختمة مغادرتها — يمكنك إغلاقها');
      }
      final completed = List<int>.from(data['completedParts'] as List);
      final members = List<String>.from(data['memberIds'] as List)..remove(uid);
      final assignments = Map<String, dynamic>.from(data['assignments'] as Map);
      for (final p in List<int>.from(mData['parts'] as List)) {
        if (!completed.contains(p)) {
          assignments.remove('$p');
        }
      }
      final unassigned = List<int>.generate(30, (i) => i + 1)
          .where((p) => assignments['$p'] == null)
          .toList();

      tx.update(room, {
        'memberIds': members,
        'memberCount': members.length,
        'assignments': assignments,
        'unassignedParts': unassigned,
      });
      tx.delete(memberDoc);
    });
  }

  Future<void> extendDeadline(String code, DateTime newDeadline) async {
    final room = rooms.doc(code);
    final data = (await room.get()).data();
    if (data?['creatorId'] != uid || data?['closed'] == true) {
      throw StateError('مالك الختمة فقط يعدّل الموعد');
    }
    await room.update({'deadline': Timestamp.fromDate(newDeadline)});
  }

  final Set<String> _touchedCodes = {};

  Future<void> touchLastActive(String code) async {
    if (_touchedCodes.contains(code)) return;
    _touchedCodes.add(code);
    try {
      await rooms
          .doc(code)
          .collection('members')
          .doc(uid)
          .update({'lastActiveAt': FieldValue.serverTimestamp()});
    } catch (_) {}
  }

  Future<void> remind(
    String code,
    String recipient, {
    String? customMessage,
  }) async {
    final room = rooms.doc(code);
    final data = (await room.get()).data();
    if (data == null ||
        data['creatorId'] != uid ||
        data['closed'] == true ||
        !(data['memberIds'] as List).contains(recipient) ||
        recipient == uid) {
      throw StateError('التذكير غير متاح');
    }
    final reminder = room.collection('reminders').doc(recipient);
    await db.runTransaction((tx) async {
      final old = await tx.get(reminder);
      final last = (old.data()?['sentAt'] as Timestamp?)?.toDate();
      if (last != null &&
          DateTime.now().difference(last) < const Duration(hours: 12)) {
        throw StateError('يمكن إرسال تذكير جديد بعد 12 ساعة');
      }
      tx.set(reminder, {
        'senderId': uid,
        'sentAt': FieldValue.serverTimestamp(),
      });
    });
    final msg = (customMessage ?? '').trim().isNotEmpty
        ? customMessage!.trim()
        : 'نذكّرك بلطف بإتمام وردك في ختمة «${data['title'] ?? 'الختمة'}»';
    try {
      await db
          .collection('users')
          .doc(recipient)
          .collection('khatmaNotifications')
          .add({
        'title': 'تذكير من مالك الختمة · ${data['title'] ?? ''}',
        'body': msg,
        'read': false,
        'khatmaCode': code,
        'createdAt': FieldValue.serverTimestamp(),
      });
    } catch (_) {}
  }

  /// Atomically completes an assigned part, returning whether all 30 parts
  /// are now completed.
  Future<bool> complete(String code, int part) async {
    final room = rooms.doc(code);
    final member = room.collection('members').doc(uid);
    final transferDoc = room.collection('transfers').doc('part_$part');
    var completedAll = false;
    var memberName = 'مشارك';
    await db.runTransaction((tx) async {
      final roomData = (await tx.get(room)).data();
      final memberData = (await tx.get(member)).data();
      final trSnap = await tx.get(transferDoc);
      if (roomData == null ||
          roomData['closed'] == true ||
          memberData == null ||
          !(memberData['parts'] as List).contains(part)) {
        throw StateError('هذا الجزء غير مخصص لك');
      }
      memberName = memberData['name'] as String? ?? 'مشارك';
      final completed = List<int>.from(memberData['completed'] as List);
      if (completed.contains(part)) {
        completedAll = (roomData['completedParts'] as List).length >= 30;
        return;
      }
      final all = List<int>.from(roomData['completedParts'] as List);
      if (all.contains(part)) throw StateError('الجزء مكتمل بالفعل');
      completed.add(part);
      all.add(part);
      completedAll = all.length >= 30;
      tx.update(member, {'completed': completed});
      tx.update(room, {'completedParts': all});
      if (trSnap.exists && trSnap.data()?['status'] == 'pending') {
        tx.update(transferDoc, {'status': 'invalidated_completed'});
      }
    });
    await _logActivity(code, 'أتم $memberName قراءة الجزء $part');
    return completedAll;
  }

  Future<void> updateDeadline(String code, DateTime newDeadline) async {
    final room = rooms.doc(code);
    await room.update({'deadline': Timestamp.fromDate(newDeadline)});
    try {
      await _logActivity(code, 'تم تحديث موعد انتهاء الختمة');
    } catch (_) {}
  }

  Future<void> close(String code) async {
    final room = rooms.doc(code);
    final data = (await room.get()).data();
    if (data?['creatorId'] != uid) {
      throw StateError('مالك الختمة فقط يمكنه إغلاقها');
    }
    await room.update({
      'closed': true,
      'closedAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> deleteClosed(String code) async {
    final room = rooms.doc(code);
    final data = (await room.get()).data();
    if (data == null || data['creatorId'] != uid) {
      throw StateError('مالك الختمة فقط يمكنه حذفها');
    }
    for (final collection in [
      'members',
      'requests',
      'reminders',
      'transfers',
      'activity',
    ]) {
      while (true) {
        final docs = await room.collection(collection).limit(400).get();
        if (docs.docs.isEmpty) break;
        final batch = db.batch();
        for (final doc in docs.docs) {
          batch.delete(doc.reference);
        }
        await batch.commit();
      }
    }
    await room.delete();
  }

  Future<void> _logActivity(String code, String text) async {
    try {
      await rooms.doc(code).collection('activity').add({
        'text': text,
        'uid': uid,
        'createdAt': FieldValue.serverTimestamp(),
      });
    } catch (_) {}
  }
}

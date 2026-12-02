import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'part_distribution.dart';

class KhatmaService {
  KhatmaService._();
  static KhatmaService? instance;

  static Future<String?> initialize() async {
    const apiKey = String.fromEnvironment('FIREBASE_API_KEY');
    const appId = String.fromEnvironment('FIREBASE_APP_ID');
    const sender = String.fromEnvironment('FIREBASE_SENDER_ID');
    const project = String.fromEnvironment('FIREBASE_PROJECT_ID');

    try {
      if (Firebase.apps.isEmpty) {
        if ([apiKey, appId, sender, project].every((s) => s.isNotEmpty)) {
          await Firebase.initializeApp(
            options: const FirebaseOptions(
              apiKey: apiKey,
              appId: appId,
              messagingSenderId: sender,
              projectId: project,
            ),
          );
        } else {
          await Firebase.initializeApp();
        }
      }
      FirebaseFirestore.instance.settings = const Settings(
        persistenceEnabled: true,
      );
      if (FirebaseAuth.instance.currentUser == null) {
        await FirebaseAuth.instance.signInAnonymously();
      }
      instance = KhatmaService._();
      return null;
    } on FirebaseException catch (e) {
      return friendlyFirebaseError(e);
    } catch (e) {
      if ([apiKey, appId, sender, project].any((s) => s.isEmpty)) {
        return 'ربط الختمات والخدمات السحابية يحتاج تهيئة مشروع Firebase قبل التفعيل.';
      }
      return 'تعذر الاتصال بالخدمة السحابية: $e';
    }
  }

  static String friendlyFirebaseError(Object error) {
    if (error is FirebaseException) {
      return switch (error.code) {
        'permission-denied' =>
          'ليست لديك صلاحية تنفيذ هذه العملية أو انتهت الجلسة.',
        'unavailable' => 'لا يوجد اتصال بالخادم حاليًا؛ يمكنك المحاولة عند عودة الشبكة.',
        'aborted' => 'حدث تحديث متزامن من مستخدم آخر؛ أعد المحاولة الآن.',
        'not-found' => 'لم يُعثر على الختمة أو رمز الدعوة غير صحيح.',
        'failed-precondition' => 'العملية غير متاحة وفق الحالة الحالية للختمة.',
        'invalid-argument' => 'البيانات المدخلة غير صالحة؛ تأكد من الحقول المطلوبة.',
        _ => error.message ?? 'تعذر إتمام العملية (${error.code})',
      };
    }
    if (error is StateError) return error.message;
    return '$error';
  }

  FirebaseFirestore get db => FirebaseFirestore.instance;
  String get uid => FirebaseAuth.instance.currentUser!.uid;
  CollectionReference<Map<String, dynamic>> get rooms =>
      db.collection('khatmas');

  Stream<QuerySnapshot<Map<String, dynamic>>> publicRooms() =>
      rooms.where('privacy', isEqualTo: 'public').snapshots();

  Stream<QuerySnapshot<Map<String, dynamic>>> myRooms() =>
      rooms.where('memberIds', arrayContains: uid).snapshots();

  Future<String> create({
    required String title,
    required String name,
    String description = '',
    String dedicatedTo = '',
    required bool isPublic,
    required bool auto,
    required int capacity,
    DateTime? startDate,
    required DateTime deadline,
  }) async {
    if (title.trim().length < 3 ||
        name.trim().length < 2 ||
        capacity < 2 ||
        capacity > 30) {
      throw StateError('تحقق من اسم الختمة واسمك وعدد المشاركين (2 - 30)');
    }
    final room = rooms.doc();
    final batch = db.batch();
    final initialParts = auto
        ? List.generate(30, (i) => i + 1)
        : <int>[];
    final initialAssignments = auto
        ? {for (var i = 1; i <= 30; i++) '$i': uid}
        : <String, String>{};

    batch.set(room, {
      'title': title.trim(),
      if (description.trim().isNotEmpty) 'description': description.trim(),
      if (dedicatedTo.trim().isNotEmpty) 'dedicatedTo': dedicatedTo.trim(),
      'creatorId': uid,
      'code': room.id,
      'privacy': isPublic ? 'public' : 'private',
      'distribution': auto ? 'auto' : 'manual',
      'capacity': capacity,
      'startDate': Timestamp.fromDate(startDate ?? DateTime.now()),
      'deadline': Timestamp.fromDate(deadline),
      'createdAt': FieldValue.serverTimestamp(),
      'started': true,
      'closed': false,
      'memberIds': [uid],
      'memberCount': 1,
      'assignments': initialAssignments,
      'completedParts': <int>[],
    });
    batch.set(room.collection('members').doc(uid), {
      'name': name.trim(),
      'parts': initialParts,
      'completed': <int>[],
      'slot': 0,
      'joinedAt': FieldValue.serverTimestamp(),
    });
    await batch.commit();
    return room.id;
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
    await db.runTransaction((tx) async {
      final roomData = (await tx.get(room)).data();
      final requestData = (await tx.get(request)).data();
      if (roomData == null ||
          roomData['creatorId'] != uid ||
          roomData['closed'] == true ||
          requestData?['status'] != 'pending') {
        throw StateError('لا يمكن قبول هذا الطلب');
      }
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
      tx.update(room, {
        'memberIds': members,
        'memberCount': members.length,
        'assignments': balanced,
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
        'name': requestData!['name'],
        'parts': newParts,
        'completed': <int>[],
        'slot': members.length - 1,
        'joinedAt': FieldValue.serverTimestamp(),
      });
      tx.update(request, {'status': 'approved'});
    });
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
      final parts = List<int>.from(memberData['parts'] as List);
      if (parts.contains(part)) return;
      parts.add(part);
      assignments['$part'] = applicant;
      tx.update(member, {'parts': parts});
      tx.update(room, {'assignments': assignments});
    });
  }

  Future<void> reassign(String code, int part, String nextUid) async {
    final room = rooms.doc(code);
    await db.runTransaction((tx) async {
      final data = (await tx.get(room)).data();
      if (data == null ||
          data['creatorId'] != uid ||
          data['closed'] == true ||
          (data['completedParts'] as List).contains(part)) {
        throw StateError('لا يمكن إعادة توزيع جزء مكتمل أو ختمة مغلقة');
      }
      final assignments = Map<String, dynamic>.from(data['assignments'] as Map);
      final previousUid = assignments['$part'] as String?;
      if (previousUid == null ||
          previousUid == nextUid ||
          !(data['memberIds'] as List).contains(nextUid)) {
        throw StateError('اختر مشاركًا آخر داخل الختمة');
      }
      final previousRef = room.collection('members').doc(previousUid);
      final nextRef = room.collection('members').doc(nextUid);
      final oldData = (await tx.get(previousRef)).data();
      final nextData = (await tx.get(nextRef)).data();
      if (oldData == null ||
          nextData == null ||
          (oldData['completed'] as List).contains(part)) {
        throw StateError('لا يمكن نقل هذا الجزء');
      }
      final oldParts = List<int>.from(oldData['parts'] as List)..remove(part);
      final nextParts = List<int>.from(nextData['parts'] as List);
      if (!nextParts.contains(part)) nextParts.add(part);
      assignments['$part'] = nextUid;
      tx.update(previousRef, {'parts': oldParts});
      tx.update(nextRef, {'parts': nextParts});
      tx.update(room, {'assignments': assignments});
    });
  }

  Future<void> removeMember(String code, String memberUid) async {
    final room = rooms.doc(code);
    await db.runTransaction((tx) async {
      final data = (await tx.get(room)).data();
      if (data == null ||
          data['creatorId'] != uid ||
          data['closed'] == true ||
          memberUid == uid) {
        throw StateError('لا يمكن إزالة هذا المشارك');
      }
      final members = List<String>.from(data['memberIds'] as List);
      if (!members.contains(memberUid)) {
        throw StateError('المشارك غير موجود في الختمة');
      }
      final memberRef = room.collection('members').doc(memberUid);
      final memberData = (await tx.get(memberRef)).data();
      final completed = Set<int>.from(memberData?['completed'] as List? ?? []);
      final assignments =
          Map<String, String>.from(data['assignments'] as Map);

      // Keep completed parts owned by the room history, release incomplete parts.
      assignments.removeWhere(
        (key, owner) => owner == memberUid && !completed.contains(int.tryParse(key)),
      );
      members.remove(memberUid);

      tx.update(room, {
        'memberIds': members,
        'memberCount': members.length,
        'assignments': assignments,
      });
      tx.delete(memberRef);
    });
  }

  Future<void> leaveKhatma(String code) async {
    final room = rooms.doc(code);
    await db.runTransaction((tx) async {
      final data = (await tx.get(room)).data();
      if (data == null || data['closed'] == true) {
        throw StateError('الختمة مغلقة');
      }
      if (data['creatorId'] == uid) {
        throw StateError('منشئ الختمة لا يغادرها؛ يمكنك إغلاقها أو حذفها');
      }
      final members = List<String>.from(data['memberIds'] as List);
      if (!members.contains(uid)) throw StateError('لست مشتركًا في هذه الختمة');

      final memberRef = room.collection('members').doc(uid);
      final memberData = (await tx.get(memberRef)).data();
      final completed = Set<int>.from(memberData?['completed'] as List? ?? []);
      final assignments =
          Map<String, String>.from(data['assignments'] as Map);
      assignments.removeWhere(
        (key, owner) => owner == uid && !completed.contains(int.tryParse(key)),
      );
      members.remove(uid);

      tx.update(room, {
        'memberIds': members,
        'memberCount': members.length,
        'assignments': assignments,
      });
      tx.delete(memberRef);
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

  Future<void> remind(String code, String recipient) async {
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
  }

  /// Atomically completes an assigned part, returning whether all 30 parts
  /// are now completed.
  Future<bool> complete(String code, int part) async {
    final room = rooms.doc(code);
    final member = room.collection('members').doc(uid);
    var completedAll = false;
    await db.runTransaction((tx) async {
      final roomData = (await tx.get(room)).data();
      final memberData = (await tx.get(member)).data();
      if (roomData == null ||
          roomData['closed'] == true ||
          memberData == null ||
          !(memberData['parts'] as List).contains(part)) {
        throw StateError('هذا الجزء غير مخصص لك');
      }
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
    });
    return completedAll;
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
    if (data == null || data['creatorId'] != uid || data['closed'] != true) {
      throw StateError('أغلق الختمة أولًا قبل حذفها');
    }
    for (final collection in ['members', 'requests', 'reminders']) {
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
}

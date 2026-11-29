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
    if ([apiKey, appId, sender, project].any((s) => s.isEmpty)) {
      return 'ربط الختمات يحتاج إعداد مشروع Firebase قبل التفعيل.';
    }
    try {
      await Firebase.initializeApp(options: const FirebaseOptions(
        apiKey: apiKey, appId: appId, messagingSenderId: sender, projectId: project));
      await FirebaseAuth.instance.signInAnonymously();
      instance = KhatmaService._();
      return null;
    } catch (e) {
      return 'تعذر الاتصال بالختمات: $e';
    }
  }
  FirebaseFirestore get db => FirebaseFirestore.instance;
  String get uid => FirebaseAuth.instance.currentUser!.uid;
  CollectionReference<Map<String, dynamic>> get rooms => db.collection('khatmas');

  Stream<QuerySnapshot<Map<String, dynamic>>> publicRooms() => rooms
      .where('privacy', isEqualTo: 'public').snapshots();
  Stream<QuerySnapshot<Map<String, dynamic>>> myRooms() => rooms
      .where('memberIds', arrayContains: uid).snapshots();

  Future<String> create({required String title, required String name,
    required bool isPublic, required bool auto, required int capacity,
    required DateTime deadline}) async {
    if (title.trim().length < 3 || name.trim().length < 2 || capacity < 2 || capacity > 30) {
      throw StateError('تحقق من الاسم والعنوان وعدد المشاركين');
    }
    final room = rooms.doc();
    final batch = db.batch();
    batch.set(room, {
      'title': title.trim(), 'creatorId': uid, 'code': room.id,
      'privacy': isPublic ? 'public' : 'private',
      'distribution': auto ? 'auto' : 'manual', 'capacity': capacity,
      'deadline': Timestamp.fromDate(deadline), 'createdAt': FieldValue.serverTimestamp(),
      'started': false, 'closed': false, 'memberIds': [uid], 'memberCount': 1,
      'assignments': <String, String>{}, 'completedParts': <int>[],
    });
    batch.set(room.collection('members').doc(uid), {
      'name': name.trim(), 'parts': <int>[], 'completed': <int>[],
      'joinedAt': FieldValue.serverTimestamp(),
    });
    await batch.commit();
    return room.id;
  }

  Future<void> requestJoin(String code, String name) async {
    if (name.trim().length < 2) throw StateError('اكتب اسمًا من حرفين على الأقل');
    final room = rooms.doc(code.trim());
    await db.runTransaction((tx) async {
      final data = (await tx.get(room)).data();
      if (data == null || data['closed'] == true ||
          (data['memberIds'] as List).contains(uid)) {
        throw StateError('الختمة غير متاحة أو أنت مشترك فيها بالفعل');
      }
      final request = room.collection('requests').doc(uid);
      tx.set(request, {'name': name.trim(), 'status': 'pending',
        'requestedAt': FieldValue.serverTimestamp()});
    });
  }

  Future<void> approve(String code, String applicant) async {
    final room = rooms.doc(code);
    final request = room.collection('requests').doc(applicant);
    final member = room.collection('members').doc(applicant);
    await db.runTransaction((tx) async {
      final roomData = (await tx.get(room)).data();
      final requestData = (await tx.get(request)).data();
      if (roomData == null || roomData['creatorId'] != uid ||
          roomData['closed'] == true || requestData?['status'] != 'pending') {
        throw StateError('لا يمكن قبول هذا الطلب');
      }
      final members = List<String>.from(roomData['memberIds'] as List);
      if (members.length >= (roomData['capacity'] as int)) throw StateError('اكتمل العدد');
      if (members.contains(applicant)) throw StateError('هذا الشخص مشترك بالفعل');
      final assignments = Map<String, String>.from(roomData['assignments'] as Map);
      final auto = roomData['distribution'] == 'auto';
      final oldMembers = <String, DocumentSnapshot<Map<String, dynamic>>>{};
      if (auto) {
        for (final id in members) {
          oldMembers[id] = await tx.get(room.collection('members').doc(id));
        }
      }
      members.add(applicant);
      final balanced = auto ? distributeParts(members, existing: assignments,
        completed: Set<int>.from(roomData['completedParts'] as List)) : assignments;
      tx.update(room, {'memberIds': members, 'memberCount': members.length,
        'assignments': balanced});
      if (auto) {
        for (final entry in oldMembers.entries) {
          final parts = List.generate(30, (i) => i + 1)
            .where((part) => balanced['$part'] == entry.key).toList();
          tx.update(entry.value.reference, {'parts': parts});
        }
      }
      final newParts = List.generate(30, (i) => i + 1)
        .where((part) => balanced['$part'] == applicant).toList();
      tx.set(member, {'name': requestData!['name'], 'parts': newParts,
        'completed': <int>[], 'joinedAt': FieldValue.serverTimestamp()});
      tx.update(request, {'status': 'approved'});
    });
  }

  Future<void> reject(String code, String applicant) async {
    final room = rooms.doc(code);
    final data = (await room.get()).data();
    if (data?['creatorId'] != uid) throw StateError('مالك الختمة فقط يرفض الطلبات');
    await room.collection('requests').doc(applicant).update({'status': 'rejected'});
  }

  Future<void> assign(String code, String applicant, int part) async {
    if (part < 1 || part > 30) throw RangeError.range(part, 1, 30);
    final room = rooms.doc(code);
    final member = room.collection('members').doc(applicant);
    await db.runTransaction((tx) async {
      final data = (await tx.get(room)).data();
      final memberData = (await tx.get(member)).data();
      if (data == null || data['creatorId'] != uid || data['closed'] == true ||
          memberData == null) { throw StateError('التوزيع غير متاح'); }
      final assignments = Map<String, dynamic>.from(data['assignments'] as Map);
      final previousOwner = assignments['$part'];
      if (previousOwner != null && previousOwner != applicant) throw StateError('الجزء محجوز');
      final completed = List<int>.from(data['completedParts'] as List);
      if (completed.contains(part)) throw StateError('الجزء مكتمل بالفعل');
      final parts = List<int>.from(memberData['parts'] as List);
      if (parts.contains(part)) { return; }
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
      if (data == null || data['creatorId'] != uid || data['closed'] == true ||
          (data['completedParts'] as List).contains(part)) {
        throw StateError('لا يمكن إعادة توزيع جزء مكتمل أو ختمة مغلقة');
      }
      final assignments = Map<String, dynamic>.from(data['assignments'] as Map);
      final previousUid = assignments['$part'] as String?;
      if (previousUid == null || previousUid == nextUid ||
          !(data['memberIds'] as List).contains(nextUid)) {
        throw StateError('اختر مشاركًا آخر داخل الختمة');
      }
      final previousRef = room.collection('members').doc(previousUid);
      final nextRef = room.collection('members').doc(nextUid);
      final oldData = (await tx.get(previousRef)).data();
      final nextData = (await tx.get(nextRef)).data();
      if (oldData == null || nextData == null ||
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

  Future<void> remind(String code, String recipient) async {
    final room = rooms.doc(code);
    final data = (await room.get()).data();
    if (data == null || data['creatorId'] != uid || data['closed'] == true ||
        !(data['memberIds'] as List).contains(recipient) || recipient == uid) {
      throw StateError('التذكير غير متاح');
    }
    final reminder = room.collection('reminders').doc(recipient);
    await db.runTransaction((tx) async {
      final old = await tx.get(reminder);
      final last = (old.data()?['sentAt'] as Timestamp?)?.toDate();
      if (last != null && DateTime.now().difference(last) < const Duration(hours: 12)) {
        throw StateError('يمكن إرسال تذكير جديد بعد 12 ساعة');
      }
      tx.set(reminder, {'senderId': uid, 'sentAt': FieldValue.serverTimestamp()});
    });
  }

  Future<void> complete(String code, int part) async {
    final room = rooms.doc(code);
    final member = room.collection('members').doc(uid);
    await db.runTransaction((tx) async {
      final roomData = (await tx.get(room)).data();
      final memberData = (await tx.get(member)).data();
      if (roomData == null || roomData['closed'] == true || memberData == null ||
          !(memberData['parts'] as List).contains(part)) {
        throw StateError('هذا الجزء غير مخصص لك');
      }
      final completed = List<int>.from(memberData['completed'] as List);
      if (completed.contains(part)) { return; }
      final all = List<int>.from(roomData['completedParts'] as List);
      if (all.contains(part)) throw StateError('الجزء مكتمل بالفعل');
      completed.add(part);
      all.add(part);
      tx.update(member, {'completed': completed});
      tx.update(room, {'completedParts': all});
    });
  }

  Future<void> close(String code) async {
    final room = rooms.doc(code);
    final data = (await room.get()).data();
    if (data?['creatorId'] != uid) throw StateError('مالك الختمة فقط يمكنه إغلاقها');
    await room.update({'closed': true, 'closedAt': FieldValue.serverTimestamp()});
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
        for (final doc in docs.docs) { batch.delete(doc.reference); }
        await batch.commit();
      }
    }
    await room.delete();
  }
}

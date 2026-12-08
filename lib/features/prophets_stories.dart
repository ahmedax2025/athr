import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:just_audio/just_audio.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../core/services/sleep_timer_service.dart';
import '../core/theme/athr_theme.dart';
import '../core/widgets/athr_components.dart';
import '../core/widgets/athr_share_card.dart';
import 'khatma_service.dart';
import 'quran_audio.dart';
import 'quran_radio.dart';

class ProphetStoryEpisode {
  const ProphetStoryEpisode({
    required this.number,
    required this.title,
    required this.subtitle,
    required this.speaker,
    required this.audioUrl,
    this.category = 'prophets', // prophets | seerah | sahaba | tawasheeh
  });

  final int number;
  final String title;
  final String subtitle;
  final String speaker;
  final String audioUrl;
  final String category;

  String get uniqueKey => '${category}_$number';

  Map<String, dynamic> toJson() => {
        'number': number,
        'title': title,
        'subtitle': subtitle,
        'speaker': speaker,
        'audioUrl': audioUrl,
        'category': category,
      };

  factory ProphetStoryEpisode.fromJson(Map<String, dynamic> map) =>
      ProphetStoryEpisode(
        number: (map['number'] as num?)?.toInt() ?? 1,
        title: map['title'] as String? ?? '',
        subtitle: map['subtitle'] as String? ?? '',
        speaker: map['speaker'] as String? ?? '',
        audioUrl: map['audioUrl'] as String? ?? '',
        category: map['category'] as String? ?? 'prophets',
      );
}

const audioLibraryCategories = <(String id, String label, IconData icon)>[
  ('prophets', 'قصص الأنبياء', Icons.auto_stories_rounded),
  ('seerah', 'السيرة النبوية', Icons.mosque_outlined),
  ('sahaba', 'قصص الصحابة', Icons.groups_2_outlined),
  ('tawasheeh', 'تواشيح وابتهالات', Icons.music_note_rounded),
];

/// Complete curated 30-episode Stories of the Prophets series (Sheikh Nabil Al-Awadi).
const prophetStoryCatalog = <ProphetStoryEpisode>[
  ProphetStoryEpisode(number: 1, title: 'المقدمة وبداية الخلق', subtitle: 'الحكمة من قصص الأنبياء وبدء خلق آدم عليه السلام', speaker: 'الشيخ نبيل العوضي', audioUrl: 'https://archive.org/download/way_12_20160523/1%20(1).mp3'),
  ProphetStoryEpisode(number: 2, title: 'آدم عليه السلام (1)', subtitle: 'خلق آدم وسجود الملائكة وإباء إبليس', speaker: 'الشيخ نبيل العوضي', audioUrl: 'https://archive.org/download/way_12_20160523/1%20(2).mp3'),
  ProphetStoryEpisode(number: 3, title: 'آدم عليه السلام (2)', subtitle: 'الهبوط إلى الأرض وقصة قابيل وهابيل', speaker: 'الشيخ نبيل العوضي', audioUrl: 'https://archive.org/download/way_12_20160523/1%20(3).mp3'),
  ProphetStoryEpisode(number: 4, title: 'إدريس ونوح عليهما السلام (1)', subtitle: 'أول الشرك في الأرض وبداية دعوة نوح عليه السلام', speaker: 'الشيخ نبيل العوضي', audioUrl: 'https://archive.org/download/way_12_20160523/1%20(4).mp3'),
  ProphetStoryEpisode(number: 5, title: 'نوح عليه السلام (2)', subtitle: 'صناعة السفينة والطوفان العظيم ونجاة المؤمنين', speaker: 'الشيخ نبيل العوضي', audioUrl: 'https://archive.org/download/way_12_20160523/1%20(5).mp3'),
  ProphetStoryEpisode(number: 6, title: 'هود عليه السلام', subtitle: 'دعوة قوم عاد وإهلاكهم بالريح العقيم', speaker: 'الشيخ نبيل العوضي', audioUrl: 'https://archive.org/download/way_12_20160523/1%20(6).mp3'),
  ProphetStoryEpisode(number: 7, title: 'صالح عليه السلام', subtitle: 'معجزة الناقة مع قوم ثمود وعاقبة التكذيب', speaker: 'الشيخ نبيل العوضي', audioUrl: 'https://archive.org/download/way_12_20160523/1%20(7).mp3'),
  ProphetStoryEpisode(number: 8, title: 'إبراهيم عليه السلام (1)', subtitle: 'محاجة قومه وتحطيم الأصنام ونجاته من النار', speaker: 'الشيخ نبيل العوضي', audioUrl: 'https://archive.org/download/way_12_20160523/1%20(8).mp3'),
  ProphetStoryEpisode(number: 9, title: 'إبراهيم عليه السلام (2)', subtitle: 'مناظرة النمرود والهجرة إلى الشام ومصر', speaker: 'الشيخ نبيل العوضي', audioUrl: 'https://archive.org/download/way_12_20160523/1%20(9).mp3'),
  ProphetStoryEpisode(number: 10, title: 'إبراهيم وإسماعيل عليهما السلام', subtitle: 'هاجر وزمزم وبناء البيت الحرام وقصة الذبيح', speaker: 'الشيخ نبيل العوضي', audioUrl: 'https://archive.org/download/way_12_20160523/1%20(10).mp3'),
  ProphetStoryEpisode(number: 11, title: 'لوط عليه السلام', subtitle: 'دعوة قومه وضيوفه من الملائكة ونزول العذاب', speaker: 'الشيخ نبيل العوضي', audioUrl: 'https://archive.org/download/way_12_20160523/1%20(11).mp3'),
  ProphetStoryEpisode(number: 12, title: 'إسحاق ويعقوب عليهما السلام', subtitle: 'ذرية الخليل وبداية قصة يوسف عليه السلام', speaker: 'الشيخ نبيل العوضي', audioUrl: 'https://archive.org/download/way_12_20160523/1%20(12).mp3'),
  ProphetStoryEpisode(number: 13, title: 'يوسف عليه السلام (1)', subtitle: 'الرؤيا والجب وابتلاء العزيز في مصر', speaker: 'الشيخ نبيل العوضي', audioUrl: 'https://archive.org/download/way_12_20160523/1%20(13).mp3'),
  ProphetStoryEpisode(number: 14, title: 'يوسف عليه السلام (2)', subtitle: 'دعوته في السجن وتعبير رؤيا الملك والتمكين', speaker: 'الشيخ نبيل العوضي', audioUrl: 'https://archive.org/download/way_12_20160523/1%20(14).mp3'),
  ProphetStoryEpisode(number: 15, title: 'يوسف عليه السلام (3)', subtitle: 'لقاء إخوته واجتماع الشمل مع يعقوب عليه السلام', speaker: 'الشيخ نبيل العوضي', audioUrl: 'https://archive.org/download/way_12_20160523/1%20(15).mp3'),
  ProphetStoryEpisode(number: 16, title: 'أيوب عليه السلام', subtitle: 'الصبر العظيم على البلاء وكشف الضر', speaker: 'الشيخ نبيل العوضي', audioUrl: 'https://archive.org/download/way_12_20160523/1%20(16).mp3'),
  ProphetStoryEpisode(number: 17, title: 'شعيب عليه السلام', subtitle: 'خطيب الأنبياء ودعوته لأصحاب الأيكة ومدين', speaker: 'الشيخ نبيل العوضي', audioUrl: 'https://archive.org/download/way_12_20160523/1%20(17).mp3'),
  ProphetStoryEpisode(number: 18, title: 'موسى عليه السلام (1)', subtitle: 'ولادته في بطش فرعون ونشأته في قصره', speaker: 'الشيخ نبيل العوضي', audioUrl: 'https://archive.org/download/way_12_20160523/1%20(18).mp3'),
  ProphetStoryEpisode(number: 19, title: 'موسى عليه السلام (2)', subtitle: 'خروجه إلى مدين وزواجه والوحي بالطور', speaker: 'الشيخ نبيل العوضي', audioUrl: 'https://archive.org/download/way_12_20160523/1%20(19).mp3'),
  ProphetStoryEpisode(number: 20, title: 'موسى عليه السلام (3)', subtitle: 'مواجهة فرعون ويوم الزينة وإيمان السحرة', speaker: 'الشيخ نبيل العوضي', audioUrl: 'https://archive.org/download/way_12_20160523/1%20(20).mp3'),
  ProphetStoryEpisode(number: 21, title: 'موسى عليه السلام (4)', subtitle: 'انفلاق البحر وغرق فرعون وخروج بني إسرائيل', speaker: 'الشيخ نبيل العوضي', audioUrl: 'https://archive.org/download/way_12_20160523/1%20(21).mp3'),
  ProphetStoryEpisode(number: 22, title: 'موسى عليه السلام (5)', subtitle: 'فتنة العجل وقصة البقرة وقارون', speaker: 'الشيخ نبيل العوضي', audioUrl: 'https://archive.org/download/way_12_20160523/1%20(22).mp3'),
  ProphetStoryEpisode(number: 23, title: 'موسى والخضر عليهما السلام', subtitle: 'رحلة طلب العلم والحكم الخفية الثلاث', speaker: 'الشيخ نبيل العوضي', audioUrl: 'https://archive.org/download/way_12_20160523/1%20(23).mp3'),
  ProphetStoryEpisode(number: 24, title: 'يوشع بن نون وداود عليهما السلام', subtitle: 'فتح بيت المقدس وطالوت وجالوت وملك داود', speaker: 'الشيخ نبيل العوضي', audioUrl: 'https://archive.org/download/way_12_20160523/1%20(24).mp3'),
  ProphetStoryEpisode(number: 25, title: 'سليمان عليه السلام (1)', subtitle: 'الملك العظيم وتسخير الجن والريح ومنطق الطير', speaker: 'الشيخ نبيل العوضي', audioUrl: 'https://archive.org/download/way_12_20160523/1%20(25).mp3'),
  ProphetStoryEpisode(number: 26, title: 'سليمان عليه السلام (2)', subtitle: 'الهدهد وملكة سبأ ووفاة سليمان عليه السلام', speaker: 'الشيخ نبيل العوضي', audioUrl: 'https://archive.org/download/way_12_20160523/1%20(26).mp3'),
  ProphetStoryEpisode(number: 27, title: 'يونس عليه السلام', subtitle: 'ذو النون ودعاؤه في الظلمات وإيمان قومه', speaker: 'الشيخ نبيل العوضي', audioUrl: 'https://archive.org/download/way_12_20160523/1%20(27).mp3'),
  ProphetStoryEpisode(number: 28, title: 'زكريا ويحيى عليهما السلام', subtitle: 'البشارة بيحيى ومريم عليها السلام', speaker: 'الشيخ نبيل العوضي', audioUrl: 'https://archive.org/download/way_12_20160523/1%20(28).mp3'),
  ProphetStoryEpisode(number: 29, title: 'عيسى عليه السلام (1)', subtitle: 'معجزة الميلاد وكلامه في المهد ودعوته', speaker: 'الشيخ نبيل العوضي', audioUrl: 'https://archive.org/download/way_12_20160523/1%20(29).mp3'),
  ProphetStoryEpisode(number: 30, title: 'عيسى عليه السلام (2) وخاتمة السلسلة', subtitle: 'رفعه إلى السماء وعلامات نزوله وفضل الأنبياء', speaker: 'الشيخ نبيل العوضي', audioUrl: 'https://archive.org/download/way_12_20160523/1%20(30).mp3'),
];

/// Seerah & Moments from the Life of the Prophet ﷺ (verified archive.org/seera21_202407).
const seerahCatalog = <ProphetStoryEpisode>[
  ProphetStoryEpisode(category: 'seerah', number: 1, title: 'العرب قبل البعثة وعام الفيل', subtitle: 'حال الجزيرة العربية وإرهاصات المولد النبوي', speaker: 'الشيخ نبيل العوضي', audioUrl: 'https://archive.org/download/seera21_202407/seera01.mp3'),
  ProphetStoryEpisode(category: 'seerah', number: 2, title: 'المولد والرضاعة والنشأة', subtitle: 'بركات حليمة السعدية وحادثة شق الصدر', speaker: 'الشيخ نبيل العوضي', audioUrl: 'https://archive.org/download/seera21_202407/seera02.mp3'),
  ProphetStoryEpisode(category: 'seerah', number: 3, title: 'شباب النبي ﷺ وزواجه بخديجة', subtitle: 'الصادق الأمين وحلف الفضول وبناء الكعبة', speaker: 'الشيخ نبيل العوضي', audioUrl: 'https://archive.org/download/seera21_202407/seera03.mp3'),
  ProphetStoryEpisode(category: 'seerah', number: 4, title: 'نزول الوحي في غار حراء', subtitle: 'اقرأ باسم ربك وثبات أم المؤمنين خديجة', speaker: 'الشيخ نبيل العوضي', audioUrl: 'https://archive.org/download/seera21_202407/seera04.mp3'),
  ProphetStoryEpisode(category: 'seerah', number: 5, title: 'الدعوة السرية والجهر بالدعوة', subtitle: 'دار الأرقم ومواقف الصبر الأولى في مكة', speaker: 'الشيخ نبيل العوضي', audioUrl: 'https://archive.org/download/seera21_202407/seera05.mp3'),
  ProphetStoryEpisode(category: 'seerah', number: 6, title: 'الهجرة إلى الحبشة وثبات المؤمنين', subtitle: 'موقف جعفر بن أبي طالب أمام النجاشي', speaker: 'الشيخ نبيل العوضي', audioUrl: 'https://archive.org/download/seera21_202407/seera06.mp3'),
  ProphetStoryEpisode(category: 'seerah', number: 7, title: 'عام الحزن ورحلة الطائف', subtitle: 'دعاء النبي ﷺ في الطائف وموقف عداس', speaker: 'الشيخ نبيل العوضي', audioUrl: 'https://archive.org/download/seera21_202407/seera07.mp3'),
  ProphetStoryEpisode(category: 'seerah', number: 8, title: 'الإسراء والمعراج وفرض الصلاة', subtitle: 'الرحلة المباركة وتصديق أبي بكر الصديق', speaker: 'الشيخ نبيل العوضي', audioUrl: 'https://archive.org/download/seera21_202407/seera08.mp3'),
  ProphetStoryEpisode(category: 'seerah', number: 9, title: 'بيعة العقبة والهجرة إلى المدينة', subtitle: 'مبيت علي في الفراش ومعجزات الطريق في الغار', speaker: 'الشيخ نبيل العوضي', audioUrl: 'https://archive.org/download/seera21_202407/seera09.mp3'),
  ProphetStoryEpisode(category: 'seerah', number: 10, title: 'بناء المسجد النبوي والمؤاخاة', subtitle: 'تأسيس المجتمع المسلم ووثيقة المدينة', speaker: 'الشيخ نبيل العوضي', audioUrl: 'https://archive.org/download/seera21_202407/seera10.mp3'),
  ProphetStoryEpisode(category: 'seerah', number: 11, title: 'غزوة بدر الكبرى', subtitle: 'يوم الفرقان ونصر الله للمؤمنين بالملائكة', speaker: 'الشيخ نبيل العوضي', audioUrl: 'https://archive.org/download/seera21_202407/seera11.mp3'),
  ProphetStoryEpisode(category: 'seerah', number: 12, title: 'غزوة أحد ودروس الثبات', subtitle: 'تضحية الصحابة ورحمة النبي ﷺ بأصحابه', speaker: 'الشيخ نبيل العوضي', audioUrl: 'https://archive.org/download/seera21_202407/seera12.mp3'),
  ProphetStoryEpisode(category: 'seerah', number: 13, title: 'غزوة الأحزاب وصلح الحديبية', subtitle: 'حفر الخندق وبيعة الرضوان والفتح المبين', speaker: 'الشيخ نبيل العوضي', audioUrl: 'https://archive.org/download/seera21_202407/seera13.mp3'),
  ProphetStoryEpisode(category: 'seerah', number: 14, title: 'فتح مكة الأعظم', subtitle: 'اذهبوا فأنتم الطلقاء وتحطيم الأصنام', speaker: 'الشيخ نبيل العوضي', audioUrl: 'https://archive.org/download/seera21_202407/seera14.mp3'),
  ProphetStoryEpisode(category: 'seerah', number: 15, title: 'حجة الوداع ووفاة الحبيب ﷺ', subtitle: 'الوصايا الخالدة ولحظات الوداع المؤثرة', speaker: 'الشيخ نبيل العوضي', audioUrl: 'https://archive.org/download/seera21_202407/seera15.mp3'),
];

/// Stories of the Companions رضي الله عنهم (verified archive.org/qesas-sahaba_munjid).
const sahabaCatalog = <ProphetStoryEpisode>[
  ProphetStoryEpisode(category: 'sahaba', number: 1, title: 'فضل الصحابة ومكانتهم', subtitle: 'أعظم جيل ربّاه النبي ﷺ على الإيمان والتضحية', speaker: 'قصص الصحابة الصوتية', audioUrl: 'https://archive.org/download/qesas-sahaba_munjid/01--1.mp3'),
  ProphetStoryEpisode(category: 'sahaba', number: 2, title: 'أبو بكر الصديق رضي الله عنه', subtitle: 'مواقف الصدق والإنفاق ورفقة الهجرة', speaker: 'قصص الصحابة الصوتية', audioUrl: 'https://archive.org/download/qesas-sahaba_munjid/02--2.mp3'),
  ProphetStoryEpisode(category: 'sahaba', number: 3, title: 'عمر بن الخطاب رضي الله عنه', subtitle: 'إسلام الفاروق وعدله وهيبته في الحق', speaker: 'قصص الصحابة الصوتية', audioUrl: 'https://archive.org/download/qesas-sahaba_munjid/03--3.mp3'),
  ProphetStoryEpisode(category: 'sahaba', number: 4, title: 'عثمان بن عفان رضي الله عنه', subtitle: 'ذو النورين وحياء الملائكة وتجهيز جيش العسرة', speaker: 'قصص الصحابة الصوتية', audioUrl: 'https://archive.org/download/qesas-sahaba_munjid/04--4.mp3'),
  ProphetStoryEpisode(category: 'sahaba', number: 5, title: 'علي بن أبي طالب رضي الله عنه', subtitle: 'شجاعة الفدائي الأول وعلمه وزهده', speaker: 'قصص الصحابة الصوتية', audioUrl: 'https://archive.org/download/qesas-sahaba_munjid/05--5.mp3'),
  ProphetStoryEpisode(category: 'sahaba', number: 6, title: 'مواقف مضيئة في حياة الصحابة (1)', subtitle: 'الثبات واليقين في الشدائد والابتلاءات', speaker: 'قصص الصحابة الصوتية', audioUrl: 'https://archive.org/download/qesas-sahaba_munjid/06--6.mp3'),
  ProphetStoryEpisode(category: 'sahaba', number: 7, title: 'مواقف مضيئة في حياة الصحابة (2)', subtitle: 'الإيثار ومحبة النبي ﷺ فوق كل شيء', speaker: 'قصص الصحابة الصوتية', audioUrl: 'https://archive.org/download/qesas-sahaba_munjid/07--7.mp3'),
  ProphetStoryEpisode(category: 'sahaba', number: 8, title: 'مواقف مضيئة في حياة الصحابة (3)', subtitle: 'الزهد والورع والمسارعة في الخيرات', speaker: 'قصص الصحابة الصوتية', audioUrl: 'https://archive.org/download/qesas-sahaba_munjid/08--8.mp3'),
  ProphetStoryEpisode(category: 'sahaba', number: 9, title: 'مواقف مضيئة في حياة الصحابة (4)', subtitle: 'الوفاء بالعهد والبطولة في ميادين الحق', speaker: 'قصص الصحابة الصوتية', audioUrl: 'https://archive.org/download/qesas-sahaba_munjid/09--9.mp3'),
  ProphetStoryEpisode(category: 'sahaba', number: 10, title: 'مواقف مضيئة في حياة الصحابة (5)', subtitle: 'بر الوالدين وصلة الرحم في سيرة السلف', speaker: 'قصص الصحابة الصوتية', audioUrl: 'https://archive.org/download/qesas-sahaba_munjid/10--10.mp3'),
  ProphetStoryEpisode(category: 'sahaba', number: 11, title: 'مواقف مضيئة في حياة الصحابة (6)', subtitle: 'التوبة الصادقة والإنابة إلى الله', speaker: 'قصص الصحابة الصوتية', audioUrl: 'https://archive.org/download/qesas-sahaba_munjid/11--11.mp3'),
  ProphetStoryEpisode(category: 'sahaba', number: 12, title: 'مواقف مضيئة في حياة الصحابة (7)', subtitle: 'التكافل والرحمة بين المؤمنين', speaker: 'قصص الصحابة الصوتية', audioUrl: 'https://archive.org/download/qesas-sahaba_munjid/12--12.mp3'),
  ProphetStoryEpisode(category: 'sahaba', number: 13, title: 'مواقف مضيئة في حياة الصحابة (8)', subtitle: 'حسن الخاتمة وشوق الصحابة للقاء الله', speaker: 'قصص الصحابة الصوتية', audioUrl: 'https://archive.org/download/qesas-sahaba_munjid/13--13.mp3'),
];

/// Classic Egyptian Tawasheeh & Ibtihalat (Al-Naqshabandi & Nasr El-Din Tobar).
const tawasheehCatalog = <ProphetStoryEpisode>[
  ProphetStoryEpisode(category: 'tawasheeh', number: 1, title: 'تواشيح ما قبل صلاة الفجر', subtitle: 'ابتهال روحاني خاشع في جوف الليل والفجر', speaker: 'الشيخ سيد النقشبندي', audioUrl: 'https://archive.org/download/20250207_20250207_1231/%D8%AA%D9%88%D8%A7%D8%B4%D9%8A%D8%AD%20%D9%85%D8%A7%20%D9%82%D8%A8%D9%84%20%D8%B5%D9%84%D8%A7%D9%87%20%D8%A7%D9%84%D9%81%D8%AC%D8%B1%20-%20%D8%B3%D9%8A%D8%AF%20%D8%A7%D9%84%D9%86%D9%82%D8%B4%D8%A8%D9%86%D8%AF%D9%8A.mp3'),
  ProphetStoryEpisode(category: 'tawasheeh', number: 2, title: 'يا رب إن عظمت ذنوبي كثرة', subtitle: 'مناجاة خاشعة في طلب العفو والمغفرة', speaker: 'الشيخ سيد النقشبندي', audioUrl: 'https://archive.org/download/20250207_20250207_1249/%D9%8A%D8%A7%20%D8%B1%D8%A8%D9%91%20%D8%A5%D9%86%20%D8%B9%D8%B8%D9%85%D8%AA%20%D8%B0%D9%86%D9%88%D8%A8%D9%8A%20%D9%83%D8%AB%D8%B1%D8%A9%20%D8%A5%D8%A8%D8%AA%D9%87%D8%A7%D9%84%D8%A7%D8%AA%20-%20%D8%B3%D9%8A%D8%AF%20%D8%A7%D9%84%D9%86%D9%82%D8%B4%D8%A8%D9%86%D8%AF%D9%8A.mp3'),
  ProphetStoryEpisode(category: 'tawasheeh', number: 3, title: 'قصدتك من كل الجهات مناديًا', subtitle: 'من روائع ابتهالات الشيخ سيد النقشبندي', speaker: 'الشيخ سيد النقشبندي', audioUrl: 'https://archive.org/download/mp-3_20250207_202502/%D8%A7%D8%A8%D8%AA%D9%87%D8%A7%D9%84%20%D9%82%D8%B5%D8%AF%D8%AA%D9%83%20%D9%85%D9%86%20%D9%83%D9%84%20%D8%A7%D9%84%D8%AC%D9%87%D8%A7%D8%AA%20%D9%85%D9%86%D8%A7%D8%AF%D9%8A%D9%8E%D8%A7%20-%20%D8%A7%D9%84%D9%86%D9%82%D8%B4%D8%A8%D9%86%D8%AF%D9%8A%20MP3.mp3'),
  ProphetStoryEpisode(category: 'tawasheeh', number: 4, title: 'سبحانك ربي', subtitle: 'توشيح خاشع في تسبيح الله وتمجيده', speaker: 'الشيخ سيد النقشبندي', audioUrl: 'https://archive.org/download/fouadwwe_gmail_20180216/%D8%A7%D9%84%D8%B4%D9%8A%D8%AE%20%D8%B3%D9%8A%D8%AF%20%D8%A7%D9%84%D9%86%D9%82%D8%B4%D8%A8%D9%86%D8%AF%D9%8A%20-%20%D8%B3%D8%A8%D8%AD%D8%A7%D9%86%D9%83%20%D8%B1%D8%A8%D9%8A.mp3'),
  ProphetStoryEpisode(category: 'tawasheeh', number: 5, title: 'يا إله العالمين', subtitle: 'ابتهال فجر مؤثر بصوت الشيخ نصر الدين طوبار', speaker: 'الشيخ نصر الدين طوبار', audioUrl: 'https://archive.org/download/20250207_20250207_1254/%D9%8A%D8%A7%20%D8%A5%D9%84%D9%87%20%20%D8%A7%D9%84%D8%B9%D8%A7%D9%84%D9%85%D9%8A%D9%86%20%D8%A5%D8%A8%D8%AA%D9%87%D8%A7%D9%84%20-%20%D9%86%D8%B5%D8%B1%20%20%D8%A7%D9%84%D8%AF%D9%8A%D9%86%20%D8%B7%D9%88%D8%A8%D8%A7%D8%B1.mp3'),
  ProphetStoryEpisode(category: 'tawasheeh', number: 6, title: 'يا مالك الملك', subtitle: 'ابتهال نادر ومهيب للشيخ نصر الدين طوبار', speaker: 'الشيخ نصر الدين طوبار', audioUrl: 'https://archive.org/download/0-_-tiko-_-0_att_201608/%D9%86%D8%B5%D8%B1%20%D8%A7%D9%84%D8%AF%D9%8A%D9%86%20%D8%B7%D9%88%D8%A8%D8%A7%D8%B1%20%D9%8A%D8%A7%20%D9%85%D8%A7%D9%84%D9%83%20%D8%A7%D9%84%D9%85%D9%84%D9%83.mp3'),
  ProphetStoryEpisode(category: 'tawasheeh', number: 7, title: 'ابتهال الفجر المختار', subtitle: 'مناجاة الفجر بصوت الشيخ نصر الدين طوبار', speaker: 'الشيخ نصر الدين طوبار', audioUrl: 'https://archive.org/download/nasr-al-din-tobar/078.mp3'),
];

List<ProphetStoryEpisode> get defaultAudioLibrary => [
      ...prophetStoryCatalog,
      ...seerahCatalog,
      ...sahabaCatalog,
      ...tawasheehCatalog,
    ];

class ProphetsAudioController extends ChangeNotifier {
  ProphetsAudioController._();
  static final ProphetsAudioController instance = ProphetsAudioController._();

  static const _cacheKey = 'audio_library_cloud_v1';

  final AudioPlayer _player = AudioPlayer();
  bool _bound = false;
  List<ProphetStoryEpisode> _episodes = List<ProphetStoryEpisode>.from(
    defaultAudioLibrary,
  );
  ProphetStoryEpisode? _current;
  bool _loading = false;
  bool _playing = false;
  double _speed = 1.0;
  Duration _position = Duration.zero;
  Duration _duration = Duration.zero;
  String? _error;
  Set<String> _completed = {};
  Set<String> _downloaded = {};
  final Set<String> _downloading = {};
  String? _lastEpisodeKey;

  List<ProphetStoryEpisode> get allEpisodes => _episodes;
  List<ProphetStoryEpisode> byCategory(String category) =>
      _episodes.where((e) => e.category == category).toList()
        ..sort((a, b) => a.number.compareTo(b.number));

  ProphetStoryEpisode? get current => _current;
  bool get isLoading => _loading;
  bool get isPlaying => _playing;
  double get speed => _speed;
  Duration get position => _position;
  Duration get duration => _duration;
  String? get error => _error;
  Set<String> get completed => _completed;
  Set<String> get downloaded => _downloaded;
  String? get lastEpisodeKey => _lastEpisodeKey;

  bool isDownloading(String key) => _downloading.contains(key);

  Future<void> init() async {
    _ensureBound();
    final prefs = await SharedPreferences.getInstance();
    _completed = (prefs.getStringList('prophets_completed_v2') ?? []).toSet();
    _lastEpisodeKey = prefs.getString('prophets_last_key');
    final cached = prefs.getString(_cacheKey);
    if (cached != null && cached.isNotEmpty) {
      try {
        final raw = jsonDecode(cached) as List<dynamic>;
        final parsed = raw
            .map(
              (e) => ProphetStoryEpisode.fromJson(
                Map<String, dynamic>.from(e as Map),
              ),
            )
            .where((e) => e.title.isNotEmpty && e.audioUrl.isNotEmpty)
            .toList();
        if (parsed.isNotEmpty) _episodes = parsed;
      } catch (_) {}
    }
    await _scanDownloads();
    notifyListeners();
    unawaited(syncFromCloud());
  }

  /// Fetches live admin-managed episodes from Firestore `content/audio_library`.
  Future<void> syncFromCloud() async {
    try {
      if (KhatmaService.instance == null) return;
      final doc = await FirebaseFirestore.instance
          .collection('content')
          .doc('audio_library')
          .get();
      final data = doc.data();
      if (data == null) return;
      final list = data['episodes'] as List<dynamic>?;
      if (list == null || list.isEmpty) return;
      final parsed = list
          .map(
            (e) => ProphetStoryEpisode.fromJson(
              Map<String, dynamic>.from(e as Map),
            ),
          )
          .where((e) => e.title.isNotEmpty && e.audioUrl.isNotEmpty)
          .toList();
      if (parsed.isNotEmpty) {
        _episodes = parsed;
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString(
          _cacheKey,
          jsonEncode(parsed.map((e) => e.toJson()).toList()),
        );
        notifyListeners();
      }
    } catch (_) {}
  }

  /// Saves admin-updated episodes to Firestore `content/audio_library` and local cache.
  Future<void> saveCloudLibrary(List<ProphetStoryEpisode> updated) async {
    final payload = updated.map((e) => e.toJson()).toList();
    await FirebaseFirestore.instance
        .collection('content')
        .doc('audio_library')
        .set({
      'published': true,
      'episodes': payload,
      'updatedAt': FieldValue.serverTimestamp(),
    });
    _episodes = List<ProphetStoryEpisode>.from(updated);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_cacheKey, jsonEncode(payload));
    notifyListeners();
  }

  void _ensureBound() {
    if (_bound) return;
    _bound = true;
    _player.playerStateStream.listen((s) {
      _playing = s.playing;
      _loading = s.processingState == ProcessingState.loading ||
          s.processingState == ProcessingState.buffering;
      if (s.processingState == ProcessingState.completed && _current != null) {
        _markCompleted(_current!.uniqueKey);
      }
      notifyListeners();
    });
    _player.positionStream.listen((p) {
      _position = p;
      notifyListeners();
    });
    _player.durationStream.listen((d) {
      _duration = d ?? Duration.zero;
      notifyListeners();
    });
  }

  Future<File> _localFile(String key) async {
    final dir = await getApplicationDocumentsDirectory();
    final folder = Directory('${dir.path}/prophets_audio');
    if (!await folder.exists()) await folder.create(recursive: true);
    final safe = key.replaceAll(RegExp(r'[^a-zA-Z0-9_]'), '_');
    return File('${folder.path}/$safe.mp3');
  }

  Future<void> _scanDownloads() async {
    try {
      final dir = await getApplicationDocumentsDirectory();
      final folder = Directory('${dir.path}/prophets_audio');
      if (!await folder.exists()) return;
      final found = <String>{};
      for (final entity in folder.listSync()) {
        if (entity is File && entity.lengthSync() > 10000) {
          final name = entity.uri.pathSegments.last;
          if (name.endsWith('.mp3')) {
            found.add(name.substring(0, name.length - 4));
          }
        }
      }
      _downloaded = found;
    } catch (_) {}
  }

  Future<void> playEpisode(ProphetStoryEpisode ep) async {
    _ensureBound();
    _error = null;
    if (_current?.uniqueKey == ep.uniqueKey && _playing) {
      await _player.pause();
      return;
    }
    try {
      if (QuranAudioController.instance.isPlaying) {
        await QuranAudioController.instance.togglePlayPause();
      }
      if (QuranRadioController.instance.isPlaying) {
        await QuranRadioController.instance.toggle();
      }
      _current = ep;
      _lastEpisodeKey = ep.uniqueKey;
      _loading = true;
      notifyListeners();

      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('prophets_last_key', ep.uniqueKey);

      final local = await _localFile(ep.uniqueKey);
      if (await local.exists() && await local.length() > 10000) {
        await _player.setFilePath(local.path);
      } else {
        await _player.setUrl(ep.audioUrl);
      }
      await _player.setSpeed(_speed);
      await _player.play();
    } catch (_) {
      _loading = false;
      _playing = false;
      _error = 'تعذر تشغيل المقطع — تأكد من اتصال الإنترنت أو حمّله للاستماع أوفلاين.';
      notifyListeners();
    }
  }

  Future<void> togglePlay() async {
    if (_current == null) return;
    if (_playing) {
      await _player.pause();
    } else {
      await _player.play();
    }
  }

  Future<void> seek(Duration target) async {
    final maxMs = _duration.inMilliseconds;
    final clamped = target.inMilliseconds.clamp(0, maxMs > 0 ? maxMs : 0);
    await _player.seek(Duration(milliseconds: clamped));
  }

  Future<void> seekBy(Duration delta) => seek(_position + delta);

  Future<void> cycleSpeed() async {
    const speeds = [1.0, 1.25, 1.5, 0.75];
    final next = speeds[(speeds.indexOf(_speed) + 1) % speeds.length];
    _speed = next;
    await _player.setSpeed(next);
    notifyListeners();
  }

  Future<void> stop() async {
    await _player.stop();
    _current = null;
    _playing = false;
    _loading = false;
    notifyListeners();
  }

  Future<void> downloadEpisode(ProphetStoryEpisode ep) async {
    final key = ep.uniqueKey;
    if (_downloading.contains(key) || _downloaded.contains(key)) return;
    _downloading.add(key);
    notifyListeners();
    try {
      final res = await http
          .get(Uri.parse(ep.audioUrl))
          .timeout(const Duration(seconds: 90));
      if (res.statusCode == 200 && res.bodyBytes.length > 10000) {
        final file = await _localFile(key);
        await file.writeAsBytes(res.bodyBytes, flush: true);
        _downloaded.add(key);
      }
    } catch (_) {
      _error = 'تعذر تحميل المقطع، حاول مجددًا عند توفر اتصال مستقر.';
    } finally {
      _downloading.remove(key);
      notifyListeners();
    }
  }

  Future<void> _markCompleted(String key) async {
    _completed.add(key);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList('prophets_completed_v2', _completed.toList());
    notifyListeners();
  }
}

class ProphetsStoriesPage extends StatefulWidget {
  const ProphetsStoriesPage({super.key, this.initialCategory = 'prophets'});
  final String initialCategory;

  @override
  State<ProphetsStoriesPage> createState() => _ProphetsStoriesPageState();
}

class _ProphetsStoriesPageState extends State<ProphetsStoriesPage> {
  final _ctrl = ProphetsAudioController.instance;
  late String _category = widget.initialCategory;
  String _query = '';

  @override
  void initState() {
    super.initState();
    _ctrl.init();
  }

  String _fmt(Duration d) {
    final m = d.inMinutes.remainder(60).toString().padLeft(2, '0');
    final s = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    return d.inHours > 0 ? '${d.inHours}:$m:$s' : '$m:$s';
  }

  String get _categoryHeaderTitle => switch (_category) {
        'seerah' => 'السيرة النبوية ومواقف من حياة النبي ﷺ',
        'sahaba' => 'قصص الصحابة رضي الله عنهم',
        'tawasheeh' => 'روائع التواشيح والابتهالات',
        _ => 'سلسلة قصص الأنبياء الكاملة',
      };

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return AnimatedBuilder(
      animation: Listenable.merge([_ctrl, AudioSleepTimer.instance]),
      builder: (context, _) {
        final categoryList = _ctrl.byCategory(_category);
        final visible = categoryList.where((e) {
          if (_query.trim().isEmpty) return true;
          final q = _query.trim();
          return e.title.contains(q) ||
              e.subtitle.contains(q) ||
              e.speaker.contains(q) ||
              '${e.number}' == q;
        }).toList();

        final completedInCat = categoryList
            .where((e) => _ctrl.completed.contains(e.uniqueKey))
            .length;
        final resumeEp = categoryList.isEmpty
            ? null
            : categoryList.firstWhere(
                (e) => e.uniqueKey == _ctrl.lastEpisodeKey,
                orElse: () => categoryList.first,
              );

        return Scaffold(
          appBar: AppBar(
            title: Text(
              _category == 'tawasheeh'
                  ? 'التواشيح والابتهالات'
                  : 'المكتبة الصوتية والقصص',
            ),
            actions: [
              IconButton(
                tooltip: 'مؤقت النوم الصوتي',
                icon: Icon(
                  AudioSleepTimer.instance.isActive
                      ? Icons.bedtime_rounded
                      : Icons.bedtime_outlined,
                ),
                onPressed: () => showSleepTimerSheet(context),
              ),
            ],
          ),
          body: SafeArea(
            child: Column(
              children: [
                SizedBox(
                  height: 46,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 2),
                    itemCount: audioLibraryCategories.length,
                    separatorBuilder: (_, _) => const SizedBox(width: 8),
                    itemBuilder: (context, i) {
                      final (id, label, icon) = audioLibraryCategories[i];
                      final selected = _category == id;
                      return ChoiceChip(
                        avatar: Icon(icon, size: 16),
                        label: Text(label),
                        selected: selected,
                        onSelected: (_) {
                          HapticFeedback.selectionClick();
                          setState(() => _category = id);
                        },
                      );
                    },
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                  child: Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        begin: Alignment.topRight,
                        end: Alignment.bottomLeft,
                        colors: [
                          AthrPalette.petroleumMid,
                          AthrPalette.petroleum,
                          AthrPalette.petroleumDeep,
                        ],
                      ),
                      borderRadius: BorderRadius.circular(24),
                      border: Border.all(
                        color: AthrPalette.gold.withValues(alpha: 0.65),
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Container(
                              width: 44,
                              height: 44,
                              decoration: BoxDecoration(
                                color: AthrPalette.gold.withValues(alpha: 0.16),
                                borderRadius: BorderRadius.circular(14),
                              ),
                              child: Icon(
                                _category == 'tawasheeh'
                                    ? Icons.music_note_rounded
                                    : Icons.podcasts_rounded,
                                color: AthrPalette.goldLight,
                                size: 24,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    _categoryHeaderTitle,
                                    style: const TextStyle(
                                      color: AthrPalette.goldLight,
                                      fontFamily: 'Amiri',
                                      fontSize: 20,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                  Text(
                                    '${categoryList.length} مقطع صوتي · أتممت $completedInCat/${categoryList.length}',
                                    style: TextStyle(
                                      color: AthrPalette.inkDark
                                          .withValues(alpha: 0.8),
                                      fontSize: 11.5,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        if (resumeEp != null) ...[
                          const SizedBox(height: 12),
                          SizedBox(
                            width: double.infinity,
                            child: FilledButton.icon(
                              style: FilledButton.styleFrom(
                                backgroundColor: AthrPalette.gold,
                                foregroundColor: AthrPalette.petroleumDeep,
                              ),
                              onPressed: () {
                                HapticFeedback.selectionClick();
                                _ctrl.playEpisode(resumeEp);
                              },
                              icon: Icon(
                                _ctrl.current?.uniqueKey ==
                                            resumeEp.uniqueKey &&
                                        _ctrl.isPlaying
                                    ? Icons.pause_rounded
                                    : Icons.play_arrow_rounded,
                              ),
                              label: Text('استمع: ${resumeEp.title}'),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
                if (_ctrl.error != null)
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Text(
                      _ctrl.error!,
                      style: const TextStyle(
                        color: AthrPalette.danger,
                        fontSize: 12,
                      ),
                    ),
                  ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 2, 16, 8),
                  child: TextField(
                    decoration: const InputDecoration(
                      prefixIcon: Icon(Icons.search_rounded),
                      hintText: 'ابحث بالعنوان أو اسم الشيخ...',
                    ),
                    onChanged: (v) => setState(() => _query = v),
                  ),
                ),
                Expanded(
                  child: ListView.separated(
                    padding: const EdgeInsets.fromLTRB(16, 2, 16, 16),
                    itemCount: visible.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 8),
                    itemBuilder: (context, i) {
                      final ep = visible[i];
                      final isActive = _ctrl.current?.uniqueKey == ep.uniqueKey;
                      final isDone = _ctrl.completed.contains(ep.uniqueKey);
                      final isOffline = _ctrl.downloaded.contains(ep.uniqueKey);
                      final isDl = _ctrl.isDownloading(ep.uniqueKey);

                      return SatinCard(
                        darkAccent: isActive,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 11,
                        ),
                        onTap: () => _ctrl.playEpisode(ep),
                        child: Row(
                          children: [
                            Container(
                              width: 40,
                              height: 40,
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                color: isActive
                                    ? AthrPalette.gold
                                    : (isDone
                                        ? AthrPalette.success
                                        : AthrPalette.petroleumDeep),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: isActive && _ctrl.isLoading
                                  ? const SizedBox(
                                      width: 18,
                                      height: 18,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                        color: AthrPalette.petroleumDeep,
                                      ),
                                    )
                                  : isActive
                                      ? Icon(
                                          _ctrl.isPlaying
                                              ? Icons.pause_rounded
                                              : Icons.play_arrow_rounded,
                                          color: AthrPalette.petroleumDeep,
                                        )
                                      : Text(
                                          '${ep.number}',
                                          style: const TextStyle(
                                            color: AthrPalette.goldLight,
                                            fontWeight: FontWeight.bold,
                                          ),
                                        ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    ep.title,
                                    style: TextStyle(
                                      fontFamily: 'Amiri',
                                      fontSize: 18,
                                      fontWeight: FontWeight.bold,
                                      color: isActive
                                          ? AthrPalette.goldLight
                                          : null,
                                    ),
                                  ),
                                  Text(
                                    '${ep.speaker} · ${ep.subtitle}',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 11.5,
                                      color: isActive
                                          ? AthrPalette.inkDark
                                              .withValues(alpha: 0.82)
                                          : (isDark
                                              ? AthrPalette.inkMutedDark
                                              : AthrPalette.inkMutedLight),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            if (isOffline)
                              Icon(
                                Icons.offline_pin_rounded,
                                size: 19,
                                color: isActive
                                    ? AthrPalette.goldLight
                                    : AthrPalette.success,
                              )
                            else
                              IconButton(
                                tooltip: 'تحميل للاستماع أوفلاين',
                                icon: isDl
                                    ? const SizedBox(
                                        width: 16,
                                        height: 16,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                        ),
                                      )
                                    : Icon(
                                        Icons.download_for_offline_outlined,
                                        size: 20,
                                        color: isActive
                                            ? AthrPalette.goldLight
                                            : null,
                                      ),
                                onPressed: isDl
                                    ? null
                                    : () => _ctrl.downloadEpisode(ep),
                              ),
                          ],
                        ),
                      );
                    },
                  ),
                ),
                if (_ctrl.current != null) _buildPlayerDock(context),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildPlayerDock(BuildContext context) {
    final ep = _ctrl.current!;
    final totalMs = _ctrl.duration.inMilliseconds;
    final posMs =
        _ctrl.position.inMilliseconds.clamp(0, totalMs > 0 ? totalMs : 1);

    return Container(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
      decoration: BoxDecoration(
        color: AthrPalette.petroleumDeep,
        border: Border(
          top: BorderSide(color: AthrPalette.gold.withValues(alpha: 0.55)),
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      ep.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: AthrPalette.goldLight,
                        fontFamily: 'Amiri',
                        fontSize: 17,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    Text(
                      ep.speaker,
                      style: TextStyle(
                        color: AthrPalette.inkDark.withValues(alpha: 0.72),
                        fontSize: 11,
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: 'مشاركة كبطاقة',
                icon: const Icon(
                  Icons.share_outlined,
                  color: AthrPalette.goldLight,
                  size: 19,
                ),
                onPressed: () => showAthrShareCardSheet(
                  context,
                  heading: _categoryHeaderTitle,
                  body: '${ep.title}\n${ep.subtitle}',
                  reference: ep.speaker,
                ),
              ),
              TextButton(
                onPressed: _ctrl.cycleSpeed,
                child: Text(
                  '${_ctrl.speed}x',
                  style: const TextStyle(
                    color: AthrPalette.goldLight,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              IconButton(
                icon: const Icon(
                  Icons.close_rounded,
                  color: AthrPalette.inkDark,
                  size: 19,
                ),
                onPressed: _ctrl.stop,
              ),
            ],
          ),
          SliderTheme(
            data: SliderTheme.of(context).copyWith(
              trackHeight: 3,
              thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 6),
            ),
            child: Slider(
              value: totalMs > 0 ? posMs / totalMs : 0,
              activeColor: AthrPalette.gold,
              inactiveColor: Colors.white.withValues(alpha: 0.18),
              onChanged: totalMs > 0
                  ? (v) => _ctrl.seek(
                        Duration(milliseconds: (v * totalMs).round()),
                      )
                  : null,
            ),
          ),
          Row(
            children: [
              Text(
                _fmt(_ctrl.position),
                style: const TextStyle(
                  color: AthrPalette.inkDark,
                  fontSize: 11,
                ),
              ),
              const Spacer(),
              IconButton(
                tooltip: 'ترجيع 15 ثانية',
                icon: const Icon(
                  Icons.replay_10_rounded,
                  color: AthrPalette.inkDark,
                ),
                onPressed: () => _ctrl.seekBy(const Duration(seconds: -15)),
              ),
              IconButton(
                iconSize: 38,
                color: AthrPalette.goldLight,
                icon: Icon(
                  _ctrl.isPlaying
                      ? Icons.pause_circle_filled_rounded
                      : Icons.play_circle_filled_rounded,
                ),
                onPressed: _ctrl.togglePlay,
              ),
              IconButton(
                tooltip: 'تقديم 15 ثانية',
                icon: const Icon(
                  Icons.forward_10_rounded,
                  color: AthrPalette.inkDark,
                ),
                onPressed: () => _ctrl.seekBy(const Duration(seconds: 15)),
              ),
              const Spacer(),
              Text(
                _fmt(_ctrl.duration),
                style: const TextStyle(
                  color: AthrPalette.inkDark,
                  fontSize: 11,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

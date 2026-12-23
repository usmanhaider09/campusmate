import 'package:cloud_firestore/cloud_firestore.dart';

/// "Computer-Science", " computer  science ", "C.S." -> text that can be
/// compared: lowercase, no dots, other symbols turned into single spaces.
String normalizeDepartment(String s) {
  return s
      .toLowerCase()
      .replaceAll(RegExp(r"[.'’]"), '')
      .replaceAll(RegExp(r'[^\p{L}\p{N}]+', unicode: true), ' ')
      .trim();
}

const _stopWords = {'of', 'and', 'the', 'in', 'for'};

/// One department of a university, with other names people use for it.
class Department {
  const Department({required this.name, this.aliases = const []});

  final String name;

  /// Other names, e.g. "CS" and "CSE" for "Computer Science".
  final List<String> aliases;

  /// First letters of the name: "Computer Science" -> "cs",
  /// "Computer Science and Engineering" -> "cse".
  String get initials {
    final words = normalizeDepartment(name)
        .split(' ')
        .where((w) => w.isNotEmpty && !_stopWords.contains(w));
    return words.map((w) => w[0]).join();
  }

  factory Department.fromMap(Map<String, dynamic> data) {
    final raw = data['aliases'];
    return Department(
      name: ((data['name'] as String?) ?? '').trim(),
      aliases: [
        if (raw is List)
          for (final a in raw)
            if (a is String && a.trim().isNotEmpty) a.trim(),
      ],
    );
  }

  Map<String, dynamic> toMap() => {'name': name, 'aliases': aliases};
}

class University {
  const University({
    required this.id,
    required this.name,
    required this.emailDomain,
    this.isActive = true,
    this.departments = const [],
  });

  final String id;
  final String name;

  /// For example "northbridge.edu" (stored lowercase, without "@").
  final String emailDomain;
  final bool isActive;

  /// The official list of departments, kept by the university admin.
  final List<Department> departments;

  String get emailHint => '@$emailDomain';

  factory University.fromMap(String id, Map<String, dynamic> data) {
    final raw = data['departments'];
    final departments = <Department>[];
    if (raw is List) {
      for (final item in raw) {
        if (item is Map) {
          final d = Department.fromMap(Map<String, dynamic>.from(item));
          if (d.name.isNotEmpty) departments.add(d);
        }
      }
    }
    return University(
      id: id,
      name: (data['name'] as String?) ?? '',
      emailDomain: ((data['emailDomain'] as String?) ?? '').toLowerCase(),
      isActive: (data['isActive'] as bool?) ?? true,
      departments: departments,
    );
  }

  Map<String, dynamic> toNewDocument() => {
    'name': name,
    'emailDomain': emailDomain,
    'isActive': true,
    'createdAt': FieldValue.serverTimestamp(),
  };

  /// The official department name for whatever the student typed, or null if
  /// it is not on the list. It matches, in this order:
  /// 1. the department name itself (ignoring capitals, dots, extra spaces),
  /// 2. one of its other names (aliases),
  /// 3. the first letters of its name ("CS" for "Computer Science").
  String? resolveDepartment(String raw) {
    final key = normalizeDepartment(raw);
    if (key.isEmpty) return null;
    for (final d in departments) {
      if (normalizeDepartment(d.name) == key) return d.name;
    }
    for (final d in departments) {
      for (final a in d.aliases) {
        if (normalizeDepartment(a) == key) return d.name;
      }
    }
    for (final d in departments) {
      if (d.initials == key) return d.name;
    }
    return null;
  }

  /// True if [email] ends with this university's domain (or a subdomain,
  /// e.g. students.northbridge.edu).
  bool matchesEmail(String email) {
    if (emailDomain.isEmpty) return true;
    final at = email.lastIndexOf('@');
    if (at < 0) return false;
    final domain = email.substring(at + 1).trim().toLowerCase();
    return domain == emailDomain || domain.endsWith('.$emailDomain');
  }
}

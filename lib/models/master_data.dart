class MedicineMaster {
  MedicineMaster({
    required this.id,
    required this.name,
  });

  final int id;
  final String name;

  factory MedicineMaster.fromMap(Map<String, dynamic> map) {
    return MedicineMaster(
      id: (map['id'] as num?)?.toInt() ?? 0,
      name: (map['name'] as String? ?? '').trim(),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      if (id > 0) 'id': id,
      'name': name.trim(),
    };
  }
}

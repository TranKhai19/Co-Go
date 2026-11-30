class Mission {
  final String id;
  final String title;
  final String description;
  final int current;
  final int target;
  final int rewardCoins;
  final int rewardExp;
  final bool isClaimed;
  final String category; // 'daily' | 'achievement'
  final String iconName;

  const Mission({
    required this.id,
    required this.title,
    required this.description,
    required this.current,
    required this.target,
    required this.rewardCoins,
    required this.rewardExp,
    this.isClaimed = false,
    this.category = 'daily',
    this.iconName = 'flutter_dash',
  });

  bool get isCompleted => current >= target;
  double get progress => (current / target).clamp(0.0, 1.0);

  Mission copyWith({
    String? id,
    String? title,
    String? description,
    int? current,
    int? target,
    int? rewardCoins,
    int? rewardExp,
    bool? isClaimed,
    String? category,
    String? iconName,
  }) {
    return Mission(
      id: id ?? this.id,
      title: title ?? this.title,
      description: description ?? this.description,
      current: current ?? this.current,
      target: target ?? this.target,
      rewardCoins: rewardCoins ?? this.rewardCoins,
      rewardExp: rewardExp ?? this.rewardExp,
      isClaimed: isClaimed ?? this.isClaimed,
      category: category ?? this.category,
      iconName: iconName ?? this.iconName,
    );
  }
}

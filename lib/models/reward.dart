/// Something a member can spend points on; redeemable any number of times.
class Reward {
  final String id;
  final String title; // 1..60 chars
  final int cost; // 1..10000

  const Reward({required this.id, required this.title, required this.cost});

  factory Reward.fromJson(Map<String, dynamic> json, String docId) => Reward(
    id: docId,
    title: json['title'] as String,
    cost: json['cost'] as int,
  );

  Map<String, dynamic> toJson() => {'title': title, 'cost': cost};
}

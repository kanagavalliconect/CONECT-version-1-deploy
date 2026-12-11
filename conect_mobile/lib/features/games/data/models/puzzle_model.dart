class PuzzleModel {
  final String id;
  final String title;
  final String fen;
  final String solution;
  final String difficulty;
  final int points;
  final String? hint;

  PuzzleModel({
    required this.id,
    required this.title,
    required this.fen,
    required this.solution,
    required this.difficulty,
    required this.points,
    this.hint,
  });

  factory PuzzleModel.fromJson(Map<String, dynamic> json) => PuzzleModel(
        id: json['id'] ?? '',
        title: json['title'] ?? '',
        fen: json['fen'] ?? '',
        solution: json['solution'] ?? '',
        difficulty: json['difficulty'] ?? 'beginner',
        points: json['points'] ?? 100,
        hint: json['hint'],
      );
}

import 'package:flutter/material.dart';

class ScienceQuizGame extends StatefulWidget {
  final Function(int) onScore;
  const ScienceQuizGame({super.key, required this.onScore});
  @override
  State<ScienceQuizGame> createState() => _ScienceQuizGameState();
}

class _ScienceQuizGameState extends State<ScienceQuizGame> {
  int score = 0;
  int currentQuestion = 0;
  bool gameOver = false;

  final List<Map<String, dynamic>> questions = [
    {
      'q': 'What is the chemical symbol for water?',
      'options': ['H2O', 'CO2', 'O2', 'NaCl'],
      'ans': 0
    },
    {
      'q': 'Which planet is known as the Red Planet?',
      'options': ['Earth', 'Mars', 'Jupiter', 'Saturn'],
      'ans': 1
    },
    {
      'q': 'What is the largest mammal?',
      'options': ['Elephant', 'Blue Whale', 'Giraffe', 'Hippopotamus'],
      'ans': 1
    },
    {
      'q': 'What gas do plants absorb?',
      'options': ['Oxygen', 'Nitrogen', 'Carbon Dioxide', 'Hydrogen'],
      'ans': 2
    },
    {
      'q': 'How many bones in the adult human body?',
      'options': ['206', '300', '150', '250'],
      'ans': 0
    },
  ];

  void _checkAnswer(int index) {
    if (index == questions[currentQuestion]['ans']) score += 20;
    if (currentQuestion < questions.length - 1) {
      setState(() => currentQuestion++);
    } else {
      setState(() => gameOver = true);
      widget.onScore(score);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (gameOver) {
      return Center(
        child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
          const Text('Quiz Complete!',
              style: TextStyle(fontSize: 24, fontWeight: FontWeight.w900)),
          Text('Score: $score', style: const TextStyle(fontSize: 18)),
          const SizedBox(height: 16),
          ElevatedButton(
            onPressed: () => setState(() {
              score = 0;
              currentQuestion = 0;
              gameOver = false;
            }),
            child: const Text('Play Again'),
          )
        ]),
      );
    }
    final q = questions[currentQuestion];
    return Padding(
      padding: const EdgeInsets.all(24),
      child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
        Text('Question ${currentQuestion + 1}/${questions.length}',
            style: const TextStyle(fontSize: 16, color: Colors.grey)),
        const SizedBox(height: 16),
        Text(q['q'],
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
        const SizedBox(height: 32),
        ...List.generate(
            q['options'].length,
            (i) => Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: SizedBox(
                      width: double.infinity,
                      child: ElevatedButton(
                        onPressed: () => _checkAnswer(i),
                        style: ElevatedButton.styleFrom(
                            minimumSize: const Size(0, 50),
                            backgroundColor: Colors.white,
                            foregroundColor: Colors.black,
                            side: const BorderSide(color: Colors.black12)),
                        child: Text(q['options'][i],
                            style: const TextStyle(fontSize: 16)),
                      )),
                )),
      ]),
    );
  }
}

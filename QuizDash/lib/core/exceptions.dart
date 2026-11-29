class QuizValidationException implements Exception {
  QuizValidationException(this.message);
  final String message;
  @override
  String toString() => message;
}

class JoinException implements Exception {
  JoinException(this.message);
  final String message;
  @override
  String toString() => message;
}

class AnswerException implements Exception {
  AnswerException(this.message);
  final String message;
  @override
  String toString() => message;
}
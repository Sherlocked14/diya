import 'package:equatable/equatable.dart';

/// The outcome of something that can fail in an expected way.
///
/// Exceptions are kept for bugs, so callers handle both cases with a `switch`.
sealed class Result<T> extends Equatable {
  const new();
}

final class Ok<T> extends Result<T> {
  const new(this.value);

  final T value;

  @override
  List<Object?> get props => [value];
}

final class Err<T> extends Result<T> {
  const new(this.message);

  final String message;

  @override
  List<Object?> get props => [message];
}

import 'package:freezed_annotation/freezed_annotation.dart';

part 'failure.freezed.dart';

@freezed
class Failure with _$Failure {
  const factory Failure.network([String? message]) = _Network;
  const factory Failure.server([String? message]) = _Server;
  const factory Failure.unexpected([String? message]) = _Unexpected;
}

import 'package:smoke/smoke.dart';

void main() {
  final sum = smokeAdd(40, 2);
  if (sum != 42) throw StateError('smoke_add(40, 2) returned $sum');
  print('smoke_add works');
}

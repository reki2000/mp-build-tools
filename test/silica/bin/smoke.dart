import 'dart:ffi';
import 'dart:typed_data';

import 'package:smoke/smoke.dart';

void main() {
  final sum = smokeAdd(40, 2);
  if (sum != 42) throw StateError('smoke_add(40, 2) returned $sum');
  final values = Uint32List(4);
  if (!smokeFill(values.address, 4, 4) || values.join(' ') != '0 1 4 9') {
    throw StateError('smoke_fill wrote $values');
  }
  if (smokeFill(values.address, 4, 5))
    throw StateError('smoke_fill ignored the capacity');
  print('smoke module works');
}

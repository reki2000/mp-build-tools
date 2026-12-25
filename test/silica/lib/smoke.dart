import 'dart:ffi';

@Native<Uint32 Function(Uint32, Uint32)>(symbol: 'smoke_add', isLeaf: true)
external int smokeAdd(int a, int b);

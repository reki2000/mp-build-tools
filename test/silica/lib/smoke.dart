import 'dart:ffi';

@Native<Uint32 Function(Uint32, Uint32)>(symbol: 'smoke_add', isLeaf: true)
external int smokeAdd(int a, int b);

@Native<Bool Function(Pointer<Uint32>, Uint32, Uint32)>(
  symbol: 'smoke_fill',
  isLeaf: true,
)
external bool smokeFill(Pointer<Uint32> memory, int capacity, int count);

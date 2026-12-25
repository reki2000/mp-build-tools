import 'dart:io';

import 'package:code_assets/code_assets.dart';
import 'package:hooks/hooks.dart';
import 'package:native_toolchain_c/native_toolchain_c.dart';

const _module = 'smoke';

/// Generates C from the Silica module and compiles it for the target.
void main(List<String> args) => build(args, (input, output) async {
  if (!input.config.buildCodeAssets) return;
  final source = input.packageRoot.resolve('src/$_module.slc');
  final generated = input.outputDirectory.resolve('$_module.c');
  output.dependencies.add(source);
  // Hooks receive PATH but not SLC.
  await _run('slc', [
    'build',
    '--emit-c',
    '--portable-c',
    source.toFilePath(),
    '-o',
    generated.toFilePath(), //
  ]);
  // CBuilder lists the C file as a dependency, and the hook runs again when a
  // dependency is newer than the start of the build.
  await File.fromUri(
    generated,
  ).setLastModified(await File.fromUri(source).lastModified());

  if (input.config.code.targetOS == OS.windows) {
    await _buildWindows(input, output, generated);
    return;
  }
  await CBuilder.library(
    name: _module,
    assetName: '$_module.dart',
    sources: [generated.toFilePath()],
    std: 'gnu11',
  ).run(input: input, output: output);
});

/// Compiles with Clang, because [CBuilder] uses MSVC on Windows and MSVC does
/// not accept the C code of Silica. Clang finds the libraries and the linker of
/// Visual Studio by itself.
Future<void> _buildWindows(
  BuildInput input,
  BuildOutputBuilder output,
  Uri source,
) async {
  final code = input.config.code;
  final target = switch (code.targetArchitecture) {
    Architecture.arm64 => 'aarch64-pc-windows-msvc',
    Architecture.x64 => 'x86_64-pc-windows-msvc',
    final other => throw UnsupportedError('Windows on $other'),
  };
  final library = input.outputDirectory.resolve('$_module.dll');
  await _run(_windowsClang(code.cCompiler?.compiler), [
    '--target=$target',
    '-std=gnu11',
    '-O2',
    '-shared',
    source.toFilePath(),
    '-o',
    library.toFilePath(), //
  ]);
  output.assets.code.add(
    CodeAsset(
      package: input.packageName,
      name: '$_module.dart',
      linkMode: DynamicLoadingBundled(),
      file: library,
    ),
  );
}

/// Returns the Clang component of the Visual Studio that Flutter selected, the
/// LLVM release in its default folder, or the `clang` on PATH.
String _windowsClang(Uri? msvc) {
  final path = msvc?.toFilePath() ?? '';
  final tools = path.toLowerCase().indexOf(r'\vc\tools\msvc\');
  final candidates = [
    if (tools >= 0)
      for (final host in ['x64', 'ARM64'])
        '${path.substring(0, tools)}\\VC\\Tools\\Llvm\\$host\\bin\\clang.exe',
    r'C:\Program Files\LLVM\bin\clang.exe',
  ];
  return candidates.firstWhere(
    (file) => File(file).existsSync(),
    orElse: () => 'clang',
  );
}

Future<void> _run(String executable, List<String> arguments) async {
  final result = await Process.run(executable, arguments);
  if (result.exitCode != 0) {
    throw ProcessException(
      executable,
      arguments,
      '${result.stdout}${result.stderr}',
      result.exitCode,
    );
  }
}

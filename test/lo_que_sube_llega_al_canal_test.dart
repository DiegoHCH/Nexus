import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:nexus/features/assistant/data/datasources/claude_cli_data_source.dart';
import 'package:nexus/features/assistant/data/datasources/el_proceso_que_espera.dart';
import 'package:nexus/features/assistant/domain/entities/peticion_de_permiso.dart';
import 'package:nexus/features/workspace/domain/usecases/allowed_commands.dart';

// Con qué argumentos se lanza `claude` cuando la carpeta niega lo que sube
// con curl: con alguien delante, como pregunta; sin nadie, como negación.
//
// 🔴 El reporte: crear unos mocks en `localhost:9777` y Nexus negándolo aunque
// se autorizara en el chat. Los patrones iban siempre por `--disallowedTools`,
// y ahí el CLI corta sin que el comando llegue al canal donde Nexus lee a
// dónde va. Ver `LoQueSubeSePregunta`, donde está medido contra el binario.
//
// Con un proceso de verdad, como `el_proceso_que_espera_test`: lo que se
// prueba es lo que le llega al CLI, y eso solo se ve lanzándolo.

/// Un `claude` de mentira que apunta sus argumentos, uno por línea, y contesta
/// lo justo del protocolo.
const _sustituto = r'''
mkdir -p "$CLAUDE_CONFIG_DIR"
flujo=0
for a in "$@"; do
  printf '%s\n' "$a"
  [ "$a" = "--input-format" ] && flujo=1
done > "$CLAUDE_CONFIG_DIR/argv"
turno() {
  echo '{"type":"system","subtype":"init","session_id":"s1"}'
  echo '{"type":"result","subtype":"success","session_id":"s1","result":"hecho"}'
}
if [ $flujo = 0 ]; then turno; exit 0; fi
while IFS= read -r linea; do
  case "$linea" in
    *'"type":"user"'*) turno;;
  esac
done
''';

void main() {
  const bloqueado = 'Bash(*rm -rf*)';

  late Directory tmp;
  late String config;
  late LosProcesosEnEspera enEspera;
  late ClaudeCliDataSource cli;

  setUp(() async {
    tmp = await Directory.systemTemp.createTemp('lo_que_sube_llega');
    config = '${tmp.path}/config';
    final binario = '${tmp.path}/claude';
    await File(binario).writeAsString('#!/bin/sh\n$_sustituto');
    await Process.run('chmod', ['+x', binario]);
    enEspera = LosProcesosEnEspera();
    cli = ClaudeCliDataSource(binario: binario, enEspera: enEspera);
  });

  tearDown(() async {
    enEspera.soltarTodos();
    await tmp.delete(recursive: true);
  });

  /// Lanza un turno y devuelve los argumentos que le llegaron al CLI.
  Future<List<String>> argumentos({required bool conAlguien}) async {
    await cli
        .run(
          'hola',
          workingDirectory: tmp.path,
          permissionMode: 'default',
          configDir: config,
          disallowedTools: [bloqueado, ...AllowedCommands.loQueNoSube],
          alPedirPermiso: conAlguien
              ? (_) async => const PermisoDenegado('no')
              : null,
        )
        .toList();
    return File('$config/argv').readAsLines();
  }

  /// Lo que va detrás de un flag variádico, hasta el flag siguiente.
  List<String> detrasDe(List<String> args, String flag) {
    final donde = args.indexOf(flag);
    if (donde == -1) return const [];
    return args.skip(donde + 1).takeWhile((a) => !a.startsWith('--')).toList();
  }

  test('con alguien delante, lo que sube con curl va como pregunta', () async {
    final args = await argumentos(conAlguien: true);

    final ajustes = args[args.indexOf('--settings') + 1];
    expect(jsonDecode(ajustes), {
      'permissions': {'ask': AllowedCommands.loQueNoSube},
    });
    // Y lo bloqueado en la carpeta se sigue negando en seco, sin los de curl.
    expect(detrasDe(args, '--disallowedTools'), [bloqueado]);
  });

  test('sin nadie delante sigue siendo negación, y no hay ajustes', () async {
    final args = await argumentos(conAlguien: false);

    expect(args, isNot(contains('--settings')));
    expect(detrasDe(args, '--disallowedTools'), [
      bloqueado,
      ...AllowedCommands.loQueNoSube,
    ]);
  });
}

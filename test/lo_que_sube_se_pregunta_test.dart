import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:nexus/features/assistant/domain/usecases/lo_que_sube_se_pregunta.dart';
import 'package:nexus/features/workspace/domain/usecases/allowed_commands.dart';

/// 🔴 El reporte: crear unos mocks en la consola de pruebas —`localhost:9777`—
/// y Nexus negándolo aunque se autorizara en el chat. La negación por patrón
/// cortaba en el CLI, antes de que nadie leyera a dónde iba el `curl`.
///
/// Medido contra el binario 2.1.333: como `permissions.ask` los mismos
/// patrones llegan al canal de permisos, también con `curl` ya concedido y
/// también en `acceptEdits`. Ver [LoQueSubeSePregunta].
void main() {
  const bloqueado = 'Bash(*rm -rf*)';
  final negadas = [bloqueado, ...AllowedCommands.loQueNoSube, 'mcp__x__enviar'];

  test('sin nadie delante todo sigue siendo negación', () {
    final (:negar, :preguntar) = LoQueSubeSePregunta.repartir(
      negadas,
      hayCanal: false,
    );
    expect(negar, negadas);
    expect(preguntar, isEmpty);
    expect(LoQueSubeSePregunta.comoAjustes(preguntar), isNull);
  });

  test('con alguien delante, lo que sube con curl se pregunta', () {
    final (:negar, :preguntar) = LoQueSubeSePregunta.repartir(
      negadas,
      hayCanal: true,
    );
    expect(preguntar, AllowedCommands.loQueNoSube);
    // Y solo eso: lo bloqueado en la carpeta y lo que escribe hacia fuera por
    // un conector se siguen negando en seco.
    expect(negar, [bloqueado, 'mcp__x__enviar']);
  });

  test('y viaja como ajustes del CLI, en `permissions.ask`', () {
    final ajustes = LoQueSubeSePregunta.comoAjustes(const [
      'Bash(curl -d*)',
      'Bash(curl * -d*)',
    ])!;
    expect(jsonDecode(ajustes), {
      'permissions': {
        'ask': ['Bash(curl -d*)', 'Bash(curl * -d*)'],
      },
    });
  });

  test('si la carpeta no trae esos patrones, no se inventa ninguno', () {
    final (:negar, :preguntar) = LoQueSubeSePregunta.repartir(const [
      bloqueado,
    ], hayCanal: true);
    expect(negar, [bloqueado]);
    expect(preguntar, isEmpty);
  });
}

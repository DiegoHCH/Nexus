import 'dart:convert';

import 'package:nexus/features/workspace/domain/usecases/allowed_commands.dart';

/// Con alguien delante, lo que sube con curl **se pregunta** en vez de negarse
/// en seco.
///
/// 🔴 **Porque una negación por patrón no sabe leer a dónde va.** Los patrones
/// de [AllowedCommands.loQueNoSube] viajaban siempre por `--disallowedTools`,
/// y ahí el CLI corta sin consultar a nadie: `curl -d … http://localhost:9777`
/// —crear un mock en una consola de pruebas de este mismo Mac— moría antes de
/// que Nexus pudiera leerlo. El lector que sí distingue el destino
/// —[LoQueSubeUnCurl.subeHaciaFuera]— vive al otro lado del canal de permisos,
/// así que el comando tiene que **llegar** al canal.
///
/// Quitar los patrones sin más no valía: si el perfil de quien usa esto ya
/// concede `curl` por su cuenta —un `Bash(curl:*)` en sus ajustes de Claude—,
/// el CLI no pregunta y la subida pasa sin que nadie la lea. Lo que hace falta
/// es una regla que **gane al permiso y aun así pregunte**, y el CLI la tiene:
/// `permissions.ask`, que se le pasa por `--settings`.
///
/// Medido contra el binario 2.1.333, con `--permission-prompt-tool stdio` y
/// `curl -s -m 2 -d a=b http://127.0.0.1:9/x`, siempre con `curl` concedido
/// por `--allowedTools 'Bash(curl:*)'`:
///
/// | además | qué pasa |
/// |---|---|
/// | nada | corre sin preguntar |
/// | `--disallowedTools` con los patrones | se niega sin llegar al canal |
/// | `--settings` con los patrones en `ask` | **llega al canal**, en `default` |
/// | lo mismo en `acceptEdits` | llega al canal igual |
///
/// O sea: como `ask`, los patrones siguen atrapando exactamente lo que
/// atrapaban como negación, y quien decide pasa a ser Nexus, que lee el
/// comando entero. Hacia fuera lo niega igual que antes; hacia este Mac lo
/// deja seguir.
///
/// **Sin nadie delante no cambia nada**, y es a propósito: la agenda, la cola
/// y el teléfono no tienen canal, y una pregunta sin canal se pierde. Ahí los
/// patrones siguen siendo negación, también para `localhost`.
abstract final class LoQueSubeSePregunta {
  /// Lo negado, repartido entre lo que el CLI niega solo y lo que pregunta.
  static ({List<String> negar, List<String> preguntar}) repartir(
    List<String> negadas, {
    required bool hayCanal,
  }) {
    if (!hayCanal) return (negar: negadas, preguntar: const []);
    final sube = AllowedCommands.loQueNoSube.toSet();
    return (
      negar: [
        for (final regla in negadas)
          if (!sube.contains(regla)) regla,
      ],
      preguntar: [
        for (final regla in negadas)
          if (sube.contains(regla)) regla,
      ],
    );
  }

  /// Lo que se le pasa al CLI por `--settings`, o `null` si no hay nada que
  /// preguntar. Se suma a los ajustes del perfil, no los sustituye.
  static String? comoAjustes(List<String> preguntar) => preguntar.isEmpty
      ? null
      : jsonEncode({
          'permissions': {'ask': preguntar},
        });
}

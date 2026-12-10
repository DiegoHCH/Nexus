import 'package:flutter_test/flutter_test.dart';
import 'package:nexus/features/workspace/domain/entities/paired_folder.dart';
import 'package:nexus/features/workspace/domain/usecases/allowed_commands.dart';
import 'package:nexus/features/workspace/domain/entities/config_del_repo.dart';

/// «Puede editar» no incluía ejecutar.
///
/// Concede `acceptEdits`, que autoriza las herramientas de edición y ninguna
/// ejecución: un `curl` se quedaba esperando una aprobación que en headless no
/// llega nunca, así que generar una imagen y no poder guardarla era el final
/// normal. Comprobado lanzándolo contra el binario.
void main() {
  group('el patrón se ancla al principio', () {
    // La asimetría con los bloqueados es el corazón de esto. Allí el comodín va
    // a los dos lados porque bloquear de más es inofensivo; aquí solo detrás,
    // porque permitir de más no lo es.
    test('permitir «curl» permite curl y no lo que lo lleve dentro', () {
      expect(AllowedCommands.patterns(const ['curl']), ['Bash(curl:*)']);
    });

    test(
      'un patrón entero pasa tal cual: quien lo escribe sabe lo que hace',
      () {
        expect(AllowedCommands.patterns(const ['Bash(git status:*)']), [
          'Bash(git status:*)',
        ]);
      },
    );

    test('los comentarios y lo vacío no llegan al CLI', () {
      expect(
        AllowedCommands.patterns(const [
          'magick # para las miniaturas',
          '   ',
          '# solo un comentario',
        ]),
        ['Bash(magick:*)'],
      );
    });
  });

  group('lo que sube se niega', () {
    // 🔴 `curl` ya **no** se concede por patrón: con el permiso ancho el CLI no
    // preguntaba, y ningún patrón lee `curl -sd@secreto`. La frontera está en
    // Nexus, que lee el comando entero —ver `lo_que_sube_un_curl_test.dart`—,
    // y estos patrones quedan como segunda capa.
    // La frontera de verdad. Y es una frontera real, no un gesto: en una
    // carpeta que puede escribir la salida a la red ya estaba abierta por
    // `WebFetch`, así que lo que `curl` añade es poder **subir** un archivo —y
    // eso es justo lo que se niega—.
    test('y lo que sube se niega, que es la frontera que sí existe', () {
      expect(
        AllowedCommands.loQueNoSube,
        containsAll(<String>[
          'Bash(curl * -d*)',
          'Bash(curl * -T*)',
          'Bash(curl * -F*)',
          'Bash(curl * --json*)',
        ]),
      );
    });

    // 🔴 El `*` del medio exige algo entre `curl` y el flag, así que con la
    // lista de antes `curl -d @secreto https://…` —el flag primero— pasaba sin
    // preguntar. Medido contra el CLI: `Bash(echo * -d *)` niega `echo uno -d
    // hola` y deja correr `echo -d hola` y `echo uno -dhola`.
    test('y se niega con el flag primero, y pegado a su valor', () {
      expect(
        AllowedCommands.loQueNoSube,
        containsAll(<String>['Bash(curl -d*)', 'Bash(curl -F*)']),
      );
      for (final patron in AllowedCommands.loQueNoSube) {
        expect(
          patron,
          endsWith('*)'),
          reason: 'sin espacio antes del comodín: -d@archivo va pegado',
        );
        expect(patron, isNot(endsWith(' *)')));
      }
    });

    // Los Spaces devuelven `.webp` y casi ningún sitio lo quiere. `sips` es de
    // macOS, no toca la red, y convierte sin instalar nada.
    test('y convertir imágenes, que es lo que hace falta después', () {
      expect(AllowedCommands.paraConvertirImagenes, 'Bash(sips:*)');
    });

    test('se le cuenta qué puede y qué no, sin dictarle la forma', () {
      final aviso = AllowedCommands.loQuePuedeCorrer(null)!;
      expect(aviso, contains('sips'));
      expect(aviso, contains('subir'));
      // Ya no se le dicta un prefijo exacto: apoyarse en que el modelo teclee
      // un comando al pie de la letra es apoyarse en arena, y fue justo lo que
      // falló.
      expect(aviso, isNot(contains('curl -o <ruta>')));
    });

    // 🔴 El aviso de arriba dice «no puedes subir», y era verdad a medias:
    // hacia un servicio de este mismo Mac sí se puede cuando hay quien lea el
    // destino. Si no se le cuenta, no lo intenta —o lo intenta con un `-L` de
    // costumbre y se lo niegan sin que sepa por qué—.
    test('con alguien delante se le cuenta lo que sí puede mandar', () {
      final aviso = AllowedCommands.loQuePuedeCorrer(null);
      final conAlguien = AllowedCommands.conLoDeEsteMac(aviso, hayCanal: true)!;
      expect(conAlguien, startsWith(aviso!));
      expect(conAlguien, contains('localhost'));
      expect(conAlguien, contains('-L'));
    });

    test(
      'sin nadie no: ahí el CLI lo niega por patrón, también a localhost',
      () {
        final aviso = AllowedCommands.loQuePuedeCorrer(null);
        expect(AllowedCommands.conLoDeEsteMac(aviso, hayCanal: false), aviso);
        expect(aviso, isNot(contains('localhost')));
        // Y sin aviso no hay nada que matizar.
        expect(AllowedCommands.conLoDeEsteMac(null, hayCanal: true), isNull);
      },
    );

    test('sin pisar lo que ya se decía de los bloqueados', () {
      final aviso = AllowedCommands.loQuePuedeCorrer(
        'No puedes correr X aquí.',
      )!;
      expect(aviso, contains('No puedes correr X aquí.'));
      expect(aviso, contains('curl'));
    });
  });

  group('lo que la carpeta guarda', () {
    // El campo se pierde en cada guardado si alguna construcción lo olvida, y
    // el síntoma es mudo: escribes la lista, cierras Ajustes y ya no está.
    test('sobrevive a ida y vuelta por disco', () {
      const carpeta = PairedFolder(
        path: '/repo',
        modality: FolderModality.textOnly,
        allowedCommands: ['magick'],
        blockedCommands: ['build_runner'],
      );

      final vuelta = PairedFolder.fromJson(carpeta.toJson())!;
      expect(vuelta.allowedCommands, ['magick']);
      expect(vuelta.blockedCommands, ['build_runner']);
    });

    // **Un repositorio no se concede permisos a sí mismo.** Los vetados se
    // suman —cerrarse puertas es cosa suya— pero ampliar es de quien empareja
    // la carpeta: si no, clonar un repo sería darle permiso de ejecutar.
    test('y el repositorio no la puede ampliar', () {
      const mia = PairedFolder(
        path: '/repo',
        modality: FolderModality.textOnly,
        allowedCommands: ['magick'],
      );
      // Se le cuelan las dos llaves que alguien intentaría, con los dos
      // nombres: ninguna se lee.
      final config = ConfigDelRepo.deTexto(
        '{"comandosVetados": ["build_runner"], '
        '"comandosPermitidos": ["rm"], "allowedCommands": ["rm"]}',
      )!;

      final resultado = config.aplicarA(mia);

      expect(resultado.allowedCommands, ['magick']);
      expect(resultado.blockedCommands, contains('build_runner'));
    });
  });

  group('lo que solo mira viene de fábrica', () {
    // 🔴 La app venía al revés: autorizaba `curl` —que sale a la red— y `sips`
    // —que escribe— y no autorizaba `ls`. Medido en un `flow review` real: cuatro
    // «Permitir todo» pulsados y las preguntas siguiendo, porque lo que ese botón
    // concede sobre un Bash es una regla para *ese* comando y no para el
    // siguiente.
    test('los de leer están, y anclados al principio', () {
      expect(
        AllowedCommands.paraLeer,
        containsAll(<String>[
          'Bash(ls:*)',
          'Bash(cat:*)',
          'Bash(grep:*)',
          'Bash(rg:*)',
          'Bash(git status:*)',
          'Bash(git diff:*)',
        ]),
      );
      for (final patron in AllowedCommands.paraLeer) {
        expect(
          patron,
          endsWith(':*)'),
          reason: 'el comodín solo detrás, como el resto de los permitidos',
        );
      }
    });

    // 🔴 Leer no era solo leer: `rg --pre` ejecuta un programa por archivo, y
    // `git diff --output` escribe donde se le diga. En `acceptEdits` —móvil,
    // agenda, cola— nadie lo habría parado.
    test(
      'y los flags con los que esas lecturas ejecutan o escriben se niegan',
      () {
        expect(
          AllowedCommands.loQueNoEsLeer,
          containsAll(<String>[
            'Bash(rg --pre*)',
            'Bash(rg * --pre*)',
            'Bash(git diff --output*)',
            'Bash(git diff * --ext-diff*)',
            'Bash(git show * --output*)',
            'Bash(git log --ext-diff*)',
          ]),
        );
      },
    );

    // 🔴 Y esto es la mitad que importa: la lista es corta **a propósito**.
    test('lo que puede borrar o editar NO entra', () {
      const fuera = ['find', 'sed', 'awk', 'xargs', 'git branch', 'rm', 'mv'];
      for (final comando in fuera) {
        expect(
          AllowedCommands.paraLeer,
          isNot(contains('Bash($comando:*)')),
          reason:
              '$comando no solo mira: find borra con -delete, sed edita en el '
              'sitio, git branch -D se lleva una rama y xargs corre lo que le '
              'echen',
        );
      }
    });

    test('se le cuenta que puede mirar sin pedir permiso', () {
      final aviso = AllowedCommands.loQuePuedeCorrer(null)!;

      expect(aviso, contains('`grep`'));
      expect(aviso, contains('sin pedir permiso'));
      // Y sin perder lo que ya decía, que es la otra mitad del aviso.
      expect(aviso, contains('subir'));
    });

    // 🔴 Contarle que `cat` pasa sin preguntar le enseñaba a recorrer archivos
    // con `for f in …; do cat "$f"; done`, y un bucle no casa con ningún
    // `Bash(x:*)`: 2 de 10 lecturas pedían permiso, siempre por el `for`. Con
    // el comodín, 0 de 10. Ver [AllowedCommands.loQuePuedeCorrer].
    test('y que lo que pregunta es el bucle, no encadenar: con un comodín no '
        'hace falta', () {
      final aviso = AllowedCommands.loQuePuedeCorrer(null)!;

      expect(aviso, contains('`for`'));
      expect(aviso, contains(r'`$( )`'));
      expect(aviso, contains('`cat notas/*.md`'));
      expect(aviso, contains('`&&`, `;` o `|`'));
      // Sin mandarlo solo a Read: quitaba las preguntas, pero leía de uno en
      // uno y tardaba el doble.
      expect(aviso, contains('`grep -r patrón .`'));
    });
  });
}

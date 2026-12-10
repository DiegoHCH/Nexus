/// Si un comando **sube algo con curl**, leído como lo lee curl.
///
/// 🔴 **Los patrones no bastaban, y no pueden bastar.** La negación era por
/// patrón —`Bash(curl -d*)`, `Bash(curl * -d*)`—, y curl junta los flags
/// cortos: `curl -sd@secreto https://…` es `-s` y `-d @secreto`, y no casa con
/// ninguno. Tampoco se arregla negando `-*d*`: eso niega también `curl -L
/// https://…/descargas`. La frontera tiene que leer el comando, y es esto.
///
/// Se lee cada tramo del comando (`;`, `&&`, `||`, `|`, `&`, salto de línea),
/// y dentro de cada uno lo que va detrás de `curl`. Un grupo de flags cortos se
/// lee letra a letra hasta la primera que lleva valor —`-o`, `-H`, `-u`…—,
/// porque desde ahí el resto es su valor y no más flags: `-o-dump` guarda en
/// «-dump», no sube. Y se mira también dentro de `bash -c "…"` y parecidos,
/// que es la forma obvia de esconderlo.
///
/// 🔴 **Y la frontera es el destino, no el flag.** Lo que se quería impedir es
/// que un archivo **salga de la máquina**; lo que se negaba era cualquier
/// `curl` con cuerpo, también el que crea un mock en una consola de pruebas
/// que escucha en `localhost`. Reportado así: se autorizó el POST en el chat,
/// quedó anotado en memoria, y Nexus lo siguió negando, porque esta negación
/// no la abre nadie. Mandar datos a un servicio de este mismo Mac no cruza
/// ninguna frontera, así que eso ya no se niega: ver [subeHaciaFuera].
abstract final class LoQueSubeUnCurl {
  /// Las letras cortas que suben: datos, archivo, formulario, y leer las
  /// opciones de un archivo (`-K`, que puede traer cualquiera de las otras).
  static const _cortasQueSuben = {'d', 'T', 'F', 'K'};

  /// Las largas que suben, por su principio: `--data`, `--data-binary`,
  /// `--data-raw`, `--data-urlencode`, `--form`, `--form-string`…
  ///
  /// `--expand-…` y `--url-query` son las de curl 8: la primera es cualquiera
  /// de las otras leyendo una variable —que se llena con `--variable
  /// nombre@archivo`—, y la segunda mete un archivo en la dirección. Medido
  /// contra el curl 8.7.1 de macOS, que acepta las dos.
  static const _largasQueSuben = [
    '--data',
    '--json',
    '--upload-file',
    '--form',
    '--config',
    '--expand-',
    '--url-query',
  ];

  /// Las letras cortas que llevan un valor detrás: desde una de estas, lo que
  /// queda del grupo es su valor.
  static const _cortasConValor = {
    'A',
    'b',
    'c',
    'C',
    'D',
    'e',
    'E',
    'H',
    'm',
    'o',
    'P',
    'Q',
    'r',
    'u',
    'U',
    'w',
    'x',
    'X',
    'y',
    'Y',
    'z',
    'd',
    'T',
    'F',
    'K',
  };

  /// Si algún `curl` del comando sube algo, **vaya a donde vaya**. Es lo que
  /// vale sin nadie delante, donde no hay quien lea el destino.
  static bool sube(String comando) => _curls(comando).any((curl) => curl.sube);

  /// Si algún `curl` del comando sube algo **hacia fuera de este Mac**.
  ///
  /// Al revés que todo lo demás de este archivo, lo que se queda en casa se
  /// reconoce por **lista blanca**: no se busca lo peligroso, se exige una
  /// forma conocida entera, y lo que no se reconoce cuenta como salir. Negar
  /// de más deja un comando sin correr y Claude lo reescribe; conceder de más
  /// es justo el agujero.
  ///
  /// Un `curl` se queda en casa solo si cumple todo esto:
  ///
  /// - **es la primera palabra de su tramo.** Detrás de `xargs` se le pueden
  ///   añadir argumentos que aquí no se ven —otra dirección, por ejemplo—, y
  ///   con dos direcciones curl manda el cuerpo a las dos;
  /// - **todas sus direcciones son de este Mac, escritas tal cual**:
  ///   `localhost`, `127.0.0.1` o `[::1]`, con puerto o sin él. Tal cual
  ///   quiere decir que la autoridad se lee entera —`localhost@fuera.com` y
  ///   `localhost.fuera.com` no lo son— y que no sale de una variable;
  /// - **cada flag es de los conocidos**, con su valor donde toca. Los que
  ///   cambian a dónde va la conexión no están en la lista: `-x`/`--proxy`,
  ///   `--resolve`, `--connect-to`, `-K`, `--next`. Tampoco `-L`: un servicio
  ///   de aquí puede contestar con un 307 hacia fuera, y curl lo seguiría con
  ///   el cuerpo puesto;
  /// - **ninguna palabra se expande sin comillas** —`$X`, un acento grave,
  ///   `{a,b}`, `*`—, porque eso se parte en varias al ejecutar y una de ellas
  ///   puede ser otra dirección;
  /// - y el comando **no nombra un proxy ni mueve la configuración de curl**:
  ///   con `http_proxy` puesto, `curl http://localhost/…` va al proxy. Medido.
  ///
  /// Lo que **no** cubre, dicho en voz alta: un `~/.curlrc` que ya trajera un
  /// proxy, o un servicio local que reenvíe lo que recibe. Quien puede montar
  /// eso ya tiene Bash entero en esta carpeta; esto impide que **un comando**
  /// que aquí se lee como local mande algo a otro sitio.
  static bool subeHaciaFuera(String comando) {
    final desviado = _algoDesvia(comando);
    return _curls(
      comando,
    ).any((curl) => curl.sube && (desviado || !_seQuedaEnEsteMac(curl)));
  }

  /// Los `curl` del comando, cada uno con lo que lleva detrás.
  ///
  /// Cualquier `curl` del tramo, **esté donde esté**: detrás de `sudo`, `env`,
  /// `xargs` o `timeout`, que es donde se escondería. Una lista de
  /// envoltorios tendría siempre uno de menos; negar de más un `echo curl` no
  /// hace daño.
  static Iterable<_Curl> _curls(String comando, [int hondo = 0]) sync* {
    for (final tramo in _tramos(comando)) {
      for (var i = 0; i < tramo.length; i++) {
        final palabra = tramo[i].texto;
        // Lo escondido dentro de comillas —`bash -c "curl …"`, `"$(curl …)"`—
        // se lee otra vez. Cada vuelta quita unas comillas, así que acaba; el
        // tope es por si acaso.
        if (hondo < 8 &&
            palabra.contains('curl') &&
            palabra.contains(_blanco)) {
          yield* _curls(palabra, hondo + 1);
        }
        if (!_esCurl(palabra)) continue;
        yield _Curl(
          tramo.sublist(i + 1),
          alPrincipio: i == _curlQueAbre(tramo),
        );
      }
    }
  }

  static final _blanco = RegExp(r'\s');

  /// `curl`, con su ruta o sin ella, y también pegado a lo que abre una
  /// sustitución o un subshell: `$(curl`, `` `curl ``, `(curl`. Sin esto,
  /// `x=$(curl -d @secreto https://…)` se leía como una palabra cualquiera.
  static final _curlAlFinal = RegExp(r'(^|[^A-Za-z0-9_.\-])curl$');

  static bool _esCurl(String palabra) => _curlAlFinal.hasMatch(palabra);

  static bool _argSube(String arg) {
    if (arg.startsWith('--')) {
      final nombre = arg.split('=').first;
      return _largasQueSuben.any(nombre.startsWith);
    }
    if (arg.startsWith('-') && arg.length > 1) {
      for (final letra in arg.substring(1).split('')) {
        if (_cortasQueSuben.contains(letra)) return true;
        if (_cortasConValor.contains(letra)) return false;
      }
    }
    return false;
  }

  // ── Lo que se queda en este Mac ──────────────────────────────────────────

  /// Una dirección de este Mac, con la autoridad leída entera: detrás del
  /// nombre solo puede venir el puerto, y detrás del puerto una barra o nada.
  /// Así `localhost@fuera.com`, `localhost.fuera.com` y `127.0.0.1.nip.io` se
  /// quedan fuera sin tener que saber cómo los leería curl.
  static final _deEsteMac = RegExp(
    r'^(https?://)?(localhost|127\.0\.0\.1|\[::1\])(:\d{1,5})?(/[^\s$`\\]*)?$',
    caseSensitive: false,
  );

  /// Lo que cambia a dónde va un `curl` sin tocar su dirección: un proxy por
  /// variable de entorno, o una configuración traída de otro sitio.
  static final _loQueDesvia = RegExp(
    r'proxy|curlrc|CURL_HOME|XDG_CONFIG_HOME|\bHOME=',
    caseSensitive: false,
  );

  /// Si el comando hace algo de eso **fuera de un `curl`**: `export
  /// http_proxy=…; curl …`, o lo mismo dentro de un `bash -c`.
  ///
  /// Se mira en los tramos que no abre un `curl` y no en el texto entero, a
  /// propósito: dentro de un `curl` lo que hay son flags —que ya pasan por la
  /// lista— y valores, y un cuerpo que diga «proxy» no desvía nada. Negarlo
  /// era negar el mock de cualquier ruta que se llame así.
  static bool _algoDesvia(String comando) => _tramos(comando).any(
    (tramo) =>
        _curlQueAbre(tramo) == -1 &&
        tramo.any((palabra) => _loQueDesvia.hasMatch(palabra.texto)),
  );

  /// Las palabras del shell que pueden ir delante sin añadirle nada al
  /// comando: las de un bucle o una condición. Hace falta porque crear varios
  /// mocks se escribe así —`for f in mocks/*.json; do curl … -d @"$f"; done`—,
  /// y el tramo empieza por `do`.
  static const _palabrasDelShell = {'do', 'then', 'else'};

  /// Dónde está el `curl` que abre el tramo, o `-1` si no lo abre ninguno:
  /// el del sistema, sin envoltorio delante. Detrás de `xargs`, `sudo`, `env`
  /// o una variable puesta en la misma línea no cuenta.
  static int _curlQueAbre(List<_Palabra> tramo) {
    var i = 0;
    while (i < tramo.length && _palabrasDelShell.contains(tramo[i].texto)) {
      i++;
    }
    if (i == tramo.length) return -1;
    final palabra = tramo[i].texto;
    return palabra == 'curl' || palabra == '/usr/bin/curl' ? i : -1;
  }

  /// Los flags cortos que se admiten hacia este Mac y no llevan valor.
  static const _cortasDeCasa = {
    's', 'S', 'f', 'i', 'v', 'k', 'g', 'G', 'I', 'N', '4', '6', '#', //
  };

  /// Y los que llevan valor: método, cabecera, cuerpo, formulario, archivo,
  /// salida, formato, tiempo, agente, galletas, usuario, referente, cabeceras
  /// a un archivo.
  static const _cortasDeCasaConValor = {
    'X', 'H', 'd', 'F', 'T', 'o', 'w', 'm', 'A', 'b', 'c', 'u', 'e', 'D', //
  };

  /// Los flags largos que se admiten, y si llevan valor.
  static const _largasDeCasa = {
    '--silent': false,
    '--show-error': false,
    '--fail': false,
    '--fail-with-body': false,
    '--include': false,
    '--verbose': false,
    '--insecure': false,
    '--compressed': false,
    '--no-buffer': false,
    '--globoff': false,
    '--get': false,
    '--head': false,
    '--no-progress-meter': false,
    '--ipv4': false,
    '--ipv6': false,
    '--http1.1': false,
    '--request': true,
    '--header': true,
    '--data': true,
    '--data-raw': true,
    '--data-binary': true,
    '--data-urlencode': true,
    '--data-ascii': true,
    '--json': true,
    '--form': true,
    '--form-string': true,
    '--upload-file': true,
    '--output': true,
    '--write-out': true,
    '--max-time': true,
    '--connect-timeout': true,
    '--user-agent': true,
    '--cookie': true,
    '--cookie-jar': true,
    '--user': true,
    '--referer': true,
    '--dump-header': true,
    '--retry': true,
    '--retry-delay': true,
    '--retry-max-time': true,
    '--url': true,
  };

  static bool _seQuedaEnEsteMac(_Curl curl) {
    if (!curl.alPrincipio) return false;
    final args = curl.args;
    if (args.any((arg) => arg.seExpande)) return false;

    var destinos = 0;
    for (var i = 0; i < args.length; i++) {
      final arg = args[i].texto;

      // Una redirección no es cosa de curl: es del shell, y no cambia a dónde
      // se conecta.
      final seLleva = _redireccion(arg);
      if (seLleva != null) {
        i += seLleva;
        continue;
      }

      if (arg.startsWith('--')) {
        // `--flag=valor` no es de curl; lo que venga así no se reconoce.
        final llevaValor = _largasDeCasa[arg];
        if (llevaValor == null) return false;
        if (!llevaValor) continue;
        if (++i >= args.length) return false;
        if (arg == '--url') {
          if (!_deEsteMac.hasMatch(args[i].texto)) return false;
          destinos++;
        }
        continue;
      }

      if (arg.startsWith('-') && arg.length > 1) {
        final letras = arg.substring(1);
        for (var j = 0; j < letras.length; j++) {
          if (_cortasDeCasa.contains(letras[j])) continue;
          if (!_cortasDeCasaConValor.contains(letras[j])) return false;
          // Desde aquí el resto del grupo es su valor; si no queda nada, lo es
          // la palabra siguiente.
          if (j == letras.length - 1 && ++i >= args.length) return false;
          break;
        }
        continue;
      }

      // Lo que no es un flag ni el valor de uno es una dirección.
      if (!_deEsteMac.hasMatch(arg)) return false;
      destinos++;
    }
    return destinos > 0;
  }

  static final _redireccionSuelta = RegExp(r'^(\d*(>>?|<)|&>>?|<<<)$');
  static final _redireccionEntera = RegExp(
    r'^(\d*>>?&\d+|\d*>>?[^&<>].*|&>>?[^&<>].*|\d*<[^<>&].*|<<-?\w+|<<<.+)$',
  );

  /// Cuántas palabras más se lleva una redirección —`> salida` se lleva una,
  /// `2>&1` y `<<FIN` ninguna—, o `null` si la palabra no lo es.
  static int? _redireccion(String palabra) {
    if (_redireccionSuelta.hasMatch(palabra)) return 1;
    if (_redireccionEntera.hasMatch(palabra)) return 0;
    return null;
  }

  // ── Leer el comando ──────────────────────────────────────────────────────

  /// Los tramos de un comando compuesto, cada uno ya partido en palabras.
  ///
  /// 🔴 **Respetando las comillas y las líneas partidas, que antes no.** Se
  /// cortaba por `;`, `|` y salto de línea estuvieran donde estuvieran, y eso
  /// dejaba pasar dos formas que Claude escribe a diario:
  ///
  /// - `curl https://… \` y en la línea siguiente `-d @secreto`: el tramo del
  ///   `curl` no tenía flag que subiera y el del flag no tenía `curl`;
  /// - `curl "https://x;y" -d @secreto`: el `;` de dentro de las comillas
  ///   cortaba igual.
  ///
  /// Y no se podía leer un cuerpo JSON de varias líneas, que es como llega un
  /// POST de verdad. La barra invertida se quita como la quita el shell:
  /// `\-d` es `-d`, y `c\url` es `curl`.
  static List<List<_Palabra>> _tramos(String comando) {
    final tramos = <List<_Palabra>>[];
    var palabras = <_Palabra>[];
    final actual = StringBuffer();
    var hayPalabra = false;
    var seExpande = false;
    String? comilla;

    void cierraPalabra() {
      if (!hayPalabra) return;
      palabras.add(_Palabra(actual.toString(), seExpande: seExpande));
      actual.clear();
      hayPalabra = false;
      seExpande = false;
    }

    void cierraTramo() {
      cierraPalabra();
      if (palabras.isEmpty) return;
      tramos.add(palabras);
      palabras = <_Palabra>[];
    }

    // Una línea partida con `\` es una sola línea.
    final texto = comando.replaceAll('\\\n', '');
    for (var i = 0; i < texto.length; i++) {
      final c = texto[i];
      final siguiente = i + 1 < texto.length ? texto[i + 1] : '';

      if (comilla == "'") {
        if (c == "'") {
          comilla = null;
        } else {
          actual.write(c);
        }
        continue;
      }
      if (comilla == '"') {
        if (c == '"') {
          comilla = null;
        } else if (c == r'\' &&
            r'"\$`'.contains(siguiente) &&
            siguiente != '') {
          actual.write(siguiente);
          i++;
        } else {
          actual.write(c);
        }
        continue;
      }

      switch (c) {
        case "'" || '"':
          comilla = c;
          hayPalabra = true;
        case r'\':
          if (siguiente != '') {
            actual.write(siguiente);
            hayPalabra = true;
            i++;
          }
        case ' ' || '\t':
          cierraPalabra();
        case ';' || '\n' || '|':
          cierraTramo();
        case '&':
          final previo = actual.isEmpty ? '' : actual.toString();
          if (siguiente == '&') {
            i++;
            cierraTramo();
          } else if (siguiente == '>' || previo.endsWith('>')) {
            // `&>` y `>&` son redirecciones, no el final de un comando.
            actual.write(c);
            hayPalabra = true;
          } else {
            cierraTramo();
          }
        default:
          // Lo que el shell expande **sin comillas** se puede partir en varias
          // palabras al ejecutar. Dentro de comillas dobles no se parte.
          if (c == r'$' || c == '`' || c == '{' || c == '*') seExpande = true;
          actual.write(c);
          hayPalabra = true;
      }
    }
    cierraTramo();
    return tramos;
  }
}

/// Una palabra del comando, ya sin comillas, y si el shell la expandiría.
class _Palabra {
  const _Palabra(this.texto, {required this.seExpande});

  final String texto;
  final bool seExpande;
}

/// Un `curl` del comando: lo que lleva detrás, y si abre su tramo.
class _Curl {
  const _Curl(this.args, {required this.alPrincipio});

  final List<_Palabra> args;
  final bool alPrincipio;

  bool get sube => args.any((arg) => LoQueSubeUnCurl._argSube(arg.texto));
}

import 'dart:async';
import 'dart:io';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nexus/features/personalidad/presentation/providers/la_personalidad_provider.dart';
import 'package:nexus/features/assistant/data/datasources/las_sesiones_del_marco.dart';
import 'package:nexus/core/i18n/language_preference.dart';
import 'package:nexus/features/artifacts/presentation/providers/artifacts_providers.dart';
import 'package:nexus/features/assistant/data/datasources/claude_cli_data_source.dart';
import 'package:nexus/features/assistant/data/repositories/claude_bridge_impl.dart';
import 'package:nexus/features/assistant/data/repositories/stays_awake_impl.dart';
import 'package:nexus/features/assistant/domain/repositories/stays_awake.dart';
import 'package:nexus/features/assistant/domain/repositories/claude_bridge.dart';
import 'package:nexus/features/assistant/data/datasources/conversation_memory_data_source.dart';
import 'package:nexus/features/assistant/data/repositories/conversation_memory_impl.dart';
import 'package:nexus/features/assistant/domain/repositories/conversation_memory.dart';
import 'package:nexus/features/assistant/domain/usecases/ask_claude.dart';
import 'package:nexus/features/assistant/domain/usecases/folder_errand_queue.dart';
import 'package:nexus/features/assistant/domain/usecases/quien_es_nexus.dart';
import 'package:nexus/features/assistant/presentation/providers/conversations_providers.dart';
import 'package:nexus/features/workspace/domain/usecases/allowed_commands.dart';
import 'package:nexus/features/workspace/domain/usecases/blocked_commands.dart';
import 'package:nexus/features/workspace/domain/usecases/repo_from_instruction.dart';
import 'package:nexus/features/e2e/presentation/providers/raiz_de_los_flows_provider.dart';
import 'package:nexus/features/workspace/domain/entities/paired_folder.dart';
import 'package:nexus/features/workspace/domain/usecases/el_permiso_que_vale.dart';
import 'package:nexus/features/memoria/domain/entities/lo_que_se_sabe_de_ti.dart';
import 'package:nexus/features/memoria/presentation/providers/lo_que_recuerda_de_ti.dart';
import 'package:nexus/features/workspace/presentation/providers/workspace_providers.dart';
import 'package:nexus/features/assistant/domain/usecases/el_modelo_al_abrir.dart';
import 'package:nexus/features/assistant/presentation/providers/las_rapidas_por_voz.dart';
import 'package:nexus/features/history/domain/usecases/la_memoria_del_proyecto.dart';
import 'package:nexus/features/history/domain/entities/conversation_summary.dart';
import 'package:nexus/features/history/domain/repositories/conversation_archive.dart';
import 'package:nexus/features/history/presentation/providers/archive_providers.dart';
import 'package:nexus/features/history/data/datasources/la_memoria_del_proyecto_data_source.dart';
import 'package:nexus/features/assistant/data/datasources/el_resumen_de_la_compresion.dart';

final claudeCliDataSourceProvider = Provider<ClaudeCliDataSource>(
  (ref) => const ClaudeCliDataSource(),
);

final conversationMemoryProvider = Provider<ConversationMemory>(
  (ref) => const ConversationMemoryImpl(ConversationMemoryDataSource()),
);

/// Las notas de memoria de la bóveda. Aparte para que las pruebas pongan otra.
final laMemoriaDelProyectoProvider = Provider<LaMemoriaDelProyectoDataSource>(
  (ref) => const LaMemoriaDelProyectoDataSource(),
);

/// El resumen de la última compresión de una sesión, del archivo de la sesión.
/// Ver [LoQueSeProponeApuntar].
final elResumenDeLaCompresionProvider = Provider<ElResumenDeLaCompresion>(
  (ref) => const ElResumenDeLaCompresion(),
);

final claudeBridgeProvider = Provider<ClaudeBridge>(
  (ref) => ClaudeBridgeImpl(ref.watch(claudeCliDataSourceProvider)),
);

/// Aquí se cose `assistant` con `workspace`: el puente pide «dónde y con qué
/// permiso» y esta capa se lo resuelve, sin que ninguna de las dos features
/// tenga que conocer a la otra.
///
/// Se lee en el momento de cada encargo —no al construir el provider— para que
/// mover el interruptor de permisos valga desde el turno siguiente.
final askClaudeProvider = Provider.family<AskClaude, String>((
  ref,
  conversationId,
) {
  return AskClaude(
    ref.watch(claudeBridgeProvider),
    (instruction) async {
      final workspace = ref.read(workspaceControllerProvider);
      final folder = ref.read(conversationFolderProvider(conversationId));
      if (folder == null) return null;
      final paired = workspace.folders
          .where((item) => item.path == folder)
          .firstOrNull;
      // La memoria del proyecto, de su nota en la bóveda, si hay bóveda. Ver
      // [LaMemoriaDelProyecto].
      final archivo = ref.read(archiveControllerProvider);
      final delProyecto =
          archivo.isReady &&
              archivo.destination != ArchiveDestination.notion &&
              archivo.folderPath != null
          ? await ref
                .read(laMemoriaDelProyectoProvider)
                .paraElPrompt(
                  raiz: archivo.folderPath!,
                  cuenta: LaCarpetaEnLaBoveda.deLaCuenta(paired?.claudeProfile),
                  proyecto: ConversationSummary.projectNameOf(folder),
                )
          : null;

      // Con una raíz de varios repos, nombrar uno en el encargo coloca a Claude
      // dentro. Se guarda además de usarse, para que la barra enseñe dónde se
      // movió: un cambio de directorio invisible es de los que luego nadie
      // entiende al leer un commit.
      final repos = await ref.read(reposInsideProvider(folder).future);
      if (repos.length > 1) {
        final nombrado = RepoFromInstruction.resolve(instruction, repos);
        if (nombrado != null && nombrado != paired?.activeRepo) {
          await ref
              .read(workspaceControllerProvider.notifier)
              .setActiveRepo(folder, nombrado);
        }
      }
      // Tu personalidad, ya leída del disco: sin esperar, el primer encargo
      // tras abrir la app se iba con la de la casa. Ver [LaPersonalidadEscrita.leida].
      await ref.read(laPersonalidadProvider.notifier).leida;
      // Lo que puede leer fuera de la carpeta, si encendiste que lea todo el
      // Mac. Ver [Workspace.lecturasPara].
      final home = Platform.environment['HOME'] ?? '';
      final lecturas = workspace.lecturasPara(folder, home: home);
      final loQueSeSabe = [
        LoQueSeSabeDeTi.paraElPrompt(ref.read(loQueRecuerdaDeTiProvider)),
        delProyecto,
      ].nonNulls.join('\n\n');
      final activo =
          ref
              .read(workspaceControllerProvider)
              .folders
              .where((item) => item.path == folder)
              .firstOrNull
              ?.workingDirectory ??
          folder;
      return (
        workingDirectory: activo,
        // 🔴 **De la carpeta y no de la app.** Era el interruptor global, así
        // que dar escritura en un proyecto la daba también en el del trabajo —y
        // el reporte que lo destapó empezó justo así, «la carpeta ya tiene
        // permiso de puede editar»—. El de la app sigue mandando por encima.
        // Ver [ElPermisoQueVale].
        canEdit: ElPermisoQueVale.enLaCarpeta(workspace, folder),
        // **Ninguna otra carpeta.** Antes viajaban todas las emparejadas como
        // `--add-dir` para que un repo pudiera leer sus reglas en una carpeta
        // hermana, y con varias conversaciones eso significaba que el trabajo de
        // un proyecto se metía en otro — se vio en vivo: un encargo sobre un repo
        // listando los archivos del otro. Si las reglas viven fuera del repo, la
        // solución es emparejar la carpeta padre, no abrirle la puerta a todo.
        extraDirectories: const <String>[],
        language: ref.read(stringsProvider).languageName,
        // Modelo, esfuerzo y cuenta salen de **la carpeta**: es la unidad que
        // organiza todo lo demás —memoria, contexto, archivo— y no había motivo
        // para que estos dos fueran la excepción global.
        disallowedTools: [
          ...BlockedCommands.patterns(paired?.blockedCommands ?? const []),
          // Lo que recorta el permiso ancho de `curl`: las formas que suben un
          // archivo. Van siempre, también en solo lectura, porque ahí no
          // estorban: negar de más no rompe nada. Con alguien delante el
          // lanzador las pasa como pregunta y no como negación, para que
          // Nexus pueda leer a dónde va cada una. Ver `LoQueSubeSePregunta`.
          ...AllowedCommands.loQueNoSube,
          // Y lo que convierte una lectura en ejecutar o escribir:
          // `rg --pre`, `git diff --output`… Ver [AllowedCommands.loQueNoEsLeer].
          ...AllowedCommands.loQueNoEsLeer,
          // Y las carpetas de solo texto, si esta conversación tiene voz y
          // puede leer todo el Mac: la negación gana al permiso de leer.
          ...lecturas.negar,
        ],
        // 🔴 **`curl` ya no se concede por patrón.** Con él concedido el CLI
        // no preguntaba, y ningún patrón lee `curl -sd@secreto`: los flags
        // cortos van juntos. Ahora cada `curl` pasa por el canal de permisos,
        // donde Nexus lo lee entero —ver [LoQueSubeUnCurl]—: descargar sigue
        // sin preguntar con la carpeta en «puede editar», subir hacia fuera
        // se niega, y mandar datos a un servicio de este mismo Mac pasa.
        // Sin nadie delante —la agenda, la cola, el teléfono— no hay canal, y
        // ahí `curl` no se concede: es donde más importa que no se cuele.
        comandosPermitidos: [
          // Lo que solo mira va primero y de fábrica: es lo que evita que un
          // repaso al código sean veinte preguntas seguidas. Ver
          // [AllowedCommands.paraLeer], donde está dicho qué entra y qué no.
          ...AllowedCommands.paraLeer,
          AllowedCommands.paraConvertirImagenes,
          ...AllowedCommands.patterns(paired?.allowedCommands ?? const []),
          // Leer todo el Mac, si está encendido. **Viaja también en solo
          // lectura**: es una regla de `Read`, que ni ejecuta ni escribe. Ver
          // el AND de [AskClaude], que deja pasar estas y nada más.
          ...lecturas.permitir,
        ],
        constraintsNotice: [
          AllowedCommands.loQuePuedeCorrer(
            BlockedCommands.notice(paired?.blockedCommands ?? const []),
          ),
          if (lecturas.permitir.isNotEmpty)
            AllowedCommands.loQueSeLeeFuera(home, lecturas.cerradas),
        ].nonNulls.join('\n\n'),
        // Cómo se llama quien contesta y cómo llamarte a ti. Global y no por
        // carpeta: tu nombre no cambia según el repo. Ver [LosNombres].
        nombres: ref.read(losNombresProvider).paraElPrompt(),
        // Y quién es, del mismo sitio que lo dice la voz: preguntarle quién es
        // escribiendo tiene que dar la misma respuesta que preguntárselo
        // hablando. Ver [QuienEsNexus].
        identidad: QuienEsNexus.comoSePresenta(
          ref.read(losNombresProvider).agente,
          personalidad: ref.read(laPersonalidadProvider),
        ),
        // Lo que le pediste que recordara de ti. Global como los nombres, y por
        // el mismo motivo elevado a regla: lo tuyo no cambia según el repo.
        // Y lo del proyecto detrás: lo tuyo y lo de este repo son dos bloques
        // con su encabezado, y viajan por el mismo sitio.
        loQueSeSabeDeTi: loQueSeSabe.isEmpty ? null : loQueSeSabe,
        model: paired?.claudeModel,
        effort: paired?.claudeEffort,
        claudeProfile: paired?.claudeProfile,
        artifactsFolder: ref.read(artifactsFolderProvider),
        // Solo cuando hay algo elegido —la carpeta declarada o la raíz común—. Sin
        // nada, vale `.maestro/`, que es la convención de Maestro y Claude ya conoce:
        // decirlo en cada encargo de cada proyecto sería ruido para quien no tiene
        // pruebas.
        carpetaDePruebas: _dondeVanLasPruebas(ref, paired),
      );
    },
    ref.watch(conversationMemoryProvider),
    ref.watch(folderErrandQueueProvider),
    ref.watch(staysAwakeProvider),
    // Cuál es esta, que es lo que permite distinguir «la carpeta la tiene
    // otra conversación» —y entonces se trabaja en paralelo— de «te estás
    // comprimiendo tú», que solo se puede esperar.
    conversacion: conversationId,
    // Con qué abrir una sesión que empieza por voz. Ver [ElModeloAlAbrir].
    laRapida: (directorio) async {
      final folder = ref.read(conversationFolderProvider(conversationId));
      final paired = ref
          .read(workspaceControllerProvider)
          .folders
          .where((item) => item.path == folder)
          .firstOrNull;
      // Con la misma regla que esconde lo de programar: si allí se ven los
      // botones de correr, aquí va el modelo de la carpeta. Ver
      // [LaCarpetaDeCodigo].
      return ElModeloAlAbrir.paraLaVoz(
        encendido: ref.read(lasRapidasPorVozProvider),
        esCodigo: await ref.read(
          laCarpetaEsDeCodigoProvider(folder ?? directorio).future,
        ),
        hayModeloElegido: paired?.claudeModel != null,
      );
    },
    // El hilo propio, a la ficha: sin esto una conversación separada lo perdía
    // al reabrir la app. Ver [Conversation.sesionPropia].
    alAbrirSuSesion: (sesion) => unawaited(
      ref
          .read(conversationsProvider.notifier)
          .apuntarSesionPropia(conversationId, sesion),
    ),
    rapidas: ref.watch(lasSesionesRapidasProvider),
  );
});

/// La carpeta de pruebas que se le nombra al encargo, o `null` si no hay nada elegido.
///
/// Aparte del contexto porque decide **si se dice o no**, que es una regla y no un dato:
/// con `.maestro/` no hace falta decir nada, y con una carpeta elegida hace falta decirlo
/// o Claude escribe la prueba donde Nexus no mira.
String? _dondeVanLasPruebas(Ref ref, PairedFolder? paired) {
  if (paired == null) return null;
  final raiz = ref.read(raizDeLosFlowsProvider);
  final declarada = (paired.carpetaDePruebas ?? '').trim();
  if (declarada.isEmpty && (raiz == null || raiz.trim().isEmpty)) return null;
  return paired.pruebasEn(Platform.environment['HOME'] ?? '', raiz: raiz);
}

/// Uno solo para toda la app, por el mismo motivo que la cola: lleva la cuenta
/// de cuántos encargos hay en marcha, y esa cuenta cruza conversaciones.
final staysAwakeProvider = Provider<StaysAwake>((ref) => StaysAwakeImpl());

/// Una sola cola para toda la app, no una por conversación: su trabajo es
/// justamente coordinar entre conversaciones distintas.
final folderErrandQueueProvider = Provider<FolderErrandQueue>(
  (ref) => FolderErrandQueue(),
);

/// Qué sesiones tienen encendido el marco de trabajo. Ver [LasSesionesDelMarco]
/// y [ElMarcoApagado]: solo se lee, nunca se enciende desde aquí.
final lasSesionesDelMarcoProvider = Provider<LasSesionesDelMarco>(
  (ref) => const LasSesionesDelMarco(),
);

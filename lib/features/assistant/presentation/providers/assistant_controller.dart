import 'dart:async';
import 'dart:io';

import 'package:nexus/features/assistant/domain/entities/pregunta_de_claude.dart';
import 'package:nexus/features/assistant/presentation/providers/lo_contesta_ella.dart';

import 'package:flutter/foundation.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nexus/core/i18n/language_preference.dart';
import 'package:nexus/features/assistant/domain/usecases/attached_files.dart';
import 'package:nexus/features/agenda/presentation/providers/el_vigilante_de_la_agenda.dart';
import 'package:nexus/features/artifacts/presentation/providers/artifacts_providers.dart';
import 'package:nexus/features/artifacts/presentation/providers/generar_una_imagen.dart';
import 'package:nexus/features/assistant/domain/entities/claude_event.dart';
import 'package:nexus/features/artifacts/domain/entities/lo_que_salio_del_dibujo.dart';
import 'package:nexus/features/assistant/domain/entities/peticion_de_permiso.dart';
import 'package:nexus/features/assistant/domain/repositories/el_despacho_de_carpeta.dart';
import 'package:nexus/features/assistant/domain/usecases/a_donde_va_lo_que_se_escribe.dart';
import 'package:nexus/features/assistant/domain/usecases/los_comandos_de_la_casa.dart';
import 'package:nexus/features/superpowers/presentation/providers/superpowers_providers.dart';
import 'package:nexus/features/superpowers/domain/usecases/la_lista_de_mcp.dart';
import 'package:nexus/features/superpowers/domain/entities/mcp_server.dart';
import 'package:nexus/features/assistant/domain/usecases/la_compresion_de_la_conversacion.dart';
import 'package:nexus/features/assistant/domain/usecases/la_puerta_de_la_voz.dart';
import 'package:nexus/features/assistant/domain/usecases/las_preguntas_en_pie.dart';
import 'package:nexus/features/assistant/domain/usecases/el_marco_apagado.dart';
import 'package:nexus/features/assistant/domain/usecases/el_trabajo_aparte.dart';
import 'package:nexus/features/assistant/presentation/providers/las_tareas_de_fondo.dart';
import 'package:nexus/features/avisos/presentation/providers/el_que_habla_primero.dart';
import 'package:nexus/features/assistant/presentation/providers/los_trabajos_providers.dart';
import 'package:nexus/features/assistant/domain/usecases/lo_que_queda_permitido.dart';
import 'package:nexus/features/workspace/domain/usecases/el_permiso_que_vale.dart';
import 'package:nexus/features/assistant/domain/usecases/lo_que_se_contesta_al_permiso.dart';
import 'package:nexus/features/assistant/domain/entities/voice_event.dart';
import 'package:nexus/features/assistant/presentation/providers/voice_input_providers.dart';
import 'package:nexus/features/assistant/domain/usecases/la_sesion_que_se_comparte.dart';
import 'package:nexus/features/assistant/presentation/providers/claude_bridge_providers.dart';
import 'package:nexus/features/assistant/presentation/providers/conversations_providers.dart';
import 'package:nexus/features/assistant/presentation/providers/el_despacho_de_carpeta_impl.dart';
import 'package:nexus/features/programadas/domain/entities/encargo_programado.dart';
import 'package:nexus/features/programadas/domain/usecases/lo_que_toca_lanzar.dart';
import 'package:nexus/features/programadas/presentation/providers/el_vigilante_de_las_programadas.dart';
import 'package:nexus/features/assistant/presentation/providers/lo_que_dejo_el_encargo.dart';
import 'package:nexus/features/assistant/presentation/providers/model_providers.dart';
import 'package:nexus/features/assistant/presentation/providers/voice_session_providers.dart';
import 'package:nexus/features/assistant/presentation/state/assistant_hud_state.dart';
import 'package:nexus/features/assistant/presentation/state/que_decir_del_fallo_de_la_voz.dart';
import 'package:nexus/features/assistant/presentation/state/chat_message.dart';
import 'package:nexus/features/assistant/presentation/state/lo_que_hace_cada_comando.dart';
import 'package:nexus/features/assistant/presentation/state/el_orbe_cuando_calla.dart';
import 'package:nexus/features/assistant/presentation/state/lo_que_hace_un_evento.dart';
import 'package:nexus/features/assistant/presentation/state/orb_state.dart';
import 'package:nexus/features/assistant/presentation/state/session_meter.dart';
import 'package:nexus/features/history/domain/entities/conversation_record.dart';
import 'package:nexus/features/history/domain/entities/conversation_summary.dart';
import 'package:nexus/features/history/domain/repositories/conversation_archive.dart';
import 'package:nexus/features/assistant/domain/usecases/por_que_murio_claude.dart';
import 'package:nexus/features/history/presentation/providers/archive_providers.dart';
import 'package:nexus/features/history/presentation/providers/el_archivo_de_la_conversacion.dart';
import 'package:nexus/features/history/presentation/providers/el_parte_desde_la_voz.dart';
import 'package:nexus/features/memoria/presentation/providers/lo_que_recuerda_de_ti.dart';
import 'package:nexus/features/opinion/presentation/providers/lo_que_veo.dart';
import 'package:nexus/features/run/domain/usecases/decision_de_recarga.dart';
import 'package:nexus/features/run/presentation/providers/corridas_providers.dart';
import 'package:nexus/features/run/presentation/providers/run_providers.dart';
import 'package:nexus/features/workspace/data/datasources/git_data_source.dart';
import 'package:nexus/features/workspace/data/datasources/claude_auth_data_source.dart';
import 'package:nexus/features/workspace/data/datasources/claude_profiles_data_source.dart';
import 'package:nexus/features/workspace/domain/usecases/el_comando_directo.dart';
import 'package:nexus/features/workspace/presentation/providers/workspace_providers.dart';
import 'package:nexus/features/assistant/domain/usecases/el_hilo_que_viaja.dart';
import 'package:nexus/features/lo_que_te_espera/presentation/providers/lo_que_te_espera_provider.dart';
import 'package:nexus/features/history/domain/usecases/la_memoria_del_proyecto.dart';
import 'package:nexus/features/history/presentation/providers/las_ideas_providers.dart';
import 'package:nexus/features/history/domain/usecases/lo_que_se_propone_apuntar.dart';

/// El pegamento entre los dos modelos y la pantalla: traduce cada
/// [ClaudeEvent] y cada [VoiceEvent] al mismo [AssistantHudState] que el orbe,
/// el horizonte y la franja de subtítulos escuchan.
///
/// Los dos caminos comparten estado a propósito: para quien mira, hablar y
/// escribir son la misma conversación, aunque por dentro uno sea un proceso
/// y el otro un socket.
class AssistantController extends Notifier<AssistantHudState> {
  AssistantController(this.conversationId);

  /// La conversación a la que sirve este controlador. Hay uno por cada una y
  /// **corren a la vez**: cada uno con su proceso de Claude, su actividad y su
  /// memoria. Lo único que no se duplica es el micrófono.
  final String conversationId;

  String? get _folder => ref.read(conversationFolderProvider(conversationId));

  StreamSubscription<ClaudeEvent>? _subscription;

  /// Se cumple cuando el proceso del turno **se fue de verdad**, que no es
  /// cuando dio su resultado.
  ///
  /// 🔴 **Comprimir con el anterior todavía vivo pierde la compactación.** El
  /// `result` no cierra el proceso: el flujo solo termina cuando el proceso
  /// muere —lo marca `ElFinalDeLaSalida`— y hasta entonces Nexus le deja el
  /// stdin abierto para los permisos. Pero `_afterErrand` sale del `result`, así
  /// que `/compact` arrancaba un segundo después, con **dos `claude --resume`
  /// a la vez sobre la misma sesión**. Eso ya estaba medido en este repo: los
  /// dos contestan bien y después solo consta uno. La que se perdía era la
  /// compactación.
  ///
  /// Medido en el archivo de sesión de una carpeta: 864 turnos, tres `/compact`
  /// recibidos y procesados por el CLI, **cero compactaciones** en el registro y
  /// el contexto subiendo hasta 907.171 tokens.
  Completer<void>? _elProcesoSeFue;

  /// Lo que se escribió mientras había un encargo corriendo.
  ///
  /// 🔴 **Enviar no interrumpe.** Antes cada mensaje nuevo cancelaba el encargo
  /// en curso, así que escribir tres cosas seguidas dejaba dos sin respuesta —y
  /// sin decir por qué: las tres se quedaban pintadas como si esperasen turno.
  /// Se reportó como «se me trabó, escribí varias veces y cuando reaccionó
  /// tenía los mensajes encolados»; no estaban encolados, estaban muertos.
  ///
  /// Se hace como el CLI, que es la referencia que la gente ya tiene en las
  /// manos: escribir mientras trabaja **encola**, y para interrumpir está el
  /// botón de Detener —el `esc to interrupt` de la terminal—. Son dos gestos
  /// distintos porque son dos intenciones distintas, y unirlos hacía que la
  /// intención más común, seguir hablando, ejecutara la más destructiva.
  final _enCola = <_Encargo>[];

  /// La pregunta que contesta el encargo en curso, si esperó turno.
  ///
  /// Solo se llena para lo que salió de la cola. En un intercambio normal la
  /// respuesta va pegada a su pregunta y citarla sería ruido; al encolar, entre
  /// las dos hay otros mensajes y el orden deja de decir a cuál contesta cada
  /// una. La cita devuelve lo que la cola se llevó.
  String? _respondiendoA;
  StreamSubscription<VoiceEvent>? _voiceSubscription;

  /// Lo que va diciendo el usuario y lo que va respondiendo el modelo, por
  /// separado: la franja muestra uno u otro según quién tenga el turno.
  final _heard = StringBuffer();
  final _reply = StringBuffer();

  @override
  AssistantHudState build() {
    ref.onDispose(() {
      // Lo mismo que en `stopWork` y por lo mismo: un permiso sin contestar
      // deja la cancelación esperando a un generador que no vuelve. Aquí no se
      // toca el estado —Riverpod lo prohíbe en un ciclo de vida— y tampoco
      // haría falta: la conversación se está cerrando.
      _soltarPermisos();
      _elSilencio?.cancel();
      _subscription?.cancel();
      _voiceSubscription?.cancel();
    });

    unawaited(_loadMemory());
    unawaited(_recuperarLoDicho());
    unawaited(_siYaSeHabiaIdoSola());
    // 🔴 **Y cuando se sepa la carpeta, no antes.** Al arrancar la app las
    // conversaciones se leen del disco en asíncrono, así que en el primer
    // fotograma esto todavía no sabe dónde trabaja. Se intenta ya —para la
    // conversación que se abre con la app en marcha, que sí lo sabe— y se
    // vuelve a intentar en cuanto aparezca.
    //
    // Escuchando y no esperando un segundo, que es lo primero que escribí: un
    // temporizador suelto en el arranque se queda pendiente en cada prueba de
    // pantalla, y eso lo pescaron tres de golpe.
    unawaited(_loQueVeoDeEstaCarpeta());
    ref.listen(conversationFolderProvider(conversationId), (antes, ahora) {
      if (antes == null && ahora != null) {
        unawaited(_loQueVeoDeEstaCarpeta());
      }
    });
    _cuandoAcabeElTrabajo();

    // Perder el foco cierra el micrófono: solo la conversación en foco puede
    // hablar, y dejarlo abierto en una que ya no miras sería exactamente el
    // estado que el proyecto lleva evitando desde 2.5.
    ref.listen(conversationsProvider, (previous, next) {
      // **Solo si el foco está en otra**, no cuando no hay foco. Sin ese matiz,
      // cualquier estado sin foco —la lista todavía sin leer, o vacía— cerraba el
      // micrófono a mitad de un turno: se veía como que la voz se corta sola, y el
      // encargo se quedaba sin terminar.
      if (!next.cargado || next.focusedId == null) return;
      if (state.voiceActive && next.focusedId != conversationId) {
        unawaited(stopVoice());
      }
    });

    // Y si a su carpeta le quitan el modo voz, también (i5).
    ref.listen(workspaceControllerProvider, (previous, next) {
      if (!state.voiceActive) return;
      final folder = _folder;
      final allowed = next.folders.any(
        (f) => f.path == folder && f.modality.allowsVoice,
      );
      if (!allowed) unawaited(stopVoice());
    });

    return const AssistantHudState();
  }

  /// El historial es de la carpeta, no de la ficha: dos conversaciones sobre
  /// el mismo repo comparten contexto, así que compartir también lo pedido es
  /// lo coherente — verían el mismo hilo desde dos sitios.
  /// Si esta conversación ya se había separado, se lo dice a su `AskClaude`.
  ///
  /// 🔴 **Sin esto, separarse duraba hasta el siguiente arranque.** El hilo
  /// propio vive en memoria, así que al reabrir la app la conversación volvía al
  /// de la carpeta — y sin sesión que olvidar, el botón de empezar de cero ya no
  /// aparece, porque vive dentro del aviso de «continué donde quedé». Quien lo
  /// hubiera usado se quedaba compartiendo y sin forma de volver a separarse.
  ///
  /// La ficha sí lo recuerda, así que lo que faltaba era volver a decirlo al
  /// cargar.
  Future<void> _siYaSeHabiaIdoSola() async {
    // 🔴 **Fuera del `build`, y por un salto de microtarea.** Pedir la lista
    // puede reconciliarla con el disco, o sea **escribir en otro proveedor
    // mientras este se construye** — Riverpod lo prohíbe y lo dice con una
    // aserción. Lo cazó la prueba de cerrar una conversación, que monta el
    // controlador de verdad; sin ella habría llegado a la app.
    //
    // Es la tercera vez que este repo tropieza con la misma regla —ver
    // `soltarLaConversacionProvider` y `retomarDelArchivo`—, y las tres veces la
    // salida ha sido la misma: salirse del ciclo de construcción antes de tocar
    // nada.
    await Future<void>.microtask(() {});
    if (!_vive) return;
    await ref.read(conversationsProvider.notifier).asegurarCargado();
    if (!_vive) return;
    final ficha = ref.read(conversationsProvider).byId(conversationId);
    if (ficha?.memoriaPropia != true) return;
    // **Con su hilo, si lo tenía.** Sin él seguía sola pero desde cero: el
    // turno siguiente abría una sesión nueva, sin lo hablado y con el marco de
    // trabajo apagado. Ver [Conversation.sesionPropia].
    ref
        .read(askClaudeProvider(conversationId))
        .empezarSolo(conSesion: ficha?.sesionPropia);
    state = state.copyWith(memoriaPropia: true);
  }

  Future<void> _loadMemory() async {
    final folder = _folder;
    if (folder == null) return;
    final memory = await ref.read(conversationMemoryProvider).read(folder);
    // Sale con `unawaited`: si la pantalla se fue mientras tanto, el proveedor
    // ya no existe y esto lanzaria en vez de no hacer nada.
    if (!_vive) return;
    state = state.copyWith(history: memory.prompts);
  }

  /// Vuelve a pintar lo que ya se había dicho en esta conversación.
  ///
  /// Al reabrir la app, las conversaciones abiertas volvían **vacías**: la lista se
  /// guardaba —ids y carpetas— y los turnos no se recuperaban, aunque estuvieran en
  /// disco desde el primer encargo. El efecto es peor que perderlos: la ficha sigue
  /// ahí, con su nombre, invitando a seguir una conversación de la que no se ve nada.
  ///
  /// Lo guardado se busca **por el id de esta conversación**, que es con el que se
  /// guarda —el archivo se llama así—. Se reusa `resume`, que es exactamente esto:
  /// pintar un registro entero y seguir escribiendo en él.
  ///
  /// **Solo si no ha llegado nada todavía.** Esto es asíncrono y el usuario puede
  /// haber empezado a hablar mientras se leía el disco; sobrescribir entonces sería
  /// borrarle lo que acaba de decir.
  Future<void> _recuperarLoDicho() async {
    final folder = _folder;
    if (folder == null) return;

    // El almacén se coge **antes de cualquier espera**. Después ya no se puede:
    // esta conversación puede haberse cerrado mientras se leía el disco, y
    // preguntarle nada a un `ref` desechado revienta.
    final almacen = ref.read(localConversationStoreProvider);

    final List<ConversationSummary> guardadas;
    try {
      guardadas = await almacen.list(folder);
    } catch (error) {
      // Un historial ilegible no puede impedir abrir la conversación: se sigue en
      // blanco, que es lo que había antes de esto.
      debugPrint('archivo · no se pudo leer lo dicho: $error');
      return;
    }

    // **Que la pestaña siga viva.** Entre pedir el disco y volver puede haberse
    // cerrado, y a un `ref` desechado no se le puede preguntar nada. Recuperar
    // lo dicho en una conversación que ya no está no le sirve a nadie.
    if (!ref.mounted) return;

    // La lista, leída del disco antes de preguntarle nada: recién construida está
    // vacía, y preguntar ahí devolvía «no adoptó ningún registro» siempre.
    await ref.read(conversationsProvider.notifier).asegurarCargado();
    if (!ref.mounted) return;

    // **El registro adoptado primero.** Una conversación retomada del archivo escribe
    // en el id de ese registro, no en el suyo: buscar por el propio no encontraba nada
    // y la pestaña salía vacía.
    final buscado =
        ref
            .read(conversationsProvider)
            .items
            .where((c) => c.id == conversationId)
            .firstOrNull
            ?.recordId ??
        conversationId;
    final ficha = guardadas.where((r) => r.id == buscado).firstOrNull;
    if (ficha == null) {
      // No hay nada que pintar: esta conversación **acaba de nacer**. Es el
      // único momento en que se sabe, y es cuando toca decir si se está
      // continuando un hilo que no se ve.
      await _avisaSiContinuaLaSesion(folder);
      return;
    }
    if (state.messages.isNotEmpty) return;

    // Los mensajes se leen **solo de la que se busca**. La lista trae fichas
    // sin turnos dentro; pintar esta necesita la conversación entera, y es una
    // lectura, no todas.
    final ConversationRecord? mia;
    try {
      mia = await almacen.read(ficha);
    } catch (error) {
      debugPrint('archivo · no se pudo leer lo dicho: $error');
      return;
    }
    if (mia == null || mia.messages.isEmpty) return;
    // 🔴 Y que la pestaña siga viva, igual que arriba. Este salto se quedó sin
    // el guardia que sí tienen los dos anteriores: leer `state` de un notifier
    // desechado lanza lo mismo que escribirlo.
    if (!ref.mounted) return;
    // Se vuelve a mirar después de leer: entre una cosa y otra ha habido una
    // espera, y en ese hueco el usuario puede haber empezado a hablar.
    if (state.messages.isNotEmpty) return;

    resume(mia);
  }

  /// Empezar de cero: **esta** conversación deja de reanudar la sesión anterior
  /// y sigue con hilo propio. El historial de lo pedido se conserva —sirve
  /// para repetir una petición— porque lo que estorba es el contexto
  /// arrastrado, no la lista.
  ///
  /// 🔴 **Y no le quita la sesión a la otra.** Empezar de cero olvidaba la
  /// sesión de la carpeta, que es la que reanuda cualquier otra conversación
  /// abierta sobre el mismo repo: al volver a ella no quedaba nada que
  /// retomar, arrancaba una sesión nueva y el marco de trabajo salía apagado.
  /// Reportado así: «cuando abro otra conversación, cambio de rama y le doy
  /// empezar desde cero, esa conversación debería quedar con su contexto aparte
  /// y la anterior con su contexto aparte». Solo se olvida si no la comparte
  /// nadie más.
  Future<void> forgetConversation() async {
    final folder = _folder;
    if (folder == null) return;
    final laComparteOtra = ref
        .read(conversationsProvider)
        .items
        .any(
          (otra) =>
              otra.id != conversationId &&
              otra.folderPath == folder &&
              !otra.memoriaPropia,
        );
    if (!laComparteOtra) {
      await ref.read(conversationMemoryProvider).forget(folder);
    }
    // Y **esta** deja de compartir la de la carpeta. Sin esto, con dos
    // conversaciones abiertas, olvidar se llevaba el contexto de las dos y la
    // siguiente volvía a ser común — empezar de cero duraba hasta que la otra
    // escribiera. Ver `AskClaude.empezarSolo`.
    ref.read(askClaudeProvider(conversationId)).empezarSolo();
    // Y que se sepa desde fuera: el chip de memoria compartida lo mira en la
    // ficha, porque lo pregunta **la otra** conversación.
    await ref.read(conversationsProvider.notifier).seFueSola(conversationId);
    state = state.copyWith(
      subtitle: ref.read(stringsProvider).conversationForgotten,
      meter: const SessionMeter(),
      // El aviso se va con la sesión: ya no continúa nada.
      notice: null,
      puedeEmpezarDeCero: false,
      memoriaPropia: true,
    );
  }

  /// Esta conversación sigue por su cuenta, **sin tocar a las demás**.
  ///
  /// 🔴 **Separarse y olvidar no son lo mismo, y hasta ahora iban juntos.** La
  /// única puerta para independizar una conversación era «empezar de cero», que
  /// además borra la sesión **de la carpeta** — o sea que para separar la tuya
  /// le quitabas el contexto a la otra. Y esa puerta solo aparece cuando hay
  /// sesión que olvidar: reportado tal cual, «me tocó escribir en la
  /// conversación anterior para abrir una nueva y ahí sí saliera el modal».
  ///
  /// Esto hace solo la mitad que se pedía: de aquí en adelante esta lleva hilo
  /// propio. La otra conserva el suyo, y lo que hubiera dicho sigue donde
  /// estaba.
  Future<void> irSola() async {
    if (state.memoriaPropia) return;
    ref.read(askClaudeProvider(conversationId)).empezarSolo();
    await ref.read(conversationsProvider.notifier).seFueSola(conversationId);
    if (!_vive) return;
    state = state.copyWith(
      memoriaPropia: true,
      subtitle: ref.read(stringsProvider).ahoraVaSola,
    );
  }

  /// Si esta carpeta ya tenía sesión, decirlo: la pantalla vacía engaña.
  ///
  /// 🔴 **Cerrar todos los chats no suelta la sesión.** Cierras todo, abres una
  /// conversación nueva sobre la misma carpeta y el modelo sigue acordándose
  /// —comprobado en el código— sin que nada lo diga. Y no es teórico: un chat
  /// recién abierto avisó «ojo que cambiaste de rama», y ese dato venía de la
  /// sesión del anterior.
  ///
  /// **La sesión se pregunta por carpeta y cuenta**, como la lee el encargo: la
  /// misma carpeta abierta con otro perfil no tiene la del anterior, y avisar de
  /// una continuidad que no va a ocurrir sería peor que callarse.
  Future<void> _avisaSiContinuaLaSesion(String folder) async {
    final perfil = ref
        .read(workspaceControllerProvider)
        .folders
        .where((carpeta) => carpeta.path == folder)
        .firstOrNull
        ?.claudeProfile;
    final memoria = await ref
        .read(conversationMemoryProvider)
        .read(folder, claudeProfile: perfil);
    if (!ref.mounted) return;
    // 🔴 **Y no si esta ya va sola.** Una conversación separada no continúa la
    // sesión de la carpeta: decirle «continué donde quedé» sería prometerle un
    // hilo que no tiene, y ofrecerle empezar de cero, deshacer algo que no pasó.
    //
    // Pasa al reabrir la app: la marca se guarda, así que una separada y vacía
    // llega hasta aquí como cualquier pestaña recién nacida.
    if (state.memoriaPropia) return;
    if (!LaSesionQueSeComparte.continuaSinVerse(memoria.sessionId)) return;
    // Lo que haya llegado mientras se leía el disco manda: avisar de que se
    // continúa encima de una conversación que ya empezó sería ruido.
    if (state.messages.isNotEmpty) return;
    avisaQueContinua();
  }

  /// Esta conversación **continúa un hilo que no se ve**.
  ///
  /// 🔴 **Cerrar todos los chats no suelta la sesión** —comprobado en el
  /// código— así que puedes cerrar todo, abrir una conversación nueva sobre la
  /// misma carpeta y el modelo seguir acordándose, sin que nada lo diga. Se dice
  /// aquí, con la salida a mano: el aviso trae «empezar de cero».
  ///
  /// Se llama al terminar de buscar lo dicho y **solo cuando no había nada**:
  /// ahí se sabe que la pestaña acaba de nacer. Una retomada del archivo tiene
  /// su registro, así que por ese camino no pasa — y continuar es justo lo que
  /// se pidió al retomarla.
  void avisaQueContinua() => state = state.copyWith(
    notice: ref.read(stringsProvider).continuoDondeQuedo,
    puedeEmpezarDeCero: true,
  );

  /// Añade un turno a la conversación.
  void _say(
    ChatAuthor author,
    String text, {
    bool spoken = false,
    List<String> attachments = const [],
    String? respondeA,
    PropuestaDeProgramar? propuesta,
    List<String>? propuestaDeMemoria,
    bool esLaListaDeProgramadas = false,
    bool esLaAyuda = false,
  }) {
    state = state.copyWith(
      messages: LosMensajes.diciendo(
        state.messages,
        author,
        text,
        spoken: spoken,
        attachments: attachments,
        respondeA: respondeA,
        esElParte: _elParteEnCurso,
        propuesta: propuesta,
        propuestaDeMemoria: propuestaDeMemoria,
        esLaListaDeProgramadas: esLaListaDeProgramadas,
        esLaAyuda: esLaAyuda,
      ),
    );
  }

  /// Suelta una respuesta que llegó entera **como si llegara hablando**: el
  /// orbe en «hablando» y el texto palabra a palabra, y al acabar a dormir.
  ///
  /// 🔴 Lo que contesta ella por escrito llega de una pieza, y soltarlo de
  /// golpe con el orbe todavía pensando se leía distinto a cualquier otra
  /// respuesta: sin el estado de hablar y con el texto cayendo entero
  /// (reportado el 27 sep). Al ritmo de una lectura rápida, con tope: una
  /// respuesta larga no se hace esperar más de un par de segundos.
  Future<void> _decirloAPoco(String texto) async {
    final trozos = RegExp(
      r'\S+\s*',
    ).allMatches(texto).map((m) => m[0]!).toList();
    if (trozos.isEmpty) return;
    final paso = Duration(
      milliseconds: (_loQueTardaEnDecirlo.inMilliseconds / trozos.length)
          .clamp(8, 45)
          .round(),
    );
    _sealLast();
    final dicho = StringBuffer();
    for (final trozo in trozos) {
      dicho.write(trozo);
      _appendTo(ChatAuthor.nexus, trozo);
      state = state.copyWith(
        orbState: NexusOrbState.speak,
        isStreaming: true,
        subtitle: dicho.toString(),
      );
      await Future<void>.delayed(paso);
      if (!_vive) return;
    }
    _sealLast();
    state = state.copyWith(
      orbState: NexusOrbState.sleep,
      isStreaming: false,
      subtitle: '',
    );
  }

  /// Lo más que tarda en soltarse una respuesta entera. Ver [_decirloAPoco].
  static const _loQueTardaEnDecirlo = Duration(milliseconds: 2200);

  /// Va completando el último turno de ese autor mientras llega.
  ///
  /// El texto entra a trozos —deltas de Claude, transcripción de Gemini— y
  /// crear un mensaje por trozo llenaría la ventana de fragmentos sueltos.
  void _appendTo(
    ChatAuthor author,
    String text, {
    bool spoken = false,
    String? respondeA,
  }) {
    state = state.copyWith(
      messages: LosMensajes.alargando(
        state.messages,
        author,
        text,
        spoken: spoken,
        respondeA: respondeA,
        esElParte: _elParteEnCurso,
      ),
    );
  }

  /// Cierra el turno en curso: se le quita el cursor.
  /// Corre lo que se pidió con `!` y enseña lo que git contestó.
  ///
  /// 🔴 **La lista de comandos vetados de la carpeta no ata aquí, y es
  /// deliberado.** Esa lista existe para lo contrario: su propio texto le dice a
  /// Claude «no los ejecutes, y termina diciendo el comando exacto que tiene que
  /// lanzar el usuario». O sea que está pensada para acabar justo aquí. Si el
  /// `!` la respetara, Claude te pasaría un comando que la caja de texto te
  /// niega, y el círculo se cerraría en el sitio equivocado.
  ///
  /// No es un agujero en la promesa del repo: lo que `.nexus/config.json`
  /// declara es qué **no hace Claude solo**, y eso sigue intacto. Lo que tú
  /// escribes con un `!` delante lo has escrito tú.
  Future<void> _correrloYo(
    ({String comando, List<String> argumentos}) directo, {
    required String loQueSeVe,
  }) async {
    final s = ref.read(stringsProvider);
    _say(ChatAuthor.user, loQueSeVe);
    _sealLast();

    if (directo.comando != ElComandoDirecto.soloEste) {
      _say(ChatAuthor.nexus, s.soloGit(directo.comando));
      _sealLast();
      return;
    }

    final carpeta = _workingDirectory;
    if (carpeta == null) {
      _say(ChatAuthor.nexus, s.sinCarpetaDondeCorrer);
      _sealLast();
      return;
    }

    // 🔴 **Dónde se corrió, dicho siempre.** La salida de git no lo dice, y la
    // primera vez que esto se usó de verdad contestó sobre un repo que no era
    // el que se esperaba —la conversación en foco iba de otra carpeta— y lo
    // único que lo delató fue que el nombre de una rama sonaba a otro
    // proyecto. Con `!git log` o `!git stash` no habría habido ni esa pista, y
    // ahí lo que está en juego es un stash en el repo equivocado.
    //
    // Y es además lo único que se puede decir en español: git en este Mac no
    // trae traducciones, así que sus palabras van a seguir siendo inglesas
    // haga lo que haga el `LC_ALL`. Lo que Nexus pone alrededor sí es tuyo.
    final donde = await const GitDataSource().read(carpeta);
    final hecho = await const GitDataSource().correr(
      carpeta,
      directo.argumentos,
    );
    if (!ref.mounted) return;

    final cabecera = s.dondeSeCorrio(
      donde?.repository ?? carpeta.split('/').last,
      donde?.branch ?? '—',
    );

    // Cómo se compone el parte —qué va en bloque, qué en prosa, y qué se dice
    // cuando no hay salida— vive en `ElComandoDirecto.comoSeCuenta`: son reglas
    // y tienen prueba ahí.
    _say(
      ChatAuthor.nexus,
      ElComandoDirecto.comoSeCuenta(
        hecho,
        cabecera: cabecera,
        tardoDemasiado: s.tardoDemasiado,
        fallo: s.gitFallo,
        sinNadaQueDecir: s.sinNadaQueDecir,
      ),
    );
    _sealLast();

    // 🔴 **Y se archiva, como los otros tres caminos.** Faltaba, y el síntoma no
    // se parecía a la causa: una conversación cuyos únicos turnos fueran `!`
    // volvía **vacía** al relanzar la app, y eso se lee como «Nexus no guarda
    // las conversaciones» y no como «este camino se olvidó de guardar».
    //
    // Los otros tres —el encargo, la imagen, la voz— llaman a [_archive] al
    // terminar su turno. Este copió de ahí el `_say` y el `_sealLast` y se dejó
    // justo la línea que persiste, que es la única que no se nota hasta que
    // reinicias.
    unawaited(_enFila(_archive));
  }

  /// Lo dice aquí y lo cierra, que es lo que hace falta cuando no se enruta:
  /// quedarse callado se lee como que la app no hizo nada.
  void _decir(String texto) {
    _say(ChatAuthor.nexus, texto);
    _sealLast();
  }

  /// Las preguntas de permiso vivas de **esta** conversación.
  ///
  /// Suyas y no de un buzón global porque una pregunta pertenece al encargo que
  /// la hizo, y un encargo a una conversación: con uno compartido, dos
  /// conversaciones a la vez se disputaban un único hueco y la pregunta salía en
  /// la pestaña que no era.
  final _permisos = LasPreguntasEnPie();

  /// Si esta carpeta puede escribir de verdad: el tope de la app, el permiso de
  /// la carpeta y lo que el propio repositorio declara, los tres. Es el mismo
  /// cálculo con el que se lanza el encargo — ver [ElPermisoQueVale] — y por eso
  /// se lee de ahí en vez de mirar solo el interruptor.
  bool get _puedeEditar => ElPermisoQueVale.enLaCarpeta(
    ref.read(workspaceControllerProvider),
    _folder,
  );

  /// Las herramientas que ya dijiste que sí **para toda esta conversación**.
  ///
  /// 🔴 **El botón lo prometía y no lo cumplía.** Reportado por un compañero:
  /// «cada cosa que hace pide permiso, para leer una imagen, para todo», con la
  /// captura de dos `Bash` seguidos con su «lo permitiste, y el resto de la
  /// sesión» encima y un tercero preguntando lo mismo. Lo que el CLI concede en
  /// esa salida es `acceptEdits` —ediciones de archivo— y una regla para el
  /// comando literal que se escribiría en tu repositorio; ni una ni otra cubren
  /// el `Bash` siguiente ni un `Read` de fuera de la carpeta. Ver
  /// [LoQueQuedaPermitido], donde está la medición.
  ///
  /// Vive en el controlador porque es de esta conversación y muere con ella:
  /// mañana, en otra pestaña, se vuelve a preguntar. Lo que quiera durar más va
  /// a la lista de la carpeta, que se escribe a sabiendas.
  final _permitidas = <String>{};

  /// Claude quiere usar algo que no tiene concedido: se pregunta **en la
  /// conversación**, como un turno más.
  Future<RespuestaDePermiso> _pedirPermiso(PeticionDePermiso peticion) {
    // 🔴 **Una pregunta con opciones no es un permiso**, aunque llegue por su
    // canal: va antes que las reglas de abajo, que la concederían sin
    // preguntar —es una herramienta de casa— y Claude se quedaría sin
    // respuesta. Ver [LaPreguntaDeClaude].
    if (LaPreguntaDeClaude.es(peticion)) return _preguntar(peticion);

    // 🔴 **Subir un archivo hacia fuera no se concede nunca**, ni con «puede
    // editar» ni con «permitir todo»: es la frontera de salida. Se lee el
    // comando entero, no un patrón, y lo que va a un servicio de este mismo
    // Mac no la cruza: eso sigue por las reglas de abajo. Ver
    // [LoQueSubeUnCurl].
    if (LoQueQuedaPermitido.seNiegaSiempre(peticion)) {
      debugPrint(
        'permiso · se niega: el comando sube un archivo con curl hacia fuera',
      );
      return Future.value(
        PermisoDenegado(ref.read(stringsProvider).permisoNoSeSube),
      );
    }

    // 🔴 **Con la carpeta en «puede editar» no se pregunta por lo de casa.** El
    // interruptor de abajo **es** el permiso: decía «puede editar» y la pantalla
    // preguntaba por cada comando, y ese desajuste es lo que se reportó dos
    // veces. Lo que sale de la máquina —las herramientas MCP— sí sigue
    // preguntando. Ver [LoQueQuedaPermitido.sinPreguntar].
    if (LoQueQuedaPermitido.sinPreguntar(
      puedeEditar: _puedeEditar,
      peticion: peticion,
    )) {
      debugPrint(
        'permiso · ${peticion.herramienta} va sin preguntar: la carpeta puede '
        'editar',
      );
      return Future.value(LoQueQuedaPermitido.laRespuesta(peticion));
    }

    // Y si no, lo que hayas dicho antes en esta conversación. Entonces tampoco
    // hay pregunta: eso es lo que se pulsó, y volver a preguntarlo es lo que
    // hacía que el botón no sirviera.
    if (LoQueQuedaPermitido.yaLoDijiste(peticion, _permitidas)) {
      debugPrint(
        'permiso · ${peticion.herramienta} ya lo permitiste en esta '
        'conversación',
      );
      return Future.value(LoQueQuedaPermitido.laRespuesta(peticion));
    }

    final strings = ref.read(stringsProvider);
    // El texto en curso se cierra antes: la pregunta es su propio turno, y sin
    // esto el trozo siguiente de la respuesta se pegaría debajo de los botones.
    _sealLast();
    final espera = _permisos.abrir(
      peticion,
      cancelado: strings.permisoCanceladoMotivo,
    );
    state = state.copyWith(
      messages: [
        ...state.messages,
        ChatMessage(
          author: ChatAuthor.nexus,
          text: strings.permisoPregunta(peticion.nombreVisible),
          permiso: peticion,
        ),
      ],
      // Un turno se puede ignorar sin querer —basta con haber subido a releer
      // algo—, y desde fuera «detenido esperándote» y «colgado» se ven igual.
      // Es lo que la modal daba gratis y aquí hay que decir a mano.
      notice: strings.permisoEnEspera,
    );
    return espera;
  }

  /// Claude duda y pregunta con opciones: se pinta en la conversación, con su
  /// recomendada y su respuesta libre, y se espera a que se conteste.
  Future<RespuestaDePermiso> _preguntar(PeticionDePermiso peticion) {
    final strings = ref.read(stringsProvider);
    _sealLast();
    final espera = _permisos.abrir(
      peticion,
      cancelado: strings.permisoCanceladoMotivo,
    );
    state = state.copyWith(
      messages: [
        ...state.messages,
        ChatMessage(
          author: ChatAuthor.nexus,
          text: LaPreguntaDeClaude.comoTexto(LaPreguntaDeClaude.de(peticion)),
          permiso: peticion,
        ),
      ],
      notice: strings.preguntaEnEspera,
    );
    return espera;
  }

  /// Lo que se eligió en una pregunta con opciones: pregunta → respuesta.
  void responderPregunta(String id, Map<String, String> respuestas) {
    final mensajes = [...state.messages];
    final donde = mensajes.indexWhere((m) => m.permiso?.id == id);
    final peticion = donde == -1 ? null : mensajes[donde].permiso;
    if (peticion == null) return;
    final contestada = _permisos.contestar(
      id,
      LaPreguntaDeClaude.contestada(peticion, respuestas),
    );
    if (!contestada) return;
    mensajes[donde] = mensajes[donde].copyWith(
      decision: DecisionDePermiso.concedido,
      respuestas: respuestas,
    );
    state = state.copyWith(
      messages: mensajes,
      notice: _permisos.hayAlguna ? state.notice : null,
    );
  }

  /// «Prefiero no contestar»: Claude sigue, sabiendo que no hubo respuesta.
  void noContestarPregunta(String id) {
    final contestada = _permisos.contestar(
      id,
      PermisoDenegado(ref.read(stringsProvider).preguntaNoContestadaMotivo),
    );
    if (!contestada) return;
    state = state.copyWith(
      messages: [
        for (final m in state.messages)
          m.permiso?.id == id
              ? m.copyWith(decision: DecisionDePermiso.denegado)
              : m,
      ],
      notice: _permisos.hayAlguna ? state.notice : null,
    );
  }

  /// Si esto es un comando del marco de trabajo y su sesión no lo tiene
  /// encendido.
  ///
  /// El orden de las comprobaciones es el que evita trabajo: primero el texto
  /// —una expresión regular—, y solo si parece un comando se va al disco. Por
  /// aquí pasa **cada** mensaje que se escribe.
  Future<bool> _elMarcoEstaApagado(String texto) async {
    if (ElMarcoApagado.elComandoDe(texto) == null) return false;
    final folder = _folder;
    if (folder == null) return false;

    final perfil = _perfilDeLaCarpeta() ?? ClaudeProfile.elDeSiempre();
    final encendidas = ref.read(lasSesionesDelMarcoProvider).de(perfil);
    if (encendidas.isEmpty) return false;

    // **La suya primero, y la de la carpeta solo si comparte.** Una
    // conversación separada lleva hilo propio y no escribe en la memoria de la
    // carpeta, así que preguntar ahí devolvería la sesión de la otra — y con
    // ella, que el marco está apagado un minuto después de encenderlo.
    final suya = ref.read(askClaudeProvider(conversationId)).miSesion;
    final sesion =
        suya ??
        (await ref
                .read(conversationMemoryProvider)
                .read(folder, claudeProfile: _perfilDeLaCarpeta()))
            .sessionId;
    if (!_vive) return false;

    return ElMarcoApagado.hayQueAvisar(
      texto: texto,
      sesionesEncendidas: encendidas,
      sesion: sesion,
    );
  }

  /// Arranca un trabajo largo y deja dicho qué está corriendo.
  ///
  /// **El permiso es el de la carpeta y no uno nuevo.** `ElComandoDirecto` dejó
  /// escrito por qué el `!` solo corre `git`: «con cualquier binario del PATH
  /// esa pregunta pasa a ser una frontera de seguridad de verdad, y esa se
  /// diseña antes de abrirla». Aquí no se abre ninguna: corre lo que **tú** ya
  /// autorizaste para esta carpeta, y si no está, se dice dónde autorizarlo.
  Future<void> _correrloAparte(String comando) async {
    final strings = ref.read(stringsProvider);
    final folder = _folder;
    final donde = _workingDirectory;
    if (folder == null || donde == null) {
      _say(ChatAuthor.nexus, strings.sinCarpetaDondeCorrer);
      _sealLast();
      return;
    }

    // Sin comando detrás: el último que corrió aquí, que es lo que quiere quien
    // escribe `/gate` a secas.
    final linea = comando.isNotEmpty
        ? comando
        : ref.read(losTrabajosProvider)[conversationId]?.comando ?? '';
    if (linea.isEmpty) {
      _say(ChatAuthor.nexus, strings.elTrabajoSinComando);
      _sealLast();
      return;
    }

    final permitidos =
        ref
            .read(workspaceControllerProvider)
            .folders
            .where((item) => item.path == folder)
            .firstOrNull
            ?.allowedCommands ??
        const <String>[];
    if (!ElTrabajoAparte.loAutorizaLaCarpeta(linea, permitidos)) {
      _say(
        ChatAuthor.nexus,
        strings.elTrabajoNoAutorizado(ElTrabajoAparte.elBinarioDe(linea) ?? ''),
      );
      _sealLast();
      return;
    }

    final arrancado = await ref
        .read(losTrabajosProvider.notifier)
        .arrancar(conversacion: conversationId, comando: linea, carpeta: donde);
    if (!_vive) return;
    _say(
      ChatAuthor.nexus,
      arrancado
          ? strings.elTrabajoArranca(linea)
          : strings.elTrabajoNoArranco(linea),
    );
    _sealLast();
  }

  /// Cuenta el trabajo que acaba de terminar, en la conversación que lo lanzó.
  ///
  /// Se escucha en vez de devolverse por el camino de ida porque **el trabajo
  /// dura más que el turno**: cuando termina, el encargo que lo pidió hace rato
  /// que se cerró. Es justo lo que se quería — que no muera con él.
  void _cuandoAcabeElTrabajo() {
    ref.listen(losTrabajosProvider, (antes, ahora) {
      final trabajo = ahora[conversationId];
      if (trabajo == null || trabajo.corriendo) return;
      if (antes?[conversationId]?.corriendo != true) return;
      final strings = ref.read(stringsProvider);
      final codigo = trabajo.codigo ?? 0;
      final salida = trabajo.lineas.join('\n');
      _sealLast();
      _say(
        ChatAuthor.nexus,
        strings.elTrabajoTermino(
          trabajo.comando,
          ElTrabajoAparte.elVeredicto(codigo),
          // Lo que se lee, que no es todo lo que dijo: ver
          // [ElTrabajoAparte.loQueSeEnsena]. Lo entero sigue viajando en
          // `ElTrabajoQueSalio`, que es lo que se le pasa al marco.
          ElTrabajoAparte.loQueSeEnsena(salida),
        ),
      );
      // Y el trabajo se cuelga del mensaje: es lo que permite ofrecer el único
      // botón que tiene sentido aquí —pasárselo al marco— sin copiar nada.
      _colgarElTrabajo(
        ElTrabajoQueSalio(
          comando: trabajo.comando,
          salida: salida,
          codigo: codigo,
        ),
      );
      _sealLast();
      // 🔴 **Y se avisa, que es lo que faltaba.** Un `/gate` tarda minutos —esa
      // es la razón de lanzarlo aparte— así que cuando termina hace rato que te
      // fuiste a otra cosa. Hasta ahora lo único que lo contaba era este
      // mensaje en la conversación, y un mensaje en una pantalla que no estás
      // mirando no cuenta nada.
      unawaited(
        ref
            .read(elQueHablaPrimeroProvider)
            .avisa(
              titulo: _folder?.split('/').last ?? 'Nexus',
              frase: strings.elTrabajoTerminoEnVoz(
                _folder?.split('/').last ?? 'Nexus',
                trabajo.comando,
                ElTrabajoAparte.elVeredicto(codigo),
              ),
              escrito:
                  '${trabajo.comando} · '
                  '${ElTrabajoAparte.elVeredicto(codigo)}',
              llave: 'trabajo·$conversationId·${trabajo.comando}·$codigo',
            ),
      );
      ref.read(losTrabajosProvider.notifier).recoger(conversationId);
    });
  }

  /// Cuelga el trabajo del último mensaje de Nexus, que es el que lo cuenta.
  void _colgarElTrabajo(ElTrabajoQueSalio trabajo) {
    final mensajes = [...state.messages];
    final donde = mensajes.lastIndexWhere((m) => m.author == ChatAuthor.nexus);
    if (donde == -1) return;
    mensajes[donde] = ChatMessage(
      author: mensajes[donde].author,
      text: mensajes[donde].text,
      streaming: mensajes[donde].streaming,
      trabajo: trabajo,
    );
    state = state.copyWith(messages: mensajes);
  }

  /// Le pasa al marco de trabajo la salida de un trabajo, tal cual.
  ///
  /// 🔴 **El mismo círculo que ya se cerró con los errores de la app**: la
  /// salida está en pantalla, lo siguiente que hace cualquiera es copiarla al
  /// `flow check`, y ahí se pierde lo que importa — medido dos días seguidos
  /// con un comando retranscrito a medias.
  ///
  /// Va **literal y detrás** por lo mismo que el bloque del error: resumirlo
  /// tira el veredicto, y ponerlo delante entierra la instrucción. Y va como un
  /// encargo normal porque lo es: el marco lee lo que se escribe en el chat, y
  /// esto lo escribe quien pulsa el botón.
  Future<void> pasarElTrabajoAlMarco(ElTrabajoQueSalio trabajo) => submit(
    '${ElTrabajoAparte.comoSeLePasaAlMarco} ${trabajo.salida}',
    loQueSeVe: ref.read(stringsProvider).elTrabajoSePasa(trabajo.comando),
  );

  /// Lo que la persona eligió en el turno de la pregunta.
  void responderPermiso(String id, DecisionDePermiso decision) {
    final mensajes = [...state.messages];
    final donde = mensajes.indexWhere((m) => m.permiso?.id == id);
    // La petición sale del mensaje: es la misma que la del buzón, y así lo que
    // se contesta se compone con lo que se estaba enseñando de verdad.
    final peticion = donde == -1 ? null : mensajes[donde].permiso;

    final strings = ref.read(stringsProvider);
    // Lo que el CLI ofrecía y no se le devuelve, dicho en el registro: son
    // reglas que se escribirían en el repositorio de quien pregunta, y una
    // decisión así no puede quedar solo en el código. Ver
    // [LoQueSeContestaAlPermiso.loQueDuraLaSesion].
    if (decision == DecisionDePermiso.concedidoTodo && peticion != null) {
      final fuera = LoQueSeContestaAlPermiso.loQueSeDescarta(
        peticion.sugerencias,
      );
      if (fuera.isNotEmpty) {
        debugPrint(
          'permiso · no se devuelve, escribe en disco: ${fuera.join(', ')}',
        );
      }
    }
    // Y lo que queda permitido de aquí en adelante, apuntado antes de
    // contestar: el CLI puede pedir la siguiente en el mismo instante.
    if (LoQueQuedaPermitido.laHerramientaDe(decision, peticion)
        case final herramienta?) {
      _permitidas.add(herramienta);
    }

    final contestada = _permisos.contestar(
      id,
      LoQueSeContestaAlPermiso.de(
        decision,
        peticion,
        motivoDenegado: strings.permisoDenegadoMotivo,
        motivoCancelado: strings.permisoCanceladoMotivo,
      ),
    );
    // Ya no estaba: contestada, cancelada, o de otra conversación. No se toca la
    // pantalla, que es lo que evita marcar como decidido lo que no lo fue.
    if (!contestada) return;

    if (donde != -1) {
      mensajes[donde] = mensajes[donde].copyWith(decision: decision);
    }
    state = state.copyWith(
      messages: mensajes,
      // El aviso solo se va cuando no queda ninguna: contestar la primera de
      // dos no es haber terminado.
      notice: _permisos.hayAlguna ? state.notice : null,
    );
  }

  /// Suelta a quien espere, sin tocar el estado. Para el `onDispose`.
  void _soltarPermisos() => _permisos.soltarTodas();

  /// Lo mismo, y además deja dicho en la conversación que nadie contestó.
  void _cancelarPermisos() {
    if (!_permisos.hayAlguna) return;
    _permisos.soltarTodas();
    state = state.copyWith(
      messages: [
        for (final mensaje in state.messages)
          mensaje.esperaPermiso
              ? mensaje.copyWith(decision: DecisionDePermiso.cancelado)
              : mensaje,
      ],
      notice: null,
    );
  }

  void _sealLast() {
    final sellados = LosMensajes.sellados(state.messages);
    // 🔴 **Si no había nada que sellar, no se escribe el estado.** Antes de que
    // las reglas salieran a [LosMensajes] había aquí un `return` temprano, y al
    // sacarlas se perdió: sellar sobre una conversación ya sellada escribía un
    // estado nuevo igual al anterior. Cada escritura repinta el HUD —y el orbe
    // es un `CustomPainter` con su malla y sus anillos—, que es la ruta por la
    // que este archivo ya midió que **la voz se entrecorta**. Y `_sealLast` se
    // llama desde una docena de sitios, varios mientras suena audio.
    if (identical(sellados, state.messages)) return;
    state = state.copyWith(messages: sellados);
  }

  /// [allowWrites] es un **tope y no un permiso**: baja lo que la carpeta concede,
  /// nunca lo sube. Lo usa el canal del teléfono, que manda `false` mientras no
  /// tenga abierta la frase de escritura.
  Future<void> submit(
    String instruction, {
    List<String> attachments = const [],
    bool allowWrites = true,
    bool esElParte = false,
    String? loQueSeVe,
    bool reintento = false,
    bool yaEstaDicho = false,

    /// Si quien lo pide **está mirando esta pantalla**.
    ///
    /// Lo pone en `false` el canal del teléfono: el móvil navega a una
    /// conversación concreta y no sigue al foco, así que moverlo haría saltar
    /// la pantalla de quien esté delante del Mac sin haberlo pedido.
    bool elFocoSigue = true,
  }) async {
    var trimmed = instruction.trim();
    if (trimmed.isEmpty && attachments.isEmpty) return;

    // 🔴 **Primero dónde, y solo después qué.** Nombrar la carpeta —«en el
    // front mobile, arregla el login»— ya dice dónde hay que trabajar. Va
    // delante del enrutado de atajos porque son dos ejes: uno decide **en qué
    // conversación** cae esto y el otro **qué clase de cosa** es.
    //
    // Quien lo decide y lo lleva es `ElDespachoDeCarpeta`, y vive fuera **por la
    // voz**: la conversación hablada no pasa por aquí, llama al puente de Claude
    // directamente. Con esto metido en `submit`, enrutar funcionaba escribiendo
    // y no hablando, que es de donde salió la idea.
    //
    // Solo para lo que acaba de escribir una persona: un reintento ya se enrutó
    // en su día, uno encolado también, y el parte se redacta donde se pidió.
    if (!esElParte && !reintento && !yaEstaDicho) {
      switch (await ref
          .read(elDespachoDeCarpetaProvider)
          .despachar(
            trimmed,
            carpetaDeAqui: _folder,
            loQueSeVe: loQueSeVe ?? instruction,
            allowWrites: allowWrites,
            attachments: attachments,
            elFocoSigue: elFocoSigue,
            // 🔴 **Y con lo que se venía diciendo aquí.** Si esto se va a otra
            // carpeta, allí nace una conversación que sabe la tarea y no de qué
            // hablaba: «copia eso en Pixela» aterrizaba sin saber qué era
            // «eso». Se manda desde aquí porque el hilo es de esta
            // conversación, y el despacho no sabe de quién es el encargo.
            hilo: [
              for (final mensaje in state.messages)
                TurnoDicho(
                  mio: mensaje.author == ChatAuthor.user,
                  texto: mensaje.text,
                ),
            ],
          )) {
        case AtiendeloTu(:final tarea):
          trimmed = tarea;
        // 🔴 **Si el foco no se movió, hay que decir a dónde fue.** Desde el
        // Mac el salto de pestaña es la señal y basta; desde el teléfono no hay
        // ninguna, y callarse deja a quien lo pidió mirando una conversación
        // donde no va a pasar nada.
        case YaSeFue(:final carpeta):
          if (!elFocoSigue) {
            if (!_vive) return;
            _say(ChatAuthor.user, loQueSeVe ?? instruction);
            _sealLast();
            _decir(ref.read(stringsProvider).seMandoA(carpeta));
          }
          return;
        case HayQueDecir(:final texto):
          if (!_vive) return;
          _decir(texto);
          return;
      }
      if (!_vive) return;
    }

    // Si lo tuyo ya está en la conversación —lo pintó el camino de [AElla]
    // antes de pasárselo a Claude—, no se vuelve a escribir.
    var yaSeVe = false;

    // A dónde va esto, decidido en un solo sitio. El orden y las condiciones
    // —qué atajo se mira antes que cuál, y cuáles admiten adjuntos— viven en
    // `ADondeVaLoQueSeEscribe`: es una precedencia, y equivocarla secuestra
    // trabajo de verdad. Aquí solo queda llevarlo a cada sitio.
    switch (ADondeVaLoQueSeEscribe.de(
      trimmed,
      esElParte: esElParte,
      hayAdjuntos: attachments.isNotEmpty,
    )) {
      // `!git status` no es un encargo: va derecho a git y la salida se enseña
      // literal, que es lo que uno quiere de git — no un resumen de la salida
      // de git.
      case AlGit(:final comando):
        await _correrloYo(comando, loQueSeVe: loQueSeVe ?? trimmed);
        return;

      // `/imagen una cosa` no pasa por Claude: va derecho a Gemini, que es
      // quien dibuja, y el resultado cae en la carpeta de documentos como
      // cualquier otra cosa que produce Nexus. Se desvía aquí y no en el
      // compositor porque por escrito también se pide desde el móvil, y el
      // atajo tiene que valer por los dos sitios.
      case ADibujar(:final descripcion):
        await _dibujar(
          descripcion,
          loQueSeVe: loQueSeVe ?? trimmed,
          referencias: attachments,
          reintento: reintento,
        );
        return;

      // La lista de lo que se puede escribir, **dentro** de la conversación.
      // Nace de una pregunta que no tenía respuesta en la app: «qué comandos
      // puedo usar aquí, como el `/clear` de Claude». Ver [ElComandoDeLaCasa].
      case ALaAyuda():
        _say(ChatAuthor.user, loQueSeVe ?? trimmed);
        _sealLast();
        final s = ref.read(stringsProvider);
        // Marcada como la ayuda: la conversación la pinta en dos columnas, y
        // el texto queda para lo que no la pinta —el historial, el móvil—.
        _say(
          ChatAuthor.nexus,
          esLaAyuda: true,
          ElComandoDeLaCasa.laLista(
            s.ayudaTitulo,
            (comando) => loQueHaceElComando(s, comando),
            // Lo de programar, solo donde hay código. Mientras no se sabe,
            // todo: es lo que había.
            deCodigo:
                !ref.read(soloAsistenteProvider) &&
                switch (_folder) {
                  final carpeta? =>
                    ref.read(laCarpetaEsDeCodigoProvider(carpeta)).value ??
                        true,
                  null => true,
                },
          ),
        );
        _sealLast();
        return;

      // 🔴 **El listado de MCP, en la conversación.** Pedido con la referencia
      // delante: «que me mostrara el listado de MCP en el chat, así como se
      // hace en el CLI, con su conectado o desconectado». Estaba en Ajustes, y
      // eso es levantarse de la conversación para responder una pregunta de
      // una línea.
      //
      // **No se espera a comprobarlos.** Preguntarle al CLI tarda casi un
      // minuto —comprueba la salud de cada uno, uno por uno—, así que se pinta
      // lo que se sabe ya y, si eso está viejo, se vuelve a preguntar por
      // detrás para que el siguiente `/mcp` lo tenga. Ver [LaListaDeMcp].
      case ALosMcp():
        _say(ChatAuthor.user, loQueSeVe ?? trimmed);
        _sealLast();
        await _contarLosMcp();
        return;

      // La lista de lo que se repite, con sus salidas. Pedido con nombre y
      // apellido: «cuando ya no necesite esa tarea, poder borrarla o
      // cancelarla… o desactivarla».
      case ALasProgramadas():
        _say(ChatAuthor.user, loQueSeVe ?? trimmed);
        _sealLast();
        _say(
          ChatAuthor.nexus,
          ref.read(stringsProvider).laListaDeProgramadas,
          esLaListaDeProgramadas: true,
        );
        _sealLast();
        return;

      // 🔴 **Se propone, no se programa.** Lo que llega aquí es lo que Nexus
      // creyó entender de una frase normal, y crear una tarea que se repite a
      // partir de una corazonada es la clase de error que se paga cada día a
      // la misma hora. La propuesta cuelga del mensaje —como el permiso, y por
      // lo mismo: no es una modal— con la carpeta y la primera cita a la vista,
      // que es lo que deja comprobar de un vistazo que se entendió.
      case AProgramar(:final loQueSeEntendio):
        final carpeta = _folder;
        if (carpeta == null) {
          _say(ChatAuthor.user, loQueSeVe ?? trimmed);
          _sealLast();
          _decir(ref.read(stringsProvider).sinCarpetaParaProgramar);
          return;
        }
        _say(ChatAuthor.user, loQueSeVe ?? trimmed);
        _sealLast();

        final encargo = EncargoProgramado(
          id: '${DateTime.now().microsecondsSinceEpoch}',
          carpeta: carpeta,
          tarea: loQueSeEntendio.tarea,
          dias: loQueSeEntendio.dias,
          hora: loQueSeEntendio.hora,
          minuto: loQueSeEntendio.minuto,
          creado: ref.read(relojProvider)(),
        );
        _say(
          ChatAuthor.nexus,
          ref.read(stringsProvider).propuestaDeProgramar,
          propuesta: PropuestaDeProgramar(
            encargo: encargo,
            proxima: LoQueTocaLanzar.proxima(
              encargo,
              desde: ref.read(relojProvider)(),
            ),
          ),
        );
        _sealLast();
        return;

      // El `/clear` de la terminal, que aquí ya existía como botón: lo mismo
      // que «Empezar de cero». Se dice lo que ha pasado, porque una pantalla
      // que no cambia se lee como que el comando no hizo nada — y lo escrito
      // sigue estando, que es lo que hay que aclarar.
      case AOlvidar():
        // 🔴 **`/clear` limpia la pantalla, no contesta un turno.** Contestaba
        // «Hecho: Claude empieza de cero…» y dejaba toda la conversación
        // escrita debajo, que es lo contrario de lo que se pide: en el CLI
        // `/clear` **borra lo de arriba**, y aquí se leía como que no había
        // hecho nada. Reportado así: «debería borrar todos los mensajes
        // anteriores sin responder ese mensaje».
        await forgetConversation();
        if (!_vive) return;
        _empezarDeCero();
        return;

      case AEditarLaImagen(:final cambio):
        // Sin nada anterior no hay qué editar, y decirlo es mejor que dibujar
        // desde cero algo que no era lo que se pidió — y cobrarlo.
        if (_laUltimaImagen == null) {
          _say(ChatAuthor.user, loQueSeVe ?? trimmed);
          _sealLast();
          _say(ChatAuthor.nexus, ref.read(stringsProvider).noImageToEdit);
          _sealLast();
          return;
        }
        await _dibujar(
          cambio,
          loQueSeVe: loQueSeVe ?? trimmed,
          referencias: attachments,
          siguiendo: true,
          reintento: reintento,
        );
        return;

      // «¿Qué reuniones tengo hoy?» no vuelve a Claude: la app ya leyó el
      // calendario para poder avisar, así que la respuesta está en memoria.
      // Mandar un encargo para releer lo mismo cuesta un minuto de espera y
      // tokens de la suscripción, y devuelve lo que ya se tiene.
      case ALaAgenda():
        // 🔴 La misma espera que hablando: si la lectura del día va en vuelo,
        // esto son los 32 s del `claude -p` con el conector. Escribiendo no
        // mata ninguna sesión, pero sí puede volver a una ya cerrada.
        final agendaDeHoy = await ref.read(laAgendaDeHoyProvider).deHoy();
        if (!_vive) return;
        if (agendaDeHoy case final agenda?) {
          _say(ChatAuthor.user, loQueSeVe ?? trimmed);
          _sealLast();
          _say(ChatAuthor.nexus, agenda);
          _sealLast();
          return;
        }
      // Sin agenda que mirar se sigue de largo: Claude sí puede salir a
      // preguntarlo.

      // «¿Qué me espera hoy?» se junta aquí —agenda, PR, programadas, cupo—
      // y no va a Claude, que no tiene delante nada de eso. Siempre contesta:
      // lo que no se sabe, lo calla en vez de inventarlo.
      case ALoQueTeEspera():
        _say(ChatAuthor.user, loQueSeVe ?? trimmed);
        _sealLast();
        final elDia = await ref
            .read(loQueTeEsperaProvider(conversationId))
            .deHoy();
        if (!_vive) return;
        _say(ChatAuthor.nexus, elDia);
        _sealLast();
        return;

      // Escribir «dame el daily» es pedir el parte, no encargarle esa frase a
      // Claude: él no tiene delante lo de ayer, así que contestaba algo con
      // cara de parte que no lo era —y sin el botón para mandarlo—.
      case AlParte():
        if (await pedirElParte(loQueSeVe: trimmed)) return;
        // Sin día que contar se dice, y no se le pide a Claude que se lo
        // invente: un parte de la nada se lee igual de convincente que uno de
        // verdad.
        _say(ChatAuthor.user, trimmed);
        _sealLast();
        _say(ChatAuthor.nexus, ref.read(stringsProvider).parteSinDia);
        _sealLast();
        return;

      // 🔴 **Un trabajo largo, con Nexus de padre.** Lo que se lanza en segundo
      // plano dentro de un encargo se muere con el turno —`SIGTERM` a mitad del
      // gate, reportado— porque es hijo del `claude -p` que Nexus cierra al
      // terminar. Esto lo lanza la app, así que sobrevive al turno, a cerrar la
      // conversación y a que Claude se vaya. Ver [ElTrabajoAparte].
      case AUnTrabajoAparte(:final comando):
        _say(ChatAuthor.user, loQueSeVe ?? trimmed);
        _sealLast();
        await _correrloAparte(comando);
        return;

      // Lo que sé de ti: apuntar algo, o enseñarlo entero. Las dos formas
      // contestan **en la conversación**, que es donde se preguntó: mandar a
      // Ajustes a ver qué se está diciendo de ti en cada encargo sería esconder
      // justo lo que hay que poder mirar.
      case ALaMemoria(:final queApuntar):
        _say(ChatAuthor.user, loQueSeVe ?? trimmed);
        _sealLast();
        final s = ref.read(stringsProvider);
        if (queApuntar.isEmpty) {
          final cosas = ref.read(loQueRecuerdaDeTiProvider);
          _decir(
            cosas.isEmpty
                ? s.laMemoriaVacia
                : [
                    s.laMemoriaTitulo,
                    for (final cosa in cosas) '- ${cosa.texto}',
                  ].join('\n'),
          );
          return;
        }
        await ref
            .read(loQueRecuerdaDeTiProvider.notifier)
            .recuerda(queApuntar, ref.read(relojProvider)());
        if (!_vive) return;
        _decir(s.laMemoriaApuntada(queApuntar));
        return;

      // Una idea a la bóveda, sin Claude: es apuntar, no un encargo. Ver
      // [UnaIdea].
      case AApuntarLaIdea(:final texto):
        _say(ChatAuthor.user, loQueSeVe ?? trimmed);
        _sealLast();
        final carpeta = _folder;
        final s = ref.read(stringsProvider);
        final salio = carpeta == null
            ? const SinBoveda()
            : await ref.read(apuntarUnaIdeaProvider)(
                carpeta,
                texto,
                ref.read(relojProvider)(),
              );
        if (!_vive) return;
        _decir(loQueSeDiceDeLaIdea(s, salio));
        return;

      // Lo suyo —quién es, qué sabe hacer— lo contesta ella, sin Claude. Si
      // no puede, se sigue de largo hacia Claude, como antes.
      case AElla():
        // 🔴 **Lo tuyo se pinta ya, no cuando conteste.** Esperaba la
        // respuesta de Gemini para no pintarlo dos veces si acababa en Claude,
        // y el mensaje tardaba en aparecer: se leía como que no se había
        // enviado (reportado el 27 sep). Ahora sale al momento, el orbe piensa
        // mientras tanto, y si va a Claude él ya no lo repite.
        if (!yaEstaDicho) {
          _say(ChatAuthor.user, loQueSeVe ?? trimmed);
          _sealLast();
        }
        yaSeVe = true;
        state = state.copyWith(orbState: NexusOrbState.think);
        final dicho = await ref.read(loContestaEllaProvider)(trimmed);
        if (!_vive) return;
        if (dicho != null) {
          await _decirloAPoco(dicho);
          return;
        }
      case AClaude():
        break;
    }

    // 🔴 **Un `flow …` con el marco apagado no hace nada, y eso no se ve.** El
    // plugin se calla —su puerta deja pasar solo `flow init` cuando la sesión no
    // está marcada— así que el comando no contesta, no falla y no deja rastro:
    // costó una tarde y una vuelta a la terminal que no hacía falta. Se dice
    // aquí y **no se gasta el encargo**: con el marco apagado, mandarlo es tirar
    // un turno y además invitar a Claude a improvisar con un comando que no era
    // para él. Ver [ElMarcoApagado].
    if (await _elMarcoEstaApagado(trimmed)) {
      _say(ChatAuthor.user, loQueSeVe ?? trimmed);
      _sealLast();
      _say(ChatAuthor.nexus, ref.read(stringsProvider).elMarcoApagado);
      _sealLast();
      return;
    }

    // Lo que se le manda a Claude lleva las rutas detrás —las necesita para
    // abrir los archivos—; lo que se enseña en la conversación, no. Antes eran
    // el mismo texto y por eso el chat mostraba rutas absolutas en vez del
    // archivo.
    final paraClaude = AttachedFiles.instruction(
      trimmed,
      attachments,
      label: ref.read(stringsProvider).attachedFilesLabel,
    );

    // Hay algo corriendo: se encola y se sale.
    //
    // 🔴 **El reintento también, y por aquí se colaba.** Esto decía «un
    // reintento no, que es precisamente volver a lanzar lo que acaba de
    // fallar», y esa razón solo vale cuando de verdad no queda nada corriendo
    // —que es lo que ya comprueba la línea de arriba—. Fallar arranca **lo
    // siguiente de la cola** en el acto (ver [_elEncargoTermino]), así que un
    // segundo después de ver el fallo hay otro encargo en marcha y pulsar
    // «reintentar» lanzaba un segundo en paralelo sobre la misma sesión. Lo
    // que se veía entonces —reportado— era un paso diciendo «esperando a que
    // termine lo anterior de esta conversación» sin haber pedido nada más: la
    // cola de la carpeta frenando a los dos encargos de la misma pestaña, que
    // es justo para lo que está.
    //
    // Encolado se ve mejor y se puede adelantar: sale el contador y el botón
    // de «decírselo ahora».
    if (_subscription != null && !yaEstaDicho) {
      // La marca del fallo se quita ya, no al llegarle el turno: el reintento
      // está aceptado, y dejar el botón puesto invita a pulsarlo otra vez.
      if (reintento) {
        _quitaLaMarcaDeFallo();
      } else if (!yaSeVe) {
        _say(ChatAuthor.user, loQueSeVe ?? trimmed, attachments: attachments);
        _sealLast();
      }
      _enCola.add(
        _Encargo(
          instruction: instruction,
          attachments: attachments,
          allowWrites: allowWrites,
          esElParte: esElParte,
          loQueSeVe: loQueSeVe,
          pintado: !reintento || yaSeVe,
        ),
      );
      // Y se cuenta, que es lo que permite ofrecer adelantarlo. Ver
      // [AssistantHudState.enCola] y [decirseloAhora].
      state = state.copyWith(enCola: _enCola.length);
      return;
    }

    _sealLast();
    _respondiendoA = yaEstaDicho ? (loQueSeVe ?? trimmed) : null;
    _elParteEnCurso = esElParte;
    final buffer = StringBuffer();
    state = state.copyWith(
      orbState: NexusOrbState.think,
      subtitle: '',
      isStreaming: true,
      activity: const [],
      errorMessage: null,
      laSesionCaduco: false,
      // El aviso también es del turno anterior. Si las reglas siguen
      // cambiadas, este encargo lo vuelve a decir; si no, ya se leyó.
      notice: null,
      // Los cambios del turno anterior se van con él: son de esa tarea.
      changes: null,
      history: _remember(paraClaude),
    );
    // Lo que se ve puede no ser lo que se manda: quien escribe «dame el daily»
    // pidió dos palabras, y enseñarle en su sitio las cuarenta líneas de
    // material que salieron hacia Claude no le dice nada.
    // **Un reintento no se vuelve a escribir**: el mensaje ya está en la
    // conversación, y añadirlo otra vez dejaría la misma petición dos veces
    // seguidas con una sola respuesta debajo. Lo que se pidió fue reintentar
    // *eso*, no mandarlo de nuevo.
    if (reintento) {
      _quitaLaMarcaDeFallo();
    } else if (!yaEstaDicho && !yaSeVe) {
      _say(ChatAuthor.user, loQueSeVe ?? trimmed, attachments: attachments);
      _sealLast();
    }
    // La marca se toma **antes** de que Claude toque nada: es lo que hace que
    // al terminar se pueda enseñar lo de esta tarea y no lo de toda la tarde.
    unawaited(_loQueDejo.tomaLaMarca(_workingDirectory));

    final ask = ref.read(askClaudeProvider(conversationId));
    // Vale de aviso y de marca: quien se cierre tarde puede preguntar con él
    // si el turno que está acabando sigue siendo el que manda. Ver
    // [_elTurnoSeCorto].
    final procesoDeEsteTurno = _elProcesoSeFue = Completer<void>();
    _subscription =
        ask(
          paraClaude,
          allowWrites: allowWrites,
          // **Aquí sí hay alguien mirando**, y es lo único que distingue este
          // encargo de los que lanza la agenda: quien escribió en la caja está
          // delante de la pantalla, así que lo que Claude no tenga concedido se le
          // puede preguntar en vez de concederlo o negarlo por él.
          alPedirPermiso: _pedirPermiso,
        ).listen(
          (event) => switch (event) {
            ClaudeQueued() => _aplicar(event),
            ClaudeEnParalelo() => _onEnParalelo(),
            ClaudeRulesChanged() => _onRulesChanged(event.paths),
            ClaudeMcpCaido() => _onMcpCaido(event.servidores),
            ClaudeAvisoDeFondo() => _onAvisoDeFondo(),
            ClaudeTareaDeFondo() => _laTareaDeFondo(event),
            // Por aquí no llega: la compactación la pide `_compactIfNeeded`,
            // que consume su propio flujo. Se nombra para que añadir un evento
            // nuevo siga sin compilar hasta que alguien decida de qué lado cae.
            ClaudeCompacto() => null,
            ClaudeSessionStarted() => _alArrancarLaSesion(event),
            ClaudeTextDelta() => _onTextDelta(buffer, event),
            ClaudeToolUsed() => _onClaudeToolUsed(event),
            ClaudeToolFinished() => _onClaudeToolFinished(
              event.id,
              event.output,
            ),
            ClaudeTurnCompleted() => _onTurnCompleted(event),
            ClaudeFailed() => _onFailed(event.message),
          },
          onError: (Object error) => _onFailed(error.toString()),
          // 🔴 **Un turno puede acabarse sin decir que acabó, y eso se tragaba
          // entero.** Sin esto, un flujo que se cierra sin `ClaudeTurnCompleted` y
          // sin error dejaba la respuesta **cortada a media palabra** con cara
          // de terminada —se archivó así: 300 caracteres que acaban en «y en
          // **»— y, peor, el encargo nunca se daba por cerrado: la suscripción
          // se quedaba puesta y lo siguiente que escribieras se encolaba detrás
          // de un turno que ya no existía.
          onDone: () => _elTurnoSeCorto(procesoDeEsteTurno),
        );
  }

  /// El generador se cerró sin que nadie dijera que el turno terminó.
  ///
  /// Reportado como «se están quedando cortados los mensajes pero sigue
  /// hablando en el estado», y comprobado en el registro guardado: dos
  /// respuestas archivadas a media palabra, sin bandera de fallo y sin un solo
  /// paso. La causa de que el proceso se fuera puede ser de fuera —lo veremos
  /// cuando vuelva a pasar, porque ahora deja dicho—; lo que no puede pasar es
  /// **presentar media frase como una respuesta entera**.
  void _elTurnoSeCorto(Completer<void> suProceso) {
    // ── La puerta que no se puede saltar ──────────────────────────────────
    //
    // 🔴 **Hay tres finales de turno y uno se escapó.** Reportado con la
    // pantalla delante: dos pasos girando, el orbe en «trabajando», y en la
    // máquina **ni un `claude` vivo** ni una tubería suya abierta — o sea, el
    // flujo se había cerrado y ninguna de las tres salidas lo recogió.
    //
    // Lo de aquí arriba corre **siempre**, antes del guardia: cerrar el
    // generador es lo único que pasa seguro, y es la única señal que no depende
    // de qué camino tomó el turno.
    if (!suProceso.isCompleted) suProceso.complete();

    // 🔴 **Y solo manda el turno que está mandando.** Un turno que ya falló
    // sigue con el flujo abierto un rato —el `claude -p` no sale hasta que
    // mueren sus servidores MCP— y mientras tanto ya arrancó **el siguiente**:
    // fallar vacía la cola en el acto. Cuando por fin se cerraba, esto se
    // ejecutaba entero sobre el turno del vecino: le marcaba el fallo, le
    // ponía «el turno se cortó» y le soltaba la suscripción, dejando corriendo
    // un encargo que la app ya daba por muerto.
    //
    // Lo que se veía después es lo que se reportó: reintentar lanzaba un
    // segundo encargo encima del que seguía vivo, y la cola de la carpeta los
    // frenaba — «no estaba haciendo nada, envié el flow pr, falló, le di
    // reintentar y me dice esperando a que termine lo anterior».
    if (!identical(_elProcesoSeFue, suProceso)) return;
    final loLlevabaAlguien = _subscription != null;
    _cerrarLosPasosAbiertos();
    if (!loLlevabaAlguien) {
      _elOrbeNoSeQuedaTrabajando();
      return;
    }
    _sealLast();
    _marcaElFallo();
    state = state.copyWith(
      orbState: NexusOrbState.sleep,
      isStreaming: false,
      errorMessage: ref.read(stringsProvider).elTurnoSeCorto,
    );
    // 🔴 **Y se escribe, que es lo que faltaba.** El registro se guarda al
    // terminar un turno, así que un turno que no termina bien se llevaba por
    // delante todo lo que se había dicho en él: la pregunta y lo que Claude
    // alcanzó a contestar desaparecían al cerrar la app. Se buscó uno de estos
    // en el historial para averiguar qué había pasado y no había **ni rastro**
    // — ni el mensaje que se envió.
    //
    // Solo el historial local: es barato e idempotente, y el destino de fuera
    // cuesta red. Lo que se salvó aquí viaja allí con el turno siguiente.
    unawaited(_enFila(() => _archive(soloLocal: true)));
    // Y se suelta el encargo: sin esto, lo siguiente que escribas se encola
    // detrás de un turno que ya no está corriendo.
    _elEncargoTermino();
  }

  /// El paso que se enseña mientras se dibuja. Uno solo: no hay herramientas
  /// que listar, hay una espera — pero una espera de veinte segundos sin nada
  /// en pantalla se lee igual que un cuelgue.
  static const _dibujoId = 'dibujando';

  /// `/imagen …`: se genera, se guarda y se enseña. Sin pasar por Claude.
  /// La última imagen que salió de esta conversación.
  ///
  /// Es lo que permite `/edita`: a la API se le manda **el identificador** de
  /// aquella interacción en vez del PNG entero, así que encadenar cambios no
  /// cuesta resubir la imagen en cada vuelta.
  ///
  /// Vive en el controlador y no en el estado porque no se pinta: es una pista
  /// para la petición siguiente. Y por conversación, que es lo que hace que
  /// «la anterior» signifique algo — con una global, editar en una pestaña
  /// seguiría de lo que se dibujó en otra.
  String? _laUltimaImagen;

  Future<void> _dibujar(
    String descripcion, {
    required String loQueSeVe,
    List<String> referencias = const [],
    bool siguiendo = false,
    bool reintento = false,
  }) async {
    await _subscription?.cancel();
    // Y se suelta, no solo se cancela: la guarda de `submit` mira **si hay
    // suscripción**, no si sigue viva. Dejándola puesta, el mensaje siguiente a
    // un `/imagen` se encolaba para siempre — la misma puerta al mismo
    // callejón, por otro camino.
    _subscription = null;
    // Cancelar **espera a que el generador llegue a un punto donde pueda
    // parar**, y uno detenido en un `await` que no vuelve tarda lo que tarde:
    // está medido y escrito en `stopWork`. Ese es el hueco.
    if (!_vive) return;
    _sealLast();
    final strings = ref.read(stringsProvider);

    state = state.copyWith(
      orbState: NexusOrbState.think,
      subtitle: '',
      isStreaming: false,
      errorMessage: null,
      notice: null,
      // Los cambios del turno anterior se van con él, igual que en un encargo.
      changes: null,
      activity: [
        ActivityItem(
          id: _dibujoId,
          description: strings.drawingIt,
          writes: true,
        ),
      ],
    );
    // 🔴 **Un reintento no se vuelve a escribir.** El desvío de `/imagen` ocurre
    // antes de donde `submit` decide eso, así que si no se trae la bandera hasta
    // aquí, pulsar «reintentar» dejaba la misma petición dos veces seguidas con
    // una sola respuesta debajo. Y con las imágenes pasa más que con nada: el
    // modelo se satura y contesta «vuelve a intentarlo más tarde».
    //
    // Los adjuntos van en el mensaje: son parte de lo que se pidió y se ven en
    // su miniatura, igual que en un encargo normal.
    if (reintento) {
      _quitaLaMarcaDeFallo();
    } else {
      _say(ChatAuthor.user, loQueSeVe, attachments: referencias);
      _sealLast();
    }

    // Con la cuenta de la carpeta donde se está trabajando: la llave de
    // imágenes es por cuenta, así que pedir un dibujo desde una carpeta del
    // trabajo no puede gastar del saldo personal.
    final carpeta = _folder;
    final salio = await ref.read(generarUnaImagenProvider)((
      descripcion: descripcion,
      perfil: carpeta == null ? null : _cuentaDe(carpeta),
      seguirDe: siguiendo ? _laUltimaImagen : null,
      referencias: referencias,
      // Con la identidad visual de la carpeta, si tiene: la del repositorio
      // activo primero, que es más concreta.
      dondes: carpeta == null ? const [] : _dondeEstaLaIdentidad(carpeta),
    ));
    // La generación tarda, y en ese rato la pestaña se puede haber cerrado.
    if (!_vive) return;

    // Se apunta antes de pintar nada: es lo que hace que el siguiente `/edita`
    // siga de ésta. Solo si salió — encadenar sobre una que falló no existe.
    if (salio case LaImagenSalio(:final id?)) _laUltimaImagen = id;

    // Los tres motivos que no son un fallo del modelo se arreglan de maneras
    // distintas —poner la llave, elegir carpeta, reintentar—, así que se dicen
    // por separado.
    final texto = switch (salio) {
      LaImagenSalio(:final ruta) => strings.imageDone(ruta.split('/').last),
      FaltaLaLlaveDeImagenes() => strings.imageNeedsKey,
      FaltaLaCarpetaDeDocumentos() => strings.imageNeedsFolder,
      NoSePudoDibujar(:final motivo) => strings.imageFailed(motivo),
    };

    state = state.copyWith(
      orbState: NexusOrbState.sleep,
      isStreaming: false,
      activity: [for (final paso in state.activity) paso.asDone()],
      // Lo que falló se marca en tu mensaje, igual que un encargo caído: el
      // botón de reintentar vale aquí exactamente igual — y con más motivo,
      // porque volver a escribir la descripción es lo caro.
    );
    _say(ChatAuthor.nexus, texto);
    _sealLast();
    if (salio case LaImagenSalio(:final ruta)) {
      _sellarEnElMensaje(documento: ruta);
    } else {
      _marcaElFallo();
    }

    // 🔴 Se archiva, pero **no se llama a `_afterErrand`**: ahí dentro está el
    // diff de la tarea, y esto no tocó el repositorio. Con la marca de git de un
    // encargo anterior todavía en memoria, enseñaría los cambios de aquél como
    // si los hubiera hecho el dibujo.
    unawaited(_enFila(_archive));
  }

  /// Vuelve a mandar un encargo que no llegó a hacerse.
  ///
  /// Pedido mirándolo: cuando algo falla, la única salida era **copiar el
  /// mensaje y pegarlo otra vez**. La petición ya está escrita ahí; volver a
  /// teclearla es trabajo que la app puede ahorrarse.
  ///
  /// Se reconstruye desde lo que se ve más los adjuntos, y no desde el texto
  /// que salió hacia Claude —que llevaba las rutas pegadas detrás y no se
  /// guarda—: `submit` lo vuelve a componer igual que la primera vez, así que
  /// el reintento manda exactamente lo mismo.
  Future<void> reintentar(ChatMessage fallido) =>
      submit(fallido.text, attachments: fallido.attachments, reintento: true);

  /// La marca se quita de **todos**, no solo del que se reintenta.
  ///
  /// Solo puede haber un encargo en marcha, así que un intento nuevo deja sin
  /// sentido cualquier «esto se quedó a medias» anterior. Quitarla de uno solo
  /// dejaría botones de reintentar por la conversación que ya no reintentan
  /// nada.
  void _quitaLaMarcaDeFallo() {
    if (!state.messages.any((mensaje) => mensaje.fallo)) return;
    state = state.copyWith(
      messages: [
        for (final mensaje in state.messages)
          mensaje.fallo ? mensaje.copyWith(fallo: false) : mensaje,
      ],
    );
  }

  /// Lo que se pidió y no se hizo, marcado en su propio mensaje.
  ///
  /// El tuyo y no el suyo: un fallo no deja respuesta que marcar, y lo que se
  /// reintenta es la petición. Se busca el último tuyo porque un fallo puede
  /// llegar con texto a medias ya escrito debajo, y entonces el último mensaje
  /// de la lista es de Nexus.
  /// Cierra los pasos que se quedaron a medias.
  ///
  /// 🔴 **Un paso solo se cierra cuando llega el resultado de su herramienta**,
  /// y un turno que se corta no trae ninguno: los que estaban en curso se
  /// quedan diciendo «corriendo» para siempre. Es lo que se ve en pantalla
  /// cuando ya no hay nada que correr — reportado así, dos pasos girando sobre
  /// un proceso muerto hacía media hora.
  ///
  /// Se marcan terminados y no se borran: lo que se hizo, se hizo, y esconderlo
  /// sería peor que enseñarlo sin su resultado.
  void _cerrarLosPasosAbiertos() {
    if (!state.activity.any((paso) => !paso.done)) return;
    state = state.copyWith(
      activity: [
        for (final paso in state.activity)
          if (paso.done) paso else paso.asDone(),
      ],
    );
  }

  /// La red de seguridad: si el flujo se cerró y el orbe sigue trabajando, es
  /// que ninguna de las tres salidas lo recogió.
  ///
  /// **No tapa el fallo, lo cuenta.** Un turno que se pierde en silencio deja
  /// la conversación muda y sin rastro que mirar —tres cuelgues distintos se
  /// diagnosticaron a mano por esto—; dicho, al menos se sabe qué pasó y que no
  /// hay nada esperando.
  ///
  /// La voz y la compresión tienen su propio ciclo y no pasan por aquí: si una
  /// de las dos está viva, el orbe trabaja con razón.
  ///
  /// 🔴 **Y «hablando» también se queda pegado.** Esto solo miraba
  /// «trabajando», y el orbe pasa a hablando en cuanto llega la primera
  /// palabra de la respuesta: un turno que se corta **después** de empezar a
  /// contestar —que es lo normal, porque contestar es lo que más dura— caía
  /// justo en el estado que la red no recogía. Reportado tal cual: «en la
  /// conversación de front-mobile-b2c se quedó pegado el orbe en hablando».
  ///
  /// Comprobado en la sesión del CLI de ese turno: la última línea es el
  /// resultado de una herramienta a las 12:50:42, sin respuesta detrás, y el
  /// registro de la app dice que a las 12:50:48 rematamos el proceso. O sea que
  /// el turno se fue mientras contestaba, que es el caso de arriba.
  void _elOrbeNoSeQuedaTrabajando() {
    const trabajando = {NexusOrbState.think, NexusOrbState.speak};
    if (!trabajando.contains(state.orbState)) return;
    if (state.voiceActive || _compacting) return;
    state = state.copyWith(orbState: NexusOrbState.sleep, isStreaming: false);
    _say(ChatAuthor.nexus, ref.read(stringsProvider).elTurnoSeQuedoSinDueno);
    _sealLast();
  }

  /// Lo que costó el turno, pegado a la respuesta que lo contestó.
  ///
  /// Al último mensaje de Nexus y no al estado de la pantalla: el medidor de
  /// arriba enseña **lo último**, así que al pedir la segunda cosa dejaba de
  /// saberse qué había costado la primera. Colgado del mensaje, cada turno
  /// conserva lo suyo aunque subas por la conversación.
  void _apuntarLoQueCosto(ClaudeTurnCompleted evento) {
    final coste = LoQueCostoElTurno(
      tokens: evento.turnTokens,
      duracion: evento.durationMs == null
          ? null
          : Duration(milliseconds: evento.durationMs!),
    );
    if (!coste.hayAlgoQueDecir) return;

    final mensajes = [...state.messages];
    final donde = mensajes.lastIndexWhere(
      (mensaje) => mensaje.author == ChatAuthor.nexus,
    );
    if (donde == -1) return;
    mensajes[donde] = mensajes[donde].copyWith(loQueCosto: coste);
    state = state.copyWith(messages: mensajes);
  }

  /// 🔴 **La marca va en el que falló, no en el último que escribiste.**
  ///
  /// Esto cogía el último mensaje del usuario, y escribir mientras Claude
  /// trabaja pone uno detrás **sin haberse lanzado todavía**: si el encargo en
  /// vuelo fallaba, la marca roja y el botón de reintentar aparecían sobre la
  /// frase que aún esperaba turno. Y reintentar volvía a mandar **esa**, no la
  /// que había fallado. Salió midiendo el reintento encolado, en este mismo
  /// escenario.
  ///
  /// Los que esperan son los del final, tantos como encargos pintados haya en
  /// la cola. El que falló es el primero por encima de ellos.
  void _marcaElFallo() {
    final mensajes = [...state.messages];
    var enEspera = _enCola.where((encargo) => encargo.pintado).length;
    var donde = -1;
    for (var i = mensajes.length - 1; i >= 0; i--) {
      if (mensajes[i].author != ChatAuthor.user) continue;
      if (enEspera > 0) {
        enEspera--;
        continue;
      }
      donde = i;
      break;
    }
    if (donde == -1) return;
    mensajes[donde] = mensajes[donde].copyWith(fallo: true);
    state = state.copyWith(messages: mensajes);
  }

  /// Esperando turno: la otra conversación sobre esta misma carpeta sigue
  /// trabajando. Se pinta como un paso más porque lo es —el encargo ya está
  /// aceptado— y porque esperar sin decirlo se ve igual que un cuelgue.
  /// 🔴 **Quien tiene el turno puede ser esta misma conversación.** El aviso
  /// decía «esperando a la otra conversación» siempre, y con una sola abierta
  /// eso no se lee como una espera: se lee como un cuelgue. Se reportó como
  /// tal, dos veces.
  ///
  /// Pasa porque comprimir es **un turno entero de Claude sobre esta carpeta**,
  /// así que la compresión toma el turno de la cola como cualquier encargo. Lo
  /// que se midió en la máquina: `flow init` contestó, el contexto pasó del
  /// 85 %, salió la compresión, y el mensaje siguiente del usuario se puso a
  /// esperar detrás de ella — con tres procesos vivos en la carpeta, uno de
  /// ellos el `/compact`.
  ///
  /// La espera es correcta y no se toca: dos turnos a la vez sobre la misma
  /// sesión pierden uno, que es justo por lo que existe la cola. Lo que estaba
  /// mal era a quién se culpaba.
  ///
  /// `_compacting` es la condición exacta y ya estaba aquí: es de **esta**
  /// conversación. Si el turno lo tiene otra —trabajando o comprimiéndose—, el
  /// mensaje de siempre sigue siendo verdad.
  /// El estado que deja un evento, que **ya no se decide aquí**.
  ///
  /// Ver [conElEvento]: el mapeo de evento a estado salió a una función pura,
  /// que es lo que el PR #306 dejó anotado como paso siguiente y lo que ya hace
  /// `aplicaEvento` en la feature de correr. Lo que queda en el controlador es
  /// la coreografía —avisar, archivar, recordar el modelo—, que es lo que sí
  /// necesita el resto de la app.
  void _aplicar(ClaudeEvent evento) {
    // Cualquier cosa que llegue cuenta como que no está callado: un paso, una
    // palabra, el arranque de la sesión. Ver [_contarElSilencio].
    _contarElSilencio();
    state = conElEvento(
      state,
      evento,
      espera: () {
        final strings = ref.read(stringsProvider);
        return (
          laPropia: strings.waitingForOwnCompaction,
          loAnterior: strings.waitingForOwnErrand,
        );
      },
      // `_compacting` es la condición exacta: es de **esta** conversación. Si el
      // turno lo tiene otra —trabajando o comprimiéndose—, el mensaje de
      // siempre sigue siendo verdad.
      comprimiendose: _compacting,
      respondeA: _respondiendoA,
      esElParte: _elParteEnCurso,
    );
  }

  /// Contestar a una propuesta de repetir algo.
  ///
  /// 🔴 **Las dos salidas hacen algo, y ninguna es «cancelar».** Quien escribió
  /// la frase quería que se hiciera; lo único que estaba en duda era si además
  /// se repite. Así que «solo ahora» no tira el encargo: lo manda a Claude como
  /// cualquier otro. Un botón que descarta el trabajo obligaría a reescribir la
  /// frase entera por haber contestado que no a una pregunta que no se hizo.
  Future<void> responderPropuesta(
    String id,
    DecisionDeProgramar decision,
  ) async {
    final mensajes = [...state.messages];
    final donde = mensajes.lastIndexWhere(
      (mensaje) => mensaje.propuesta?.encargo.id == id,
    );
    if (donde == -1) return;
    final propuesta = mensajes[donde].propuesta!;

    // Se marca antes de hacer nada: contestar tiene que quitar los botones en
    // el acto, o se pulsa dos veces mientras arranca el encargo.
    mensajes[donde] = mensajes[donde].copyWith(decidido: decision);
    state = state.copyWith(messages: mensajes);

    switch (decision) {
      case DecisionDeProgramar.programada:
        // 🔴 **Nace ahora, aunque la propuesta sea de ayer.** Una propuesta
        // sobrevive al cierre de la app —se guarda con la conversación— y
        // guardarla con su `creado` original haría que naciera anunciando que
        // se perdió la cita de esta mañana, cuando todavía no existía. Ver
        // `LoQueTocaLanzar`.
        await ref
            .read(lasCitasProvider.notifier)
            .guardar(
              propuesta.encargo.copyWith(creado: ref.read(relojProvider)()),
            );
      case DecisionDeProgramar.soloAhora:
        // La tarea sola no vuelve a parecer una programación —`LoQueSePideProgramar`
        // exige el ritmo **y** la hora, y aquí ya no queda ninguno de los dos—,
        // así que esto no se puede morder la cola.
        await submit(propuesta.encargo.tarea, yaEstaDicho: true);
    }
  }

  /// Dónde está la bóveda de esta conversación, si hay una que no sea Notion.
  ({String raiz, String? cuenta, String proyecto})? _laBoveda() {
    final carpeta = _folder;
    final archivo = ref.read(archiveControllerProvider);
    final raiz = archivo.folderPath;
    if (carpeta == null ||
        !archivo.isReady ||
        archivo.destination == ArchiveDestination.notion ||
        raiz == null) {
      return null;
    }
    return (
      raiz: raiz,
      cuenta: _profileName(carpeta),
      proyecto: ConversationSummary.projectNameOf(carpeta),
    );
  }

  /// Lo que el resumen de la compresión propone apuntar en la memoria del
  /// proyecto, preguntado en la conversación. Sin bóveda no se propone nada:
  /// no habría dónde apuntarlo. Ver [LoQueSeProponeApuntar].
  Future<void> _proponerLaMemoria(String sesion) async {
    final boveda = _laBoveda();
    final carpeta = _folder;
    if (boveda == null || carpeta == null) return;
    try {
      final configDir =
          ref
              .read(workspaceControllerProvider)
              .folders
              .where((item) => item.path == carpeta)
              .firstOrNull
              ?.claudeProfile ??
          '${Platform.environment['HOME']}/.claude';
      final resumen = await ref
          .read(elResumenDeLaCompresionProvider)
          .leer(configDir: configDir, sesion: sesion);
      if (resumen == null || !_vive) return;
      final nota = await ref
          .read(laMemoriaDelProyectoProvider)
          .laDelProyecto(
            raiz: boveda.raiz,
            cuenta: boveda.cuenta,
            proyecto: boveda.proyecto,
          );
      final lineas = LoQueSeProponeApuntar.sinLasQueYaEstan(
        LoQueSeProponeApuntar.delResumen(resumen),
        nota,
      );
      if (lineas.isEmpty || !_vive) return;
      _say(ChatAuthor.nexus, '', propuestaDeMemoria: lineas);
      _sealLast();
    } on Object catch (error) {
      // Proponer es un extra: si el archivo de la sesión no se puede leer, la
      // compresión ya está hecha y se sigue sin propuesta.
      debugPrint('memoria · no se pudo proponer: $error');
    }
  }

  /// Contestar a lo que se propuso apuntar: con «apuntar», las líneas van a la
  /// nota de memoria del proyecto; con «ahora no», no pasa nada más.
  Future<void> responderPropuestaDeMemoria(
    List<String> lineas,
    bool apuntar,
  ) async {
    final mensajes = [...state.messages];
    final donde = mensajes.lastIndexWhere(
      (mensaje) =>
          mensaje.memoriaDecidida == null &&
          listEquals(mensaje.propuestaDeMemoria, lineas),
    );
    if (donde == -1) return;
    // Se marca antes: contestar quita los botones en el acto.
    mensajes[donde] = mensajes[donde].copyWith(memoriaDecidida: apuntar);
    state = state.copyWith(messages: mensajes);
    if (!apuntar) return;
    final boveda = _laBoveda();
    if (boveda == null) return;
    await ref
        .read(laMemoriaDelProyectoProvider)
        .apuntar(
          raiz: boveda.raiz,
          cuenta: boveda.cuenta,
          proyecto: boveda.proyecto,
          lineas: lineas,
        );
  }

  /// Le llegó el turno: se cierra la espera y se apunta con qué modelo corrió.
  void _alArrancarLaSesion(ClaudeSessionStarted evento) {
    _aplicar(evento);
    _recordarElModelo(evento.model);
  }

  /// Con qué modelo corrió, apuntado para después.
  ///
  /// Es lo único de este evento que no es estado de la pantalla: **es lo único
  /// que permite enseñar el modelo de un perfil que no fija ninguno** en su
  /// configuración.
  void _recordarElModelo(String model) {
    if (model.isEmpty) return;
    final folder = _folder;
    if (folder == null) return;
    final paired = ref
        .read(workspaceControllerProvider)
        .folders
        .where((item) => item.path == folder)
        .firstOrNull;
    unawaited(
      ref
          .read(seenModelsProvider.notifier)
          .remember(paired?.claudeProfile, model),
    );
  }

  /// Un paso que empieza, venga de Claude o de la voz. Ver [conElEvento].
  void _onClaudeToolUsed(ClaudeToolUsed event) => _aplicar(event);

  /// Y uno que acaba. Lo llama también la voz, y la compresión para cerrar el
  /// suyo, así que sigue recibiendo el identificador y no el evento.
  void _onClaudeToolFinished(String id, [String? output]) =>
      _aplicar(ClaudeToolFinished(id, output: output));

  /// El texto que llega a trozos. Lo único que no es estado es **el búfer**, que
  /// es lo que se archiva al final del turno.
  void _onTextDelta(StringBuffer buffer, ClaudeTextDelta event) {
    buffer.write(event.text);
    _aplicar(event);
    _siLoDisparoUnAviso();
  }

  /// Lo que devuelve el orbe a «trabajando» si la respuesta se queda callada.
  ///
  /// Ver [ElOrbeCuandoCalla]: hablando es mientras salen palabras, y entre dos
  /// trozos Claude puede callarse minutos. Se rearma con cada trozo, así que
  /// mientras escriba no salta.
  Timer? _elSilencio;

  void _contarElSilencio() {
    _elSilencio?.cancel();
    // Volvió a decir algo: ya no está callado.
    if (state.pensandoDesde != null) {
      state = state.copyWith(pensandoDesde: null);
    }
    _elSilencio = Timer(ElOrbeCuandoCalla.sinPalabras, () {
      if (!_vive || !state.isStreaming) return;
      final ahora = ElOrbeCuandoCalla.loQueToca(
        state.orbState,
        enVuelo: state.isStreaming,
      );
      // Los dos a la vez o ninguno: el rótulo del orbe y el contador de la
      // conversación son el mismo estado contado dos veces, y verlos decir
      // cosas distintas es peor que no verlos. Trabajando callado no es
      // pensando: ahí hay un paso corriendo y la columna lo enseña.
      if (ahora == state.orbState) return;
      state = state.copyWith(
        orbState: ahora,
        // Desde cuándo lleva callado, que es lo que la conversación enseña
        // corriendo. Se cuenta desde lo último que dijo, no desde ahora: es el
        // rato que llevas mirando una respuesta que no avanza.
        pensandoDesde: ref
            .read(relojProvider)()
            .subtract(ElOrbeCuandoCalla.sinPalabras),
      );
    });
  }

  /// Lo que Claude dejó corriendo aparte, para que se vea mientras corre.
  ///
  /// Ver [LasTareasDeFondo]: va a un sitio propio y no al estado de la
  /// conversación porque **sobrevive al turno**, que es lo que la hace de
  /// fondo.
  void _laTareaDeFondo(ClaudeTareaDeFondo evento) {
    final tareas = ref.read(lasTareasDeFondoProvider.notifier);
    if (evento.acabo) {
      tareas.acabo(conversationId, evento.id);
      return;
    }
    tareas.anda(
      TareaDeFondo(
        id: evento.id,
        conversacion: conversationId,
        que: evento.que,
      ),
    );
  }

  /// Un trabajo de fondo terminó: lo que se diga a partir de ahora lo dice él.
  var _loSiguienteLoDiceUnAviso = false;

  void _onAvisoDeFondo() => _loSiguienteLoDiceUnAviso = true;

  /// Marca el mensaje que nació de ese aviso.
  ///
  /// Se hace aquí y no al crear el mensaje porque quien lo crea es el reductor
  /// puro, que no sabe de dónde vino el turno — y ensanchar su firma por esto
  /// obligaría a pasarlo por los seis sitios que lo llaman.
  void _siLoDisparoUnAviso() {
    if (!_loSiguienteLoDiceUnAviso) return;
    _loSiguienteLoDiceUnAviso = false;
    final mensajes = [...state.messages];
    final donde = mensajes.lastIndexWhere(
      (mensaje) => mensaje.author == ChatAuthor.nexus,
    );
    if (donde == -1) return;
    mensajes[donde] = mensajes[donde].copyWith(porUnAvisoDeFondo: true);
    state = state.copyWith(messages: mensajes);
  }

  /// Lo que se ve de esta carpeta nada más abrirla, si hay algo que ver.
  ///
  /// 🔴 **Va al aviso flotante y no al chat.** Una opinión no es un turno: si
  /// se dijera como mensaje quedaría archivada con la conversación, se mezclaría
  /// con lo que le pediste a Claude y al releer el historial mañana parecería
  /// que alguien dijo eso en medio de una tarea. En la franja se lee al llegar
  /// y se va con el primer encargo, que es exactamente lo que dura una
  /// observación.
  ///
  /// Y **no interrumpe hablando**: los avisos de voz son para lo que termina
  /// —un hecho que pasó mientras no mirabas— y esto es lo contrario, algo que
  /// lleva ahí parado y que te vas a encontrar al llegar.
  Future<void> _loQueVeoDeEstaCarpeta() async {
    final folder = _folder;
    if (folder == null) return;
    final visto = await ref
        .read(loQueVeoDeLaCarpetaProvider)
        .deLaCarpeta(folder);
    if (visto == null || !_vive) return;
    // Sin pisar lo que ya hubiera: un aviso puesto —«continué donde quedé»— es
    // de esta conversación y esto es de la carpeta, así que el primero manda.
    if (state.notice != null) return;
    state = state.copyWith(notice: visto);
  }

  /// ¿Sigue existiendo esta conversación?
  ///
  /// 🔴 **Media docena de cosas del final de un encargo salen con `unawaited`**
  /// —la marca del repo, el diff, el archivado, mirar si salió un documento— y
  /// todas tocan `ref` o `state` **después de un `await`**. Si la pestaña se
  /// cierra mientras tanto, el proveedor ya no existe y eso lanza en vez de no
  /// hacer nada.
  ///
  /// Lo destapó el CI, no la máquina de nadie: en local el trabajo pendiente
  /// solía terminar antes de que se desmontara el proveedor y no se veía. Es la
  /// clase de fallo que solo asoma cuando la máquina va lenta — o cuando el
  /// usuario cierra la pestaña justo después de mandar algo, que es exactamente
  /// cuando esto ocurre de verdad.
  bool get _vive => ref.mounted;

  /// Qué dejó tocado el encargo —el repositorio y los documentos—, que ya no
  /// vive aquí. Ver [LoQueDejoElEncargo].
  LoQueDejoElEncargo get _loQueDejo =>
      ref.read(loQueDejoElEncargoProvider(conversationId));

  /// Qué dejó tocado, si tocó algo.
  Future<void> _readChanges() async {
    final folder = _workingDirectory;
    final cambios = await _loQueDejo.losCambios(folder);
    if (cambios == null || folder == null || !_vive) return;
    state = state.copyWith(changes: cambios);
    _sellarEnElMensaje(cambios: cambios);

    // **Y si hay una app corriendo de este proyecto, se recarga sola.**
    //
    // Aquí y no al guardar cada archivo: quien guarda es Claude, veinte
    // ediciones en un encargo, y una recarga por escritura sería un bucle de
    // recompilaciones sobre código a medio escribir. Al terminar el encargo el
    // cambio está completo, que es cuando tiene sentido mirarlo.
    //
    // Se aprovecha el diff que este método ya calculaba para el resumen: pedirlo
    // otra vez sería un `git diff` más por el mismo dato.
    if (!ref.read(autoRecargaProvider)) return;
    await ref
        .read(corridasProvider.notifier)
        .alTerminarUnEncargo(
          proyecto: folder,
          rutas: [
            ...QueHacerConElCambio.rutasDelDiff(cambios.diff),
            ...cambios.newFiles,
          ],
          diff: cambios.diff,
        );
  }

  /// Donde trabaja Claude: el repo elegido dentro de la carpeta, o la carpeta.
  String? get _workingDirectory {
    final folder = _folder;
    if (folder == null) return null;
    return ref
            .read(workspaceControllerProvider)
            .folders
            .where((item) => item.path == folder)
            .firstOrNull
            ?.workingDirectory ??
        folder;
  }

  void _onTurnCompleted(ClaudeTurnCompleted event) {
    _aplicar(event);
    _apuntarLoQueCosto(event);
    // Con el medidor ya actualizado: es de aquí de donde sale el número que le
    // faltaba al aviso de la compresión anterior.
    _completarLaCompresion();
    _afterErrand();
  }

  /// Si el encargo en curso es el parte del día.
  ///
  /// **Se pone al empezar y se lee al crear el mensaje**, no minutos después al
  /// sellarlo. La primera versión lo consumía en `_afterErrand` —a un turno
  /// entero de distancia— y el botón no aparecía: entre medias cabe cualquier
  /// cosa que reconstruya el estado, y una marca que depende de sobrevivir a
  /// eso no es una marca. Naciendo marcado, el botón está desde la primera
  /// palabra de la respuesta.
  bool _elParteEnCurso = false;

  /// Pide el parte del último día con trabajo.
  ///
  /// **Lo redacta Claude**: aquí solo se junta el material —qué conversaciones
  /// hubo ese día, en qué carpetas y con cuántos turnos— y se le pone delante.
  /// Devuelve `false` si no hay ningún día anterior que contar, que es distinto
  /// de fallar: se dice y no se le pide un parte de la nada.
  Future<bool> pedirElParte({String? loQueSeVe}) async {
    final instruccion = await laInstruccionDelParte(ref);
    if (instruccion == null) return false;

    // Sin escritura: un parte se escribe leyendo, y esto lo puede pedir alguien
    // que no tiene por qué darle permiso de escribir para contar lo que hizo.
    await submit(
      instruccion,
      allowWrites: false,
      esElParte: true,
      loQueSeVe: loQueSeVe,
    );
    return true;
  }

  /// Deja en la conversación un parte que se pidió **hablando**.
  ///
  /// Hace falta un camino aparte porque hablando el encargo no pasa por
  /// [submit]: lo lleva la conversación de voz, y lo que Claude devuelve
  /// alimenta la narración, no el chat. Sin esto el parte se oiría y no
  /// quedaría en ninguna parte — ni el texto, ni el botón para mandarlo.
  ///
  /// Se sella lo anterior y lo siguiente: entre medias llega la narración del
  /// modelo de voz, que es otro turno y no puede acabar pegada al parte.
  void dejarElParte(String parte) {
    _sealLast();
    _elParteEnCurso = true;
    _say(ChatAuthor.nexus, parte);
    _sealLast();
    _elParteEnCurso = false;
  }

  /// Deja en el último mensaje de Nexus lo que este encargo produjo.
  ///
  /// **En el mensaje y no solo en la pantalla**, que es donde vivía: el estado
  /// guarda uno y lo pisa el siguiente, así que al subir por la conversación el
  /// segundo encargo borraba de la vista lo que había hecho el primero. Cada
  /// turno se queda con lo suyo.
  void _sellarEnElMensaje({
    GitChanges? cambios,
    String? documento,
    List<ActivityItem>? actividad,
  }) {
    final conLoQueDejo = LosMensajes.conLoQueDejo(
      state.messages,
      cambios: cambios,
      documento: documento,
      actividad: actividad,
    );
    // Lo mismo que en [_sealLast]: sin ningún mensaje de Nexus no hay dónde
    // colgarlo, y escribir el estado igual solo cuesta un repintado.
    if (identical(conLoQueDejo, state.messages)) return;
    state = state.copyWith(messages: conLoQueDejo);
  }

  /// El documento que salió de este encargo, si salió alguno.
  ///
  /// El más reciente de los que no estaban antes. Si un encargo produjo dos, se
  /// ofrece el último: son las notas de la misma tarea y el botón lleva a la
  /// carpeta igual, con el resto al lado.
  Future<void> _mirarSiHayDocumento() async {
    // 🔴 **Con lo que hizo este turno delante.** Ver [LoQueDejoElEncargo]: el
    // cajón de documentos es uno solo para todas las conversaciones, así que
    // restar fotos dice que apareció algo pero no de quién es — y lo que otra
    // conversación escribiera mientras esta terminaba se colgaba aquí.
    final documento = await _loQueDejo.elDocumentoNuevo(
      loQueHizoElTurno: [
        for (final paso in state.activity) ...[?paso.detail, ?paso.output],
      ],
    );
    if (documento == null || !_vive) return;
    _sellarEnElMensaje(documento: documento);
  }

  /// Lo que hay que hacer cuando un encargo termina, **venga de donde venga**.
  ///
  /// Vivía dentro de [_onTurnCompleted], que solo corre escribiendo: hablando,
  /// los turnos de Claude los consume el caso de uso de voz y no llegan aquí.
  /// El resultado era que una conversación entera por voz no releía la rama, no
  /// miraba los cambios y —lo peor— **no se guardaba en el historial**, porque
  /// `_archive` colgaba de aquí y de ningún otro sitio.
  void _afterErrand() {
    // **Los pasos se cuelgan del mensaje antes que nada**, y por eso van
    // síncronos: `_archive()` sale unas líneas más abajo, y si el sellado
    // esperara a un `await` el registro se guardaría sin ellos y solo los
    // recogería el turno siguiente. Es el mismo cuidado que ya pedían los
    // cambios, con el agravante de que la actividad se borra al empezar el
    // encargo que viene — lo que no quede sellado aquí no existe después.
    if (state.activity.isNotEmpty) {
      _sellarEnElMensaje(actividad: state.activity);
    }
    // La rama puede haber cambiado durante el encargo —se lo pediste tú, o
    // Claude hizo checkout—, así que se relee en vez de dejar la de antes.
    //
    // 🔴 **Con `_workingDirectory` y no con la carpeta emparejada**, que es lo
    // que había y no coincidía. El chip lee la rama de donde Claude trabaja de
    // verdad, y con una raíz de varios repos eso es el repo elegido, no la
    // raíz: se invalidaba una clave de la familia que nadie estaba mirando, así
    // que en ese caso el fin del encargo no refrescaba nada. Ya no se nota,
    // porque el vigía del `HEAD` cubre el mismo hueco desde el otro lado, pero
    // dejar las dos claves en desacuerdo es una trampa para quien lo lea luego.
    if (_workingDirectory case final donde?) {
      ref.invalidate(gitInfoProvider(donde));
    }
    _elParteEnCurso = false;
    _elEncargoTermino();
    unawaited(_enFila(_sellarYGuardar));
    unawaited(_avisar(ref.read(stringsProvider).errandDone));
  }

  /// El listado de servidores MCP de **la cuenta de esta carpeta**.
  ///
  /// La cuenta importa: los servidores se configuran por cuenta, así que
  /// enseñar los de otra sería contestar sobre una máquina distinta. Sin perfil
  /// elegido, la de siempre.
  Future<void> _contarLosMcp() async {
    final s = ref.read(stringsProvider);
    final configDir = _perfilDeLaCarpeta() ?? ClaudeProfile.elDeSiempre();
    final delArchivo = await ref.read(mcpDataSourceProvider).list(configDir);
    final recordado = await ref
        .read(elRecuerdoDeLosMcpProvider)
        .leer(configDir);
    if (!_vive) return;

    final lista = LaListaDeMcp.junta(
      delArchivo: delArchivo,
      recordados: recordado?.servidores ?? const [],
    );
    final hayQuePreguntar = LaListaDeMcp.hayQuePreguntar(recordado?.cuando);
    if (hayQuePreguntar) {
      // Por detrás y sin esperarlo: lo que devuelva se recuerda, así que el
      // siguiente `/mcp` sale con el estado nuevo.
      ref.invalidate(mcpHealthProvider(configDir));
      unawaited(
        ref
            .read(mcpHealthProvider(configDir).future)
            .catchError((Object _) => null),
      );
    }

    final cuantos = LaListaDeMcp.deLaCuenta(lista);
    _decir(
      LaListaDeMcp.comoSeCuenta(
        lista: lista,
        titulo: lista.isEmpty
            ? s.mcpNingunoEnElChat
            : s.mcpEnElChat(
                lista.length,
                ClaudeProfile.nameFromPath(configDir) ?? s.cuentaGeneral,
              ),
        comoEsta: (estado) => switch (estado) {
          McpStatus.connected => s.mcpConectado,
          McpStatus.needsAuth => s.mcpPideEntrar,
          McpStatus.failed => s.mcpNoResponde,
          McpStatus.unknown => s.mcpSinComprobar,
        },
        deLaCuentaDicho: cuantos > 0 ? s.mcpDeLaCuenta(cuantos) : null,
        elEstado: recordado == null
            ? (hayQuePreguntar ? s.mcpPreguntandoDeNuevo : null)
            : [
                s.mcpEstadoDe(_laHora(recordado.cuando)),
                if (hayQuePreguntar) s.mcpPreguntandoDeNuevo,
              ].join(' '),
      ),
    );
  }

  static String _laHora(DateTime cuando) {
    String dos(int valor) => valor.toString().padLeft(2, '0');
    return '${dos(cuando.hour)}:${dos(cuando.minute)}';
  }

  /// Cuelga del mensaje lo que aún falta y **entonces** lo escribe.
  ///
  /// 🔴 **Los cambios y el documento iban sueltos con `unawaited` junto al
  /// archivado, y eso era una carrera que el archivado ganaba.** Los dos
  /// cuelgan algo del último mensaje después de un `await`, así que
  /// `_archive()` serializaba `state.messages` cuando ese algo todavía no
  /// estaba. En pantalla el chip sí aparecía —el estado se actualiza igual—,
  /// pero el registro se guardaba sin él y al reabrir la app el enlace no
  /// volvía.
  ///
  /// Medido en un registro real de `directory_ipuc`: el mensaje tenía
  /// `pasos: 84` y `documento: null`. Los pasos estaban porque su sellado es
  /// **síncrono** —el comentario de arriba lo pide por este mismo motivo— y
  /// estos dos no lo son. El documento seguía en el disco: lo que se perdió
  /// fue el enlace, que es la peor forma de perderlo, porque parece que el
  /// archivo tampoco está.
  /// La fila la lleva quien escribe. Ver [ElArchivoDeLaConversacion.enFila].
  Future<void> _enFila(Future<void> Function() tarea) =>
      ref.read(elArchivoDeLaConversacionProvider(conversationId)).enFila(tarea);

  Future<void> _sellarYGuardar() async {
    await _readChanges();
    await _mirarSiHayDocumento();
    if (!_vive) return;
    await _archive();

    // **Comprimir va después de archivar, no antes.** `/compact` es un turno
    // entero de Claude —un minuto largo— y dejar el registro esperándolo
    // arriesga perder la conversación completa si la app se cierra en medio.
    // Perder el aviso es molesto; perder lo hablado, inaceptable.
    await _compactIfNeeded();
    if (!_vive) return;

    // Y por eso se reescribe: el aviso de la compresión nace **después** del
    // archivado, así que sin esta segunda pasada nunca llegaba al registro —el
    // otro síntoma del mismo informe—. Solo el historial local, que es
    // idempotente y barato: el destino externo sale de la máquina y no se
    // escribe dos veces por el mismo turno.
    await _archive(soloLocal: true);
  }

  /// El encargo terminó: se suelta la suscripción y sale el siguiente de la
  /// cola, si lo hay.
  ///
  /// 🔴 **Soltar la suscripción vivía dentro del `if` de la cola, y ahí estaba
  /// el callejón.** La guarda de `submit` pregunta si hay una suscripción para
  /// saber si hay algo corriendo; terminar un encargo **con la cola vacía** la
  /// dejaba puesta para siempre. A partir de ese momento la guarda contestaba
  /// «hay algo corriendo» sobre un encargo terminado hacía rato, y todo lo que
  /// escribieras se encolaba — en una cola que solo vacía el final de un
  /// encargo, que ya no iba a volver a ocurrir.
  ///
  /// Se vio así: se pidió «flow init», contestó, y a partir de ahí ni una
  /// respuesta más. Dos mensajes escritos, el orbe dormido, y en el registro ni
  /// una línea de que se hubiera lanzado nada — porque no se lanzó.
  ///
  /// Existe como función y no como una línea suelta porque hay **tres** finales
  /// de encargo y solo uno la tenía: el turno que termina bien, el que falla, y
  /// el dibujo que cancela lo anterior. Los tres dejaban el mismo callejón.
  ///
  /// Uno cada vez y por orden: soltarlos todos de golpe volvería a ser el fallo
  /// de antes con otra cara, porque cada uno cancelaría al anterior.
  void _elEncargoTermino() {
    _subscription = null;
    // El turno ya no está en vuelo: el orbe lo resuelve su propio final.
    _elSilencio?.cancel();
    _elSilencio = null;
    if (state.pensandoDesde != null) {
      state = state.copyWith(pensandoDesde: null);
    }
    if (_enCola.isEmpty) return;
    final siguiente = _enCola.removeAt(0);
    state = state.copyWith(enCola: _enCola.length);
    unawaited(
      submit(
        siguiente.instruction,
        attachments: siguiente.attachments,
        allowWrites: siguiente.allowWrites,
        esElParte: siguiente.esElParte,
        loQueSeVe: siguiente.loQueSeVe,
        yaEstaDicho: true,
      ),
    );
  }

  /// El aviso de que ya está, con **el nombre de la carpeta y nada más**.
  ///
  /// No va ni un trozo de la respuesta: lo que se escribe en un aviso acaba en la
  /// base de datos de notificaciones del sistema, y meter ahí lo que Claude leyó
  /// de tu repo sería sacarlo de la app por una puerta que nadie ha mirado. Es la
  /// misma idea que i5, aplicada a otro sitio.
  /// 🔴 **Y desde ahora se dice en voz alta cuando merece la pena.** Era una
  /// notificación muda, y una notificación muda no te saca de donde estés: el
  /// caso para el que existe este aviso es precisamente que te fuiste a otra
  /// cosa. Quien decide si se dice o se calla es [ElQueHablaPrimero], y solo
  /// habla si **no** estás mirando la pantalla — lo que ya ves no hace falta
  /// que nadie te lo lea.
  ///
  /// El aviso escrito sale igual, se diga o no: hablar es un extra, no un
  /// sustituto.
  Future<void> _avisar(String texto) async {
    final folder = _folder;
    final carpeta = folder == null ? 'Nexus' : folder.split('/').last;
    await ref
        .read(elQueHablaPrimeroProvider)
        .avisa(
          titulo: carpeta,
          // Hablando hace falta decir **dónde**: «el encargo terminó» desde la
          // otra habitación no dice cuál de las tres conversaciones era.
          frase: ref.read(stringsProvider).loQueSeDice(carpeta, texto),
          escrito: texto,
          llave: '$conversationId·$texto',
        );
  }

  /// Deja la conversación guardada donde el usuario haya dicho.
  ///
  /// Se escribe **al terminar cada turno**, no al cerrar: cerrar puede no
  /// ocurrir nunca —se cierra la app, se va la luz— y entonces lo hablado se
  /// perdería entero. Reescribir el archivo cada vez es barato y deja el mismo
  /// resultado, que es justo lo que se quiere de un archivo idempotente.
  /// Con [soloLocal] se reescribe **nada más que el historial de la app**.
  ///
  /// Para las segundas pasadas del mismo turno: el historial local es
  /// idempotente —reescribirlo deja el mismo archivo— y el destino externo no,
  /// porque sale de la máquina y cuesta red cada vez.
  /// Arma el registro y se lo da a quien escribe.
  ///
  /// 🔴 **Lo que se escribe y dónde ya no vive aquí**: eso es
  /// [ElArchivoDeLaConversacion], que además es **el único que escribe** y por
  /// eso puede garantizar la fila. Aquí se queda lo que sí es de esta
  /// conversación: qué mensajes hay ahora mismo y cómo se dice que algo falló.
  Future<void> _archive({bool soloLocal = false}) async {
    final folder = _folder;
    if (folder == null) return;

    final fallo = await ref
        .read(elArchivoDeLaConversacionProvider(conversationId))
        .guardar(
          ConversationRecord(
            id: _recordId,
            folderPath: folder,
            startedAt: _startedAt,
            messages: state.messages,
            // El perfil es el primer nivel del vault: `work/proyecto/…`. Sale
            // de la carpeta, que es donde se elige la cuenta.
            profileName: _profileName(folder),
            model: state.meter.model,
            contextTokens: state.meter.contextTokens,
            // El nombre de la pestaña, si se lo pusieron: guardar reescribe el
            // registro entero, y sin él cada turno le quitaba al historial el
            // nombre que se le dio desde el orbe o desde el teléfono.
            nombre: ref.read(conversationsProvider).byId(conversationId)?.name,
          ),
          soloLocal: soloLocal,
        );

    // 🔴 **El guardia va aquí abajo, que es donde faltaba.** Lo que queda
    // necesita `ref` y `state` —el nombre del destino, los textos— y esto corre
    // después de dos `await` que pueden tardar: si la conversación se cerró
    // mientras se archivaba, leer el proveedor lanza «Cannot use the Ref … after
    // it has been disposed», y lanza desde dentro de un `unawaited`, así que no
    // lo atrapa nadie. Salió en CI, donde la carrera se pierde.
    //
    // Sin aviso no se pierde nada: si el proveedor está muerto no hay pantalla
    // donde ponerlo, y el historial local ya está escrito o ya se dijo por qué
    // no.
    if (!_vive || !fallo.algo) return;
    _reportArchiveFailure(
      local: fallo.local,
      destination: fallo.destino ? _destinationName() : null,
    );
  }

  /// El aviso, uno solo y con **dónde** se intentó guardar.
  ///
  /// «No se pudo archivar» a secas no sirve de nada: lo que hace falta saber es
  /// si la conversación está a salvo en el historial de la app o si se ha
  /// perdido del todo, porque una cosa se arregla luego y la otra no.
  void _reportArchiveFailure({required bool local, String? destination}) {
    if (!local && destination == null) return;

    final strings = ref.read(stringsProvider);
    state = state.copyWith(
      errorMessage: switch ((local, destination)) {
        (true, final destino?) => strings.archiveFailedBoth(destino),
        (true, _) => strings.archiveFailedLocal,
        // Solo el externo: el historial de la app lo tiene, y decirlo es la
        // mitad útil del aviso.
        (_, final destino?) => strings.archiveFailedExternal(destino),
        _ => null,
      },
    );
  }

  /// Cómo se llama el destino elegido, tal como se lee en Ajustes.
  String _destinationName() {
    final strings = ref.read(stringsProvider);
    return switch (ref.read(archiveControllerProvider).destination) {
      ArchiveDestination.folder => strings.archiveFolder,
      ArchiveDestination.obsidian => strings.archiveObsidian,
      ArchiveDestination.notion => strings.archiveNotion,
      ArchiveDestination.none => strings.archiveNone,
    };
  }

  /// `work`, `private`… tal como se llama la cuenta elegida para esta carpeta.
  /// La cuenta de Claude de esa carpeta, con la derivación canónica.
  ///
  /// 🔴 No se reusa [_profileName], que es la del vault y **no es la misma**:
  /// aquella devuelve `.claude` para la cuenta de siempre y ésta devuelve
  /// `null`, que es lo que espera el llavero. Con la otra, la llave se
  /// guardaría bajo un nombre y se buscaría bajo otro.
  String? _cuentaDe(String folder) => ClaudeProfile.nameFromPath(
    ref
        .read(workspaceControllerProvider)
        .folders
        .where((item) => item.path == folder)
        .firstOrNull
        ?.claudeProfile,
  );

  /// Dónde buscar `.nexus/identidad.md` para [folder]: el repositorio activo,
  /// si lo hay, y la carpeta.
  List<String> _dondeEstaLaIdentidad(String folder) {
    final emparejada = ref
        .read(workspaceControllerProvider)
        .folders
        .where((item) => item.path == folder)
        .firstOrNull;
    return {?emparejada?.activeRepo, folder}.toList();
  }

  String? _profileName(String folder) {
    final paired = ref
        .read(workspaceControllerProvider)
        .folders
        .where((item) => item.path == folder)
        .firstOrNull;
    // La misma regla que lee la memoria del proyecto: si se calcularan
    // distinto, las notas irían a una carpeta y la memoria se buscaría en otra.
    return LaCarpetaEnLaBoveda.deLaCuenta(paired?.claudeProfile);
  }

  /// Cuándo empezó, para fechar el archivo. Se fija al construir el
  /// controlador: la conversación existe desde que se abre, no desde que
  /// alguien dice algo.
  DateTime _startedAt = DateTime.now();

  /// Con qué identidad se guarda. Es la de esta conversación salvo que se
  /// retome una del historial: entonces se adopta la suya, o la siguiente
  /// respuesta crearía un archivo nuevo en vez de continuar el que estás
  /// leyendo.
  late String _recordId = conversationId;

  /// Si esta conversación es la que se está viendo de ese archivo. Se compara
  /// con el identificador del registro y no con el de la conversación: al
  /// retomar una del historial, la conversación adopta el suyo.
  bool isShowing(String recordId) => _recordId == recordId;

  /// Deja la pantalla como recién abierta, sin tocar lo ya guardado.
  ///
  /// 🔴 **Y lo segundo es la mitad que no se ve.** Lo de arriba ya está escrito
  /// en el historial bajo [_recordId]; si se vaciara la pantalla y se siguiera
  /// archivando con ese mismo identificador, **el turno siguiente reescribiría
  /// ese archivo con solo lo nuevo** y la conversación de antes desaparecería
  /// del historial. Borrar de la vista no puede borrar del disco, así que a
  /// partir de aquí se escribe en un registro nuevo — igual que [resume] adopta
  /// el suyo, pero al revés.
  void _empezarDeCero() {
    _recordId =
        '${DateTime.now().microsecondsSinceEpoch}-${conversationId.hashCode}';
    _startedAt = DateTime.now();
    unawaited(
      ref
          .read(conversationsProvider.notifier)
          .apuntarRegistro(conversationId, _recordId),
    );
    // La marca del parte y lo que dejó el encargo anterior también se van: son
    // de la conversación que se acaba de dejar atrás.
    _elParteEnCurso = false;
    _laUltimaImagen = null;
    _respondiendoA = null;
    _permitidas.clear();
    state = state.copyWith(
      messages: const [],
      activity: const [],
      history: const [],
      changes: null,
      errorMessage: null,
      isStreaming: false,
      orbState: NexusOrbState.sleep,
      // Lo que se dice queda en la línea de estado, que se lee y se va: un
      // mensaje en el chat sería justo lo que se pidió quitar.
      subtitle: ref.read(stringsProvider).conversationForgotten,
    );
  }

  /// Un documento de esta conversación cambió de nombre en el disco.
  ///
  /// 🔴 **Lo que hay en pantalla se guarda entero en el turno siguiente**, así
  /// que cambiar el registro del disco no bastaba: esta conversación seguía
  /// teniendo la ruta vieja en su turno, la reescribía al archivar y el
  /// documento volvía a quedarse sin origen —y su botón, apuntando a nada—.
  void seMovioUnDocumento(String antes, String ahora) {
    if (!state.messages.any((m) => m.documento == antes)) return;
    state = state.copyWith(
      messages: [
        for (final m in state.messages)
          m.documento == antes ? m.copyWith(documento: ahora) : m,
      ],
    );
  }

  /// Vuelve a abrir una conversación guardada: se pinta entera y lo que sigas
  /// diciendo se añade a ella.
  void resume(ConversationRecord record) {
    _recordId = record.id;
    // **Y se apunta en la lista guardada.** Adoptar el registro solo en memoria era lo
    // que hacía que al reabrir la app la conversación volviera vacía: la recuperación
    // buscaba un fichero con el id de la conversación, y esta escribe en el del
    // registro adoptado.
    unawaited(
      ref
          .read(conversationsProvider.notifier)
          .apuntarRegistro(conversationId, record.id),
    );
    // Y su nombre, si lo tenía: es la misma conversación, y la pestaña que la
    // retoma tiene que llamarse como se llama en el historial.
    if (record.nombre case final nombre? when nombre.trim().isNotEmpty) {
      unawaited(
        ref
            .read(conversationsProvider.notifier)
            .renombrar(conversationId, nombre),
      );
    }
    _startedAt = record.startedAt;
    state = state.copyWith(
      messages: record.messages,
      subtitle: '',
      activity: const [],
      errorMessage: null,
      notice: null,
      // Con lo que decía el medidor al guardarla. Si no, retomar una
      // conversación dejaba la barra superior en blanco hasta el siguiente
      // turno, como si el contexto se hubiera perdido — y no se ha perdido:
      // Claude reanuda su sesión con todo dentro.
      meter: SessionMeter(
        model: record.model ?? state.meter.model,
        contextTokens: record.contextTokens ?? state.meter.contextTokens,
      ),
    );
  }

  /// A partir de aquí se comprime la conversación.
  ///
  /// Antes del tope a propósito: al llenarse, Claude resume solo y **se pierde
  bool _compacting = false;

  /// Dónde dejó el contexto la última compresión de esta conversación.
  ///
  /// 🔴 **Es lo que impide reintentarla cada turno.** Una compresión que no baja
  /// nada deja la condición de disparo intacta, y al final del turno siguiente
  /// vuelve a cumplirse — reportado como «a cada rato me sale el mensaje de
  /// comprimiendo y nunca se comprime», y medido en la sesión: siete seguidas
  /// sin una sola bajada. Ver `LaCompresionDeLaConversacion.toca`.
  int? _dondeLoDejoLaUltimaCompresion;

  /// Comprime la conversación con `/compact`, el mismo comando de la terminal.
  ///
  /// Medido contra el binario antes de cablearlo, porque no era obvio que
  /// funcionara en modo headless: en una sesión de 39.890 tokens de contexto,
  /// después de `/compact` el siguiente turno arrancó con 31.841 — y seguía
  /// recordando un dato del principio. No baja a cero: el suelo son las
  /// instrucciones y las reglas del proyecto, que viajan en cada encargo y no
  /// se pueden resumir.
  ///
  /// Se lanza **al terminar un turno**, nunca en medio: comprimir mientras
  /// Claude trabaja sería cambiarle el suelo bajo los pies.
  /// Dos conversaciones sobre la misma carpeta comparten sesión, así que las
  /// dos podrían pedir compresión casi a la vez. No se coordina a propósito:
  /// la cola por carpeta las serializa y la segunda encuentra el contexto ya
  /// bajado, así que lo peor que pasa es un turno de más — bastante menos
  /// aparato que un candado compartido para un caso raro e inofensivo.
  Future<void> _compactIfNeeded() async {
    final medida = state.meter.contextPercent;
    if (!LaCompresionDeLaConversacion.toca(
      contexto: medida,
      yaComprimiendo: _compacting,
      dondeLoDejoLaUltima: _dondeLoDejoLaUltimaCompresion,
      tokens: state.meter.contextTokens,
    )) {
      return;
    }
    // No nulo por la línea de arriba: `toca` devuelve falso sin medida.
    final before = medida!;

    // 🔴 **Y se espera a que el proceso del turno se haya ido.** Ver
    // [_elProcesoSeFue]: resumir la sesión mientras el anterior sigue vivo es
    // perder la compactación en silencio.
    //
    // El plazo está acotado por el propio cierre —a los tres segundos del
    // resultado se le cierra la entrada y a los diez más se le remata—, así que
    // treinta segundos es holgado. Si aun así no se fue, **no se comprime**: se
    // deja para el turno siguiente, que es mucho mejor que gastar un turno
    // entero de Claude en una compactación que se va a perder.
    if (_elProcesoSeFue case final aviso? when !aviso.isCompleted) {
      await aviso.future.timeout(esperaAQueSeVaya, onTimeout: () {});
      if (!_vive) return;
      if (!aviso.isCompleted) return;
    }

    _compacting = true;
    int? medido;
    final strings = ref.read(stringsProvider);
    state = state.copyWith(
      activity: [
        ...state.activity,
        ActivityItem(
          id: _compactItemId,
          description: strings.compacting(before),
          writes: false,
        ),
      ],
    );

    ClaudeCompacto? comoFue;
    String? laSesion;
    try {
      // Con lo que se propone apuntar al final del resumen: la compresión ya
      // es un turno de Claude, y pedirle esas líneas no cuesta otro. Ver
      // [LoQueSeProponeApuntar].
      await for (final event in ref.read(askClaudeProvider(conversationId))(
        '/compact ${LoQueSeProponeApuntar.instrucciones}',
        remember: false,
      )) {
        if (event case ClaudeSessionStarted(:final sessionId)) {
          laSesion = sessionId;
        }
        // 🔴 **Cómo fue, que es lo único que dice si comprimió de verdad.**
        // Antes solo se miraba el turno completado, así que una compactación
        // fallida y una buena se contaban igual — y una carpeta se pasó nueve
        // seguidas sin que el contexto bajara y sin que la app lo supiera. Ver
        // [ClaudeCompacto].
        if (event case final ClaudeCompacto compacto) comoFue = compacto;
        if (event case ClaudeTurnCompleted(:final contextTokens)) {
          medido = contextTokens;
          if (!_vive) return;
          state = state.copyWith(
            meter: state.meter.copyWith(contextTokens: contextTokens),
          );
        }
      }
      // 🔴 **El plazo más largo de todos los `unawaited` de esta clase.**
      // `/compact` es un turno entero de Claude —un minuto largo— y no cuelga
      // de `_subscription`, así que el `onDispose` que cancela las
      // suscripciones no lo alcanza: cerrar la conversación mientras comprime
      // dejaba todo lo de abajo tocando `state` sobre un proveedor muerto.
      if (!_vive) return;
      _onClaudeToolFinished(_compactItemId);

      // **Solo se anuncia una bajada si de verdad se midió otra vez.**
      //
      // `copyWith` conserva el valor anterior cuando le llega `null`, así que
      // un `/compact` que no reporta contexto dejaba el medidor intacto — y el
      // aviso salía como «el contexto baja del 132 % al 132 %», que además de
      // no decir nada hacía dudar de si la compresión había hecho algo. Sí la
      // hizo: lo que faltaba era la medida nueva, que llega con el turno
      // siguiente.
      // Lo que no pudo comprimir se dice tal cual, con el motivo del CLI: una
      // compactación que no comprime y anuncia que «se actualiza en el
      // siguiente turno» deja mirando un número que no va a moverse.
      if (comoFue case ClaudeCompacto(ok: false, :final error)) {
        _say(
          ChatAuthor.nexus,
          ref.read(stringsProvider).noSePudoComprimir(error ?? ''),
        );
        _sealLast();
        return;
      }
      // 🔴 **Sin confirmación no se canta una compresión.** Que no llegue
      // `compact_result` no es «comprimió y no midió»: es que **no consta que
      // comprimiera**, y el CLI lo reporta siempre que procesa el `/compact`.
      //
      // Decir «conversación comprimida, la medida se actualiza en el siguiente
      // turno» ante ese silencio es afirmar lo que no se sabe — y lo que se
      // sabía era lo contrario. Medido en el archivo de sesión de una carpeta:
      // 864 turnos, tres `/compact` mandados, **cero compactaciones** en el
      // registro, y la app anunciando las tres. El contexto seguía subiendo y
      // el mensaje decía que no.
      if (comoFue == null) {
        _say(ChatAuthor.nexus, strings.compactedUnconfirmed);
        _sealLast();
        return;
      }

      final dejo = LaCompresionDeLaConversacion.loQueDejo(
        antes: before,
        despues: medido == null ? null : state.meter.contextPercent,
      );
      // Después del aviso de la compresión, para que se lea en su orden.
      final sesionComprimida = laSesion;
      if (dejo case BajoDe(:final antes, :final despues)) {
        _say(ChatAuthor.nexus, strings.compacted(antes, despues));
        _sealLast();
      } else {
        _say(ChatAuthor.nexus, strings.compactedUnknown);
        _sealLast();
        // **Queda apuntado, porque ese mensaje promete una medida.** Decía «se
        // actualiza en el siguiente turno» y no se actualizaba nada: el turno
        // siguiente sí traía el contexto nuevo, pero al medidor de arriba, no
        // al mensaje. Quien lo leía se quedaba sin saber en cuánto quedó.
        _compresionSinMedida = (
          antes: before,
          indice: state.messages.length - 1,
        );
      }
      if (sesionComprimida != null) {
        await _proponerLaMemoria(sesionComprimida);
      }
    } catch (error) {
      // Que falle la compresión no puede tumbar la conversación: se sigue con
      // el contexto lleno, que es exactamente como se estaba antes. Y el mismo
      // guardia: por aquí también se pasa después del turno.
      if (!_vive) return;
      _onClaudeToolFinished(_compactItemId);
    } finally {
      // Fuera del guardia a propósito: es un campo, no el estado, y dejarlo en
      // `true` bloquearía la compresión de la siguiente conversación que use
      // este mismo notifier.
      _compacting = false;
      // Dónde quedó, haya bajado o no. **También cuando falló**: un `/compact`
      // que revienta tampoco baja el contexto, así que reintentarlo al turno
      // siguiente es el mismo bucle por otro camino.
      //
      // Con el guardia de siempre: por aquí se pasa después de un turno largo,
      // y `state` sobre un proveedor muerto revienta. Muerta la conversación, el
      // campo ya no lo lee nadie.
      if (_vive) _dondeLoDejoLaUltimaCompresion = state.meter.contextPercent;
    }
  }

  static const _compactItemId = 'comprimiendo';

  /// Cuánto se le espera al proceso del turno antes de comprimir.
  static const esperaAQueSeVaya = Duration(seconds: 30);

  /// Una compresión ya anunciada a la que le falta la medida final.
  ///
  /// Guarda el porcentaje de antes y **dónde** quedó el mensaje, para poder
  /// completarlo en cuanto haya una medida nueva.
  ({int antes, int indice})? _compresionSinMedida;

  /// Le pone el número al aviso de compresión que salió sin él.
  ///
  /// `/compact` no siempre reporta el contexto resultante —de ahí el mensaje
  /// sin medida—, pero el turno siguiente sí lo trae. Aquí es donde eso deja de
  /// ser una promesa: el mismo mensaje se reescribe con el texto completo, «el
  /// contexto baja del X % al Y %», que es el que ya se usaba cuando la medida
  /// llegaba a tiempo. No se añade una línea nueva: dos avisos para una sola
  /// compresión se leerían como dos compresiones.
  void _completarLaCompresion() {
    final pendiente = _compresionSinMedida;
    if (pendiente == null) return;
    final ahora = state.meter.contextPercent;
    if (ahora == null) return;

    _compresionSinMedida = null;
    final strings = ref.read(stringsProvider);
    // **Se comprueba que el mensaje siga siendo ese y no solo que el índice
    // quepa.** Entre la compresión y esta medida cabe cualquier cosa que
    // rehaga la lista —reabrir un registro, cambiar de conversación—, y
    // reescribir por índice a ciegas pisaría el mensaje de otro.
    if (pendiente.indice >= state.messages.length) return;
    if (state.messages[pendiente.indice].text != strings.compactedUnknown) {
      return;
    }

    final mensajes = [...state.messages];
    mensajes[pendiente.indice] = mensajes[pendiente.indice].copyWith(
      text: strings.compacted(pendiente.antes, ahora),
    );
    state = state.copyWith(messages: mensajes);
  }

  void _onFailed(String message) {
    _sealLast();
    _cerrarLosPasosAbiertos();
    _marcaElFallo();
    state = state.copyWith(
      orbState: NexusOrbState.sleep,
      isStreaming: false,
      errorMessage: _loQuePaso(message),
      laSesionCaduco: PorQueMurioClaude.esSesionCaducada(message),
    );
    // También cuando falla, y sobre todo cuando falla: si te fuiste a otra cosa,
    // enterarte tarde de que no se hizo es peor que enterarte tarde de que sí.
    unawaited(_avisar(ref.read(stringsProvider).errandFailed));
    // 🔴 **Fallar también es terminar.** Sin esto, un encargo que falla dejaba
    // la conversación muda para siempre por el mismo callejón: la suscripción
    // puesta, la guarda diciendo «hay algo corriendo», y lo que escribieras
    // encolado sin nadie que lo sacara. Y lo que ya estuviera esperando turno
    // sale ahora: lo que quisiste después de lo que falló sigue valiendo.
    //
    // No pasa por `_afterErrand` a propósito: eso comprime y avisa de que ya
    // está, y aquí no ha terminado nada bien. Lo hablado sí se guarda, por lo
    // que dice `_elTurnoSeCorto`: perderlo es lo único que no se arregla luego.
    _elEncargoTermino();
    // 🔴 **Y se escribe, que es lo que faltaba.** El registro se guarda al
    // terminar un turno, así que un turno que no termina bien se llevaba por
    // delante todo lo que se había dicho en él: la pregunta y lo que Claude
    // alcanzó a contestar desaparecían al cerrar la app. Se buscó uno de estos
    // en el historial para averiguar qué había pasado y no había **ni rastro**
    // — ni el mensaje que se envió.
    //
    // Solo el historial local: es barato e idempotente, y el destino de fuera
    // cuesta red. Lo que se salvó aquí viaja allí con el turno siguiente.
    unawaited(_enFila(() => _archive(soloLocal: true)));
  }

  /// Entra en la cuenta de esta carpeta, abriendo el navegador.
  ///
  /// **Aquí y no en Ajustes** porque es aquí donde te enteras: el fallo dice
  /// qué cuenta caducó y el botón está debajo. Mandar a buscar la pantalla de
  /// cuentas sería dejar a medias justo el paso que se puede dar solo.
  Future<void> entrarConLaCuenta() async {
    final strings = ref.read(stringsProvider);
    final perfil = _perfilDeLaCarpeta();
    final cuenta = ClaudeProfile.nameFromPath(perfil) ?? strings.cuentaGeneral;

    state = state.copyWith(
      errorMessage: null,
      laSesionCaduco: false,
      notice: strings.entrandoEnLaCuenta(cuenta),
    );

    final resultado = await ref.read(claudeAuthProvider).entrar(perfil);
    if (!ref.mounted) return;

    // Las cuentas se leyeron una vez al abrir Ajustes; si ahí decía «sin
    // sesión», ahora dice otra cosa.
    ref.invalidate(claudeProfilesProvider);
    state = switch (resultado.como) {
      ComoAcabo.entro => state.copyWith(notice: strings.entroLaCuenta),
      ComoAcabo.seAgotoElPlazo => state.copyWith(
        notice: null,
        errorMessage: strings.nadieTerminoDeEntrar,
      ),
      ComoAcabo.fallo => state.copyWith(
        notice: null,
        errorMessage: resultado.detalle,
      ),
    };
  }

  /// La cuenta con la que corre esta carpeta, o `null` si usa la de siempre.
  String? _perfilDeLaCarpeta() {
    final carpeta = _folder;
    if (carpeta == null) return null;
    return ref
        .read(workspaceControllerProvider)
        .folders
        .where((item) => item.path == carpeta)
        .firstOrNull
        ?.claudeProfile;
  }

  /// El fallo, dicho de forma que se pueda hacer algo con él.
  ///
  /// Solo se traduce lo que se reconoce; el resto sale literal, que es lo que
  /// ya hacía y sigue siendo lo correcto: el CLI dice cosas accionables y
  /// taparlas con un «no se pudo» obliga a abrir la terminal.
  ///
  /// **La cuenta se nombra**, y no es un adorno: las carpetas usan cuentas
  /// distintas y quien lee esto no tiene por qué acordarse de cuál lleva la
  /// suya. Un «entra otra vez» sin decir dónde deja el mismo trabajo de
  /// averiguación que había antes.
  String _loQuePaso(String message) {
    if (!PorQueMurioClaude.esSesionCaducada(message)) return message;
    final strings = ref.read(stringsProvider);
    return strings.sesionCaducada(
      ClaudeProfile.nameFromPath(_perfilDeLaCarpeta()) ?? strings.cuentaGeneral,
    );
  }

  /// Mientras no hay sesión de voz, el campo de texto enfocado es la señal
  /// más cercana a "te estoy escuchando" que hay — solo mientras no haya
  /// nada en curso.
  void setListening(bool isListening) {
    if (state.voiceActive) return;
    final idle =
        state.orbState == NexusOrbState.sleep ||
        state.orbState == NexusOrbState.listen;
    if (!idle) return;
    state = state.copyWith(
      orbState: isListening ? NexusOrbState.listen : NexusOrbState.sleep,
    );
  }

  /// Abre o cierra la conversación por voz. Es un interruptor y no dos
  /// métodos porque el mando en la interfaz es uno solo: el orbe.
  /// [saludo] es lo que dice al abrirse cuando la abriste llamándola por su
  /// nombre. Ver `ElOidoQueEspera`.
  ///
  /// [primeraFrase] es lo que dijiste después del nombre al llamarla: va como
  /// tu primer turno, y entonces no hay saludo.
  Future<void> toggleVoice({String? saludo, String? primeraFrase}) async {
    if (state.voiceActive) {
      await stopVoice();
      return;
    }

    // Los guardias, en un solo sitio. El orden y los motivos viven en
    // `SiSePuedeAbrirLaVoz`: es la promesa del producto —«una carpeta en solo
    // texto no abre sesión de voz»— y ahí tiene prueba.
    //
    // Van aquí —donde se abre la sesión— y no en un botón deshabilitado: si
    // vivieran en la interfaz, cualquier otro camino que abra sesión (el atajo
    // global, sin ir más lejos) se los saltaría.
    //
    // Sobre **la carpeta de esta conversación**, no sobre una «activa» global:
    // con varias abiertas, esa noción ya no existe, y consultarla haría que el
    // permiso de una decidiera por otra.
    final folder = _folder;
    final workspace = ref.read(workspaceControllerProvider);
    final strings = ref.read(stringsProvider);

    // Primero lo que se decide sin preguntar nada.
    switch (SiSePuedeAbrirLaVoz.loQueEstorba(
      carpeta: workspace.folders
          .where((item) => item.path == folder)
          .firstOrNull,
      duenoDelCajon: workspace.textOnlyOwnerOf(
        ref.read(artifactsFolderProvider),
      ),
    )) {
      case SinCarpeta():
        state = state.copyWith(errorMessage: strings.noFolderForConversation);
        return;
      case LaCarpetaEsDeSoloTexto(:final carpeta):
        state = state.copyWith(
          errorMessage: strings.textOnlyFolder(carpeta.name),
        );
        return;
      case ElCajonCaeEnUnaDeSoloTexto(:final carpeta):
        state = state.copyWith(
          errorMessage: strings.textOnlyArtifactsFolder(carpeta.name),
        );
        return;
      case _:
        break;
    }

    // Y solo entonces el micrófono, que cuesta tocar el canal nativo.
    //
    // 🔴 **Los dos guardias de `_vive` son porque aquí se espera a una
    // persona.** Esto se llama desde el `onTap` del orbe, sin que nadie lo
    // espere, y en «sin decidir» lo que hay en medio es el diálogo del sistema:
    // tarda lo que tarde quien lo lea, y puede cerrar la conversación antes de
    // contestarlo.
    final microfono = await ref.read(microphoneAccessProvider).status();
    if (!_vive) return;
    switch (SiSePuedeAbrirLaVoz.porElMicrofono(microfono)) {
      case ElMicrofonoEstaBloqueado():
        state = state.copyWith(errorMessage: strings.microphoneBlocked);
        return;
      case HayQuePedirElMicrofono():
        final concedido = await ref.read(voiceInputProvider).hasPermission();
        if (!_vive) return;
        if (!concedido) {
          state = state.copyWith(errorMessage: strings.microphoneBlocked);
          return;
        }
      case _:
        break;
    }

    // Hablar es del foco: si esta conversación no lo tiene, se lo lleva.
    unawaited(ref.read(conversationsProvider.notifier).focus(conversationId));

    _heard.clear();
    _reply.clear();
    // `copyWith` y no un estado nuevo: construirlo de cero **borraba la
    // conversación entera**. Al tocar el orbe para hablar, los mensajes
    // desaparecían y con ellos la ventana de la derecha, así que el orbe se
    // volvía a poner en medio como si nunca hubieras dicho nada. Lo único que
    // empieza de cero al abrir la voz es la actividad de este turno.
    state = state.copyWith(
      orbState: NexusOrbState.think,
      voiceActive: true,
      isStreaming: false,
      subtitle: '',
      activity: const [],
      errorMessage: null,
    );

    // **Lo que te espera hoy, la primera vez del día que la llamas**, en vez
    // de «¿Sí?» —o del silencio, abriéndola con el atajo o el orbe—. Va aquí
    // porque es por donde pasan todas las formas de llamarla. Si dijiste algo
    // detrás de su nombre, eso manda: venías a otra cosa.
    //
    // Se espera con el orbe ya pensando —lo de arriba— y con un tope corto:
    // ver `ElDiaQueTeEspera.esperaAlLlamarla`.
    var alAbrir = saludo;
    if (primeraFrase == null) {
      final elDia = await ref
          .read(elDiaQueTeEsperaProvider)
          .alLlamarlaHoy(configDir: _perfilDeLaCarpeta());
      // La cerraste mientras se juntaba: no se abre detrás de ti.
      if (!_vive || !state.voiceActive) return;
      alAbrir = elDia ?? saludo;
    }

    final conversation = ref.read(
      holdVoiceConversationProvider(conversationId),
    );
    _voiceSubscription =
        conversation(saludo: alAbrir, primeraFrase: primeraFrase).listen(
          (event) => switch (event) {
            VoiceSessionReady() => _onVoiceReady(),
            VoiceUserTranscript() => _onHeard(event.text),
            VoiceReplyTranscript() => _onReply(event.text),
            VoiceInterrupted() => _onInterrupted(),
            VoiceIgnorado() => _onIgnorado(event.texto),
            VoiceTurnCompleted() => _onVoiceTurnCompleted(),
            VoiceToolStarted() => _onToolStarted(event.instruction),
            VoiceLookupStarted() => _onLookupStarted(event.headline),
            VoiceToolProgress() => _onToolProgress(event.text),
            VoiceToolActivity() => _onVoiceActivity(event),
            VoiceToolFinished() => _onToolFinished(event),
            VoiceFraseAparte() => _onFraseAparte(event.texto),
            VoiceFraseAparteDicha() => _onFraseAparteDicha(),
            VoiceSessionFailed() => unawaited(
              _onVoiceFailed(event.causa, event.message),
            ),
            // El audio no llega hasta aquí: lo reproduce el caso de uso. La
            // interfaz solo necesita el texto y el estado.
            VoiceReplyAudio() => null,
            // La petición la atiende el caso de uso; la pantalla ve el trabajo,
            // no la fontanería.
            VoiceToolRequested() => null,
            VoiceToolCancelled() => null,
          },
          onError: (Object error) =>
              unawaited(_onVoiceFailed(error, error.toString())),
          onDone: () => state = state.copyWith(
            voiceActive: false,
            orbState: NexusOrbState.sleep,
          ),
        );
  }

  /// Detiene lo que esté en curso, venga de la voz o del teclado. Es el
  /// Corta lo que está haciendo y pasa ya a lo que escribiste mientras tanto.
  ///
  /// 🔴 **Reportado así:** «si envío un mensaje mientras está haciendo algo, y
  /// eso tiene que ver con lo que está haciendo, no lo toma hasta que no
  /// termina lo anterior».
  ///
  /// Y por abajo no se puede arreglar: **el CLI no mete un mensaje en la
  /// respuesta que está escribiendo**. Medido contra el binario — se le mandó
  /// «para, di solo ZANAHORIA» a mitad de un cuento y contestó el cuento
  /// entero, `turns=1`, sin rastro de lo nuevo; lo guarda para el turno
  /// siguiente. Así que lo único que cambia lo que está haciendo es cortarlo.
  ///
  /// Lo que se pierde es **el mensaje a medio escribir y nada más**: lo que ya
  /// hizo con herramientas sigue en la sesión, y el encargo nuevo la reanuda.
  /// Medido las dos formas —matando el proceso y con el `interrupt` del
  /// protocolo— y las dos dejan la sesión igual de reanudable, así que se hace
  /// con lo que ya había.
  ///
  /// **Se distingue de [stopWork] en una cosa y es la que importa**: aquél tira
  /// la cola porque detener es «para»; este la respeta, porque adelantarla es
  /// justo lo que se está pidiendo.
  Future<void> decirseloAhora() async {
    // Sin nada esperando no hay nada que adelantar, y cortar por cortar es lo
    // que ya hace el botón de detener.
    if (_enCola.isEmpty) return;
    final enVuelo = _subscription;
    if (enVuelo == null) return;

    // Lo dicho hasta aquí se queda como está: es media respuesta, pero es la
    // que hay, y tirarla sería esconder lo que sí se hizo.
    _sealLast();
    _subscription = null;
    // Por lo mismo que en `stopWork`: lo que puede tener parado al generador es
    // un permiso sin contestar, y negarlo es lo que suelta ese `await`.
    _cancelarPermisos();
    state = state.copyWith(orbState: NexusOrbState.sleep, isStreaming: false);
    // Sin esperarla, igual que allí: cancelar espera al generador y el botón
    // tiene que responder ya. Su `finally` mata el proceso por detrás.
    unawaited(enVuelo.cancel());
    // Y sale el siguiente de la cola, que es el mensaje por el que se pulsó.
    _elEncargoTermino();
  }

  /// «Detener ⌘.» del diseño: un encargo puede durar minutos y quedarse sin
  /// salida visible sería lo peor que puede pasarte.
  Future<void> stopWork() async {
    // **La voz y el encargo se paran los dos**, no uno u otro. Esto salía aquí
    // con un `return` en cuanto había voz, así que con una sesión abierta
    // —o con la marca colgada— el botón paraba el micrófono y dejaba a Claude
    // trabajando. Detener es detener.
    if (state.voiceActive) await stopVoice();
    if (!_vive) return;

    // Lo mismo con lo que Claude dejó corriendo aparte: vive dentro del proceso
    // que estamos matando, así que dejar su fila puesta sería enseñar un
    // trabajo que ya no existe.
    ref.read(lasTareasDeFondoProvider.notifier).olvidaLasDe(conversationId);

    // Y se tira lo que esperaba turno. Detener es «para», no «pausa»: dejar la
    // cola viva haría que al soltar el botón arrancara solo lo siguiente, que
    // es lo contrario de lo que se acaba de pedir.
    _enCola.clear();
    state = state.copyWith(enCola: 0);

    // 🔴 **El estado primero, y la cancelación sin esperarla.**
    //
    // Esto era `await _subscription?.cancel()` con el `copyWith` detrás, y ahí
    // estaba «el detener no hace acción»: cancelar una suscripción **espera a
    // que el generador llegue a un punto donde pueda parar**, y uno detenido en
    // un `await` que no vuelve no llega nunca. Con el `await` delante, la línea
    // que apaga el orbe no se ejecutaba: el botón se pulsaba, no pasaba nada, y
    // no había forma de distinguirlo de un botón muerto.
    //
    // Medido con una prueba: `stopWork` se quedaba colgada los 30 s del tope
    // del test. Ahora el botón responde siempre y la cancelación —con su
    // `finally`, que es quien mata el proceso— sigue su curso por detrás.
    final enVuelo = _subscription;
    _subscription = null;
    // Antes de cancelar, y no después: cancelar espera al generador, y lo que
    // puede estar deteniéndolo es justamente un permiso sin contestar. Negarlo
    // primero es lo que suelta ese `await`.
    _cancelarPermisos();
    // Y los pasos que estaban a medias se cierran: detener no los va a
    // terminar, y dejarlos girando dice que sigue pasando algo.
    _cerrarLosPasosAbiertos();
    state = state.copyWith(orbState: NexusOrbState.sleep, isStreaming: false);
    unawaited(enVuelo?.cancel() ?? Future<void>.value());
  }

  /// Las reglas del repositorio cambiaron desde el encargo anterior.
  ///
  /// No detiene nada ni pinta un error: el encargo ya está en marcha y el
  /// cambio puede ser perfectamente normal —un `git pull`, cambiar de rama—.
  /// Lo que no puede ser es que pase sin que se vea, porque ese texto entra en
  /// el prompt de sistema de **cada** encargo.
  /// Un servidor MCP declarado no arrancó.
  ///
  /// Por el mismo canal que las reglas cambiadas, y por el mismo motivo: no
  /// detiene nada —el encargo puede ir perfectamente sin esa herramienta— pero
  /// no puede pasar sin que se vea. Cuando el gateway de la empresa se cayó, lo
  /// único que llegó a pantalla fue el error crudo de la herramienta al usarla,
  /// y ese texto apunta al comando de quien pregunta y no a la causa.
  /// Lo último que se avisó de los MCP caídos, para no repetirlo.
  ///
  /// 🔴 **Salía en cada prompt.** Reportado por otra persona con captura: el
  /// arranque del CLI trae el parte de los servidores en **cada** encargo, así
  /// que un gateway caído pintaba el mismo aviso una y otra vez —«los
  /// servidores plugin:firebase:firebase, figma-console, docs-context no
  /// arrancaron»— encima de la respuesta que estaba leyendo. Un aviso que se
  /// repite deja de avisar: se convierte en algo que se cierra sin leer.
  ///
  /// Se guarda el **conjunto** y no un booleano porque si mañana cae otro
  /// servidor eso **sí** es nuevo y hay que decirlo. Es la misma regla que el
  /// aviso del audio ajeno, que se dice una vez por sesión.
  ///
  /// Lo que no cubre, dicho aquí para que nadie lo descubra por sorpresa: si un
  /// servidor se recupera y vuelve a caerse **en la misma conversación**, la
  /// segunda caída no se avisa —el parte del CLI solo nombra a los que fallan,
  /// así que la recuperación no llega como evento—. Queda en el registro, que
  /// es donde se mira cuando algo no cuadra.
  Set<String>? _mcpQueYaDije;

  void _onMcpCaido(List<String> servidores) {
    debugPrint('claude · no arrancaron: ${servidores.join(', ')}');
    final caidos = servidores.toSet();
    if (_mcpQueYaDije != null &&
        _mcpQueYaDije!.length == caidos.length &&
        _mcpQueYaDije!.containsAll(caidos)) {
      return;
    }
    _mcpQueYaDije = caidos;
    state = state.copyWith(
      notice: ref.read(stringsProvider).mcpCaido(servidores),
    );
  }

  /// Se oyó algo que no iba con ella mientras hablaba.
  ///
  /// Se dice **una vez por sesión de voz**: el aviso enseña el mecanismo —para
  /// cortarla, su nombre o «para»— y repetirlo en cada frase de la habitación
  /// convertiría la pantalla en un contador de ruido.
  void _onIgnorado(String texto) {
    debugPrint('voz · ignorado, no iba dirigido a ella: «$texto»');
    if (_yaLoDijo) return;
    _yaLoDijo = true;
    state = state.copyWith(notice: ref.read(stringsProvider).noEraParaMi);
  }

  var _yaLoDijo = false;

  /// Este encargo va a la vez que el de otra conversación sobre la misma
  /// carpeta.
  ///
  /// 🔴 **Se avisa porque hay dos cosas que no se pueden adivinar.** Pedido
  /// así: «que se pueda trabajar en simultáneo en la misma carpeta, solo
  /// mostrarle una alerta al usuario de que se le pueden chocar o generar
  /// conflictos los dos trabajos». Y además de los archivos está lo otro: desde
  /// aquí este chat lleva su propio hilo, porque dos encargos escribiendo en la
  /// misma sesión de Claude pierden uno de los dos turnos del historial —medido
  /// con el binario—.
  ///
  /// Como aviso y no como error: no ha fallado nada, y va donde van los avisos
  /// que se pueden cerrar con un clic.
  void _onEnParalelo() {
    state = state.copyWith(notice: ref.read(stringsProvider).enParalelo);
  }

  void _onRulesChanged(List<String> paths) {
    state = state.copyWith(
      notice: ref.read(stringsProvider).rulesChanged(paths),
    );
  }

  /// Quita el aviso ya leído. Un error que no se puede cerrar obliga a
  /// convivir con él el resto de la sesión.
  void dismissError() => state = state.copyWith(errorMessage: null);

  /// Lo mismo para el aviso que no es un fallo.
  void dismissNotice() =>
      state = state.copyWith(notice: null, puedeEmpezarDeCero: false);

  Future<void> stopVoice() async {
    await _voiceSubscription?.cancel();
    _voiceSubscription = null;
    if (!_vive) return;
    state = state.copyWith(
      voiceActive: false,
      orbState: NexusOrbState.sleep,
      isStreaming: false,
    );
  }

  void _onVoiceReady() {
    state = state.copyWith(orbState: NexusOrbState.listen, subtitle: '');
  }

  /// Lo pedido antes, lo más reciente primero y sin repetir el turno en curso.
  List<String> _remember(String prompt) {
    const keep = 6;
    final rest = state.history.where((item) => item != prompt);
    return [prompt, ...rest].take(keep).toList();
  }

  void _onHeard(String text) {
    _diciendoAparte = false;
    if (_reply.isNotEmpty) {
      _reply.clear();
      _heard.clear();
      _sealLast();
    }
    _heard.write(text);
    _appendTo(ChatAuthor.user, text, spoken: true);
    state = state.copyWith(orbState: NexusOrbState.listen, isStreaming: true);
  }

  /// Lo que va diciendo ella: su mensaje y **el subtítulo de la sala**.
  ///
  /// 🔴 **El subtítulo era lo que había contestado Claude, no lo que decía
  /// ella** (reportado el 28 sep). Un encargo hablado pone en el subtítulo su
  /// titular y luego el texto de Claude según llega —`_onToolStarted`,
  /// `_onToolProgress`— y nadie lo cambiaba al empezar la narración. La sala
  /// prefiere el subtítulo al último mensaje, así que mientras ella resumía en
  /// voz alta se pintaba la respuesta entera de Claude: ya llegada de golpe,
  /// otras palabras y otra longitud, cortada por el avance de un audio que no
  /// era el suyo. Por eso iba por delante de la voz y a su aire.
  ///
  /// Ahora el subtítulo es esta respuesta y nada más, y el corte de
  /// `ElSubtituloAlCompas` —lo que ya sonó de lo que llegó— cae sobre el texto
  /// de ese mismo audio.
  void _onReply(String text) {
    _diciendoAparte = false;
    if (_reply.isEmpty) _sealLast();
    _reply.write(text);
    _appendTo(ChatAuthor.nexus, text, spoken: true);
    state = state.copyWith(
      orbState: NexusOrbState.speak,
      isStreaming: true,
      subtitle: _reply.toString(),
    );
  }

  void _onInterrupted() {
    _diciendoAparte = false;
    _reply.clear();
    state = state.copyWith(orbState: NexusOrbState.listen, isStreaming: false);
  }

  /// Está sonando una frase suya que no es un turno del modelo: el acuse, por
  /// dónde va o el saludo guardado. Ver [VoiceFraseAparte].
  ///
  /// 🔴 **El orbe habla mientras suena** (pedido el 29 sep): con el acuse puesto
  /// y el orbe en TRABAJANDO, su voz sonaba sobre un orbe que no se movía como
  /// cuando habla. El subtítulo es la frase, que es lo que se oye; al callarse
  /// vuelve el titular del trabajo. **No se escribe en la conversación**: es
  /// relleno para no quedarse muda, no una respuesta.
  void _onFraseAparte(String texto) {
    _diciendoAparte = true;
    state = state.copyWith(orbState: NexusOrbState.speak, subtitle: texto);
  }

  void _onFraseAparteDicha() {
    // Si mientras sonaba empezó la respuesta de verdad, o hablaste tú, el
    // estado ya es de ellos y no se toca.
    if (!_diciendoAparte) return;
    _diciendoAparte = false;
    if (state.orbState != NexusOrbState.speak) return;
    state = state.copyWith(
      orbState: state.isStreaming ? NexusOrbState.think : NexusOrbState.listen,
      subtitle: _titularDelTrabajo ?? '',
    );
  }

  /// Si suena una frase aparte: mientras, lo que llega de Claude no devuelve
  /// el orbe a TRABAJANDO.
  var _diciendoAparte = false;

  /// El titular del trabajo en curso, para volver a él al callarse.
  String? _titularDelTrabajo;

  /// TRABAJANDO, salvo que esté sonando una frase aparte.
  NexusOrbState get _trabajando =>
      _diciendoAparte ? NexusOrbState.speak : NexusOrbState.think;

  void _onVoiceTurnCompleted() {
    // Si Claude está trabajando, el turno hablado que acaba es el "voy a
    // mirarlo": el orbe tiene que seguir en trabajando, no volver a escuchar.
    // Y lo mismo si está sonando el acuse o por dónde va: el orbe habla, pero
    // el trabajo sigue.
    if (state.orbState == NexusOrbState.think ||
        (_diciendoAparte && state.isStreaming)) {
      return;
    }
    _sealLast();
    _heard.clear();
    _reply.clear();
    state = state.copyWith(orbState: NexusOrbState.listen, isStreaming: false);
    // Se guarda también cuando el turno lo contestó Gemini solo, sin pasar por
    // Claude: eso sigue siendo una conversación con mensajes, y era el caso que
    // desaparecía entero del historial. Guardar es reescribir el mismo registro,
    // así que hacerlo cada turno es barato e idempotente — la misma razón por
    // la que ya se hacía turno a turno escribiendo.
    unawaited(_enFila(_archive));
  }

  /// Se muestra la instrucción que redactó Gemini, no lo que dijo el usuario:
  /// es lo que se va a ejecutar de verdad, y es la única parte revisable
  /// antes de que pase.
  void _onToolStarted(String instruction) {
    _heard.clear();
    _reply.clear();
    // 🔴 **La misma marca que toma `submit`, y aquí faltaba.**
    //
    // Este es el arranque de un encargo hablado, el gemelo de `submit`, y
    // `_afterErrand` —que corre por los dos caminos— compara contra lo marcado
    // aquí. Sin esta línea, hablando la lista de partida se quedaba vacía para
    // siempre: `_mirarSiHayDocumento` restaba contra el conjunto vacío, así que
    // **todos** los documentos de la carpeta contaban como recién salidos y
    // cada turno se colgaba uno cualquiera. Se vio en pantalla con un resumen
    // viejo pegado a dos respuestas que no tenían nada que ver, y de nuevo con
    // el mismo patrón: se arregló la mitad de después para la voz y la de antes
    // se quedó en el camino de escribir.
    unawaited(_loQueDejo.tomaLaMarca(_workingDirectory));
    _titularDelTrabajo = instruction;
    state = state.copyWith(
      orbState: _trabajando,
      subtitle: _diciendoAparte ? state.subtitle : instruction,
      isStreaming: true,
      activity: const [],
      history: _remember(instruction),
    );
  }

  /// Se está mirando algo aquí mismo: TRABAJANDO con su titular, **y nada
  /// más**.
  ///
  /// 🔴 El contraste con [_onToolStarted] es el arreglo entero. Aquél toma la
  /// marca del repositorio y apunta la instrucción en «lo que has pedido»,
  /// porque un encargo lo necesita: hay que saber qué había antes para saber
  /// qué dejó, y lo pedido sirve para repetirlo. Una lectura de memoria no deja
  /// nada y no es una petición que nadie quiera repetir desde una lista.
  ///
  /// Tampoco suelta el estado al acabar, porque no hay «acabar» que anunciar:
  /// lo siguiente es el modelo hablando, y ahí `_onReply` lo pasa a hablando.
  void _onLookupStarted(String headline) {
    _heard.clear();
    _reply.clear();
    _titularDelTrabajo = headline;
    state = state.copyWith(
      orbState: _trabajando,
      subtitle: _diciendoAparte ? state.subtitle : headline,
      isStreaming: true,
      activity: const [],
    );
  }

  /// Una acción marcada como terminada llega sin descripción: solo dice
  /// «aquella ya está», así que se conserva el texto que ya se mostraba.
  void _onVoiceActivity(VoiceToolActivity event) {
    if (event.done) {
      _onClaudeToolFinished(event.id);
      return;
    }
    _onClaudeToolUsed(
      ClaudeToolUsed(
        id: event.id,
        description: event.description,
        writes: event.writes,
      ),
    );
  }

  void _onToolProgress(String text) {
    _reply.write(text);
    _titularDelTrabajo = _reply.toString();
    state = state.copyWith(
      orbState: _trabajando,
      subtitle: _diciendoAparte ? state.subtitle : _reply.toString(),
      isStreaming: true,
    );
  }

  /// El resultado ya viajó de vuelta al modelo, y lo siguiente que llegue será
  /// su narración hablada.
  ///
  /// 🔴 **Sigue en TRABAJANDO, y eso es el cambio.** Soltar el estado aquí era
  /// prometer un turno que todavía no existe: al modelo le queda lo que más
  /// tarda —generar la respuesta hablada, medido entre 5 y 11 s— y en ese rato
  /// la cabecera decía ESCUCHANDO con el orbe en reposo. Quien está delante lee
  /// «te toca», habla encima de una respuesta que venía en camino, y el modelo
  /// se interrumpe a sí mismo.
  ///
  /// Se suelta cuando hay algo de verdad que enseñar: `_onReply` lo pasa a
  /// hablando en cuanto llega la primera palabra, `_onHeard` a escuchando si
  /// hablas tú primero, y si la respuesta no llega nunca la sesión se cierra
  /// sola por inactividad y el orbe se duerme. Ninguno de los tres necesita que
  /// esto adivine el estado por ellos.
  void _onToolFinished(VoiceToolFinished event) {
    _reply.clear();
    state = state.copyWith(
      // Las cifras del turno de Claude, que hablando llegan por aquí. Sin
      // ellas la ventana de contexto se quedaba en «Sin dato» toda la
      // conversación, mientras que escribiendo lo mismo sí se veía.
      //
      // **Y el modelo con ellas**, que era la mitad que faltaba: sin él la
      // ventana se da por 200k, así que hablando con un modelo de un millón el
      // porcentaje salía multiplicado por cinco. Se arregló el numerador y se
      // olvidó el denominador.
      meter: state.meter.copyWith(
        model: event.model,
        turnTokens: event.turnTokens,
        contextTokens: event.contextTokens,
      ),
    );
    _afterErrand();
  }

  /// La voz no se abrió o se cayó.
  ///
  /// 🔴 **Lo que se enseña lo dice [QueDecirDelFalloDeLaVoz], y lo crudo va al
  /// registro.** Antes el aviso era `error.toString()` tal cual, y sin llave
  /// la sala decía «ParallelWaitError: Bad state: No hay llave de Gemini
  /// guardada.».
  Future<void> _onVoiceFailed(Object? causa, String mensaje) async {
    await _voiceSubscription?.cancel();
    _voiceSubscription = null;
    if (!_vive) return;
    debugPrint('voz · no se abrió o se cayó: $mensaje');
    final dicho = QueDecirDelFalloDeLaVoz.de(
      causa,
      mensaje,
      ref.read(stringsProvider),
    );
    state = state.copyWith(
      voiceActive: false,
      orbState: NexusOrbState.sleep,
      isStreaming: false,
      errorMessage: dicho.texto,
      faltaLaLlaveDeGemini: dicho.faltaLaLlave,
    );
  }
}

final assistantControllerProvider =
    NotifierProvider.family<AssistantController, AssistantHudState, String>(
      AssistantController.new,
    );

/// Un encargo que espera turno.
///
/// Guarda **lo que hacía falta para lanzarlo**, no el texto suelto: los
/// adjuntos, el tope de escritura y si era el parte cambian lo que se manda, y
/// perderlos al encolar habría convertido «espera un momento» en «se envía otra
/// cosa».
class _Encargo {
  const _Encargo({
    required this.instruction,
    required this.attachments,
    required this.allowWrites,
    required this.esElParte,
    required this.loQueSeVe,
    this.pintado = true,
  });

  final String instruction;
  final List<String> attachments;
  final bool allowWrites;
  final bool esElParte;
  final String? loQueSeVe;

  /// Si al encolarlo se escribió su mensaje en la conversación.
  ///
  /// Casi siempre sí —lo que escribes se ve en el acto, esperando turno—, pero
  /// un reintento no escribe nada: su mensaje ya está ahí desde que falló. Lo
  /// necesita [AssistantController._marcaElFallo] para saber cuántos mensajes
  /// del final están esperando y no son el que falló.
  final bool pintado;
}

local strings = {
    ["English"] = "Inglés",
    ["UNDERGROUND FAMOUS"] = "FAMA SUBTERRÁNEA",
    ["Continue game"] = "Continuar partida",
    ["New game"] = "Nueva partida",
    ["Start game"] = "Empezar partida",
    ["Continue"] = "Continuar",
    ["Map"] = "Mapa",
    ["Missions"] = "Misiones",
    ["Drone backpack"] = "Mochila de drones", ["DRONE BACKPACK"] = "MOCHILA DE DRONES",
    ["Open drone backpack"] = "Abrir mochila de drones", ["Launch %s"] = "Despegar %s",
    ["JB's Bench Test"] = "La prueba de taller de JB", ["FEATURED VIDEO"] = "VÍDEO DESTACADO",
    ["Settings"] = "Opciones",
    ["Controls"] = "Controles",
    ["Diagnostics"] = "Diagnóstico",
    ["Exit"] = "Salir",
    ["Save & exit"] = "Guardar y salir",
    ["Keep current game"] = "Conservar partida",
    ["Start over"] = "Empezar de nuevo",
    ["Starting again replaces the saved campaign and equipment."] = "Al empezar de nuevo se borra la campaña guardada y el equipo.",
    ["PAUSE"] = "PAUSA",
    ["LIPO CITY MAP"] = "MAPA DE LIPO CITY",
    ["DRONE GARAGE"] = "GARAJE DE DRONES",
    ["SETTINGS"] = "OPCIONES",
    ["CONTROLS"] = "CONTROLES",
    ["DIAGNOSTICS"] = "DIAGNÓSTICO",
    ["MISSIONS"] = "MISIONES",
    ["NEW GAME"] = "NUEVA PARTIDA",
    ["Language"] = "Idioma",
    ["Units"] = "Unidades",
    ["Imperial (ft)"] = "Imperial (ft)",
    ["Metric (m)"] = "Métrico (m)",
    ["Sound effects"] = "Efectos sonoros",
    ["Title music"] = "Música del título",
    ["Music"] = "Música",
    ["Play jukebox"] = "Poner la rocola",
    ["Music is off in Settings."] = "La música está desactivada en Opciones.",
    ["Now playing: %s"] = "Sonando: %s",
    ["Jukebox track unavailable."] = "Pista no disponible.",
    ["Haptics"] = "Vibración",
    ["Visual effects"] = "Efectos visuales",
    ["Wide camera"] = "Cámara panorámica",
    ["Camera field of view"] = "Campo visual",
    ["Crowd density"] = "Cantidad de peatones",
    ["Graphics detail"] = "Detalle gráfico",
    ["ON"] = "SÍ", ["OFF"] = "NO", ["LOW"] = "BAJO", ["FULL"] = "MÁXIMO",
    ["PLAIN"] = "SIMPLE", ["TEXTURED"] = "TEXTURAS",
    ["Walking and flight"] = "Caminar y volar",
    ["Bike throttle neutral"] = "Gas neutro de la bici",
    ["Bike throttle neutral captured."] = "Posición neutra de la bici guardada.",
    ["Stick dead zone"] = "Zona muerta",
    ["Primary action"] = "Acción principal",
    ["Launch / auto return"] = "Despegar / volver",
    ["Full map"] = "Mapa completo",
    ["Action / launch / map"] = "Acción / despegar / mapa",
    ["Gamepad"] = "Mando",
    ["Move with the right stick. Left yaw strafes on foot. Flight height is automatic."] =
        "Muévete con la palanca derecha. El giro izquierdo desplaza de lado a pie. La altura es automática.",
    ["WASD walks, rides and flies. Q/Z strafe on foot. Flight height is automatic."] =
        "WASD para caminar, pedalear y volar. Q/Z desplaza de lado a pie. La altura es automática.",
    ["Right stick flies. The left throttle can drive the e-bike after passing neutral."] =
        "Vuela con la palanca derecha. Activa el gas de la bici pasando por su punto neutro.",
    ["F again to auto-return and land."] = "Pulsa F de nuevo para volver y aterrizar.",
    ["Esc pauses. F3 shows metrics. F12 takes a screenshot."] = "Esc pausa. F3 muestra métricas. F12 toma una captura.",
    ["WHEEL  Navigate"] = "RUEDA  Navegar",
    ["ARROWS  Navigate"] = "FLECHAS  Navegar",
    ["Select"] = "Elegir", ["RTN  Back"] = "RTN  Atrás", ["ESC  Back"] = "ESC  Atrás",
    ["SAVE FROM A NEWER BUILD"] = "PARTIDA DE UNA VERSIÓN POSTERIOR",
    ["SAVE WRITE FAILED"] = "ERROR AL GUARDAR",
    ["$%d    %d SUBS"] = "$%d    %d SUBS",
    ["RADIO SETUP REQUIRED"] = "CONFIGURA LA RADIO",
    ["RF CHECK FAILED"] = "FALLÓ LA COMPROBACIÓN RF",
    ["An RF module is enabled."] = "Hay un módulo RF activado.",
    ["Could not verify both RF modules are off."] = "No se pudo verificar que los módulos RF estén apagados.",
    ["Set both to OFF in Model Setup"] = "Apaga ambos en Ajustes del modelo",
    ["Your USB Joystick model works with both modules off."] = "Tu modelo USB Joystick funciona con ambos módulos apagados.",
    ["Select this model in EdgeTX"] = "Selecciona este modelo en EdgeTX",
    ["Internal RF"] = "RF interna", ["External RF"] = "RF externa",
    ["Reopen Grand Theft Drone after switching both off."] = "Vuelve a abrir Grand Theft Drone después de apagar ambos.",
    ["Reopen Grand Theft Drone with that model selected."] = "Vuelve a abrir Grand Theft Drone con ese modelo seleccionado.",
    ["Exit to EdgeTX"] = "Salir a EdgeTX",
    ["Select a dedicated game model."] = "Selecciona un modelo para el juego.",
    ["Set Internal RF and External RF to OFF."] = "Desactiva RF interna y RF externa.",
    ["Exit to EdgeTX and reopen the tool."] = "Vuelve a EdgeTX y abre el juego de nuevo.",
    ["RTN  Exit"] = "RTN  Salir",
    ["Navigate to choose a benchmark. Select to run it."] = "Navega para elegir una prueba y selecciónala para ejecutarla.",
    ["COMPLETE"] = "HECHO", ["ACTIVE"] = "ACTIVA", ["LOCKED"] = "BLOQUEADO",
    ["AVAILABLE"] = "DISPONIBLE", ["OPTIONAL"] = "OPCIONAL", ["BEST %ds"] = "RÉCORD %d s",
    ["WAYPOINT"] = "DESTINO", ["Waypoint"] = "Destino", ["Waypoint set"] = "Destino marcado",
    ["Choose a destination"] = "Elige un destino",
    ["Pilot"] = "Piloto", ["Mission"] = "Misión",
    ["Bot's alley"] = "Callejón de Bot",
    ["JB's FPV Shop"] = "Tienda FPV de JB", ["JB'S FPV SHOP"] = "FPV DE JB",
    ["Mojo Lofts"] = "Edificio Mojo",
    ["Print Shop pickup"] = "La imprenta", ["Clear waypoint"] = "Quitar destino",
    ["READY"] = "LISTO", ["OWNED"] = "COMPRADO", ["MAX"] = "MÁX.",
    ["Battery"] = "Batería", ["Motors"] = "Motores", ["VTX"] = "VTX", ["Repair"] = "Reparar",
    ["Paint"] = "Pintura", ["STOCK"] = "ORIGINAL", ["ORANGE"] = "NARANJA", ["MINT"] = "MENTA", ["ROSE"] = "ROSA",
    ["Stock"] = "Original", ["Orange"] = "Naranja", ["Mint"] = "Menta", ["Rose"] = "Rosa",
    ["INDOOR"] = "INTERIOR", ["CINEMATIC"] = "CINEMÁTICO",
    ["AGILITY %d  SPEED %s"] = "AGILIDAD %d  VELOC. %s",
    ["RANGE %s  PACK %ds"] = "ALCANCE %s  BATERÍA %d s",
    ["CAMERA %d   PAYLOAD %d"] = "CÁMARA %d  CARGA %d",
    ["CONDITION %d%%"] = "ESTADO %d%%",
    ["Get a drone to change its paint."] = "Consigue un dron para cambiar la pintura.",
    ["Land before changing equipment."] = "Aterriza antes de cambiar el equipo.",
    ["Visit JB to purchase a drone."] = "Visita a JB para comprar un dron.",
    ["Talk to JB to receive the Tiny Whoop."] = "Habla con JB para conseguir el Tiny Whoop.",
    ["You need $%d."] = "Necesitas $%d.",
    ["%s equipped."] = "%s equipado.",
    ["%s paint applied."] = "Pintura aplicada: %s.",
    ["%s installed."] = "Mejora instalada: %s.",
    ["Drone repaired."] = "Dron reparado.",
    ["Service is available at JB's shop."] = "JB ofrece servicio en su tienda.",
    ["Maximum level installed."] = "Ya está al máximo nivel.",
    ["Everything is in working order."] = "Todo funciona bien.",
    ["NEW CONTACT"] = "NUEVO CONTACTO",
    ["YOU"] = "TÚ", ["FINISH"] = "TERMINAR", ["CONTINUE"] = "CONTINUAR",
    ["CASH"] = "DINERO", ["SUBSCRIBERS"] = "SUSCRIPTORES",
    ["ON FOOT"] = "A PIE", ["E-BIKE"] = "BICI", ["IN FLIGHT"] = "EN VUELO", ["NIGHT"] = "NOCHE",
    ["AUTO RETURN"] = "AUTO RETORNO", ["RETURNING"] = "VOLVIENDO",
    ["ALT"] = "ALT", ["SIG"] = "SEÑ", ["BATT"] = "BAT",
    ["IN BAND"] = "EN ZONA", ["CLIMB"] = "SUBE", ["DESCEND"] = "BAJA", ["TARGET BAND"] = "ZONA OBJETIVO",
    ["FIRST FLIGHT"] = "PRIMER VUELO", ["EXIT"] = "SALIDA",
    ["Launch"] = "Despegar", ["Return + land"] = "Volver y aterrizar",
    ["Returning to your pilot"] = "Volviendo al piloto",
    ["Fly through the lit frame"] = "Cruza el arco iluminado",
    ["Right stick / WASD to move"] = "Muévete con WASD o la palanca derecha",
    ["Right stick to move"] = "Muévete con la palanca derecha",
    ["Left throttle / R or V to adjust"] = "Ajusta con gas o R/V",
    ["Adjust the left throttle"] = "Ajusta la palanca de gas",
    ["Left stick sideways / Q and Z"] = "Gira con Q/Z o la palanca izquierda",
    ["Left stick sideways to turn"] = "Gira con la palanca izquierda",
    ["Center the sticks / release the keys"] = "Centra las palancas o suelta las teclas",
    ["Center the sticks and left throttle"] = "Centra las palancas y el gas",
    ["Center the left throttle to enable climb."] = "Centra el gas izquierdo para poder subir.",
    ["Move left throttle through %d%% to enable climb."] = "Pasa el gas por %d%% para poder subir.",
    ["Right stick moves in flight. %s returns and lands."] = "Palanca derecha para volar. %s vuelve y aterriza.",
    ["Where's Bot?"] = "¿Dónde está Bot?",
    ["Find Bot in the alley"] = "Busca a Bot en el callejón",
    ["Finish talking to Bot"] = "Termina de hablar con Bot",
    ["The Drone Chooses the Pilot"] = "El dron elige al piloto",
    ["Meet JB at the FPV shop"] = "Visita a JB en la tienda FPV",
    ["First Flight"] = "Primer vuelo", ["Practice inside JB's shop"] = "Practica en la tienda de JB",
    ["Explore Downtown"] = "Explora el centro",
    ["Underground Famous"] = "Fama subterránea",
    ["Choose a mission or explore Downtown"] = "Elige misión o explora el centro",
    ["Track"] = "Seguir", ["TRACKING"] = "EN SEGUIMIENTO", ["REPLAY"] = "REPETIR",
    ["Meet Chase Mojo at Mojo Lofts"] = "Busca a Chase Mojo en el edificio Mojo",
    ["Dumpster Diplomacy"] = "Diplomacia de callejón",
    ["Meet Bot in the alley"] = "Visita a Bot en el callejón",
    ["Find Bot's orange backpack"] = "Busca la mochila naranja de Bot",
    ["Pick up Bot's backpack"] = "Recoger la mochila de Bot",
    ["Return the backpack to Bot"] = "Devuelve la mochila a Bot",
    ["Backpack found. Bring it to Bot."] = "Mochila encontrada. Llévasela a Bot.",
    ["I subscribed back. Also, my orange backpack is missing. They were two separate decisions."] =
        "También me suscribí. Y se me perdió la mochila naranja. Fueron dos decisiones distintas.",
    ["Where'd you last have it? I know the alleys around here."] = "¿Dónde la viste por última vez? Conozco estos callejones.",
    ["Between Slice Joint and the old tape shop. Find it and I'll cover a pack and put your channel in my next video."] =
        "Entre Slice Joint y la tienda de cintas. Si la encuentras, te pago una batería y menciono tu canal en mi video.",
    ["Orange bag, up the alley. The new prop smell should be a clue."] =
        "Mochila naranja, por el callejón. El olor a hélice nueva te dará una pista.",
    ["You found it! Everything's here. Even the slice I was saving."] =
        "¡La encontraste! Aquí está todo, hasta la porción que me guardé.",
    ["Keep the slice. Send those viewers my way."] = "Quédate la porción. Mándame a esos espectadores.",
    ["Guerilla Whooping at Red Tag"] = "Vuelo clandestino en Red Tag",
    ["Whoop the Food Court"] = "Whoop en la zona de comidas",
    ["Guerilla whoop video headliner"] = "Estrella del whoop guerrillero",
    ["I scout the exit before I shoot the gap."] = "Busco primero la salida y luego vuelo por el hueco.",
    ["Ask Vega about the food court"] = "Pregunta a Vega por la zona de comidas",
    ["Talk to Vega FPV"] = "Hablar con Vega FPV",
    ["Launch a Tiny Whoop from the mat"] = "Despega con el Tiny Whoop desde la marca",
    ["Return to the launch mat"] = "Vuelve a la marca de despegue",
    ["Talk to Vega before launching."] = "Habla con Vega antes de despegar.",
    ["Equip the Tiny Whoop for this course."] = "Equipa el Tiny Whoop para el circuito.",
    ["Stand on the launch mat."] = "Ponte en la marca de despegue.",
    ["Course ready. Launch from the mat."] = "Circuito listo. Despega desde la marca.",
    ["Course incomplete. Relaunch from the mat."] = "Circuito incompleto. Vuelve a despegar desde la lona.",
    ["Course cleared. Vega has another line."] = "Circuito superado. Vega tiene otro recorrido.",
    ["Aisles cleared. Spider has a lead at Beer Goggles."] = "Circuito superado. Spider te espera en Beer Goggles.",
    ["Continue the main story to unlock this race"] = "Avanza en la historia principal para desbloquear esta carrera",
    ["I'm giving the store a break. Spider's got a pizza for Patch Alley over at Beer Goggles."] =
        "Voy a dejar descansar la tienda. Spider tiene una pizza para Patch Alley en Beer Goggles.",
    ["We're giving the store a breather. Check back later for the checkout line."] =
        "Vamos a darle un respiro a la tienda. Vuelve más adelante para el circuito de cajas.",
    ["You made it through the interview. I've got a faster line across the cafe and past checkout."] =
        "Ya saliste del interrogatorio. Tengo un circuito más rápido que pasa por la cafetería y las cajas.",
    ["Food court cleared."] = "Circuito de comidas superado.",
    ["Food court rematch complete."] = "Revancha de comidas superada.",
    ["Downtown missions are open. Check Missions."] = "Ya hay encargos en el centro. Abre Misiones.",
    ["I'm Vega. This is our club's indoor session. The cone lane is ours today."] =
        "Soy Vega. Hoy vuela nuestro club bajo techo. El circuito de conos es nuestro.",
    ["I saw those three frames from the door. Mind if I put a clean run on camera?"] =
        "Vi esos tres arcos desde la puerta. ¿Te importa si grabo una vuelta limpia?",
    ["All yours. Tiny Whoop, launch mat, gates A through C. Land back at the mat and I'll pay for the run."] =
        "Todo tuyo. Tiny Whoop, zona de despegue y arcos A a C. Aterriza en la zona y te pago la vuelta.",
    ["Clean as hell. The food court line runs four gates. Tight at the corners, roomy over the tables."] =
        "Limpísima. El circuito de comidas tiene cuatro arcos. Curvas cerradas y más espacio sobre las mesas.",
    ["If I get that last turn in one take, that's the thumbnail."] =
        "Si saco la última curva de una toma, de ahí sale la miniatura.",
    ["You see mint, you've got height. Take your time and bring it home."] =
        "Con el arco verde vas bien de altura. Tómate tu tiempo y tráelo de vuelta.",
    ["The mat's yours. Run it again if you've got another line in mind."] =
        "La zona es tuya. Repite el circuito si se te ocurre otra trazada.",
    ["Launch the Tiny Whoop"] = "Despega con el Tiny Whoop",
    ["Fly away from your pilot"] = "Aléjate del piloto",
    ["Reach the marked altitude band"] = "Sube a la zona de altura marcada",
    ["Turn the drone's camera"] = "Gira la cámara del dron",
    ["Hover in place"] = "Mantén el dron quieto",
    ["Fly through the next gate"] = "Cruza el siguiente arco",
    ["Fly through the next checkpoint"] = "Pasa por el siguiente punto de control",
    ["Return and land by your pilot"] = "Vuelve y aterriza junto al piloto",
    ["Check the rattling dumpster"] = "Mira el contenedor que hace ruido",
    ["SUBSCRIBE"] = "SUSCRIBIRME",
    ["Talk to Botshredder"] = "Hablar con Botshredder",
    ["Talk to JB"] = "Hablar con JB", ["Open garage"] = "Abrir el garaje",
    ["Exit to Downtown"] = "Salir al centro", ["Enter JB's FPV Shop"] = "Entrar a la tienda FPV",
    ["Pick up Chase's cable"] = "Recoger el cable de Chase",
    ["Deliver cable"] = "Entregar cable", ["Talk to Chase Mojo"] = "Hablar con Chase Mojo",
    ["Dismount e-bike"] = "Bajar de la bici", ["Ride e-bike"] = "Subir a la bici",
    ["Ask about Bot"] = "Preguntar por Bot", ["Talk to pedestrian"] = "Hablar con un peatón",
    ["Cable Management"] = "Gestión de cables", ["CABLE MANAGEMENT"] = "GESTIÓN DE CABLES",
    ["Pick up Chase's cable at the print shop"] = "Recoge el cable en la imprenta",
    ["Bring Chase his USB cable"] = "Lleva a Chase su cable USB",
    ["Critical battery. Auto-return engaged."] = "Batería crítica. Regreso automático activado.",
    ["Battery low. Return to pilot."] = "Batería baja. Vuelve al piloto.",
    ["Weak flight signal. Fly back toward your pilot."] = "Señal del dron débil. Vuela de vuelta hacia el piloto.",
    ["Flight signal lost. Auto-return engaged."] = "Señal del dron perdida. Regreso automático activado.",
    ["Battery exhausted"] = "Batería agotada", ["Whoop recovered"] = "Whoop recuperado",
    ["First flight logged. Check Missions."] = "Primer vuelo registrado. Consulta Misiones.",
    ["Fresh battery. You're good to go."] = "Batería nueva. Todo listo.",
    ["Visit JB to get your first drone."] = "Visita a JB para conseguir tu primer dron.",
    ["JB set up your first flight inside the shop."] = "JB preparó tu primer vuelo dentro de la tienda.",
    ["LIVE"] = "EN VIVO",
    ["VIDEO PUBLISHED"] = "VIDEO PUBLICADO", ["RAD %d/100"] = "ESTILO %d/100",
    ["%d VIEWS / +%d SUBS"] = "%d VISTAS / +%d SUBS",
    ["Line +%d   Control +%d"] = "Trazada +%d   Control +%d",
    ["Landing +%d"] = "Aterrizaje +%d", ["Penalty -%d"] = "Penalización -%d",
    ["Repairs -$%d"] = "Reparación -$%d", ["PERSONAL BEST"] = "RÉCORD PERSONAL",
    ["%d TOTAL SUBS"] = "%d SUBS EN TOTAL",
    ["+$%d   +%d SUBS"] = "+$%d   +%d SUBS",
    ["+$%d   +%d MISSION SUBS"] = "+$%d   +%d SUBS DE MISIÓN",
    ["JOB COMPLETE"] = "TRABAJO COMPLETADO",
    ["Practice flight"] = "Vuelo de práctica", ["Crash reel"] = "Video del choque",
    ["Cut short"] = "Vuelo interrumpido", ["Gate run"] = "Vuelta por los arcos",
    ["Alley gap"] = "Por el callejón", ["Rooftop skim"] = "Rozando azoteas",
    ["Did you just monetize a USB cable?"] = "¿Acabas de monetizar un cable USB?",
    ["Alley freestyle"] = "Estilo libre de callejón",
    ["Always broadcasting"] = "Siempre en directo",
    ["The lid is soundproof if you close it."] = "Si cierras la tapa, no se oye nada.",
    ["Chat, that's a confirmed second location!"] = "¡Chat, segundo sitio confirmado!",
    ["Shop owner and flight coach"] = "Dueño de tienda e instructor",
    ["Good props are cheaper than good excuses."] = "Las buenas hélices cuestan menos que las buenas excusas.",
    ["Pilot with a plus-one"] = "Piloto con acompañante",
    ["Mika and I are kind of a package deal."] = "Mika y yo venimos en el mismo paquete.",
    ["Here for her own reasons"] = "Aquí por sus propios motivos",
    ["You can just say I. It's allowed."] = "Puedes hablar en primera persona. Se permite.",
    ["Botshredder? Want a hand with that lid?"] = "¿Botshredder? ¿Te sujeto la tapa?",
    ["Hang on. I found a crust with cheese on it. That's lunch and a side."] =
        "Espera. Encontré un borde de pizza con queso. Eso es un plato con guarnición.",
    ["Live chat, Bot's got a food sponsor. Slice Joint just doesn't know it yet."] =
        "Chat, Bot ya tiene patrocinador de comida. Slice Joint todavía no se ha enterado.",
    ["I saw you rip past the laundromat. There's a gap behind it I walk past every day. I want to fly that."] =
        "Te vi pasar volando a toda pastilla por la lavandería. Detrás hay un hueco por el que paso a diario. Quiero volar por ahí.",
    ["Over the dryer vent? My first quad's still stuck in the grille. I posted the run where I made it."] =
        "¿Por encima del respiradero? Mi primer dron sigue atascado en la rejilla. Subí el vuelo en el que sí lo logré.",
    ["Found it. Subscribed. Who can get me flying?"] = "Ya lo encontré. Me suscribí. ¿Quién puede ayudarme a empezar a volar?",
    ["Go to JB's FPV Shop. Tell him I sent you. He'll get you in the air."] =
        "Ve a la tienda FPV de JB. Dile que vas de mi parte. Él te pondrá a volar.",
    ["Thanks, Bot. Next time I'll bring a slice."] = "Gracias, Bot. La próxima te traigo una porción.",
    ["Bot sent you? Last time he paid me in arcade tokens. Okay, let's see what fits."] =
        "¿Te manda Bot? La última vez me pagó con fichas de recreativa. A ver qué te va bien.",
    ["This one's got a custom tune. I call it Low Expectations."] = "Este lleva ajuste personalizado. Lo llamo Bajas Expectativas.",
    ["That screw took a cleaner line than I could. Want me to grab it?"] = "Ese tornillo trazó mejor que yo. ¿Lo recojo?",
    ["That's technically a feature. Try the one in the little box."] = "Técnicamente es una función. Prueba el de la caja pequeña.",
    ["I know that sound. I'm setting this one back down, nice and slow."] = "Conozco ese ruido. Voy a dejarlo en su sitio, despacito.",
    ["Curious. Very curious."] = "Curioso. Muy curioso.",
    ["Is the glow extra, or do I get to try it through those gates?"] = "¿El brillo cuesta más o puedo probarlo por los arcos?",
    ["The drone chooses the pilot. The warranty department chooses whether to answer."] =
        "El dron elige al piloto. El departamento de garantía elige si contesta.",
    ["What's the damage? I've got a little cash set aside."] = "¿Cuánto duele? Tengo algo ahorrado.",
    ["Thanks, JB. If I can link those three gaps clean, I've got my first video."] =
        "Gracias, JB. Si enlazo limpios esos tres pasos, ya tengo mi primer video.",
    ["Mika and I need a USB data cable for the quad. I left mine at the last spot. The Print Shop set one aside."] =
        "Mika y yo necesitamos un cable de datos USB para el dron. Dejé el mío donde volamos la última vez. En la imprenta nos guardaron uno.",
    ["I got both of us and three quads home. Apparently the cable didn't make the cut."] =
        "Nos traje a casa a los dos y a tres drones. Por lo visto, el cable se quedó fuera de la lista.",
    ["Mika and I put a hundred aside for the pickup. That little cable's all that's keeping me on the ground."] =
        "Mika y yo apartamos cien para la recogida. Ese cablecito es lo único que me tiene en tierra.",
    ["Mika and I will be here when you get back from the print shop."] = "Mika y yo estaremos aquí cuando vuelvas de la imprenta.",
    ["The cable's under Chase Mojo. The pickup's out front."] =
        "El cable está a nombre de Chase Mojo. Se recoge en la entrada.",
    ["Mika and I knew you'd come through. Thanks for the cable."] = "Mika y yo sabíamos que no fallarías. Gracias por el cable.",
    ["Chase called three times to make sure you got it. They started answering 'Yes, Chase.'"] =
        "Chase llamó tres veces para asegurarse de que lo recogieras. Ya descolgaban diciendo «Sí, Chase».",
    ["We've got a parts run for JB once the box is ready. Go meet the picnic group at /r/fpv Park, then find us outside CNC Bros."] =
        "Tenemos una entrega para JB en cuanto esté lista la caja. Ve a conocer al grupo del pícnic en /r/fpv Park y luego búscanos frente a CNC Bros.",
    ["Mika and I are waiting on JB's parts from CNC Bros. Have you met the picnic group at /r/fpv Park?"] =
        "Mika y yo esperamos las piezas de JB de CNC Bros. ¿Ya conociste al grupo del pícnic en /r/fpv Park?",
    ["Look for the picnic table. They brought a toolbox, so I assume somebody forgot lunch."] =
        "Busca la mesa de pícnic. Trajeron una caja de herramientas, así que alguien se habrá olvidado del almuerzo.",
    ["I'm going to get coffee. This is news to him."] = "Voy a tomar un café. Se acaba de enterar.",
    ["I subscribed back. If a mysterious account named Bin Dinner shows up, that's me."] =
        "También me suscribí. Si aparece una cuenta llamada Cena del Contenedor, soy yo.",
    ["The garage is open. Good props are cheaper than good excuses."] =
        "El garaje está abierto. Las buenas hélices cuestan menos que las buenas excusas.",
    ["Bot? Check the alley behind Slice Joint. Follow the rattling."] =
        "¿Bot? Mira en el callejón detrás de Slice Joint. Sigue el ruido.",
    ["Someone's livestreaming a dumpster. You've got a lead."] = "Alguien transmite desde un contenedor. Ya tienes una pista.",
    ["I already reported that trash can. I stand by my decision."] = "Ya denuncié ese contenedor. Mantengo mi postura.",
    ["Does it have obstacle avoidance?"] = "¿Tiene sistema anticolisión?",
    ["I spent four grand. It flies itself."] = "Me gasté cuatro mil. Vuela solo.",
    ["This sidewalk is private property!"] = "¡Esta acera es propiedad privada!",
    ["I don't consent to being filmed."] = "No doy permiso para que me grabes.",
    ["I'm calling somebody."] = "Voy a llamar a alguien.",
    ["Just one more battery."] = "Solo una batería más.",
    ["My rates are a personal matter."] = "Mis rates son asunto mío.",
    ["That ain't scale, brother."] = "Eso no está a escala, colega.",
    ["Source?"] = "¿Fuente?",
    ["Technically, that's not freestyle."] = "Técnicamente, eso no es freestyle.",
    ["Have you tried reading the wiki?"] = "¿Has probado a leer la wiki?",
    ["Is that thing filming me?"] = "¿Eso me está grabando?",
    ["It weighs twenty grams. Breathe."] = "Pesa veinte gramos. Respira.",
    ["Where's your spotter?"] = "¿Dónde está tu observador?",
    ["You can't fly here!"] = "¡No puedes volar aquí!",
    ["Turn that camera off. I know my rights."] = "Apaga esa cámara. Conozco mis derechos.",
    ["Good luck finding that prop at night."] = "Suerte buscando esa hélice de noche.",
    ["RGB LEDs make it fly faster."] = "Los LED RGB hacen que vuele más rápido.",
    ["SOMEBODY CLIP THAT SHIT!"] = "¡QUE ALGUIEN GRABE ESA MIERDA!",
    ["CHAT, THAT'S A FINANCIAL DISASTER!"] = "¡CHAT, ESO ES UN DESASTRE FINANCIERO!",
}

for key, value in pairs(require("data.encounters_es")) do strings[key] = value end
for key, value in pairs(require("data.jb_demo_es")) do strings[key] = value end
for key, value in pairs(require("data.expansion_es")) do strings[key] = value end
strings["Back"] = "Atrás"
strings["STICK / WHEEL"] = "PALANCA / RUEDA"
strings["STICK / ARROWS"] = "PALANCA / FLECHAS"
strings["IN PROGRESS"] = "EN CURSO"
strings["Choose a mission or explore LiPo City"] = "Elige una misión o explora LiPo City"
strings["Print Shop"] = "Imprenta"
strings["Pick up Chase's cable at the Print Shop"] = "Recoge el cable de Chase en la imprenta"
strings["Cable picked up. Return to Chase at Mojo Lofts."] = "Cable recogido. Vuelve con Chase al edificio Mojo."
strings["Launch loaner"] = "Despegar con el dron de prueba"
strings["Finish First Flight"] = "Termina Primer Vuelo"
strings["RTN PAUSE"] = "RTN PAUSA"
strings["ESC PAUSE"] = "ESC PAUSA"
strings["HOLD OK"] = "OK LARGO"
strings["HOLD OK  Back"] = "OK LARGO  Atrás"
strings["AUTO HEIGHT"] = "ALTURA AUTO"
strings["Follow the arrows through the lit gate"] = "Sigue las flechas hacia la puerta iluminada"
strings["Right stick flies the lap. Height is automatic."] = "Vuela con la palanca derecha. Altura automática."
strings["WASD flies the lap. Height is automatic."] = "Vuela con WASD. La altura es automática."
strings["Riding e-bike"] = "Bici en marcha"
strings["Conversations"] = "Conversaciones"
strings["CONVERSATIONS"] = "CONVERSACIONES"
strings["Conversation"] = "Conversación"
strings["ROUTE TO"] = "RUTA A"
strings["SET WAYPOINT"] = "MARCAR DESTINO"
strings["NEW"] = "NUEVA"
strings["VISITED"] = "OÍDA"
strings["Exit to LiPo City"] = "Salida a LiPo City"
strings["Follow the blue route to the Print Shop."] = "Sigue la ruta azul hasta la imprenta."
strings["Use action outdoors to get on your e-bike. It'll save you a walk."] =
    "En la calle, pulsa Acción para subir a la bici. Te ahorras la caminata."
strings["Follow the blue route to the Print Shop. Take the cable from the pickup spot out front."] =
        "Sigue la ruta azul hasta la imprenta. Recoge el cable en el punto de entrega de la entrada."
strings["Right stick flies. %s returns and lands."] = "Vuela con la palanca derecha. %s vuelve y aterriza."
strings["WASD flies. %s returns and lands."] = "Vuela con WASD. %s vuelve y aterriza."
strings["Red Tag Superstore"] = "Hipermercado Red Tag"
strings["Red Tag service lanes"] = "Carriles de servicio de Red Tag"
strings["RED TAG SUPERSTORE"] = "HIPERMERCADO RED TAG"
strings["Enter Red Tag"] = "Entrar a Red Tag"
strings["RED TAG OPEN"] = "RED TAG ABIERTO"
strings["Meet Vega FPV at Red Tag"] = "Encuentra a Vega FPV en Red Tag"
strings["Ask Vega about the checkout lap"] = "Pregunta a Vega por el circuito de cajas"
strings["I'm Vega. Store's open. Those are shoppers and that's the real checkout line. We do not have permission."] =
    "Soy Vega. La tienda está abierta. Son clientes y esta es la cola de verdad. No tenemos permiso."
strings["So this is guerrilla whooping. I can get a clean lap on camera without buzzing somebody's cart."] =
    "Así es el whoop de guerrilla. Puedo grabar una vuelta limpia sin pasar rozando ningún carrito."
strings["Follow the arrows in your feed. Three laps around the shelves. Give people room and land if staff calls it."] =
    "Sigue las flechas de la cámara. Tres vueltas a los estantes. Deja espacio a la gente y aterriza si te lo piden."
strings["Clean as hell. The cafe's busy now. This one cuts across the aisles and loops past checkout."] =
    "Qué limpio. El café está lleno. Este circuito cruza los pasillos y pasa por las cajas."
strings["Three laps. You brought the Battery +2 pack. The carts still have the right of way."] =
    "Tres vueltas. Ya traes la batería +2. Los carros siguen teniendo preferencia."
strings["The checkout line takes three laps. Get Battery +2 for your Tiny Whoop at JB's and come back."] =
    "El circuito de cajas tiene tres vueltas. Mejora la batería del Tiny Whoop a +2 en casa de JB y vuelve."
strings["Get three laps past checkout in one take. The Tiny Whoop needs Battery +2."] =
    "Haz tres vueltas por las cajas de una toma. El Tiny Whoop necesita Batería +2."
strings["Film two laps through the store aisles during opening hours."] =
    "Graba dos vueltas entre los pasillos durante el horario de apertura."
strings["THE FAA"] = "LA FAA"
strings["Goal"] = "Meta"
strings["+%d SUBS"] = "+%d SUBS"
strings["Bench Queue"] = "Banco de reparaciones"
strings["Use the repair station at JB's FPV Shop"] = "Usa el puesto de reparación de JB"
strings["Work JB's flight-controller repair queue. $150 a board and $25 extra for a clean pass."] =
    "Repara las placas de JB. Gana $150 por placa y $25 más por un trabajo limpio."
strings["Solder a flight controller at the repair station"] = "Suelda una controladora en el banco"
strings["Start bench repair"] = "Empezar la reparación"
strings["Solder"] = "Soldar"
strings["JOINT %d/%d"] = "PUNTO %d/%d"
strings["Right stick moves the iron."] = "Mueve el soldador con la palanca derecha."
strings["Cancel order"] = "Cancelar encargo"
strings["WASD or right stick moves the iron."] = "Mueve el soldador con WASD o la palanca derecha."
strings["Line up the iron with the highlighted pad."] = "Alinea el soldador con el punto iluminado."
strings["Cold joint. Try that pad again."] = "Soldadura fría. Prueba ese punto otra vez."
strings["Joint set. Move to the next pad."] = "Punto soldado. Ve al siguiente."
strings["Board repaired. Clean solder bonus."] = "Placa reparada. Extra por soldadura limpia."
strings["Board repaired. JB restocked the queue."] = "Placa reparada. JB ha traído más."
strings["Side Door Footage"] = "Tomas del almacén"
strings["Circle Mostly Declared Imports and record six moving angles for Bot's client."] =
    "Rodea Mostly Declared Imports y graba seis ángulos en movimiento para el cliente de Bot."
strings["Meet Bot at the dockside pullout"] = "Busca a Bot junto al muelle"
strings["Hear Bot's private filming offer"] = "Escucha el encargo privado de Bot"
strings["Sweep toward the west corner"] = "Dirígete hacia la esquina oeste"
strings["Glide past the loading doors"] = "Planea frente a las puertas de carga"
strings["Hold the east wall in frame"] = "Mantén la pared este en cuadro"
strings["Bank onto the roofline"] = "Gira hacia el tejado"
strings["Track the north wall"] = "Sigue la pared norte"
strings["Peel away past the west corner"] = "Sal por la esquina oeste"
strings["Keep moving through the window"] = "Sigue volando por la zona de grabación"
strings["Recording the pass"] = "Grabando la pasada"
strings["Move clear of the roofline."] = "Aléjate de los tejados."
strings["%d / %d TAKES"] = "%d / %d TOMAS"
strings["A buyer wants to see what goes in and out of Mostly Declared Imports. Two eighty-five if you cover every side of the building."] =
    "Un cliente quiere ver qué entra y sale de Mostly Declared Imports. Doscientos ochenta y cinco si grabas todos los lados del edificio."
strings["Start on the loading doors and circle the warehouse. Keep it in frame through all six windows. Give each recording bar time to fill."] =
    "Empieza en las puertas de carga y rodea el almacén. Mantenlo en cuadro en las seis zonas. Dale tiempo a cada barra para llenarse."
strings["BREAKWATER ROCK WALL"] = "MURO DEL ROMPEOLAS"
strings["Wait for the camera height to settle"] = "Espera a que se estabilice la altura"
strings["Return to deliver the recording"] = "Vuelve a entregar la grabación"
strings["Private footage delivered."] = "Grabación privada entregada."
strings["Featured upload."] = "Vídeo destacado."
strings["Launch a Tiny Whoop from the pickup mat"] = "Despega con el Tiny Whoop desde la alfombra de recogida"
strings["Is the checkout line moving?"] = "¿Avanza la cola de la caja?"
strings["My cart's right behind you."] = "Tengo el carrito justo detrás de ti."
strings["Was that a toy up there?"] = "¿Eso de ahí arriba era un juguete?"
strings["Did you find the batteries?"] = "¿Encontraste las pilas?"
strings["Can you see anything in those goggles?"] = "¿Ves algo con esas gafas?"
strings["Are those aisle signs still in the right order?"] = "¿Siguen en orden los carteles de los pasillos?"
strings["Store security called it. Return to the mat."] = "Seguridad ha parado el vuelo. Vuelve a la alfombra."
strings["Give shoppers room. Store security is watching."] = "Deja espacio a los clientes. Seguridad está mirando."
strings["Rush Delivery"] = "Entrega urgente"
strings["Ask Chase about a rush delivery"] = "Pregunta a Chase por una entrega urgente"
strings["Complete Cable Management"] = "Completa Gestión de cables"
strings["Meet Chase and Mika outside CNC Bros"] = "Busca a Chase y Mika frente a CNC Bros"
strings["CNC Bros curb"] = "Acera de CNC Bros"
strings["Pick up the parts at the curb while mounted"] = "Recoge las piezas en la acera sin bajarte de la bici"
strings["Walk to a street or sidewalk to ride."] = "Ve a una calle o acera para subirte a la bici."
strings["E-bikes stay on streets and sidewalks."] = "La bici solo va por calles y aceras."
strings["Dismount here and continue on foot."] = "Bájate aquí y sigue a pie."
strings["Get on your e-bike before picking up the parts."] = "Sube a la bici antes de recoger las piezas."
strings["Deliver the parts to JB's house"] = "Lleva las piezas a casa de JB"
strings["Pick up parts and start timer"] = "Recoger piezas e iniciar el reloj"
strings["Hand parts to JB"] = "Entregar las piezas a JB"
strings["Parts delivered to JB."] = "Piezas entregadas a JB."
strings["Express bonus +$120"] = "Bono exprés +$120"
strings["BONUS %.1fs"] = "BONO %.1fs"
strings["BASE PAY"] = "PAGO BASE"
strings["Mika and I have a parts box for JB. He's home in Cedar Heights."] =
    "Mika y yo tenemos una caja de piezas para JB. Está en su casa en Cedar Heights."
strings["$120 for the drop. Get it there in forty-two seconds and I'll double it."] =
    "Te doy $120 por la entrega. Si llegas en cuarenta y dos segundos, te pago el doble."
strings["Mika picked the curb west of CNC Bros. Meet us there on your e-bike. Taking the box starts the clock."] =
        "Mika eligió el bordillo al oeste de CNC Bros. Ve en bici eléctrica. Al recoger la caja arranca el reloj."
strings["Mika and I can line up another parts run. Track Rush Delivery on your mission board if you want it."] =
        "Mika y yo podemos preparar otra entrega de piezas. Si te apetece, marca Entrega urgente en el tablón de misiones."
strings["There they are. I was about to build this thing with spare screws from my toaster."] =
    "Ya están aquí. Iba a montar esto con tornillos de repuesto de mi tostadora."
strings["The box for JB just came in. Find us outside CNC Bros if you want another paid run."] = "Acaba de llegar la caja para JB. Búscanos frente a CNC Bros si quieres otro encargo pagado."
strings["Mika says JB's waiting for the box you've got. Cedar Heights, up the dirt driveway."] = "Mika dice que JB espera la caja que llevas. En Cedar Heights, sube por el camino de tierra."
strings["Camera aiming"] = "Apuntar la cámara"
strings["Aim the camera during filming and freestyle flights."] = "Apunta la cámara al grabar y volar en estilo libre."
strings["LEFT YAW"] = "GIRO IZQ."
strings["Left yaw aims the camera."] = "Apunta con el giro izquierdo."
strings["Q / Z aim the camera."] = "Apunta la cámara con Q / Z."
strings["AIM CAMERA"] = "APUNTA LA CÁMARA"
strings["CAMERA ALIGNED"] = "CÁMARA ALINEADA"
strings["LAP %d/%d"] = "VUELTA %d/%d"
strings["Ride your e-bike across Ridgeway Bridge."] = "Cruza el puente Ridgeway con la bici eléctrica."
strings["RC BUGGY"] = "BUGGY RC"
strings["Skynet Arena"] = "Arena Skynet"
strings["Bash & Break RC Track"] = "Circuito RC de Bash & Break"
strings["Crosswind Field"] = "Campo Crosswind"
strings["Slatewash freestyle"] = "Estilo libre en Slatewash"
strings["SPIDER / LIVE"] = "SPIDER / EN VIVO"
strings["BATT %d%%"] = "BATERÍA %d%%"
strings["QUALIFY %ds"] = "CLASIF. %d s"
strings["RAD %d / BEAT %d"] = "RAD %d / SUPERA %d"
strings["Under 10 seconds. Clip skipped."] = "Menos de 10 segundos. Vídeo omitido."
strings["JB just uploaded a deep dive on one tick in a gyro log."] = "JB acaba de publicar un análisis de una sola muestra del registro del giroscopio."
strings["FrankieFPV dropped a drift chase. He loses the car in smoke and finds it at the next apex."] =
    "FrankieFPV publicó una persecución de derrapes. Pierde el coche entre el humo y lo recupera en la siguiente curva."
strings["Blue Beast chased a snowmobile. Shaggs held the shot through a whiteout. Does that lens have defrost?"] =
    "Blue Beast siguió una moto de nieve. Shaggs mantuvo el plano en plena nube blanca. ¿Ese objetivo tiene desempañador?"
strings["Flick FPV dropped a train chase. I thought it was full-size until he passed a bottle cap."] =
    "Flick FPV subió un vídeo persiguiendo a un tren. Me pareció de tamaño real hasta que el dron pasó junto a un tapón de botella."
strings["Capt Vanny threaded a moving stage set. The door shut behind his quad right on the orchestra's downbeat."] =
    "El Capitán Vanny se coló por un decorado en movimiento. La puerta se cerró tras el dron justo en el primer tiempo del compás."
strings["New JB video. He weighed three brands of heat shrink."] = "Nuevo vídeo de JB. Pesó tres marcas de tubo termorretráctil."
strings["JB's new upload is 'UART or UARN'T?' The pad says TX. The scope says otherwise."] =
    "El nuevo vídeo de JB es «UART or UARN'T?». La placa dice TX. El osciloscopio discrepa."
strings["New JB upload. One frame, four ways to route a zip tie."] = "Nuevo vídeo de JB. Un chasis, cuatro formas de pasar una brida."
strings["Mission complete."] = "Misión completada."
strings["DJX Mavix. The DJX ViewLink does the sticks, the framing, and most of my personality."] =
    "DJX Mavix. El mando DJX ViewLink controla los sticks, el encuadre y casi toda mi personalidad."
strings["Call me when it flies a gap that isn't in the brochure."] = "Avísame cuando pase por un hueco que no salga en el folleto."
strings["Looks clean. I like earning the second take."] = "Quedó limpio. A mí me gusta ganarme la segunda toma."
strings["Anybody got a spare RadioKing?"] = "¿Alguien tiene un RadioKing de sobra?"
strings["LANGUAGE"] = "IDIOMA"
strings["ACTIVE JOB"] = "MISIÓN ACTIVA"
strings["NEXT LEAD"] = "SIGUIENTE PISTA"
for _, mod in ipairs({ "data.airspace_es", "data.rc_es", "data.campaign_es" }) do
    for key, value in pairs(require(mod)) do strings[key] = value end
end
strings["Main story"] = "Historia principal"
strings["MAIN STORY"] = "HISTORIA PRINCIPAL"
strings["CHAPTER 1 COMPLETE"] = "CAPÍTULO 1 COMPLETO"
strings["Chapter 2 is coming. Scan for updates."] = "Se acerca el capítulo 2. Escanea para ver novedades."
strings["Fixed-wing controls"] = "Controles de ala fija"
strings["Bank + pitch"] = "Alabeo y cabeceo"
strings["Hold R to add power. Hold V to reduce it."] = "R sube la potencia. V la reduce."
strings["A / D bank. S lifts the nose. W lowers it."] = "A y D inclinan. S levanta el morro. W lo baja."
strings["After the last arch, follow the runway arrow. Slow down and gently lower the nose."] = "Tras el último arco, sigue la flecha de la pista. Reduce la velocidad y baja el morro suavemente."
strings["NEW FACTION"] = "NUEVA FACCIÓN"
strings["YOUR BACKYARD. OUR AIRSPACE."] = "TU PATIO. NUESTRO ESPACIO AÉREO."
strings["We heard somebody having fun."] = "Oímos que alguien se estaba divirtiendo."
strings["ARCHIVE TERMINAL"] = "TERMINAL DEL ARCHIVO"
strings["Watch the sequence"] = "Memoriza la secuencia"
strings["Repeat the sequence"] = "Repite la secuencia"
strings["Signal rejected. Watch again."] = "Señal rechazada. Mira otra vez."
strings["Hold the ball inside the ring"] = "Mantén la bola dentro del aro"
strings["Round %d / %d"] = "Ronda %d / %d"
strings["%d / %d SUBS"] = "%d / %d SUSCRIPTORES"
strings["Reach 2,500 subs"] = "Llega a 2500 subs"
strings["Reach 1,800 subs for Creator Row"] = "Llega a 1800 subs para Creator Row"
strings["%s. %d / %d subs."] = "%s. %d / %d subs."
strings["First clear pays $%d."] = "El primer éxito paga $%d."
strings["$%d and a featured upload."] = "$%d y un vídeo destacado."
strings["Return and land to post the video"] = "Vuelve y aterriza para publicar el vídeo"
strings["Keep flying to record 10 seconds"] = "Sigue volando hasta grabar 10 segundos"
strings["The upload needs 10 seconds of piloted footage. Try another take."] = "Necesitas 10 segundos de vuelo pilotado. Haz otra toma."
strings["Flying credentials"] = "Experiencia de vuelo"
strings["Raise cash"] = "Consigue dinero"
strings["Earn subs"] = "Gana subs"
strings["Goal reached"] = "Meta alcanzada"
strings["Cinewhoop $%d or Five-inch $%d at JB's."] = "Cinewhoop $%d o cinco pulgadas $%d en lo de JB."
strings["Try Bench Queue, Chase's deliveries, or Side Door Footage."] =
    "Prueba el banco de reparaciones, los repartos de Chase o las tomas del almacén."
strings["%s. $%d / $%d. Try Bench Queue or Rush Delivery."] =
    "%s. $%d / $%d. Prueba el banco de reparaciones o el reparto exprés."
strings["%d to go. Post 10+ second flights or finish new FPV and RC events."] = "Faltan %d. Publica vuelos de al menos 10 s o completa nuevas pruebas FPV y RC."
strings["Raise $700 for the Last Pack Cup"] = "Consigue $700 para la Last Pack Cup"
strings["%s. $%d / $%d. Try Rush Delivery or Bash & Break."] = "%s. $%d / $%d. Prueba Entrega urgente o Bash & Break."
strings["Discover Reddit Park"] = "Descubre el parque Reddit"
strings["See who's hanging out at the picnic area."] = "Mira quién está en la zona de pícnic."
strings["Finish your visit to /r/fpv park"] = "Termina tu visita al parque /r/fpv"
strings["Ask JB for work"] = "Pídele trabajo a JB"
strings["First flight logged. Ask JB about paid work."] = "Primer vuelo registrado. Pídele a JB un trabajo pagado."
strings["Chat wants in on that park debate. Go sub to our pilot! +%d subs."] = "El chat quiere sumarse al debate del parque. ¡Suscríbanse a nuestro piloto! +%d subs."
strings["Leftovers"] = "Comida para llevar"
strings["Bring the food in Leftovers"] = "Entrega la comida en Comida para llevar"
strings["Clear the first Red Tag race to unlock Leftovers."] = "Termina la primera carrera de Red Tag para abrir Comida para llevar."
strings["Pick up Leftovers from Spider at Beer Goggles."] = "Recoge la comida de Spider en Beer Goggles."
strings["Get Spider's pizza at Beer Goggles"] = "Recoge la pizza de Spider en Beer Goggles"
strings["Pick up Spider's pizza"] = "Recoger la pizza de Spider"
strings["Deliver Leftovers to Patch Alley."] = "Entrega la comida en el callejón Patch."
strings["Main menu"] = "Menú principal"
strings["SAVE SLOTS"] = "PARTIDAS GUARDADAS"
strings["Slot %d"] = "Partida %d"
strings["Empty slot"] = "Ranura vacía"
strings["Playtime"] = "Tiempo jugado"
strings["Choose a save slot"] = "Elige una partida"
strings["Choose a slot for a new game"] = "Elige una ranura para la partida nueva"
strings["MAP DESTINATIONS"] = "DESTINOS DEL MAPA"
strings["Route to map center"] = "Ruta al centro del mapa"
strings["Center on pilot"] = "Centrar en el piloto"
strings["Places"] = "Lugares"
strings["Choose a place"] = "Elige un lugar"
strings["YAW / WHEEL  Zoom"] = "GUIÑADA / RUEDA  Zoom"
strings["STICK  Pan"] = "PALANCA  Desplazar"
strings["Long walk? Press Action to ride your e-bike."] = "¿Paseo largo? Pulsa Acción para subir a la bici."
strings["Start ride"] = "Empezar a rodar"
strings["First ride - Move with the right stick."] = "Primer paseo - Muévete con la palanca derecha."
strings["First ride - Move with either stick."] = "Primer paseo - Usa cualquiera de las palancas."
strings["First ride - Move with WASD."] = "Primer paseo - Muévete con WASD."
strings["Dismount your e-bike to launch."] = "Baja de la bici para despegar."
strings["Sidewalk ends. Ride your e-bike across."] = "Aquí acaba la acera. Cruza en bici eléctrica."
strings["Finish Leftovers in Patch Alley"] = "Termina Comida para llevar en Patch Alley"
strings["Good news, chat. Everybody left the meetup before the second pizza order showed up."] = "Buenas noticias, chat. Se fueron todos antes de que llegara el segundo pedido de pizza."
strings["Hey, can you take these extra pizzas down to Patch Alley? It's next to the Dollar Store. I'll cover the delivery."] = "Oye, ¿puedes llevar estas pizzas que sobraron al callejón Patch? Está al lado de Dollar Store. Yo pago el reparto."
strings["I'll get them there while they're still hot."] = "Las llevaré antes de que se enfríen."
strings["Bring Spider's extra pizzas from Beer Goggles to Patch Alley."] = "Lleva las pizzas que le sobraron a Spider de Beer Goggles a Patch Alley."
strings["Trace Bot's missing backpack from his last recording, then bring it home for cash and a channel plug."] = "Sigue la última grabación de Bot para hallar su mochila. Devuélvela para cobrar y salir en su canal."
strings["Review the last take outside Slice Joint"] = "Revisa la última toma frente a Slice Joint"
strings["Review Spider's outtake"] = "Ver la toma descartada de Spider"
strings["Orange backpack's gone. I had it on my back when I filmed the pizza sign. I remember setting it down, which is where my memory generally stops."] = "Desapareció la mochila naranja. La llevaba cuando grabé el cartel de la pizzería. Recuerdo haberla dejado. Ahí suele terminar mi memoria."
strings["Did the camera keep recording after that?"] = "¿La cámara siguió grabando después?"
strings["I sent Spider the outtake. Start outside Slice Joint and see if he can line the shot up. Find my bag and I'll cover a pack and put you in my next video."] = "Le mandé la toma a Spider. Ve a Slice Joint y que te ayude a ubicarla. Si encuentras la mochila, pago una batería y sales en mi próximo vídeo."
strings["Got it. Here's the outtake. Look past the pizza box when he turns. Pink HOUDINI RECORDS letters out of focus, orange flap by the service lane."] = "Aquí está la toma. Cuando gira, mira detrás de la caja. Se ve HOUDINI RECORDS en rosa y una solapa naranja en el callejón de servicio."
strings["That means he's behind the tape shop. I'll check the lane."] = "Entonces está detrás de la tienda de cintas. Revisaré el callejón."
strings["If you find an actual tape, give it to Bot. He'll try to flash it."] = "Si encuentras una cinta, dásela a Bot. Seguro que intenta ponerle firmware."
strings["I didn't delete it off Spider's phone. That's about as good as my backup system gets."] = "No lo borré del móvil de Spider. Así de sofisticadas son mis copias de seguridad."
strings["AryuPilot on a Tiny Whoop? Worst firmware choice ever."] = "¿AryuPilot en un Tiny Whoop? La peor elección de firmware de la historia."
strings["You can just say I instead of we. It's allowed."] = "Puedes decir yo en vez de nosotros. Está permitido."
strings["Finish One More Take"] = "Completa Una toma más"
strings["Finish Unauthorized Upload"] = "Completa Publicación no autorizada"
strings["Off the Books"] = "Fuera de registro"
strings["Finish Off the Books"] = "Completa Fuera de registro"
strings["Inside the Workshop"] = "Dentro del taller"
strings["You asked for more government. Here I am."] = "Pidieron más gobierno. Aquí me tienen."
strings["Side jobs"] = "Trabajos secundarios"
strings["STICK L/R  Tabs"] = "PALANCA I/D  Pestañas"
strings["A/D  Tabs"] = "A/D  Pestañas"
strings["%s Door"] = "Puerta de %s"
strings["Close map"] = "Cerrar mapa"
strings["Open city map"] = "Abrir mapa de la ciudad"
strings["Toggle city map"] = "Mostrar u ocultar el mapa"
strings["City map"] = "Mapa de la ciudad"
strings["Launch drone"] = "Despegar el dron"
strings["Launch from Drone backpack."] = "Despega desde la mochila de drones."
strings["Tap %s"] = "Pulsa %s"
strings["Right stick - Move"] = "Palanca derecha - Moverse"
strings["Either stick - Move"] = "Cualquiera de las palancas - Moverse"
strings["Either stick"] = "Cualquiera de las palancas"
strings["Either stick moves the drone. Height is automatic."] = "Mueve el dron con cualquiera de las palancas. La altura es automática."
strings["Filming and freestyle: right stick to fly, left stick sideways to aim."] = "Grabación y freestyle: vuela con la palanca derecha y apunta moviendo la izquierda a los lados."
strings["Use the left stick sideways to frame the subject."] = "Encuadra el sujeto moviendo la palanca izquierda a los lados."
strings["Either stick walks, rides or races. On camera runs, the right stick flies and the left stick aims."] = "Usa cualquiera de las palancas para caminar, ir en bici o competir. Al grabar, vuela con la derecha y apunta con la izquierda."
strings["D-pad / either stick"] = "Cruceta / ambas palancas"
strings["D-pad / stick L/R - Tabs"] = "Cruceta / palanca I/D - Pestañas"
strings["Left / Right arrows - Tabs"] = "Flechas I/D - Pestañas"
strings["Right stick - Pan"] = "Palanca derecha - Mover mapa"
strings["Right stick / D-pad L/R - Pan"] = "Palanca derecha / cruceta I/D - Mapa"
strings["WASD - Pan"] = "WASD - Mover mapa"
strings["Left stick L/R / D-pad U/D - Zoom"] = "Palanca izquierda I/D / cruceta A/B - Zoom"
strings["Arrow keys - Zoom"] = "Flechas - Zoom"
strings["Arrow keys"] = "Teclas de flecha"
strings["Left / Right arrows"] = "Flechas izquierda y derecha"
strings["Left stick L/R"] = "Palanca izquierda I/D"
strings["Left and Right arrows aim the camera. Hold Shift for finer aim. Q/Z also works."] = "Las flechas izquierda y derecha orientan la cámara. Mantén Mayús para afinar. Q/Z también funciona."
strings["WASD walks, rides and flies. Left and Right arrows control yaw."] = "Muévete y vuela con WASD. Las flechas izquierda y derecha controlan el giro."
strings["%s returns and lands."] = "%s vuelve y aterriza."
strings["CENTER LEFT STICK"] = "CENTRA LA PALANCA IZQ."
strings["Left stick up for power. Right stick back to take off."] = "Sube la palanca izquierda para dar potencia. Tira de la derecha para despegar."
strings["Center or lower the left stick to brake."] = "Centra o baja la palanca izquierda para frenar."
strings["Left / Right arrows frame the subject. Hold the shot steady."] = "Encuadra con las flechas izquierda y derecha. Mantén la toma estable."
strings["Left / Right arrows aim the camera on filming and freestyle runs."] = "Usa las flechas izquierda y derecha para orientar la cámara al grabar o hacer freestyle."
strings["Right stick / wheel - Move"] = "Palanca derecha / rueda - Navegar"
strings["Resume"] = "Reanudar"
strings["Radio quick guide"] = "Guía rápida de la radio"
strings["Action and Pause"] = "Acción y pausa"
strings["Act or select"] = "Interactuar o seleccionar"
strings["Find places and routes."] = "Encuentra lugares y rutas."
strings["Return"] = "Volver"
strings["Performance benchmark"] = "Prueba de rendimiento"
strings["PERFORMANCE BENCHMARK"] = "PRUEBA DE RENDIMIENTO"
strings["Run benchmark"] = "Iniciar prueba"
strings["Open support folder"] = "Abrir carpeta de soporte"
strings["Test storage and feedback"] = "Probar almacenamiento y avisos"
strings["Storage passed. Check for the sound and vibration."] = "Almacenamiento correcto. Comprueba el sonido y la vibración."
strings["Storage write or read failed."] = "Falló la lectura o escritura."
strings["Connect in USB Storage mode. Attach this file from SCRIPTS/GTD."] = "Conecta en modo USB Storage. Adjunta el archivo de SCRIPTS/GTD."
strings["Attach this file from the game's save folder."] = "Adjunta el archivo de la carpeta de partidas."
strings["Pulls back the gameplay camera. Map zoom is separate."] = "Aleja la cámara del juego. El mapa tiene su propio zoom."
strings["Long camera aim guide"] = "Guía de cámara larga"
strings["Extends the on-screen guide during aimed shots."] = "Alarga la guía de pantalla al encuadrar."
strings["Hold OK or the spring switch to pause or go back."] = "Mantén OK o el interruptor con resorte para pausar o volver."
strings["Open Map from Pause."] = "Abre el mapa desde Pausa."
strings["Press to open or close the map."] = "Pulsa para abrir o cerrar el mapa."
strings["Switch down to open the map. Switch up to close it."] = "Baja el interruptor para abrir el mapa y súbelo para cerrarlo."
strings["Door"] = "Puerta"
strings["Enter"] = "Entrar"
strings["Talk"] = "Charla"
strings["Exit to LiPo City"] = "Salir a LiPo City"
strings["Enter Beer Goggles"] = "Entrar en Beer Goggles"
strings["BEER GOGGLES IPA TAPS"] = "IPAS DE BARRIL DE BEER GOGGLES"
strings["Beer Goggles Meetup"] = "Encuentro en Beer Goggles"
strings["Meet Flick at the back booth"] = "Encuentra a Flick en la mesa del fondo"
strings["Join the back-booth meetup"] = "Únete al encuentro del fondo"
strings["Catch up in the booth"] = "Charla en la mesa del fondo"
strings["Beer Goggles meetup heard."] = "Escuchaste la charla de Beer Goggles."
strings["IPA purchased."] = "IPA comprada."
strings["Dry-hopped at sunrise."] = "Lupulada en frío al amanecer."
strings["West Coast. Analog finish."] = "Costa Oeste. Acabado analógico."
strings["Small batch. Large opinion."] = "Tirada corta. Opinión larga."
strings["Props stay off at Beer Goggles."] = "En Beer Goggles, las hélices se quedan paradas."
strings["PILOT"] = "PILOTO"
strings["Beginner FPV pilot"] = "Piloto novato de FPV"
strings["FIRST OBJECTIVE"] = "PRIMER OBJETIVO"
strings["First I need a quad. Then I want a clip worth watching."] = "Primero necesito un dron. Luego quiero grabar algo que valga la pena ver."
strings["Find Botshredder in the alley. He knows who can get you flying."] = "Busca a Botshredder en el callejón. Sabe quién puede ayudarte a volar."
strings["You're new to FPV and need a first quad. Find Botshredder in the alley. He knows who can get you flying."] =
    "Estás empezando en FPV y necesitas un dron. Busca a Botshredder en el callejón. Sabe quién puede ayudarte a volar."
strings["Is that a drone?"] = "¿Eso es un dron?"
strings["Watch the cart!"] = "¡Cuidado con el carrito!"
strings["Where's the pilot?"] = "¿Dónde está el piloto?"
strings["Security! Help!"] = "¡Seguridad! ¡Ayuda!"
strings["Security to the aisle!"] = "¡Seguridad al pasillo!"
strings["No drones in the store."] = "No se permiten drones en la tienda."
strings["Back off and take a clear aisle."] = "Retrocede y busca un pasillo despejado."
strings["Ease off the right stick at crossings. The amber marker is a cart or shopper ahead. Center the stick to stop."] =
    "Afloja el stick derecho en los cruces. La marca ámbar indica un carrito o un cliente delante. Centra el stick para parar."
strings["CART"] = "CARRITO"
strings["SHOPPER"] = "CLIENTE"
strings["JB's work orders"] = "Trabajos de JB"
strings["View JB's work orders"] = "Ver los trabajos de JB"
strings["Charge Queue"] = "Cola de carga"
strings["Take order"] = "Aceptar encargo"
strings["Come back later"] = "Vuelve más tarde"
strings["JB has fresh work orders."] = "JB tiene nuevos encargos."
strings["Workshop budget"] = "Presupuesto para el próximo dron"
strings["Check JB's workshop for repair orders"] = "Busca reparaciones en el taller de JB"
strings["Check JB's workshop for charging orders"] = "Busca encargos de carga en el taller de JB"
strings["Choose an order at JB's repair bench"] = "Elige un encargo en la mesa de reparación de JB"
strings["Earn cash at JB's repair bench or make deliveries."] = "Gana dinero reparando en el taller de JB o haciendo entregas."
strings["Wire a flight controller for JB. Earn $150 per repair and $25 extra for clean work. Save it for your next quad."] =
    "Cablea un controlador para JB. Gana $150 por reparación y $25 extra por un trabajo limpio. Ahorra para tu próximo dron."
strings["Set the charge current for three packs. Earn $100 per order and $15 extra for a clean pass. Put it toward your next quad."] =
    "Ajusta la corriente de tres baterías. Gana $100 por encargo y $15 extra si no te equivocas. Ahorra para tu próximo dron."
strings["$%d  +$%d CLEAN"] = "$%d  +$%d SIN ERRORES"
strings["Solder both ends, then test."] = "Suelda ambos extremos y prueba."
strings["Receiver"] = "Receptor"
strings["WIRE %d/%d"] = "CABLE %d/%d"
strings["TEST BOARD"] = "PRUEBA FINAL"
strings["Test board"] = "Probar placa"
strings["Solder the %s wire"] = "Suelda el cable %s"
strings["Desolder the %s wire"] = "Desuelda el cable %s"
strings["red"], strings["black"], strings["yellow"], strings["white"] = "rojo", "negro", "amarillo", "blanco"
strings["orange"], strings["green"], strings["blue"], strings["purple"] = "naranja", "verde", "azul", "morado"
strings["Left end"], strings["Right end"], strings["Desolder"] = "Extremo izquierdo", "Extremo derecho", "Desoldar"
strings["Center the tip on a pad, then press action."] = "Centra la punta en un punto de soldadura y pulsa acción."
strings["Center the tip on the marked joint."] = "Centra la punta sobre la soldadura marcada."
strings["Remove the next marked joint."] = "Retira la siguiente soldadura marcada."
strings["Joint removed. Reconnect the wire."] = "Soldadura retirada. Vuelve a conectar el cable."
strings["Joint set."] = "Soldadura hecha."
strings["WASD / right stick moves the iron."] = "WASD o stick derecho para mover el soldador."
strings["JB: The smoke stopper earned its pay."] = "JB: El limitador se ha ganado el sueldo."
strings["JB: A lesson in that mistake, there is. Back to the bad joint, you go."] =
    "JB: Una lección en ese error hay. A la soldadura mala volverás."
strings["JB: Two people talking and nobody listening."] = "JB: Dos personas hablando y nadie escuchando."
strings["JB: The GPS found six satellites. The flight controller heard none."] = "JB: El GPS encontró seis satélites. El controlador no oyó ninguno."
strings["JB: The motors answered in the wrong order."] = "JB: Los motores respondieron en otro orden."
strings["PACK %d/%d"] = "BATERÍA %d/%d"
strings["RUSH %s"] = "URGENTE %s"
strings["Set the charger to %s."] = "Ajusta el cargador a %s."
strings["%s = %s A. Required setting: %s"] = "%s = %s A. Ajuste requerido: %s"
strings["Stick L/R: 0.1 A   U/D: 1.0 A"] = "Palanca I/D: 0.1 A   A/B: 1.0 A"
strings["Check setting"] = "Comprobar ajuste"
strings["Next pack"] = "Siguiente batería"
strings["Hand to JB"] = "Entregar a JB"
strings["Over the limit. %s is a label. Turn it down."] = "Supera el límite. %s es solo una etiqueta. Baja la corriente."
strings["JB: Too slow! The customer is already here."] = "JB: ¡Muy lento! El cliente ya está aquí."
strings["Pack cleared for the pickup shelf."] = "Batería lista para el estante de recogida."
strings["New JB deep dive. One tick in a gyro log. The fix was a loose screw."] =
    "Nuevo análisis de JB. Una muestra del registro del giro. Era un tornillo flojo."
strings["JB weighed three brands of heat shrink. The lightest one costs more than the scale."] =
    "JB pesó tres marcas de termorretráctil. La más ligera cuesta más que la balanza."
strings["JB's new upload is 'UART or UARN'T?' Three ports on the board. The only free one is under the stack."] =
    "Nuevo vídeo de JB: «¿UART o no UART?». Tres puertos. El único libre está debajo de la torre de placas."
strings["New JB upload. Four ways to route a zip tie. I used up all four ways getting it off."] =
    "Nuevo vídeo de JB. Cuatro formas de pasar una brida. Las probé todas para sacarla."
strings["So I buy another board, right? Let this one mature in the drawer."] =
    "Entonces compro otra placa, ¿no? Dejo que esta madure en el cajón."
strings["Save the config and change one thing at a time. The drawer's full of boards that needed one correct setting."] =
    "Guarda la configuración y cambia una cosa por vez. El cajón está lleno de placas a las que les faltaba un solo ajuste."
strings["A hundred bucks for a cable run. Chat, I take back everything I said about that drawer full of old cords."] =
        "Cien por ir a buscar un cable. Chat, retiro todo lo que dije de ese cajón lleno de cables viejos."
strings["Forty-two seconds. Chat, you can race the clock and still get paid if the clock wins."] =
        "Cuarenta y dos segundos. Chat, en esta carrera hasta te pagan si gana el cronómetro."
strings["I'm missing an orange backpack. Last time I set it down it was in a shot. I might've deleted the evidence myself."] =
    "No encuentro mi mochila naranja. La última vez que la dejé salió en una toma. Igual borré yo mismo la prueba."
strings["Need a new frame or a tune? I'll be here till the last build arms."] =
    "¿Necesitas un chasis nuevo o un ajuste? Aquí estaré hasta que arme el último dron."
strings["I'm Vega. Store's open. We do not have permission. The lady by the carts absolutely does."] =
    "Soy Vega. La tienda está abierta. Permiso no tenemos. La señora de los carritos, desde luego, sí."
strings["I thought those cereal aisles looked huge on camera. Turns out that's because we're filming from a cereal box."] =
    "En cámara los pasillos de cereales se veían enormes. Claro, es que grabamos desde una caja de cereales."
strings["Two laps on one pack. Watch the battery at the crossings. If someone asks you to land, that's the end of the take."] =
    "Dos vueltas con una batería. Vigila la carga en los cruces. Si te piden aterrizar, se acabó la toma."
strings["One take. No cart cameos if I can help it."] = "Una toma. Si puedo, sin cameos de carritos."
strings["I want a clean clip. If the manager comes on camera, that's a different kind of reel."] =
    "Quiero una toma limpia. Si sale el gerente, eso ya es otro tipo de vídeo."
strings["The checkout marshal is in a vest and she does not work for the race."] =
    "La comisaria de cajas lleva chaleco y no trabaja para la carrera."
strings["For noncustomers, the product team offers a ninety-minute window on the second Tuesday of never."] =
    "Para los que no son clientes, el equipo da cita de noventa minutos el segundo martes de nunca."
strings["Put the elevator on a payment plan. Let's see what floor it goes to."] =
    "Financia el ascensor a plazos. A ver a qué piso llega."
strings["Lane's clear behind me. Save your battery for the inside turn."] =
    "La pista está libre detrás de mí. Guarda batería para la curva interior."
strings["Leave the last gap for last. It has ruined a lot of good runs."] =
    "Deja el último hueco para el final. Ya ha arruinado muchas buenas tandas."
return strings

# SiriPlus 18 — reimplementación experimental 0.1.7

## Candidato 0.1.8: interrupción por voz

El usuario confirmó que 0.1.7 sigue leyendo cuando habla sin decir «Siri» ni tocar la pantalla. Las consultas adicionales no llegan al reconocimiento. El menú nativo de accesibilidad del dispositivo no muestra la opción de exigir «Siri» para interrumpir. Las preferencias internas observadas ya permiten barge-in y no desactivan la escucha tras hablar; no se modificaron.

Las fuentes 0.1.8 añaden **Interrumpir hablando**, una opción experimental de SiriPlus que solicita la disponibilidad de la conversación continua nativa. Al recibir un inicio de voz del usuario durante una respuesta propia, detiene la reproducción de esa conexión de Siri y retira el turno anterior. Conserva los callbacks originales, sin reutilizarlos para la pregunta siguiente. No implementa un grabador de audio propio. Las firmas privadas se contrastaron con el runtime de iOS 18.7.1. La eficacia de la escucha simultánea requiere una prueba física; todavía no está confirmada.

## Corrección 0.1.7 instalada; prueba de interrupción pendiente

El usuario confirmó que 0.1.6 entrega la primera respuesta sin el aviso previo, pero notificó un fallo al preguntar de nuevo sin cerrar Siri. La versión 0.1.7 amplía el plazo nativo antes de que expire, utilizando `_extendRequestTimeoutForReason:durationInSeconds:`. Su firma completa `v32@0:8@16d24` se comprobó en el runtime del 11 Pro mediante un auxiliar arm64 compilado en el XS. El watchdog sigue su recorrido original. Se mantienen los límites de 18 segundos del cliente y 20 segundos de SiriPlus.

0.1.7 está compilada e instalada en el 11 Pro, con ambos grupos de hooks cargados. El trabajo correcto fue [GitHub Actions 48893824753](https://github.com/Gokuencinar/SiriPlus18-Experimental/actions/runs/48893824753), commit `d07dcc14b1d03e45ade128bf6c32b01359589828`. Se verificó el DEB y se comprobó que el repositorio volviera a privado. El usuario quiere poder interrumpir una respuesta hablada con la pregunta siguiente; esa prueba física en 0.1.7 está pendiente.

## Versión anterior 0.1.6: primera respuesta comprobada y fallo de seguimiento

El usuario confirmó la limpieza de citas y la respuesta hablada en 0.1.5, pero oyó un aviso nativo de error antes de la respuesta de ChatGPT. Una traza nueva de tipos de eventos confirmó que `_invokeRequestTimeoutForReason:` se ejecuta 12 segundos después del reconocimiento, antes de llegar el texto de ChatGPT. La versión 0.1.6 aplaza ese watchdog solo para la conexión y consulta que SiriPlus está atendiendo. Al entregar la respuesta se descarta el aviso; si falla el proveedor o vence el límite de SiriPlus, se libera el timeout original una vez. Al cerrar Siri o empezar otra consulta se descarta el timeout del turno anterior. Se conservan los límites de 18 segundos del cliente y 20 segundos de retención.

0.1.6 se compiló con Apple Xcode / SDK 26.5 y el esquema RootHide en [GitHub Actions 48892422535](https://github.com/Gokuencinar/SiriPlus18-Experimental/actions/runs/48892422535), commit `87c065dcdcb9322a4ded00742c2d2d1af173472d`. Ambos binarios son arm64e USR00 y se verificaron sus páginas firmadas, archivos y hashes. Se instaló en el 11 Pro, se observaron los hooks cargados y se retiró la traza temporal. El repositorio volvió a privado al terminar. El usuario confirmó una primera respuesta sin aviso de error y notificó el fallo al hacer la siguiente pregunta.

Implementación nueva a partir de la evaluación del paquete SiriPlus 1.4, que no contenía fuentes. No corresponde a SiriPlus 2.0 de Havoc. El código nuevo no contiene comprobaciones de licencia propias.

## Actualización anterior 0.1.5

El DEB 0.1.5 se instaló y comprobó en el iPhone 11 Pro. Se observaron ambos grupos de hooks cargados y la reconexión del agente después del respring. El usuario confirmó texto legible dentro de Siri y lectura en voz alta. Las fuentes de `Port/` corresponden a 0.1.7.

- La captura solicitada confirmó que los caracteres problemáticos eran marcas internas de citas de ChatGPT (`cite`, `turn…` y delimitadores Unicode privados). El nuevo formateador elimina esas marcas, conserva el nombre visible de entidades y preserva acentos, emojis y otros idiomas. Doce casos pasaron con Foundation real en el iPhone XS, SDK 17.0, arm64. El usuario confirmó que la respuesta ya se ve bien en Siri.
- El panel añade **Cambiar cuenta en ChatGPT**: abre la app oficial, explica cómo cambiar o añadir la cuenta y cancela las solicitudes pendientes de SiriPlus. La integración usa la cuenta activa de la app; no contiene credenciales de un usuario concreto. No es un inicio de sesión independiente dentro de SiriPlus. El panel se compiló como parte de un auxiliar arm64 aislado; su nueva interfaz aún no se ha probado en Ajustes.
- **Chats temporales: pendiente.** El `AskIntent` que devuelve texto a Siri solo expone `prompt`, `newChat` y `continuous`. `newChat=YES` crea un chat normal, no temporal. `AskIntentV2` sí declara `temporaryChat`, pero abre ChatGPT y no devuelve una respuesta de texto, por lo que no cumple el requisito de responder dentro de Siri. No se han añadido parámetros inventados ni un interruptor sin efecto.
- **Esfuerzo Medio: pendiente.** La acción actual no permite fijarlo ni comprobarlo por consulta. El panel lo explica; la configuración disponible en la app depende de la cuenta.

Una sesión web propia requeriría iniciar sesión adicionalmente y validar que cada consulta sea temporal antes de enviarla. Esa alternativa está pendiente de la elección del usuario; no está implementada.

La compilación se completó en GitHub Actions con Apple Xcode / SDK 18.5, runner `macos-15-intel` y el esquema RootHide. Por instrucción expresa del usuario se puso el repositorio público durante la compilación y se devolvió a **privado** al terminar; la visibilidad privada se comprobó de nuevo antes de instalar. El trabajo correcto fue [48865771496](https://github.com/Gokuencinar/SiriPlus18-Experimental/actions/runs/48865771496), sobre el commit `5c9d4a8e411f6caa8d7c838a3ff78989571e526c`. Se verificaron los hashes del artefacto, los dos binarios arm64e USR00, todas sus páginas firmadas, los cinco archivos del paquete y la simulación de instalación. Se conserva el DEB 0.1.4 como rollback.

Los intentos anteriores en TheosLocal quedaron bloqueados por la validación arm64e del XS y del 11 Pro. El primer trabajo privado de GitHub fue rechazado por facturación/límite de gasto. No se forzaron esos controles ni se modificaron toolchains. `evidence/update-0.1.5-status.json` distingue las pruebas realizadas de las pendientes.

## Resultado comprobado el 11-12-2026

Instalado y cargado en iPhone 11 Pro con iOS 18.7.1 (22H31) y RootHide.

**ChatGPT mediante la cuenta iniciada en la app oficial, sin clave API, con respuesta dentro de Siri: comprobado.**

En la versión 0.1.4, la prueba interna preguntó el resultado de dos más dos y obtuvo «4». Después, el usuario pidió a Siri «Responde únicamente con la palabra cascabel» y confirmó que apareció «cascabel» dentro de Siri sin abrir ChatGPT. El registro contiene `account-request-started`, `workflow-chatgpt-data-created`, `workflow-text-returned`, `answer-ready` y `replacement-delivered`. La solicitud de voz tardó aproximadamente 7,6 segundos; es una observación, no una garantía de latencia. En 0.1.5 el usuario confirmó texto y voz, y notificó el aviso nativo previo que motivó la corrección 0.1.6.

El modo Cuenta ChatGPT queda activado. La prueba local y la prueba de Atajos quedan desactivadas. Cada pregunta inicia un chat nuevo en ChatGPT. Se aplican las funciones, disponibilidad y límites de la cuenta de la app oficial; no se ha verificado por separado cada modalidad de suscripción.

## Compilación y alcance

- La dylib y las preferencias 0.1.4 son arm64e USR00 y se compilaron con TheosLocal preview43 / SDK real 16.4 en el 11 Pro. Ese trabajo ya estaba en marcha cuando el usuario pidió cambiar el host al XS.
- La actualización 0.1.5 se compiló en GitHub Actions con Apple Xcode / SDK 18.5; ambos binarios son arm64e USR00. La comprobación del formateador y la compilación aislada del panel se hicieron antes con TheosLocal en el XS.
- La corrección 0.1.6 se compiló en el runner `macos-26`, SDK 26.5. Las herramientas de empaquetado usan paquetes precompilados y la descarga de Theos queda fijada al mismo commit, con límites de tiempo separados.
- 0.1.7 usa el mismo esquema y verificación de paquete que 0.1.6. Su ampliación de plazo sustituye la retención del callback de timeout de 0.1.6.
- El auxiliar WorkflowProbe 0.1.6 se compiló después en el **iPhone XS**, iOS 16.3.1 / Dopamine Rootless, usando TheosLocal preview43, SDK 17.0, esquema de paquete RootHide y código arm64. Se verificó y ejecutó en el 11 Pro; no se instaló en el XS.
- El XS pasa el preflight general con SDK 17, pero no dispone de validación arm64e utilizable. No se forzó ese modo ni se convirtió la dylib de SpringBoard a arm64.
- GitHub Actions compiló auxiliares anteriores y los tweaks 0.1.5 y 0.1.6 en el [repositorio actualmente privado](https://github.com/Gokuencinar/SiriPlus18-Experimental). No se subieron SDK Apple, registros privados, credenciales ni binarios del tweak original.

Se inspeccionaron los cinco archivos del paquete, ausencia de scripts de mantenimiento, arquitectura, hashes de páginas del CodeDirectory y simulación de instalación. Se observaron ambos grupos de hooks cargados y la reconexión del agente después del respring.

## Configuración y comportamiento

En Ajustes → Tweaks → SiriPlus 18, elegir **Cuenta ChatGPT** y activar SiriPlus. La app oficial de ChatGPT debe estar instalada y con sesión iniciada. No hace falta configurar modelo, URL ni clave API en este modo. El panel 0.1.5 añade el acceso para gestionar la cuenta en la app oficial. Sigue siendo una integración experimental.

El tweak se limita a SpringBoard y comprueba las firmas de los métodos antes de activar los hooks. Conserva los comandos y callbacks originales de Siri. Al recibir una respuesta válida sustituye su contenido; si falla el proveedor, se cierra Siri o se agota el plazo, entrega la respuesta original. El cliente de cuenta espera hasta dieciocho segundos; la retención de Siri tiene un límite de veinte. Una respuesta lenta puede terminar mostrando la contestación de Siri.

La comprobación interna es de un solo uso, usa una pregunta fija y no se ejecuta al arrancar SpringBoard. Los registros propios contienen eventos y tiempos, sin transcripciones ni respuestas personales. No se leen contraseñas, cookies, tokens ni conversaciones existentes de ChatGPT o Gemini.

## Pendiente

- **Gemini con cuenta de usuario:** no implementado. En la app observada, TypeToGeminiIntent abre Gemini y no declara salida de texto; ese recorrido no cumple el requisito de responder dentro de Siri.
- Conversación con contexto entre preguntas y funciones adicionales del SiriPlus original, como acciones sobre contactos o calendario.
- Más pruebas de estabilidad, respuestas largas, errores de red, cuotas y sesiones caducadas. La lectura en voz alta no se ha confirmado por separado.
- Los modos API de OpenAI y Gemini siguen siendo opcionales y no se han probado con claves reales. No utilizan la suscripción de las cuentas de consumo.

## Archivos

`Port/` contiene el tweak y el panel de preferencias. `WorkflowProbe/` contiene el auxiliar de diagnóstico. `RuntimeProbe/` y `RuntimeTrace/` conservan la investigación inicial; no hacen falta para usar la versión instalada. `CI/` conserva el flujo manual de compilación del tweak y del auxiliar. `evidence/` contiene evidencia técnica sin datos privados del transporte.

El ZIP 0.1.7 de entrega incluye el DEB 0.1.7 y el DEB 0.1.6 anterior como respaldo. 0.1.6 conserva el fallo de seguimiento descrito arriba. No instalar paquetes de diagnóstico como si fueran actualizaciones del tweak. `SHA256SUMS.json` identifica los archivos incluidos en el ZIP.

## Recuperación

Desactivar «Activar SiriPlus 18» conserva el comportamiento original de Siri. Para retirar el prototipo, eliminar únicamente `com.gokuencinar.siriplus18` y recargar SpringBoard con el método habitual del jailbreak. Se mantienen los paquetes anteriores como respaldo. No requiere cambiar otros tweaks, toolchains ni bootstrap.

## Referencias

Las declaraciones privadas se contrastaron con el runtime del dispositivo; las [cabeceras de iOS 18.2](https://github.com/qingralf/iOS18-Runtime-Headers/tree/cfdd406d3a0bbac8473571dda5482e155b1cc402) y la [documentación de Logos](https://theos.dev/docs/logos-syntax) orientan la implementación. La identidad pública de la app ChatGPT figura en el [archivo de asociación de OpenAI](https://chatgpt.com/.well-known/apple-app-site-association).

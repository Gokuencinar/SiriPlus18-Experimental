# SiriPlus 18 — reimplementación experimental 0.1.9 (preparación web)

Código nuevo para el iPhone 11 Pro con iOS 18.7.1 (22H31) y RootHide. El paquete original SiriPlus 1.4 no contenía fuentes; se conserva intacto. Este proyecto no corresponde a SiriPlus 2.0 de Havoc y no incluye comprobaciones de licencia propias.

## Estado de desarrollo 0.1.9

Se está preparando una sesión web aislada, con inicio de sesión manual en la página oficial de ChatGPT, para comprobar el modo temporal antes de enviar cada consulta. La sesión no se copia de la app ni de Safari. No se leen cookies, contraseñas ni tokens mediante el tweak.

**Esta build de preparación no envía consultas a ChatGPT.** En modo cuenta devuelve una explicación fija de configuración. Se ha retirado el envío por la acción anterior porque crea chats normales y no devuelve identificadores para borrarlos de forma segura. No se borra ninguna conversación existente. La ventana se abre únicamente desde Conectar cuenta web y todavía requiere validación en el dispositivo. Abrir la URL de chat temporal no se considera prueba de activación.

La respuesta temporal dentro de Siri permanece pendiente de validar la autenticación, los controles de privacidad y el envío/recepción a través de la interfaz web. Los resultados siguientes corresponden exclusivamente a la versión anterior.

## Resultado histórico 0.1.8, comprobado el 12-12-2026

**0.1.8 está instalada y cargada. El usuario confirmó que puede interrumpir una respuesta de Siri hablando directamente, sin decir «Siri» ni tocar la pantalla, y que recibe la respuesta a la pregunta nueva dentro de Siri.**

En la prueba se pidió una respuesta larga y, durante la lectura, se preguntó cuánto es siete más cinco. El usuario confirmó que la lectura se detuvo y que Siri respondió «12». El registro confirma una solicitud nativa de seguimiento durante la lectura, la retirada del turno anterior y dos respuestas entregadas sin cerrar Siri entre ambas. Las latencias observadas fueron 11.836 y 5.711 segundos; no son garantías de velocidad.

La disponibilidad nativa de conversación continua ya devolvía verdadero durante esta prueba. No se observó el evento de la llamada explícita a detener audio del hook: la interrupción de voz fue confirmada por el usuario y el recorrido nativo de seguimiento. No se atribuye el resultado a un evento que el registro no contiene.

La limpieza de códigos internos de citas (`cite`, `turn…` y delimitadores Unicode privados) se comprobó previamente en Siri y mediante doce casos de Foundation en el XS. Conserva acentos, emojis y otros idiomas. El panel actualizado también se compiló en el XS.

## Uso y ajustes

En Ajustes → Tweaks → SiriPlus 18, elegir **Cuenta ChatGPT**, activar SiriPlus y mantener **Interrumpir hablando** activado. Cerrar y volver a abrir Siri tras cambiar las opciones de conversación.

La app oficial de ChatGPT debe estar instalada y con sesión iniciada. Se utiliza su cuenta activa; no hay credenciales personales fijadas en el código ni una clave API obligatoria. Se aplican las funciones y límites de la cuenta. Las modalidades de suscripción no se probaron por separado.

**Cambiar cuenta en ChatGPT** abre la app oficial y explica cómo cambiar o añadir la cuenta. Cancela las solicitudes pendientes de SiriPlus. No es un inicio de sesión independiente dentro del tweak. La interfaz nueva de gestión de cuenta todavía no se ha probado físicamente.

**Interrumpir hablando** es experimental y usa el recorrido nativo de conversación de Siri. El tweak retira los comandos del turno sustituido una sola vez y conserva sus callbacks. Incluye una parada de audio limitada a la conexión de una respuesta propia cuando recibe un inicio de voz. No implementa un grabador de audio propio ni guarda voz o transcripciones en sus registros.

## Comportamiento y límites

El tweak se carga únicamente en SpringBoard y comprueba las firmas completas antes de activar los hooks. Mantiene el plazo del cliente de ChatGPT en 18 segundos y la retención de Siri en 20 segundos. Amplía el plazo nativo antes de que expire, conservando el cierre normal de la petición. Si falla el proveedor, la configuración o la modificación de la respuesta, conserva el recorrido original de Siri.

Se validó una prueba de interrupción con dos preguntas en el dispositivo indicado. Quedan pendientes pruebas prolongadas, distintas rutas de audio, ruido, errores de red y fallback. Los registros propios son limitados y solo contienen eventos y tiempos. No se extraen contraseñas, cookies, tokens ni conversaciones existentes de las apps.

## Funciones pendientes

- **Chats temporales:** no implementados. Cada consulta crea actualmente un chat normal nuevo en ChatGPT. El `AskIntent` que devuelve texto a Siri solo expone pregunta, chat nuevo y modo continuo. `AskIntentV2` declara chat temporal, pero abre la app y no devuelve texto, por lo que ese recorrido no satisface la respuesta dentro de Siri.
- **Esfuerzo Medio por consulta:** no implementado; la acción actual no permite fijarlo ni comprobarlo.
- Una sesión web propia requeriría iniciar sesión adicionalmente y verificar el modo temporal antes de enviar cada consulta. La ventana de preparación se incorpora en 0.1.9; el envío temporal no está implementado todavía.
- **Gemini con cuenta de usuario:** no implementado. El recorrido observado de su app abre Gemini y no declara salida de texto.
- Contexto entre consultas y acciones sobre contactos, calendario u otras aplicaciones.
- Los modos API de OpenAI y Gemini siguen siendo opcionales y no se probaron con claves reales. No utilizan la suscripción de las cuentas de consumo.

## Compilación y entrega

La build 0.1.8 procede del [trabajo de GitHub Actions 48901338498](https://github.com/Gokuencinar/SiriPlus18-Experimental/actions/runs/48901338498), commit `40ad5824afb673358c303cbf36cb96caab0eff33`. Usa Apple Xcode, SDK 26.5, esquema RootHide y dos binarios arm64e USR00. Se verificaron los hashes, las páginas firmadas, los cinco archivos del paquete, ausencia de scripts de mantenimiento y simulación de instalación antes del upgrade.

El XS compiló los auxiliares arm64 y las comprobaciones de Foundation/panel con TheosLocal y SDK 17.0. No se forzó su validación arm64e. Tampoco se modificaron toolchains del iPhone. La compilación principal se hizo en GitHub Actions.

Por instrucción del usuario, el repositorio fue público durante los trabajos y volvió a **privado** al terminar cada uno. Su estado privado se comprobó de nuevo después de instalar. No se subieron SDK Apple, binarios del tweak original, capturas personales, credenciales ni código Apple extraído durante el diagnóstico.

El ZIP 0.1.8 incluye las fuentes, evidencias sin datos privados, el DEB 0.1.8 y el DEB 0.1.7 anterior como respaldo. El SHA-256 del DEB 0.1.8 es `6b2cbb89a78bf6815915382f0aa3b9e2e8703a04f8e90b6a870da59cd2da790d`. `SHA256SUMS.json` identifica los archivos incluidos.

`Port/` contiene el tweak y el panel. `Port/Tests/` contiene las pruebas del formateador. `WorkflowProbe/`, `RuntimeProbe/` y `RuntimeTrace/` conservan auxiliares de diagnóstico; no deben instalarse como actualizaciones del tweak. `RuntimeProbe` incluye inspección acotada y de solo lectura de métodos seleccionados; los datos binarios de Apple obtenidos se conservaron únicamente en `work/` y no forman parte de la entrega. `CI/` contiene el flujo manual de compilación.

## Recuperación

Desactivar **Interrumpir hablando** desactiva la adaptación experimental de conversación en nuevas sesiones. Desactivar **Activar SiriPlus 18** conserva el recorrido nativo de Siri. Cerrar y volver a abrir Siri después del cambio. Para retirar el prototipo, eliminar únicamente `com.gokuencinar.siriplus18` y recargar SpringBoard con el método habitual del jailbreak. El paquete 0.1.7 queda como respaldo; en él no se confirmó la interrupción directa.

## Referencias

Las [cabeceras públicas de runtime](https://github.com/qingralf/iOS18-Runtime-Headers/tree/cfdd406d3a0bbac8473571dda5482e155b1cc402) orientaron la investigación y las firmas se contrastaron en el dispositivo. También se consultaron la [documentación de Logos](https://theos.dev/docs/logos-syntax), los [ajustes de accesibilidad de Siri de Apple](https://support.apple.com/es-es/guide/iphone/iphaff1d606/ios) y la [identidad pública de la app ChatGPT](https://chatgpt.com/.well-known/apple-app-site-association).

> En desarrollo: 0.1.10 corrige el registro y usa PSListController como entrada del panel. Falta compilarla y comprobarla en Ajustes; la instalación y las limitaciones descritas abajo corresponden a 0.1.9. El envío temporal sigue pendiente.

# SiriPlus 18 — 0.1.9, preparación de chats temporales

Reimplementación original para iPhone 11 Pro con iOS 18.7.1 y RootHide. El DEB antiguo SiriPlus 1.4 no contenía fuentes y permanece intacto. Este proyecto es independiente de SiriPlus 2.0 de Havoc.

## Estado comprobado el 12-12-2026

**0.1.9 está instalada y cargada. Es una build de preparación: todavía no envía consultas a ChatGPT ni entrega respuestas de chats temporales.** En modo Cuenta ChatGPT, Siri explica que hay que preparar la conexión. La acción anterior que creaba chats normales ya no recibe consultas del usuario. No se elimina ninguna conversación existente.

Se incorpora una ventana web propia para iniciar sesión manualmente en la página oficial de ChatGPT, con un almacén persistente de WebKit separado de Safari y de la app oficial. No se extrae su sesión. La ventana se abre únicamente desde el panel de Ajustes.

Falta validar en el dispositivo la ventana, el inicio de sesión, un indicador inequívoco de modo temporal y la lectura de la respuesta en Siri. La URL con `temporary-chat=true` por sí sola no acredita que el modo esté activo. El envío definitivo deberá comprobar el estado temporal antes de cada consulta; no se usará la acción anterior como fallback.

## Preparación en el iPhone

1. Abrir Ajustes → SiriPlus 18 y seleccionar Cuenta ChatGPT.
2. Pulsar **Conectar cuenta web**. Completar el inicio de sesión personalmente en la página oficial, sin compartir contraseña ni códigos.
3. Pulsar **Temporal** para abrir una página nueva y después **Estado** para obtener metadatos de los controles.
4. Mantener la conexión en preparación hasta que se valide el envío temporal dentro de Siri.

Los diagnósticos de la ventana contienen solo estados y controles acotados, sin HTML, campos de autenticación, cookies, tokens, títulos del historial, consultas ni respuestas. No se inspecciona el contenido de chats guardados. La web no recibe permisos de micrófono o cámara; Siri conserva la entrada de voz.

## Resultado histórico de la versión 0.1.8

El usuario confirmó la respuesta de su cuenta de ChatGPT dentro de Siri, sin API, y la interrupción directa durante la lectura, sin decir «Siri» ni tocar nada. En una misma sesión se interrumpió una respuesta larga preguntando cuánto es siete más cinco y se recibió «12». El registro mostró un seguimiento nativo durante la lectura y dos respuestas entregadas. No se observó la llamada explícita a detener audio del hook, por lo que no se le atribuye ese resultado.

La limpieza de códigos internos de citas preservando acentos, emojis y otros idiomas se comprobó previamente en el dispositivo y con doce casos de Foundation compilados en el XS. El código de limpieza y los hooks de conversación se conservan; las pruebas funcionales anteriores no demuestran el nuevo transporte web.

## Compilación y paquete actual

Build [GitHub Actions 48904602747](https://github.com/Gokuencinar/SiriPlus18-Experimental/actions/runs/48904602747), commit `4162da0297b75e3bcbf58dc1c9ae8d461ee31bf6`. Apple Xcode, SDK 26.5, Theos RootHide fijado por commit y dos binarios arm64e USR00. Se comprobaron páginas firmadas, SHA-256, cinco archivos esperados, ausencia de scripts de mantenimiento, lectura de vuelta tras subir el paquete y simulación de instalación antes del upgrade. Los tres grupos de hooks cargaron y el agente reconectó tras el respring.

El XS compiló auxiliares arm64 en etapas anteriores con TheosLocal y SDK 17.0. Su puerta de validación arm64e no estaba aprobada; no se forzó ni se degradó la arquitectura del tweak. La build principal actual se hizo en GitHub Actions.

Por instrucción del usuario, el repositorio fue público durante la compilación y volvió a **privado** al terminar, también tras el intento fallido inicial por una llamada obsoleta de UIKit. Su privacidad se verificó después de instalar. No se subieron SDK Apple, código binario de Apple, el tweak original, capturas, credenciales ni datos del teléfono.

DEB 0.1.9 SHA-256: `937881a14a07d3749197e47d78d508dcca1b5eda2bdf08cd1080a6adbe6088f2`.

El ZIP de preparación contiene fuentes, evidencias sin datos privados y paquetes 0.1.9 y 0.1.8. Las evidencias de versiones anteriores se conservan identificadas por versión. `SHA256SUMS.json` identifica los archivos incluidos.

## Límites y recuperación

- Pendientes: envío y respuesta temporal en Siri, esfuerzo Medio por consulta, Gemini con cuenta de consumo y contexto entre consultas.
- Las API de OpenAI y Gemini siguen siendo modalidades opcionales, con clave y cuota propias; no se probaron con claves reales y no usan la suscripción de consumo.
- No se identifican ni eliminan chats creados anteriormente por SiriPlus: la acción anterior no devuelve su identificador. No se borra el historial personal.
- Desactivar SiriPlus conserva el recorrido nativo de Siri. El DEB 0.1.8 permite volver a la versión anterior, que **crea chats normales**; no es una solución temporal.
- El plazo del cliente anterior era 18 segundos y la retención de Siri, 20. Quedan pendientes las latencias y la persistencia de sesión del transporte web.

## Referencias

[Chat temporal de ChatGPT](https://help.openai.com/en/articles/8914046-temporary-chat-in-chatgpt): no aparece en el historial mientras sigue siendo temporal y no se guarda; OpenAI puede conservar una copia hasta 30 días por seguridad. [Almacén persistente identificado de WebKit](https://developer.apple.com/documentation/webkit/wkwebsitedatastore/init(foridentifier:)), disponible desde iOS 17. Las cabeceras públicas de runtime orientaron el trabajo nativo y las firmas utilizadas se contrastaron en el dispositivo.

# SiriPlus 18 · 0.1.10

Reimplementación experimental para iPhone 11 Pro con iOS 18.7.1 y RootHide. El DEB original 1.4 permanece intacto.

Esta versión prepara el inicio de sesión web para chats temporales. Sigue en pausa el envío de consultas a ChatGPT en modo cuenta. No se borra ninguna conversación del historial.

## Acceso y verificación

En Ajustes → Tweaks → SiriPlus 18, pulsa **Conectar cuenta web**. El selector de aplicaciones debe permitir pasar a otra app para consultar un código y volver a **Ajustes**. El controlador de la página conserva la navegación durante el cambio de app. Si usas **Ocultar**, vuelve a pulsar la fila de conexión. Una recarga de SpringBoard puede interrumpir una verificación en curso.

Tras iniciar sesión, pulsa **Temporal** y el icono de información. Hasta comprobar el indicador temporal y la respuesta a cada consulta, SiriPlus muestra un aviso local. No se utiliza la acción que creaba conversaciones normales.

## Estado de las pruebas

El paquete se compiló en [GitHub Actions](https://github.com/Gokuencinar/SiriPlus18-Experimental/actions/runs/48970613851) desde `319d0d714497e0c3799748d95fe69992f954776a`. Se comprobaron los dos binarios arm64e, las páginas firmadas, el registro del panel, la simulación de instalación, la versión instalada y la carga de los tres grupos de hooks de Siri. El repositorio volvió a privado. SHA-256 del DEB `c192840b4089e93318e58cfaaac75256ce7e2a70f4f1ccc79658c54b1bcbb2a5`.

El diagnóstico independiente del XS se ejecutó en el 11 Pro. PreferenceLoader construyó una entrada de tipo enlace. Queda pendiente confirmar el panel en Ajustes y el cambio de aplicación.

## Resultado histórico de la versión 0.1.8

El usuario confirmó la respuesta de su cuenta de ChatGPT dentro de Siri, sin API, y la interrupción directa durante la lectura, sin decir «Siri» ni tocar nada. En una misma sesión se interrumpió una respuesta larga preguntando cuánto es siete más cinco y se recibió «12». El registro mostró un seguimiento nativo durante la lectura y dos respuestas entregadas. No se observó la llamada explícita a detener audio del hook, por lo que no se le atribuye ese resultado.

La limpieza de códigos internos de citas preservando acentos, emojis y otros idiomas se comprobó previamente en el dispositivo y con doce casos de Foundation compilados en el XS. El código de limpieza y los hooks de conversación se conservan; las pruebas funcionales anteriores no demuestran el nuevo transporte web.

## Privacidad

El inicio de sesión se realiza manualmente en la web de ChatGPT con un perfil de WebKit propio. El tweak no extrae la sesión de otras apps ni solicita acceso a WhatsApp. [OpenAI explica el comportamiento del chat temporal](https://help.openai.com/en/articles/8914046-temporary-chat-in-chatgpt). Una URL de inicio por sí sola no acredita que el modo temporal esté activo.

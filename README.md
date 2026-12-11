# SiriPlus 18 — reimplementación experimental 0.1.4

Implementación nueva a partir de la evaluación del paquete SiriPlus 1.4, que no contenía fuentes. No corresponde a SiriPlus 2.0 de Havoc. El código nuevo no contiene comprobaciones de licencia propias.

## Resultado comprobado el 11-12-2026

Instalado y cargado en iPhone 11 Pro con iOS 18.7.1 (22H31) y RootHide.

**ChatGPT mediante la cuenta iniciada en la app oficial, sin clave API, con respuesta dentro de Siri: comprobado.**

La prueba interna preguntó el resultado de dos más dos y obtuvo «4». Después, el usuario pidió a Siri «Responde únicamente con la palabra cascabel» y confirmó que apareció «cascabel» dentro de Siri sin abrir ChatGPT. El registro contiene `account-request-started`, `workflow-chatgpt-data-created`, `workflow-text-returned`, `answer-ready` y `replacement-delivered`. La solicitud de voz tardó aproximadamente 7,6 segundos; es una observación, no una garantía de latencia.

El modo Cuenta ChatGPT queda activado. La prueba local y la prueba de Atajos quedan desactivadas. Cada pregunta inicia un chat nuevo en ChatGPT. Se aplican las funciones, disponibilidad y límites de la cuenta de la app oficial; no se ha verificado por separado cada modalidad de suscripción.

## Compilación y alcance

- La dylib y las preferencias 0.1.4 son arm64e USR00 y se compilaron con TheosLocal preview43 / SDK real 16.4 en el 11 Pro. Ese trabajo ya estaba en marcha cuando el usuario pidió cambiar el host al XS.
- El auxiliar WorkflowProbe 0.1.6 se compiló después en el **iPhone XS**, iOS 16.3.1 / Dopamine Rootless, usando TheosLocal preview43, SDK 17.0, esquema de paquete RootHide y código arm64. Se verificó y ejecutó en el 11 Pro; no se instaló en el XS.
- El XS pasa el preflight general con SDK 17, pero no dispone de validación arm64e utilizable. No se forzó ese modo ni se convirtió la dylib de SpringBoard a arm64.
- GitHub Actions compiló auxiliares anteriores en el [repositorio privado](https://github.com/Gokuencinar/SiriPlus18-Experimental). Los intentos obsoletos se cancelaron al recuperar la compilación local. No se subieron SDK Apple, registros privados, credenciales ni binarios del tweak original.

Se inspeccionaron los cinco archivos del paquete, ausencia de scripts de mantenimiento, arquitectura, hashes de páginas del CodeDirectory y simulación de instalación. Se observaron ambos grupos de hooks cargados y la reconexión del agente después del respring.

## Configuración y comportamiento

En Ajustes → Tweaks → SiriPlus 18, elegir **Cuenta ChatGPT** y activar SiriPlus. La app oficial de ChatGPT debe estar instalada y con sesión iniciada. No hace falta configurar modelo, URL ni clave API en este modo. El panel mantiene una indicación de validación pendiente porque sigue siendo una integración experimental, con una única combinación física comprobada.

El tweak se limita a SpringBoard y comprueba las firmas de los métodos antes de activar los hooks. Conserva los comandos y callbacks originales de Siri. Al recibir una respuesta válida sustituye su contenido; si falla el proveedor, se cierra Siri o se agota el plazo, entrega la respuesta original. El cliente de cuenta espera hasta dieciocho segundos; la retención de Siri tiene un límite de veinte. Una respuesta lenta puede terminar mostrando la contestación de Siri.

La comprobación interna es de un solo uso, usa una pregunta fija y no se ejecuta al arrancar SpringBoard. Los registros propios contienen eventos y tiempos, sin transcripciones ni respuestas personales. No se leen contraseñas, cookies, tokens ni conversaciones existentes de ChatGPT o Gemini.

## Pendiente

- **Gemini con cuenta de usuario:** no implementado. En la app observada, TypeToGeminiIntent abre Gemini y no declara salida de texto; ese recorrido no cumple el requisito de responder dentro de Siri.
- Conversación con contexto entre preguntas y funciones adicionales del SiriPlus original, como acciones sobre contactos o calendario.
- Más pruebas de estabilidad, respuestas largas, errores de red, cuotas y sesiones caducadas. La lectura en voz alta no se ha confirmado por separado.
- Los modos API de OpenAI y Gemini siguen siendo opcionales y no se han probado con claves reales. No utilizan la suscripción de las cuentas de consumo.

## Archivos

`Port/` contiene el tweak y el panel de preferencias. `WorkflowProbe/` contiene el auxiliar de diagnóstico. `RuntimeProbe/` y `RuntimeTrace/` conservan la investigación inicial; no hacen falta para usar la versión instalada. `CI/` conserva el flujo manual de compilación del auxiliar. `evidence/` contiene evidencia técnica sin datos privados del transporte.

El ZIP de entrega incluye el DEB 0.1.4 y el DEB 0.1.1 como respaldo de la prueba local anterior. No instalar paquetes de diagnóstico como si fueran actualizaciones del tweak. `SHA256SUMS.json` identifica los archivos incluidos en el ZIP.

## Recuperación

Desactivar «Activar SiriPlus 18» conserva el comportamiento original de Siri. Para retirar el prototipo, eliminar únicamente `com.gokuencinar.siriplus18` y recargar SpringBoard con el método habitual del jailbreak. Se mantienen los paquetes anteriores como respaldo. No requiere cambiar otros tweaks, toolchains ni bootstrap.

## Referencias

Las declaraciones privadas se contrastaron con el runtime del dispositivo; las [cabeceras de iOS 18.2](https://github.com/qingralf/iOS18-Runtime-Headers/tree/cfdd406d3a0bbac8473571dda5482e155b1cc402) y la [documentación de Logos](https://theos.dev/docs/logos-syntax) orientan la implementación. La identidad pública de la app ChatGPT figura en el [archivo de asociación de OpenAI](https://chatgpt.com/.well-known/apple-app-site-association).

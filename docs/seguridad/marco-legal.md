# Marco legal de Zonalia

## 1. Qué datos personales trata Zonalia

La bitácora de accesos (#16) ya está integrada en la API de Zonalia y registra las peticiones realizadas al sistema, incluyendo la fecha, el usuario cuando está identificado, la dirección IP, la ruta solicitada, el código de respuesta y la duración de la petición. Esto permite mantener un registro de las actividades y facilita la investigación de posibles incidentes de seguridad.

Los datos del destinatario se guardan en una tabla aparte porque pertenecen a una persona externa a la operación, que no usa el sistema y no puede controlar cómo se manejan.

| Titular | Datos tratados | Tipo de dato | Tabla o fuente | Finalidad del tratamiento |
| --- | --- | --- | --- | --- |
| Destinatario | Nombre, teléfono, calle y número, referencias | Identificación y domicilio | `destinatario` | Identificar a quién se entrega y ubicar el domicilio |
| Destinatario (indirecto) | Número de guía | Identificable si se vincula al destinatario | `paquete` | Localizar el paquete durante el reparto |
| Administrador, supervisor y repartidor | Nombre, usuario, rol, estado activo | Identificación | `usuario` | Asignar permisos y controlar el acceso |
| Administrador, supervisor y repartidor | Hash de contraseña | Autenticación | `usuario` | Verificar la identidad al iniciar sesión |
| Repartidor | Zona y capacidad diaria | Dato laboral | `repartidor` | Asignar paquetes por zona y respetar su capacidad |
| Repartidor | Rutas, fechas y orden de entrega | Actividad laboral | `ruta`, `asignacion` | Organizar la jornada y medir la carga |
| Repartidor y destinatario | Coordenadas, foto y firma | Ubicación, imagen | `entrega` | Comprobar la entrega y atender reclamaciones |
| Usuarios de la API | Usuario, IP y actividad | Identificador en línea | Bitácora (#16) | Registrar accesos y cambios |

Los catálogos de colonias, códigos postales y zonas no son datos personales.

## 2. Ley que aplica y quién es el responsable

La ley aplicable es la Ley Federal de Protección de Datos Personales en Posesión de los Particulares, publicada el 20 de marzo de 2025 y en vigor desde el 21 de marzo de 2025. La reforma del 14 de noviembre de 2025 sólo modificó el artículo 4.

El responsable es quien decide para qué se usan los datos (artículo 2, fracción XIV). La vigilancia corresponde a la Secretaría Anticorrupción y Buen Gobierno (fracción XV).

Por efectos del Proyecto Integrador, el equipo establecio en sus bases los siguientes supuestos, J&T actúa como responsable del tratamiento de los datos personales de los destinatarios, mientras que la empresa familiar actúa como encargada, conforme a la LFPDPPP. Los datos se utilizan exclusivamente para realizar la entrega de los paquetes, siguiendo las instrucciones de J&T, sin compartirlos con terceros ni utilizarlos para finalidades distintas.

## 3. Principios de finalidad, lealtad y consentimiento

Principio de finalidad. Los datos sirven a tres fines: entregas (asignar, ordenar rutas y confirmar), administración (usuarios y roles) y seguridad (bitácora y control de acceso). Cualquier uso nuevo requiere volver a obtener el consentimiento (artículo 11).

Principio de lealtad. Los datos no pueden usarse de forma que el titular no espere (artículo 6). Zonalia no usa direcciones con fines publicitarios ni comparte datos fuera de la operación. Los repartidores deben saber que su ubicación se registra.

Principio de consentimiento. Por regla general el consentimiento es tácito si el aviso de privacidad está disponible (artículo 7). Los datos actuales no son sensibles ni financieros, por lo que no requieren consentimiento expreso (artículos 7 y 8). Hay excepciones legales, como la relación jurídica con el titular (artículo 9, fracción IV) o una orden de autoridad (fracción VII). El titular puede revocar su consentimiento en cualquier momento, y el aviso debe explicar cómo hacerlo (artículo 7).

## 4. Aviso de privacidad: principio de información

El aviso informa al titular qué datos se tratan, para qué y cómo ejercer sus derechos (artículos 14 y 15). Debe contener identidad y domicilio del responsable, datos tratados, finalidades, opciones para limitar su uso, medios ARCO y el procedimiento para avisar de cambios (artículo 15). Puede presentarse en versión integral y en versión simplificada en medios electrónicos, con un enlace a la integral (artículo 16).

En Zonalia el aviso aún no existe. Debe estar disponible antes de cualquier prueba con datos reales y presentarse a los repartidores al crear su cuenta. Para el destinatario, debe llegar por la vía en que la empresa recibe sus datos (artículo 17).

## 5. Calidad, proporcionalidad y conservación

Principio de calidad. Los datos deben ser exactos, completos y actualizados (artículo 10). En Zonalia esto se logra validando direcciones contra el catálogo de SEPOMEX, eliminando duplicados y revisando registros incompletos antes de asignar. El titular puede corregir sus datos (artículo 23).

Principio de proporcionalidad. Sólo se tratan los datos necesarios para la finalidad (artículo 12). Por eso el destinatario se separa en su propia tabla, la asignación no lee nombre ni dirección, y las referencias del domicilio no son obligatorias.

Los datos personales del destinatario se conservarán durante 30 días después de la entrega, con la finalidad de hacer la entrega en tiempo y forma y tener la oprtunidad de seguir supervisando y mejorando el sistema ante vulnerabilidades quese puedan presentar. Una vez concluido este periodo,Nombre, teléfono y dirección exacta del destinatario, los datos a conservar son; Colonia y zona para generar estadísticas, indicadores de entrega y análisis del desempeño logístico..

La bitácora de accesos se conservará durante 12 meses como evidencia de seguridad. Aunque no contiene datos personales de los destinatarios, sí registra Nombre de usuario, dirección IP, rol, fecha y actividad realizada dentro del sistema exclusivamente para el rol de administrador del sistema.

La eliminación automática de los datos que hayan cumplido su periodo de conservación se contempla en el issue #104, a cargo de Tadeo.

## 6. Derechos ARCO y principio de responsabilidad

Los derechos ARCO son acceso (artículo 22), rectificación (artículo 23), cancelación (artículo 24) y oposición (artículo 26). Ejercerlos es gratuito (artículo 34). El responsable debe responder en 20 días y hacer efectiva la respuesta en 15 más (artículo 31). Zonalia debe permitir localizar los datos de una persona por nombre, teléfono o guía, y corregir o suprimir un registro sin afectar a otros.

Principio de responsabilidad. El responsable debe adoptar medidas para cumplir la ley (artículo 13) y designar a una persona o departamento que atienda las solicitudes ARCO (artículo 29). En Zonalia, las evidencias de cumplimiento son la bitácora de accesos (#16), el registro de cambios de estado y las pruebas del sistema. Faltan la persona designada, las políticas internas y la capacitación del personal; deben marcarse como pendientes hasta que existan.

## 7. La ubicación del repartidor como dato personal

Las coordenadas de entrega y el registro de ubicación previsto en MongoDB permiten saber dónde está una persona identificable (artículo 2, fracción V). Un rastreo continuo puede revelar hábitos o el domicilio del repartidor, lo que podría generar un riesgo grave (artículo 2, fracción VI).

El rastreo de los repartidores se limitará a la jornada de entregas, desde el inicio de su ruta hasta el cierre de esta. No se realizará ningún seguimiento fuera del turno laboral, respetando el principio de proporcionalidad y la privacidad del trabajador. Esta actividad deberá comunicarse previamente al repartidor mediante el aviso de privacidad interno, considerando el marco aplicable de la Ley Federal del Trabajo y la protección de datos personales.

## 8. Seguridad de los datos y vulneraciones

El responsable debe mantener medidas de seguridad administrativas, técnicas y físicas (artículo 18). En Zonalia, las administrativas son los roles y las políticas; las técnicas son el cifrado, el hash de contraseñas, los tokens con vencimiento y la validación de entradas; las físicas son el control de acceso a los servidores. Algunas siguen planeadas y deben marcarse así en el documento final.

Si una vulneración afecta de forma significativa los derechos de los titulares, debe informarse de inmediato (artículo 19). Vulnerar la seguridad por causa imputable al responsable es una infracción (artículo 58, fracción XI). Quien, con ánimo de lucro, provoque una vulneración puede enfrentar de tres meses a tres años de prisión (artículo 62).

## 9. Datos sintéticos en este proyecto

La ley aplica sólo a datos de personas identificadas o identificables (artículo 2, fracción V). Los registros sintéticos sin relación con personas reales quedan fuera. Hay que evitar que un nombre o teléfono generado coincida con una persona real, y no mezclar datos reales en las pruebas. Las colonias pueden ser reales porque provienen del catálogo público de SEPOMEX. El proyecto no debe compartir datos reales con herramientas de IA.

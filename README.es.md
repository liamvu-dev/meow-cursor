[English](README.md) | [繁體中文](README.zh-Hant.md) | [简体中文](README.zh-Hans.md) | [日本語](README.ja.md) | [ไทย](README.th.md) | [한국어](README.ko.md) | **Español**

# Meow Cursor

Convierte el puntero del ratón en tu propio gato, en Mac y Windows.

Crea tu propio gato con los colores, las manchas y la forma que quieras, o elige uno de los 13 gatos incluidos.

Mueve el ratón y el gato corre detrás. Haz clic y da un toque con la pata. En lugar de la flecha verás un punto láser rojo: donde está el punto, ahí haces clic.

**Este fork** redibuja el gato de Mac como un gato chibi redondo y cabezón (negro liso por defecto, borde blanco grueso de pegatina, ojos de anillo) y reajusta sus gestos para las patas cortas. Mira [FORK.md](FORK.md) para ver en qué se diferencia del original. Este fork aún no tiene descarga: compila la app de Mac desde el código, abajo. La versión de Windows de este repositorio sigue siendo la original.

**Mac:** macOS 14 o posterior, chip de Apple o Intel · [Cómo instalarlo](#instalación-en-mac)

**Windows (versión original):** Windows 11 de 64 bits · [Cómo instalarlo](#instalación-en-windows)

![Un gato calicó se estira en el escritorio, pulsa un botón, hace rodar un ovillo, suelta corazones y al final se sienta a lamerse la pata](docs/images/readme/hero.gif)

- Pinta tus propias manchas. También puedes cambiar los colores y el cuerpo, y poner cada ojo de un color.
- Crea un gato como el tuyo a partir de fotos y guárdalo en un archivo para compartirlo con tus amigos.
- 14 gestos. El gato reacciona de forma distinta cuando haces clic, arrastras, giras la rueda o cambias el volumen. Si dejas quieto el ratón, se sienta, se lame y acaba durmiéndose.
- No necesita conexión a internet ni pide permisos del sistema.
- Disponible en siete idiomas: español, inglés, chino tradicional y simplificado, japonés, tailandés y coreano. Al principio usa el idioma del sistema, y puedes cambiarlo.

## Haz tu propio gato

![En el panel de control se eligen colores, se pintan manchas naranjas y negras sobre un gato blanco, se gira para pintar el otro lado y ese gato acaba siendo el puntero](docs/images/readme/paint/es.gif)

Haz clic en «Empezar» en la página «Pelaje», elige un color y el grosor del pincel, y pinta directamente sobre el gato. Puedes girarlo para llegar al lomo y a los lados, acercarte para los detalles y deshacer los errores.

- **Cambia los colores**: la base, las manchas, los ojos y la nariz. También puedes ponerle un collar y un cascabel.
- **Ajusta el cuerpo**: 4 cuerpos ya preparados y 11 ajustes para personalizarlo.
- **Compártelo**: guarda el gato en un archivo, envíalo y tus amigos tendrán el mismo. Mira [Comparte tu gato](#comparte-tu-gato).

## Gestos

**Clic y arrastre**

<table>
<tr>
<td align="center"><img src="docs/images/readme/actions/pawL.gif" width="150" alt="Pata izq."><br><b>Pata izq.</b><br>Clic izquierdo</td>
<td align="center"><img src="docs/images/readme/actions/pawR.gif" width="150" alt="Pata der."><br><b>Pata der.</b><br>Clic derecho</td>
<td align="center"><img src="docs/images/readme/actions/both.gif" width="150" alt="Abrazo"><br><b>Abrazo</b><br>Clic central</td>
<td align="center"><img src="docs/images/readme/actions/drag.gif" width="150" alt="Rodar ovillo"><br><b>Rodar ovillo</b><br>Arrastrar</td>
</tr>
</table>

**Rueda, sacudidas y más**

<table>
<tr>
<td align="center"><img src="docs/images/readme/actions/roll.gif" width="150" alt="Hacerse bola"><br><b>Hacerse bola</b><br>Rueda</td>
<td align="center"><img src="docs/images/readme/actions/meow.gif" width="150" alt="Maullar"><br><b>Maullar</b><br>Volumen</td>
<td align="center"><img src="docs/images/readme/actions/purr.gif" width="150" alt="Ronronear"><br><b>Ronronear</b><br>Agitar suave</td>
<td align="center"><img src="docs/images/readme/actions/dizzy.gif" width="150" alt="Marearse"><br><b>Marearse</b><br>Agitar fuerte</td>
<td align="center"><img src="docs/images/readme/actions/load.gif" width="150" alt="Ojos en giro"><br><b>Ojos en giro</b><br>Sistema ocupado</td>
</tr>
</table>

**Con el ratón quieto**

<table>
<tr>
<td align="center"><img src="docs/images/readme/actions/sit.gif" width="150" alt="Sentarse"><br><b>Sentarse</b><br>Al parar</td>
<td align="center"><img src="docs/images/readme/actions/groom.gif" width="150" alt="Lamerse"><br><b>Lamerse</b><br>Un rato</td>
<td align="center"><img src="docs/images/readme/actions/lie.gif" width="150" alt="Tumbarse"><br><b>Tumbarse</b><br>Un poco más</td>
<td align="center"><img src="docs/images/readme/actions/sleep.gif" width="150" alt="Dormir"><br><b>Dormir</b><br>Mucho rato</td>
<td align="center"><img src="docs/images/readme/actions/stretch.gif" width="150" alt="Estirarse"><br><b>Estirarse</b><br>Al despertar</td>
</tr>
</table>

El gato camina hacia donde mueves el ratón, y corre si lo mueves rápido. Sobre un botón o un enlace, el punto láser crece y aparece un anillo a su alrededor. Sobre un texto, vuelve el cursor de texto normal.

La marca del clic puede ser un punto láser, una huella o una flecha, o puedes no mostrar ninguna.

El gato se esconde mientras ves un vídeo a pantalla completa y vuelve al pausarlo o al salir de la pantalla completa. Si no quieres que salga en las capturas de pantalla, activa «Ocultar en capturas» en la página «Gestos». Mientras está activado, el puntero tampoco se ve en las grabaciones ni al compartir pantalla.

## Pelajes

<table>
<tr>
<td align="center"><img src="docs/images/readme/coats/white.png" height="120" alt="Blanco"><br>Blanco</td>
<td align="center"><img src="docs/images/readme/coats/black.png" height="120" alt="Negro"><br>Negro</td>
<td align="center"><img src="docs/images/readme/coats/grey.png" height="120" alt="Gris"><br>Gris</td>
<td align="center"><img src="docs/images/readme/coats/tuxedo.png" height="120" alt="Esmoquin"><br>Esmoquin</td>
<td align="center"><img src="docs/images/readme/coats/greywhite.png" height="120" alt="Gris y blanco"><br>Gris y blanco</td>
</tr>
<tr>
<td align="center"><img src="docs/images/readme/coats/cow.png" height="120" alt="Vaquita"><br>Vaquita</td>
<td align="center"><img src="docs/images/readme/coats/orange.png" height="120" alt="Naranja"><br>Naranja</td>
<td align="center"><img src="docs/images/readme/coats/orangewhite.png" height="120" alt="Naranja y blanco"><br>Naranja y blanco</td>
<td align="center"><img src="docs/images/readme/coats/tabby.png" height="120" alt="Atigrado"><br>Atigrado</td>
<td align="center"><img src="docs/images/readme/coats/silver.png" height="120" alt="Atigrado plata"><br>Atigrado plata</td>
</tr>
<tr>
<td align="center"><img src="docs/images/readme/coats/calico.png" height="120" alt="Calicó"><br>Calicó</td>
<td align="center"><img src="docs/images/readme/coats/tortie.png" height="120" alt="Carey"><br>Carey</td>
<td align="center"><img src="docs/images/readme/coats/siamese.png" height="120" alt="Siamés"><br>Siamés</td>
</tr>
</table>

Hay 13 pelajes incluidos. Úsalos tal cual o elige el más parecido y cámbialo. Cada mancha se puede mostrar u ocultar.

## Panel de control

Abre el panel de control desde la cara del gato. En un Mac está en la barra de menús; en Windows, a la derecha de la barra de tareas. Los colores del panel cambian según el gato que elijas.

<table>
<tr>
<td align="center" width="50%"><img src="docs/images/readme/panel/es-actions.jpg" width="410" alt="Gestos"><br><b>Gestos</b><br>Haz clic para ver cada gesto, cambia el tamaño y activa o quita los efectos</td>
<td align="center" width="50%"><img src="docs/images/readme/panel/es-shape.jpg" width="410" alt="Cuerpo"><br><b>Cuerpo</b><br>4 cuerpos ya preparados y 11 ajustes para personalizarlo</td>
</tr>
<tr>
<td align="center" width="50%"><img src="docs/images/readme/panel/es-coat.jpg" width="410" alt="Pelaje"><br><b>Pelaje</b><br>Cambia colores, pinta manchas y exporta a un archivo</td>
<td align="center" width="50%"><img src="docs/images/readme/panel/es-new.jpg" width="410" alt="Añadir un gato"><br><b>Añadir un gato</b><br>Elige un pelaje y un nombre, o importa el gato de otra persona</td>
</tr>
</table>

## Instalación en Mac

Necesitas macOS 14 o posterior. Este fork aún no tiene descarga compilada, así que compílala tú en un minuto más o menos, con Xcode o las Command Line Tools (`xcode-select --install`):

```bash
# en la carpeta de este repositorio
scripts/build.sh
open "dist/Meow Cursor.app"
```

`scripts/build.sh` compila una app universal (chip de Apple + Intel) y deja también un zip para compartir en `dist/`. Si solo quieres compilar para la arquitectura de tu Mac, pon `MEOW_NATIVE=1`. Para quedarte la app, arrastra `dist/Meow Cursor.app` a Aplicaciones. Si macOS la bloquea la primera vez porque no está certificada, ve a Ajustes del Sistema → Privacidad y seguridad, baja y haz clic en «Abrir igualmente». Solo tienes que hacerlo una vez.

La primera vez que la abres, el puntero se convierte en un gato chibi negro liso y la app te pide que elijas tu primer gato. Para pausar, cambiar de gato o salir, haz clic en la cara del gato en la barra de menús. Al salir vuelve tu puntero normal.

A partir de entonces, el gato aparece solo cada vez que inicias sesión. Si no lo quieres, haz clic en la cara del gato en la barra de menús y desmarca «Inicio automático», o desactívalo abajo a la derecha en la página «Gestos».

## Instalación en Windows

Necesitas Windows 11 de 64 bits, y no hace falta instalar nada más. En Windows 10 también debería funcionar, pero nadie lo ha probado todavía.

1. Descarga `Meow-Cursor-…-Windows-x64.zip` desde las [Releases del original](https://github.com/ang09356684/meow-cursor/releases) (la versión de Windows es la original, sin cambios en este fork), haz clic derecho en el archivo y elige «Extraer todo».
2. Abre la carpeta extraída y haz doble clic en `MeowCursor.exe`.
3. La app no tiene firma digital, así que Windows te avisa la primera vez. Si dice «Windows protegió su PC», haz clic en «Más información» y luego en «Ejecutar de todas formas». Si dice que no se puede comprobar quién la publica, haz clic en «Ejecutar».

La primera vez que la abres, el puntero se convierte en un gato calicó y la app te pide que elijas tu primer gato.

| Qué quieres hacer | Cómo se hace |
|---|---|
| Cambiar de gato, de color o de tamaño | Haz clic en la cara del gato, a la derecha de la barra de tareas. Si no la ves, haz clic antes en «^» |
| Pausar o salir | Haz clic derecho en la cara del gato |
| Que no se abra al iniciar sesión | Haz clic derecho en la cara del gato y desmarca «Inicio automático», o desactívalo abajo a la derecha en la página «Gestos» |
| Recuperar el puntero si desaparece | Pulsa Ctrl+Alt+Shift+M para cerrar la app. Vuelve tu puntero normal |
| Actualizar | Sal de la app y sustituye la carpeta antigua por la nueva. Tus gatos y ajustes se conservan |
| Eliminar | Desmarca «Inicio automático», sal de la app y borra la carpeta. Tus gatos y ajustes están en `%APPDATA%\MeowCursor` |

Mientras Windows pide permiso para hacer cambios, o mientras el menú Inicio está abierto, ves tu puntero normal. Después vuelve el gato.

También puedes compilarla tú con el [SDK de .NET 10](https://dotnet.microsoft.com/download/dotnet/10.0):

```powershell
# en la carpeta de este repositorio; el zip queda en windows\dist
powershell -ExecutionPolicy Bypass -File windows\package.ps1
```

## Comparte tu gato

1. En la página «Pelaje», haz clic en «Exportar…» para guardar el gato en un archivo `.meowcat` de solo unos KB.
2. Envía el archivo a un amigo. Al arrastrarlo al panel de control, tendrá el mismo gato. En un Mac también basta con hacer doble clic en el archivo. Los gatos se pueden compartir entre Mac y Windows.

El archivo solo contiene el nombre, los colores, las manchas y el cuerpo del gato. No incluye fotos.

## Crea tu gato a partir de fotos

Una herramienta traza las manchas de tus fotos en un primer borrador. Después se corrige comparándolo con las fotos hasta que se parezca.

Necesitas estos cuatro ángulos, con 2 o 3 fotos de cada uno. Izquierda y derecha son las del propio gato, y las manchas de los dos lados suelen ser distintas.

| Ángulo | Cómo hacer la foto |
|---|---|
| Cara, de frente | Agáchate a la altura del gato, con la cara hacia la cámara y los ojos abiertos |
| Lado izquierdo entero | La cabeza hacia la izquierda de la foto, de pie o andando |
| Lado derecho entero | La cabeza hacia la derecha de la foto, de pie o andando |
| Desde arriba y por detrás | El gato de espaldas, fotografiado hacia abajo, de las orejas al lomo. Es la que más se olvida, y sin ella la nuca sale mal |

Lo más fácil es abrir [Claude Code](https://claude.com/claude-code) en esta carpeta y decirle «añade un gato nuevo con las fotos de esta carpeta». La skill `new-cat` incluida revisa las fotos, hace el borrador, lo corrige y te pide que lo confirmes.

La herramienta en sí solo procesa las fotos en tu Mac. Con Claude Code, Claude necesita ver las fotos, así que se le envían.

También puedes ejecutar los comandos tú:

```bash
swift build -c release
.build/release/CatCursor --new-cat mimi --name Mimi --photos ~/Pictures/mimi --out preview/mimi
# compara las imágenes de preview/mimi/mimi-check/, edita preview/mimi/mimi.json y exporta
.build/release/CatCursor --cats preview/mimi --export-cats ~/Desktop
```

Haz doble clic en `Mimi.meowcat` en el escritorio para añadirlo a la app. La guía completa está en [docs/03_new_cat.md](docs/03_new_cat.md) (en chino).

## Desarrollo

La versión para Mac está escrita en Swift con AppKit, SwiftUI y Metal, sin paquetes de terceros. La versión para Windows está en `windows/`, escrita en C# con WPF y Direct3D. El gato no es una serie de imágenes: un esqueleto y un shader lo dibujan al momento, así que puede mirar en cualquier dirección.

![Esqueleto](docs/images/skeleton.png)

La documentación está en chino tradicional.

| Tema | Archivo |
|---|---|
| Visión general y lista de documentos | [docs/01_flow.md](docs/01_flow.md) |
| Arquitectura y coordenadas de las manchas | [docs/02_architecture.md](docs/02_architecture.md) |
| Esqueleto y gestos | [docs/04_rig.md](docs/04_rig.md), [docs/07_motion.md](docs/07_motion.md) |
| Traducciones y cómo añadir un idioma | [docs/10_languages.md](docs/10_languages.md) |
| Versión para Windows | [docs/09_mac_windows.md](docs/09_mac_windows.md) |

```bash
scripts/check.sh       # comprueba los gestos y el dibujo (chibi std max min)
scripts/check/panel.sh     # comprueba el panel de control
scripts/readme.sh          # rehace las imágenes de esta página (necesita ffmpeg)
```

## Créditos

Inspirado en [Cat cursor](https://x.com/bitan_builds/status/2136065279038029899), de Bitan Paul ([@bitan_builds](https://x.com/bitan_builds)). El gato y el programa se hicieron desde cero.

## Licencia

[MIT](LICENSE). Puedes usarla, modificarla y compartirla libremente, siempre que conserves el aviso de licencia.

<p align="center">
  <img src="docs/icon.png" width="128" height="128" alt="Icono de Prism">
</p>

<h1 align="center">Prism</h1>

<p align="center">
  Gestor de portapapeles para la barra de menús de macOS, con Liquid Glass.<br>
  Todo lo que copias, a un <kbd>⇧</kbd><kbd>⌘</kbd><kbd>V</kbd> de distancia.
</p>

<p align="center">
  <a href="https://github.com/Nonillo/Prism/releases/latest"><b>Descargar la última versión</b></a> ·
  <a href="docs/INSTALAR.md">Guía de instalación</a> ·
  <a href="LICENSE">Licencia MIT</a>
</p>

---

Prism es una app nativa (Swift 6 + SwiftUI + SwiftData) que vive en la barra de menús.
Guarda tu historial del portapapeles y lo muestra en un menú compacto junto al cursor, con
búsqueda instantánea, elementos fijados y snippets. Sin dependencias externas.

## Funciones

- **Historial inteligente**: texto, texto enriquecido, enlaces, imágenes, archivos y
  colores hex (`#RRGGBB` / `#RGB`) con muestra de color. Registra la app de origen.
- **Sin duplicados**: volver a copiar algo existente lo sube arriba.
- **Menú emergente compacto** junto al cursor: los 10 últimos a mano (<kbd>⌘1</kbd>…<kbd>⌘0</kbd>)
  y el resto en grupos «11 – 20», «21 – 30»… desplegables.
- **Vista previa** flotante al detenerte sobre un elemento (texto, imagen, color, URL…).
- **Búsqueda** por subcadena y difusa (ignora tildes y mayúsculas) y filtros por tipo.
- **Fijados**: nunca se borran automáticamente.
- **Snippets** organizados en carpetas.
- **Pegado automático** en la app activa (con permiso de Accesibilidad).
- **Privacidad**: ignora gestores de contraseñas (1Password, Bitwarden, Llaveros…) y el
  contenido marcado como oculto/temporal (`org.nspasteboard.ConcealedType`, etc.). Todo se
  guarda en local.
- Pausar captura, límite de historial configurable, abrir al iniciar sesión, color de acento.

## Instalación

1. Descarga `Prism-x.y.z.dmg` desde
   **[Releases](https://github.com/Nonillo/Prism/releases/latest)**.
2. Arrastra Prism a **Aplicaciones**.
3. La app no está notarizada por Apple: la primera vez ábrela desde
   **Ajustes del Sistema → Privacidad y seguridad → «Abrir igualmente»**, o ejecuta
   `xattr -dr com.apple.quarantine /Applications/Prism.app`.
4. Concede **Accesibilidad** para el pegado automático.

Los pasos detallados están en **[docs/INSTALAR.md](docs/INSTALAR.md)**.

Requisitos: macOS 26 o posterior.

## Atajos

| Atajo | Acción |
|-------|--------|
| <kbd>⇧⌘V</kbd> | Abrir / cerrar el menú (configurable en Ajustes › General) |
| Escribir | Buscar en historial y snippets |
| <kbd>↑</kbd> <kbd>↓</kbd> | Moverse por las filas |
| <kbd>→</kbd> / <kbd>←</kbd> | Desplegar / plegar un grupo o carpeta |
| <kbd>↩</kbd> | Pegar (o desplegar si es un grupo) |
| <kbd>⌘1</kbd> … <kbd>⌘9</kbd>, <kbd>⌘0</kbd> | Pegar el elemento con ese número |
| <kbd>⇥</kbd> | Saltar a la siguiente sección (Fijados → Historial → Snippets) |
| <kbd>⌘P</kbd> | Fijar / desfijar |
| <kbd>⌘⌫</kbd> | Eliminar |
| <kbd>⌘←</kbd> <kbd>⌘→</kbd> | Cambiar de filtro |
| <kbd>⌘,</kbd> | Ajustes |
| <kbd>esc</kbd> | Borrar la búsqueda o cerrar |

Desde el icono de la barra de menús: 10 elementos recientes (teclas <kbd>1</kbd>…<kbd>0</kbd>),
Ajustes, Pausar captura, Borrar historial y Salir.

## Compilar desde el código

Requisitos: Xcode 26+ (SDK de macOS 26, Swift 6.2+). Probado con Xcode 27.2 / Swift 6.4.

```bash
git clone https://github.com/Nonillo/Prism.git
cd Prism
./build.sh          # compila y genera dist/Prism.app
./build.sh run      # compila y abre la app
./build.sh clean    # borra .build y dist
```

`build.sh` compila con `swift build -c release`, monta `Prism.app` (`LSUIElement`, sin
icono en el Dock), inyecta la versión desde `VERSION`, genera el icono con CoreGraphics y
firma la app.

### Firma estable (recomendado)

Con firma ad-hoc cada compilación tiene una firma distinta y macOS olvida el permiso de
Accesibilidad. Crea una vez un certificado local autofirmado:

```bash
./scripts/create-signing-cert.sh
```

`build.sh` lo usa automáticamente («Prism Local Signing», con hardened runtime). El
requisito designado queda `identifier "dev.local.prism" and certificate root = H"…"`, que
no cambia entre compilaciones. Si `codesign` no puede acceder a la clave, ejecuta una vez
(pide la contraseña del Mac):

```bash
security set-key-partition-list -S apple-tool:,apple:,codesign: -s -D "Prism Local Signing" -t private ~/Library/Keychains/login.keychain-db
```

Variables de `build.sh`: `PRISM_SIGN_IDENTITY`, `PRISM_SIGNING_KEYCHAIN` (llavero concreto),
`PRISM_ALLOW_ADHOC=1` (permitir ad-hoc si falla la identidad) y `PRISM_UPDATE_FEED_URL`.

## Publicar una versión

1. Sube la versión en `VERSION` (`VERSION=` → CFBundleShortVersionString, `BUILD=` →
   CFBundleVersion) y haz commit.
2. Crea y sube la etiqueta, que debe coincidir con `VERSION`:

   ```bash
   git tag v1.0.0
   git push origin v1.0.0
   ```

3. El workflow [`release.yml`](.github/workflows/release.yml) compila en un runner de macOS,
   firma con el certificado guardado en los secretos `SIGNING_CERT_P12_BASE64` y
   `SIGNING_CERT_PASSWORD` (llavero temporal), ejecuta `./release.sh` y publica en
   Releases el DMG, el ZIP y `SHA256SUMS` con notas generadas. Si faltan los secretos,
   firma ad-hoc y lo avisa.

Para exportar el certificado y configurar los secretos:
`./scripts/export-signing-cert.sh` (guarda el `.p12` fuera del repositorio e indica los
comandos `gh secret set`).

También se puede generar todo en local con `./release.sh`, que deja en `dist/`:

| Archivo | Contenido |
|---------|-----------|
| `Prism-<versión>.dmg` | App + acceso a Aplicaciones + `LEEME.txt`, con fondo «Arrastra Prism a Aplicaciones». Si Finder no permite automatizarse, sale un DMG correcto sin decorar. |
| `Prism-<versión>.zip` | La app comprimida con `ditto` (conserva la firma). |
| `SHA256SUMS` | Sumas SHA-256 del DMG y el ZIP. |
| `LEEME.txt`, `INSTALAR.md` | Instrucciones de instalación. |

## Actualizaciones

En **Ajustes › Acerca de › Buscar actualizaciones** Prism consulta
`PrismUpdateFeedURL` (por defecto
`https://api.github.com/repos/Nonillo/Prism/releases/latest`), compara versiones y ofrece
abrir la descarga (el DMG de la release, o su página). No instala nada por sí sola.

El formato se detecta automáticamente. Además de la respuesta de la API de GitHub
(`tag_name`, `html_url`, `body`, `assets[].browser_download_url`), acepta un JSON propio
para alojarlo en cualquier hosting estático con HTTPS:

```json
{
  "version": "1.1.0",
  "url": "https://example.com/prism/Prism-1.1.0.dmg",
  "notes": "Novedades de esta versión (opcional)."
}
```

Para usar otro feed: `PRISM_UPDATE_FEED_URL="https://example.com/prism/update.json" ./release.sh`
(una cadena vacía oculta la función).

## Datos y permisos

- Historial y snippets: `~/Library/Application Support/Prism/Prism.store`.
- **Accesibilidad**: solo para simular <kbd>⌘V</kbd>. Sin ella, Prism copia el elemento y
  lo pegas tú.
- **Abrir al iniciar sesión**: `SMAppService`; puede requerir aprobación en
  Ajustes del Sistema › General › Ítems de inicio.

## Estructura

```
Prism/
├── Package.swift            # SPM, macOS 26, Swift 6 (aislamiento MainActor por defecto)
├── VERSION                  # versión y número de build (fuente única)
├── build.sh · release.sh    # compilación/firma · DMG + ZIP + SHA256SUMS
├── scripts/                 # crear y exportar el certificado de firma local
├── .github/workflows/       # CI y release por etiqueta
├── Resources/               # Info.plist, plantilla de LEEME.txt
├── Tools/                   # generadores del icono y del fondo del DMG
├── docs/                    # INSTALAR.md, icono
└── Sources/Prism/
    ├── App/                 # main.swift, AppDelegate (barra de menús, atajo)
    ├── Models/              # ClipItem, Snippet/SnippetFolder (SwiftData), tipos y filtros
    ├── Services/            # portapapeles, almacenamiento, atajo (Carbon), pegado,
    │                        # preferencias, inicio de sesión, actualizaciones
    ├── Utilities/           # colores hex, búsqueda difusa, tiempo relativo, iconos
    └── Views/               # menú emergente, vista previa, Ajustes, componentes
```

## Licencia

[MIT](LICENSE) © Nonillo

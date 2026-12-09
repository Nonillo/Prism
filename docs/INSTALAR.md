# Instalar Prism

Prism es un gestor de portapapeles para la barra de menús de macOS. Guarda lo que copias
(texto, enlaces, imágenes, colores, archivos) y lo vuelves a pegar con **⇧⌘V**.

Requisitos: **macOS 26 o posterior** (Mac con Apple silicon).

## 1. Copiar la app

1. Descarga `Prism-<versión>.dmg` de la página de
   [Releases](https://github.com/Nonillo/Prism/releases/latest) y ábrelo.
2. Arrastra **Prism** a la carpeta **Aplicaciones**.
3. Expulsa el disco «Prism».

(Si te han pasado el `.zip`, descomprímelo y mueve `Prism.app` a Aplicaciones.)

## 2. Abrirla la primera vez

Prism no está firmada por Apple (es una herramienta interna, sin cuenta de desarrollador),
así que la primera vez macOS la bloqueará con un aviso del tipo *«No se ha podido
verificar que Prism no contenga software malicioso»*. Pulsa **Hecho** (no «Trasladar a la
papelera») y elige **una** de estas dos opciones:

**Opción A — Ajustes del Sistema (recomendada)**

1. Abre **Ajustes del Sistema → Privacidad y seguridad**.
2. Baja hasta la sección **Seguridad**: verás *«Se ha bloqueado el uso de "Prism"…»*.
3. Pulsa **Abrir igualmente** y confirma con tu contraseña o Touch ID.
4. Vuelve a abrir Prism desde Aplicaciones y pulsa **Abrir** en el último aviso.

> En las versiones actuales de macOS el truco de *clic derecho → Abrir* ya **no** sirve
> para esto; usa Ajustes del Sistema o la opción B.

**Opción B — Terminal (una línea)**

```bash
xattr -dr com.apple.quarantine /Applications/Prism.app
```

Después ábrela normalmente desde Aplicaciones.

Solo hay que hacerlo una vez por versión.

## 3. Permitir el pegado automático (Accesibilidad)

Para que Prism pegue directamente en la app en la que estás, necesita permiso de
Accesibilidad:

1. En Prism: icono de la barra de menús → **Ajustes… → General → Solicitar permiso**.
2. En **Ajustes del Sistema → Privacidad y seguridad → Accesibilidad**, activa **Prism**.

Sin este permiso Prism funciona igual, pero solo **copia** el elemento: lo pegas tú con ⌘V.

> Al instalar una versión nueva normalmente se conserva el permiso. Si el pegado
> automático deja de funcionar tras actualizar, quita Prism de la lista de Accesibilidad
> (botón −) y vuelve a activarlo.

## 4. Uso básico

- **⇧⌘V** abre el menú de Prism junto al cursor (se puede cambiar en Ajustes → General).
- Escribe para buscar · **↑ ↓** para moverte · **↩** para pegar · **⌘1…⌘9 / ⌘0** pegado rápido.
- **→ / ←** abren y cierran los grupos «11 – 20», «21 – 30» y las carpetas de snippets.
- **⌘P** fija un elemento (nunca se borra) · **⌘⌫** lo elimina · **esc** cierra.
- Los snippets (textos guardados) se crean en **Ajustes → Snippets**.

## 5. Abrir al iniciar sesión (opcional)

**Ajustes → General → «Abrir Prism al iniciar sesión»**. Si macOS lo pide, apruébalo en
**Ajustes del Sistema → General → Ítems de inicio**.

## Actualizar

Cierra Prism (icono de la barra de menús → Salir), instala la nueva versión igual que en el
paso 1 (sustituye la anterior) y repite el paso 2. Tu historial y tus ajustes se conservan.

## Desinstalar

Borra `/Applications/Prism.app`. Para eliminar también los datos:
`~/Library/Application Support/Prism`.

# personal-acounting-frontend

App en Flutter de contabilidad personal para móvil, web y escritorio. Consume `personal-acounting-api`.

## Configurar

Copia `config/example.json` como `config/local.json` (git lo ignora) y completa:

| Clave | Valor |
|---|---|
| `API_URL` | Dirección de la API. En el emulador de Android, `http://10.0.2.2:5080` |
| `API_KEY` | El mismo valor que `ApiKeys__Frontend` en el `.env` de la API |

La `API_KEY` queda dentro de la app compilada y se puede extraer: identifica a la app, no es un secreto.

## Ejecutar

Con la API en marcha:

```
flutter run -d chrome --web-port 3000 --dart-define-from-file=config/local.json
```

En web, el puerto debe estar en `Cors__AllowedOrigins` de la API. Para otros dispositivos, cambia
`-d chrome` por uno de `flutter devices`.

## Compilar

```
flutter build web --dart-define-from-file=config/local.json
flutter build apk --dart-define-from-file=config/local.json
```

Fuera de tu equipo usa siempre HTTPS: además de proteger los datos, el almacenamiento cifrado de la
versión web no funciona sin él. iOS y macOS bloquean las conexiones HTTP externas.

## Verificar

```
flutter analyze
flutter test
```

## Estructura

- `lib/api`: cliente HTTP, renovación de la sesión y modelos.
- `lib/app_state.dart`: sesión, catálogos y aviso de cambios.
- `lib/pages`: una pantalla por archivo, con sus formularios.
- `lib/widgets`: piezas compartidas.
- `lib/projection.dart`: gasto previsto y saldo final de este mes y el próximo.
- `lib/money.dart`: montos enteros en la unidad mínima, sin decimales binarios.

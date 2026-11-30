# Gastito

Aplicación móvil en Flutter para llevar el control de ingresos y gastos personales, con foto del ticket, dictado por voz, ubicación GPS, presupuestos mensuales, deudas con otras personas y respaldo en un servidor propio (FastAPI + MySQL).

Proyecto final de **Programación de Dispositivos Móviles**.

**Integrantes:**

* Pablo Valladares Cardenas
* Carlos Alexis Gutiérrez

\---

## Funcionalidades

|Módulo|Qué hace|Dónde se guarda|
|-|-|-|
|Movimientos|Registrar, editar y eliminar ingresos y egresos; vista por mes con balance|SQLite (celular)|
|Dictado por voz|"Me gasté 35 pesos en el Uber" llena monto, tipo y categoría|—|
|Ticket|Foto con cámara o galería, guardada en una carpeta permanente|Archivos (celular)|
|Ubicación|GPS opcional al registrar; mapa en el detalle (OpenStreetMap)|SQLite (celular)|
|Categorías|Predeterminadas + personalizadas, en cuadrícula|SQLite (celular)|
|Presupuestos|Límite mensual por categoría con barra de avance y avisos|SQLite (celular)|
|Resumen|Totales del mes por categoría|SQLite (celular)|
|Cuentas|Registro e inicio de sesión; cada cuenta ve solo sus datos|MySQL (servidor) + SharedPreferences|
|Personas y deudas|"Me debe" / "le debo", saldo por persona y "saldar cuentas"|MySQL (servidor)|
|Respaldo|Subir y restaurar los movimientos en el servidor|MySQL (servidor)|
|Exportar|Archivo CSV con todos los movimientos para abrir en Excel|Archivo plano (celular)|

\---

## Tecnologías

**App (Flutter / Dart):** `sqflite`, `path`, `path\_provider`, `image\_picker`, `speech\_to\_text`, `geolocator`, `flutter\_map`, `latlong2`, `http`, `shared\_preferences`, `share\_plus`, `flutter\_localizations`.

**Servidor (Python):** FastAPI, Uvicorn, SQLAlchemy 2.0, Pydantic v2, PyMySQL. Base de datos **MySQL 8**.

\---

## Estructura del repositorio

```
gastito/
├── lib/                      ← App de Flutter
│   ├── main.dart             ← Punto de entrada, rutas y sesión
│   ├── models/               ← Clases de datos (Movimiento, Persona, Deuda…)
│   ├── data/                 ← Acceso a datos: SQLite (repositorios) y API (http)
│   ├── services/             ← Hardware y utilidades (cámara, voz, GPS, CSV…)
│   ├── screens/              ← Pantallas
│   ├── widgets/              ← Componentes reutilizables
│   └── utils/                ← Formato de dinero y fechas
├── assets/images/            ← Logo e ilustraciones
└── backend/                  ← API REST (FastAPI)
    ├── database/gastito\_db.sql   ← Script de la base de datos
    ├── database.py           ← Conexión con MySQL
    ├── models.py             ← Entidades ORM
    ├── schemas.py            ← DTO (Pydantic)
    ├── repository.py         ← Consultas (con joinedload contra N+1)
    ├── service.py            ← Reglas de negocio
    ├── router.py             ← Rutas REST
    ├── main.py               ← Arranque del servidor
    └── requirements.txt      ← Dependencias de Python
```

\---

## Cómo ejecutar

### 1\. Base de datos (MySQL)

1. Abrir MySQL Workbench.
2. Ejecutar el script `backend/database/gastito\_db.sql`. Crea la base `gastito\_db` con sus 4 tablas.

### 2\. Servidor (FastAPI)

```bash
cd backend
python -m venv venv
venv\\Scripts\\activate            # En Windows (PowerShell: .\\venv\\Scripts\\Activate.ps1)
pip install -r requirements.txt
```

Copiar `credenciales\_ejemplo.py` como `credenciales.py` y escribir la contraseña de MySQL (este archivo no se sube a GitHub).

```bash
python main.py
```

* Documentación interactiva: `http://127.0.0.1:8000/docs`
* El servidor escucha en `0.0.0.0:8000` para que el celular se conecte por Wi-Fi.

### 3\. App (Flutter)

1. Conectar un celular Android con depuración USB, en la **misma red Wi-Fi** que la computadora.
2. Ejecutar:

```bash
   flutter pub get
   flutter run
   ```

3. En la app: **Configurar servidor** (o **Ajustes**) → escribir la IP de la computadora con el puerto, por ejemplo `192.168.1.70:8000` → **Guardar y probar conexión**.
4. Crear una cuenta e iniciar sesión.

\---

## API REST (resumen)

|Método|Ruta|Descripción|
|-|-|-|
|POST|`/api/v1/usuarios/registro`|Crear cuenta|
|POST|`/api/v1/usuarios/login`|Iniciar sesión|
|GET / POST|`/api/v1/usuarios/{id}/personas`|Listar / agregar personas|
|PUT / DELETE|`/api/v1/usuarios/{id}/personas/{pid}`|Editar / eliminar persona|
|POST|`/api/v1/usuarios/{id}/personas/{pid}/saldar`|Marcar sus deudas como pagadas|
|GET / POST|`/api/v1/usuarios/{id}/personas/{pid}/deudas`|Listar / registrar deudas|
|PUT / DELETE|`/api/v1/usuarios/{id}/deudas/{did}`|Editar / eliminar deuda|
|GET / POST|`/api/v1/usuarios/{id}/respaldo`|Descargar / subir respaldo|

Códigos de respuesta: 200, 201, 204 y, en errores, 401, 404, 409 y 422.

\---

## Limitaciones conocidas

* La sesión se identifica con el id del usuario; una versión de producción usaría tokens JWT.
* El respaldo guarda los datos de los movimientos, pero no las fotos de los tickets.
* El servidor está pensado para correr en una red local (no está publicado en internet).


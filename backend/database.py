# =============================================================
# database.py - Conexión con MySQL (basado en S28).
#
# Diferencia con la presentación: allá usaron SQLite (un archivo);
# aquí usamos MySQL, un servidor de base de datos real.
# =============================================================

from urllib.parse import quote_plus

from sqlalchemy import create_engine
from sqlalchemy.orm import declarative_base, sessionmaker

from credenciales import DB_HOST, DB_NOMBRE, DB_PASSWORD, DB_PUERTO, DB_USUARIO

# URL de conexión con el formato:
#   mysql+pymysql://usuario:contraseña@servidor:puerto/base_de_datos
# - "pymysql" es el paquete que habla con MySQL.
# - quote_plus protege la contraseña si tiene símbolos especiales.
# - charset=utf8mb4 permite guardar acentos, ñ y emojis.
DATABASE_URL = (
    f"mysql+pymysql://{DB_USUARIO}:{quote_plus(DB_PASSWORD)}"
    f"@{DB_HOST}:{DB_PUERTO}/{DB_NOMBRE}?charset=utf8mb4"
)

# create_engine gestiona la conexión física con la base de datos.
engine = create_engine(
    DATABASE_URL,
    pool_pre_ping=True,  # Revisa que la conexión siga viva antes de usarla.
    pool_recycle=3600,   # Renueva las conexiones cada hora (MySQL cierra las inactivas).
)
# Nota: en S28 aparece connect_args={"check_same_thread": False}.
# Eso es SOLO para SQLite; con MySQL no se necesita.

# sessionmaker crea "fábricas" de sesiones: una sesión por cada petición.
SessionLocal = sessionmaker(autocommit=False, autoflush=False, bind=engine)

# Base declarativa: de ella heredarán las clases (modelos) de las tablas.
Base = declarative_base()


def get_db():
    """Abre una sesión para cada petición y la cierra al terminar (S28).

    FastAPI la usa con Depends(get_db): es inyección de dependencias.
    El "finally" garantiza que la sesión se cierre aunque haya un error.
    """
    db = SessionLocal()
    try:
        yield db
    finally:
        db.close()
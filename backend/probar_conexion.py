# =============================================================
# probar_conexion.py - Comprueba que Python puede conectarse a MySQL.
# Uso: python probar_conexion.py
# =============================================================

from sqlalchemy import text

from database import engine

try:
    with engine.connect() as conexion:
        version = conexion.execute(text("SELECT VERSION()")).scalar()
        tablas = conexion.execute(text("SHOW TABLES")).fetchall()

    print(f"Conexión exitosa a MySQL {version}")
    print("Tablas encontradas:")
    for (nombre_tabla,) in tablas:
        print(f"  - {nombre_tabla}")

except Exception as error:
    print("No se pudo conectar a MySQL:")
    print(error)
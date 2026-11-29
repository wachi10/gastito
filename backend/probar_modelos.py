# =============================================================
# probar_modelos.py - Comprueba que cada modelo coincide con su tabla.
# Uso: python probar_modelos.py
# =============================================================

from database import SessionLocal
from models import DeudaModel, MovimientoRespaldoModel, PersonaModel, UsuarioModel

db = SessionLocal()
try:
    for modelo in (UsuarioModel, PersonaModel, DeudaModel, MovimientoRespaldoModel):
        # .first() pide TODAS las columnas del modelo: si alguna no existe
        # en MySQL, aquí sale el error.
        db.query(modelo).first()
        total = db.query(modelo).count()
        print(f"OK  {modelo.__tablename__:<22} ({total} registros)")
    print("Todos los modelos coinciden con las tablas de MySQL.")
except Exception as error:
    print("Hay un problema con los modelos:")
    print(error)
finally:
    db.close()
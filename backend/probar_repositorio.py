# =============================================================
# probar_repositorio.py - Prueba los repositorios con datos reales.
# Crea datos de prueba, los consulta y al final los borra.
# Uso: python probar_repositorio.py
# =============================================================
import logging
from datetime import date

from database import SessionLocal, engine
from models import DeudaModel, PersonaModel, UsuarioModel
from repository import DeudaRepository, PersonaRepository, UsuarioRepository
from schemas import PersonaResponseDTO

db = SessionLocal()
usuarios = UsuarioRepository(db)
personas = PersonaRepository(db)
deudas = DeudaRepository(db)

usuario = None
try:
    # 1. Crear un usuario de prueba.
    usuario = usuarios.crear(UsuarioModel(
        nombre="Prueba", correo="prueba@gastito.com", password_hash="solo-prueba"
    ))
    print(f"1) Usuario creado con id {usuario.id}")

    # 2. Agregar a Carlos con el ejemplo de las deudas.
    carlos = personas.crear(PersonaModel(usuario_id=usuario.id, nombre="Carlos"))
    deudas.crear(DeudaModel(persona_id=carlos.id, tipo="me_debe", monto=200,
                            concepto="Le presté dinero", fecha=date.today()))
    deudas.crear(DeudaModel(persona_id=carlos.id, tipo="le_debo", monto=80,
                            concepto="Me compró una hamburguesa", fecha=date.today()))
    print("2) Carlos y sus 2 deudas creados")

    # 3. Listar personas con su saldo. echo=True muestra el SQL en la consola:
    #    verás UN solo SELECT con LEFT OUTER JOIN (sin problema N+1).
    print("3) Consulta SQL que hace joinedload:")
    db.expire_all()  # Olvida lo que tenía en memoria para que sí consulte a MySQL.
    logging.basicConfig()
    logging.getLogger("sqlalchemy.engine").setLevel(logging.INFO)   # Muestra el SQL
    lista = personas.listar_por_usuario(usuario.id)
    logging.getLogger("sqlalchemy.engine").setLevel(logging.WARNING)  # Lo vuelve a ocultar

    for persona in lista:
        dto = PersonaResponseDTO.from_orm_model(persona)
        print(f"   -> {dto.nombre}: saldo {dto.saldo} ({dto.deudas_pendientes} pendientes)")

    # 4. Saldar las deudas.
    total = deudas.marcar_todas_pagadas(carlos.id)
    db.expire_all()
    carlos = personas.obtener_por_id(carlos.id)
    print(f"4) {total} deudas marcadas como pagadas. "
          f"Nuevo saldo: {PersonaResponseDTO.from_orm_model(carlos).saldo}")

except Exception as error:
    print("Error durante la prueba:")
    print(error)

finally:
    # 5. Limpiar: al borrar el usuario, MySQL borra en cascada a Carlos y sus deudas.
    if usuario is not None:
        db.delete(usuario)
        db.commit()
        print("5) Datos de prueba eliminados")
    db.close()
# =============================================================
# probar_servicios.py - Prueba las reglas de negocio.
# Crea datos de prueba y al final los borra.
# Uso: python probar_servicios.py
# =============================================================

from datetime import date

from database import SessionLocal
from models import UsuarioModel
from schemas import (
    DeudaCreateDTO,
    PersonaCreateDTO,
    RespaldoCreateDTO,
    UsuarioLoginDTO,
    UsuarioRegistroDTO,
)
from service import (
    ConflictoError,
    CredencialesInvalidasError,
    DeudaService,
    NoEncontradoError,
    PersonaService,
    RespaldoService,
    UsuarioService,
)

db = SessionLocal()
ids_creados = []
try:
    usuarios = UsuarioService(db)

    # 1. Registro y contraseña cifrada.
    pablo = usuarios.registrar(UsuarioRegistroDTO(
        nombre="Pablo Prueba", correo="Pablo.Prueba@Gastito.com", password="secreta123"))
    ids_creados.append(pablo.id)
    guardado = db.get(UsuarioModel, pablo.id).password_hash
    print(f"1) Registrado: {pablo.correo} (id {pablo.id})")
    print(f"   Contraseña en MySQL: {guardado[:45]}...")

    # 2. Correo repetido.
    try:
        usuarios.registrar(UsuarioRegistroDTO(
            nombre="Otro", correo="pablo.prueba@gastito.com", password="otra1234"))
    except ConflictoError as e:
        print(f"2) Correo repetido rechazado: {e}")

    # 3. Login incorrecto y correcto.
    try:
        usuarios.iniciar_sesion(UsuarioLoginDTO(
            correo="pablo.prueba@gastito.com", password="incorrecta"))
    except CredencialesInvalidasError as e:
        print(f"3) Login con contraseña mala: {e}")
    sesion = usuarios.iniciar_sesion(UsuarioLoginDTO(
        correo="pablo.prueba@gastito.com", password="secreta123"))
    print(f"   Login correcto: bienvenido, {sesion.nombre}")

    # 4. Persona y deudas.
    personas = PersonaService(db)
    deudas = DeudaService(db)
    carlos = personas.crear(pablo.id, PersonaCreateDTO(nombre="Carlos", telefono="5512345678"))
    deudas.crear(pablo.id, carlos.id, DeudaCreateDTO(
        tipo="me_debe", monto=200, concepto="Le presté dinero", fecha=date.today()))
    deudas.crear(pablo.id, carlos.id, DeudaCreateDTO(
        tipo="le_debo", monto=80, concepto="Me compró una hamburguesa", fecha=date.today()))
    print(f"4) Saldo de Carlos: {personas.listar(pablo.id)[0].saldo}")

    # 5. Otro usuario NO puede ver a Carlos.
    intruso = usuarios.registrar(UsuarioRegistroDTO(
        nombre="Intruso", correo="intruso@gastito.com", password="intruso123"))
    ids_creados.append(intruso.id)
    try:
        deudas.listar(intruso.id, carlos.id)
    except NoEncontradoError as e:
        print(f"5) El intruso intentó ver las deudas de Carlos: {e}")

    # 6. Saldar.
    print(f"6) Después de saldar: {personas.saldar(pablo.id, carlos.id).saldo}")

    # 7. Respaldo.
    respaldos = RespaldoService(db)
    resultado = respaldos.subir(pablo.id, RespaldoCreateDTO(movimientos=[
        {"id_local": 1, "tipo": "egreso", "monto": 35, "categoria": "Transporte",
         "descripcion": "Uber", "fecha": "2026-11-29T10:30:00"},
        {"id_local": 2, "tipo": "ingreso", "monto": 4000, "categoria": "Beca",
         "fecha": "2026-11-15T09:00:00"},
    ]))
    print(f"7) Respaldo guardado: {resultado.total} movimientos")

except Exception as error:
    print("Error durante la prueba:")
    print(repr(error))

finally:
    # Limpieza: borrar los usuarios borra en cascada todo lo demás.
    for usuario_id in ids_creados:
        usuario = db.get(UsuarioModel, usuario_id)
        if usuario is not None:
            db.delete(usuario)
    db.commit()
    db.close()
    print("8) Datos de prueba eliminados")
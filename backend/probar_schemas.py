# =============================================================
# probar_schemas.py - Muestra cómo los DTO aceptan o rechazan datos.
# Uso: python probar_schemas.py
# =============================================================

from pydantic import ValidationError

from schemas import DeudaCreateDTO, UsuarioRegistroDTO

print("1) Deuda válida:")
deuda = DeudaCreateDTO(tipo="me_debe", monto=200, concepto="  Préstamo  ", fecha="2026-11-29")
print("   ", deuda)  # Fíjate: el concepto quedó sin espacios.

print("\n2) Deuda inválida (tipo raro, monto negativo, sin concepto):")
try:
    DeudaCreateDTO(tipo="regalo", monto=-50, concepto="", fecha="2026-11-29")
except ValidationError as error:
    for detalle in error.errors():
        print(f"    - {detalle['loc'][0]}: {detalle['msg']}")

print("\n3) Usuario con correo inválido y contraseña corta:")
try:
    UsuarioRegistroDTO(nombre="Pablo", correo="pablo-sin-arroba", password="123")
except ValidationError as error:
    for detalle in error.errors():
        print(f"    - {detalle['loc'][0]}: {detalle['msg']}")
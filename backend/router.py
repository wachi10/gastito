# =============================================================
# router.py - Controladores REST (S28).
#
# Definen las URL de la API. Cada función recibe la petición,
# pide la sesión de base de datos con Depends(get_db) (inyección de
# dependencias), llama al servicio y responde con el código HTTP correcto.
# =============================================================

from typing import List

from fastapi import APIRouter, Depends, status
from sqlalchemy.orm import Session

from database import get_db
from schemas import (
    DeudaCreateDTO,
    DeudaResponseDTO,
    PersonaCreateDTO,
    PersonaResponseDTO,
    RespaldoCreateDTO,
    RespaldoResponseDTO,
    UsuarioLoginDTO,
    UsuarioRegistroDTO,
    UsuarioResponseDTO,
)
from service import DeudaService, PersonaService, RespaldoService, UsuarioService

# Nota: las rutas usan "" en lugar de "/" para que la URL no termine en
# diagonal (ej. /api/v1/usuarios/1/personas). Así se evitan redirecciones
# que algunos clientes HTTP no siguen en peticiones POST.


# -------------------------------------------------------------
# Usuarios
# -------------------------------------------------------------
usuarios_router = APIRouter(prefix="/api/v1/usuarios", tags=["Usuarios"])


@usuarios_router.post(
    "/registro",
    response_model=UsuarioResponseDTO,
    status_code=status.HTTP_201_CREATED,
    summary="Crear una cuenta",
)
def registrar(dto: UsuarioRegistroDTO, db: Session = Depends(get_db)):
    return UsuarioService(db).registrar(dto)


@usuarios_router.post(
    "/login",
    response_model=UsuarioResponseDTO,
    status_code=status.HTTP_200_OK,
    summary="Iniciar sesión",
)
def iniciar_sesion(dto: UsuarioLoginDTO, db: Session = Depends(get_db)):
    return UsuarioService(db).iniciar_sesion(dto)


# -------------------------------------------------------------
# Personas (y las deudas de cada persona)
# -------------------------------------------------------------
personas_router = APIRouter(
    prefix="/api/v1/usuarios/{usuario_id}/personas", tags=["Personas"]
)


@personas_router.get(
    "",
    response_model=List[PersonaResponseDTO],
    status_code=status.HTTP_200_OK,
    summary="Listar las personas del usuario con su saldo",
)
def listar_personas(usuario_id: int, db: Session = Depends(get_db)):
    return PersonaService(db).listar(usuario_id)


@personas_router.post(
    "",
    response_model=PersonaResponseDTO,
    status_code=status.HTTP_201_CREATED,
    summary="Agregar una persona",
)
def crear_persona(
    usuario_id: int, dto: PersonaCreateDTO, db: Session = Depends(get_db)
):
    return PersonaService(db).crear(usuario_id, dto)


@personas_router.put(
    "/{persona_id}",
    response_model=PersonaResponseDTO,
    status_code=status.HTTP_200_OK,
    summary="Editar una persona",
)
def actualizar_persona(
    usuario_id: int,
    persona_id: int,
    dto: PersonaCreateDTO,
    db: Session = Depends(get_db),
):
    return PersonaService(db).actualizar(usuario_id, persona_id, dto)


@personas_router.delete(
    "/{persona_id}",
    status_code=status.HTTP_204_NO_CONTENT,
    summary="Eliminar una persona y todas sus deudas",
)
def eliminar_persona(
    usuario_id: int, persona_id: int, db: Session = Depends(get_db)
):
    PersonaService(db).eliminar(usuario_id, persona_id)
    # 204 No Content: se eliminó y no hay nada que devolver.


@personas_router.post(
    "/{persona_id}/saldar",
    response_model=PersonaResponseDTO,
    status_code=status.HTTP_200_OK,
    summary="Marcar como pagadas todas las deudas pendientes",
)
def saldar_persona(
    usuario_id: int, persona_id: int, db: Session = Depends(get_db)
):
    return PersonaService(db).saldar(usuario_id, persona_id)


@personas_router.get(
    "/{persona_id}/deudas",
    response_model=List[DeudaResponseDTO],
    status_code=status.HTTP_200_OK,
    summary="Historial de deudas de una persona",
)
def listar_deudas(
    usuario_id: int, persona_id: int, db: Session = Depends(get_db)
):
    return DeudaService(db).listar(usuario_id, persona_id)


@personas_router.post(
    "/{persona_id}/deudas",
    response_model=DeudaResponseDTO,
    status_code=status.HTTP_201_CREATED,
    summary="Registrar una deuda con una persona",
)
def crear_deuda(
    usuario_id: int,
    persona_id: int,
    dto: DeudaCreateDTO,
    db: Session = Depends(get_db),
):
    return DeudaService(db).crear(usuario_id, persona_id, dto)


# -------------------------------------------------------------
# Deudas (editar y eliminar una deuda concreta)
# -------------------------------------------------------------
deudas_router = APIRouter(
    prefix="/api/v1/usuarios/{usuario_id}/deudas", tags=["Deudas"]
)


@deudas_router.put(
    "/{deuda_id}",
    response_model=DeudaResponseDTO,
    status_code=status.HTTP_200_OK,
    summary="Editar una deuda (o marcarla como pagada)",
)
def actualizar_deuda(
    usuario_id: int,
    deuda_id: int,
    dto: DeudaCreateDTO,
    db: Session = Depends(get_db),
):
    return DeudaService(db).actualizar(usuario_id, deuda_id, dto)


@deudas_router.delete(
    "/{deuda_id}",
    status_code=status.HTTP_204_NO_CONTENT,
    summary="Eliminar una deuda",
)
def eliminar_deuda(
    usuario_id: int, deuda_id: int, db: Session = Depends(get_db)
):
    DeudaService(db).eliminar(usuario_id, deuda_id)


# -------------------------------------------------------------
# Respaldo de movimientos
# -------------------------------------------------------------
respaldo_router = APIRouter(
    prefix="/api/v1/usuarios/{usuario_id}/respaldo", tags=["Respaldo"]
)


@respaldo_router.post(
    "",
    response_model=RespaldoResponseDTO,
    status_code=status.HTTP_201_CREATED,
    summary="Subir el respaldo (reemplaza al anterior)",
)
def subir_respaldo(
    usuario_id: int, dto: RespaldoCreateDTO, db: Session = Depends(get_db)
):
    return RespaldoService(db).subir(usuario_id, dto)


@respaldo_router.get(
    "",
    response_model=RespaldoResponseDTO,
    status_code=status.HTTP_200_OK,
    summary="Descargar el último respaldo",
)
def obtener_respaldo(usuario_id: int, db: Session = Depends(get_db)):
    return RespaldoService(db).obtener(usuario_id)
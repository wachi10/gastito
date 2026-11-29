# =============================================================
# repository.py - Acceso a datos (S28).
#
# Es la ÚNICA capa que habla con MySQL. Los servicios le piden datos
# y esta capa hace las consultas con SQLAlchemy.
# =============================================================

from datetime import datetime
from typing import List, Optional

from sqlalchemy import func
from sqlalchemy.exc import SQLAlchemyError
from sqlalchemy.orm import Session, joinedload

from models import DeudaModel, MovimientoRespaldoModel, PersonaModel, UsuarioModel


class RepositorioBase:
    """Código común: guarda los cambios y, si algo falla, los deshace."""

    def __init__(self, db: Session):
        # Inyección de dependencias: la sesión llega desde fuera (S27/S28).
        self.db = db

    def _confirmar(self) -> None:
        """Confirma la transacción (commit). Si falla, la deshace (rollback)
        para que la base de datos no quede a medias, y vuelve a lanzar el error."""
        try:
            self.db.commit()
        except SQLAlchemyError:
            self.db.rollback()
            raise


# -------------------------------------------------------------
# Usuarios
# -------------------------------------------------------------

class UsuarioRepository(RepositorioBase):

    def obtener_por_correo(self, correo: str) -> Optional[UsuarioModel]:
        return (
            self.db.query(UsuarioModel)
            .filter(UsuarioModel.correo == correo)
            .first()
        )

    def obtener_por_id(self, usuario_id: int) -> Optional[UsuarioModel]:
        return (
            self.db.query(UsuarioModel)
            .filter(UsuarioModel.id == usuario_id)
            .first()
        )

    def crear(self, usuario: UsuarioModel) -> UsuarioModel:
        self.db.add(usuario)
        self._confirmar()
        self.db.refresh(usuario)  # Recarga el objeto con el id que asignó MySQL.
        return usuario


# -------------------------------------------------------------
# Personas
# -------------------------------------------------------------

class PersonaRepository(RepositorioBase):

    def listar_por_usuario(self, usuario_id: int) -> List[PersonaModel]:
        # joinedload trae las personas Y sus deudas en UNA sola consulta
        # (un JOIN de SQL), evitando el problema N+1.
        return (
            self.db.query(PersonaModel)
            .options(joinedload(PersonaModel.deudas))
            .filter(PersonaModel.usuario_id == usuario_id)
            .order_by(PersonaModel.nombre)
            .all()
        )

    def obtener_por_id(self, persona_id: int) -> Optional[PersonaModel]:
        return (
            self.db.query(PersonaModel)
            .options(joinedload(PersonaModel.deudas))
            .filter(PersonaModel.id == persona_id)
            .first()
        )

    def crear(self, persona: PersonaModel) -> PersonaModel:
        self.db.add(persona)
        self._confirmar()
        self.db.refresh(persona)
        return persona

    def actualizar(self, persona: PersonaModel) -> PersonaModel:
        # El objeto ya viene modificado desde el servicio; solo confirmamos.
        self._confirmar()
        self.db.refresh(persona)
        return persona

    def eliminar(self, persona: PersonaModel) -> None:
        # MySQL borra sus deudas automáticamente (ON DELETE CASCADE).
        self.db.delete(persona)
        self._confirmar()


# -------------------------------------------------------------
# Deudas
# -------------------------------------------------------------

class DeudaRepository(RepositorioBase):

    def listar_por_persona(self, persona_id: int) -> List[DeudaModel]:
        # Las más recientes primero.
        return (
            self.db.query(DeudaModel)
            .filter(DeudaModel.persona_id == persona_id)
            .order_by(DeudaModel.fecha.desc(), DeudaModel.id.desc())
            .all()
        )

    def obtener_por_id(self, deuda_id: int) -> Optional[DeudaModel]:
        return (
            self.db.query(DeudaModel)
            .options(joinedload(DeudaModel.persona))  # Trae también a la persona.
            .filter(DeudaModel.id == deuda_id)
            .first()
        )

    def crear(self, deuda: DeudaModel) -> DeudaModel:
        self.db.add(deuda)
        self._confirmar()
        self.db.refresh(deuda)
        return deuda

    def actualizar(self, deuda: DeudaModel) -> DeudaModel:
        self._confirmar()
        self.db.refresh(deuda)
        return deuda

    def eliminar(self, deuda: DeudaModel) -> None:
        self.db.delete(deuda)
        self._confirmar()

    def marcar_todas_pagadas(self, persona_id: int) -> int:
        """Marca como pagadas todas las deudas pendientes de una persona
        con UN solo UPDATE en SQL. Devuelve cuántas se actualizaron."""
        actualizadas = (
            self.db.query(DeudaModel)
            .filter(DeudaModel.persona_id == persona_id, DeudaModel.pagada.is_(False))
            .update({DeudaModel.pagada: True}, synchronize_session=False)
        )
        self._confirmar()
        return actualizadas


# -------------------------------------------------------------
# Respaldo de movimientos
# -------------------------------------------------------------

class RespaldoRepository(RepositorioBase):

    def reemplazar(
        self, usuario_id: int, movimientos: List[MovimientoRespaldoModel]
    ) -> None:
        """Borra el respaldo anterior del usuario y guarda el nuevo.
        Las dos cosas van en UNA transacción: si algo falla, no se borra nada."""
        self.db.query(MovimientoRespaldoModel).filter(
            MovimientoRespaldoModel.usuario_id == usuario_id
        ).delete(synchronize_session=False)
        self.db.add_all(movimientos)
        self._confirmar()

    def listar(self, usuario_id: int) -> List[MovimientoRespaldoModel]:
        return (
            self.db.query(MovimientoRespaldoModel)
            .filter(MovimientoRespaldoModel.usuario_id == usuario_id)
            .order_by(MovimientoRespaldoModel.fecha.desc())
            .all()
        )

    def fecha_ultimo_respaldo(self, usuario_id: int) -> Optional[datetime]:
        return (
            self.db.query(func.max(MovimientoRespaldoModel.respaldado_en))
            .filter(MovimientoRespaldoModel.usuario_id == usuario_id)
            .scalar()
        )
# =============================================================
# service.py - Lógica de negocio (S28).
#
# Orquesta los repositorios y los DTO, y aplica las reglas de la app:
# correos únicos, contraseñas cifradas, que cada usuario solo vea
# sus propios datos, saldar deudas, etc.
# =============================================================

import hashlib
import hmac
import secrets
from typing import List

from sqlalchemy.orm import Session

from models import DeudaModel, MovimientoRespaldoModel, PersonaModel, UsuarioModel
from repository import (
    DeudaRepository,
    PersonaRepository,
    RespaldoRepository,
    UsuarioRepository,
)
from schemas import (
    DeudaCreateDTO,
    DeudaResponseDTO,
    MovimientoRespaldoDTO,
    PersonaCreateDTO,
    PersonaResponseDTO,
    RespaldoCreateDTO,
    RespaldoResponseDTO,
    UsuarioLoginDTO,
    UsuarioRegistroDTO,
    UsuarioResponseDTO,
)


# -------------------------------------------------------------
# Errores de negocio
# El servicio NO sabe de HTTP: lanza estos errores y main.py los
# convierte en la respuesta HTTP adecuada (404, 409, 401).
# -------------------------------------------------------------

class NoEncontradoError(Exception):
    """El recurso no existe o no pertenece al usuario -> HTTP 404."""


class ConflictoError(Exception):
    """El dato choca con uno que ya existe (ej. correo repetido) -> HTTP 409."""


class CredencialesInvalidasError(Exception):
    """Correo o contraseña incorrectos -> HTTP 401."""


# -------------------------------------------------------------
# Cifrado de contraseñas (hashlib viene incluido en Python)
# -------------------------------------------------------------

_ITERACIONES = 200_000  # Cuantas más vueltas, más difícil adivinar la contraseña.


def cifrar_password(password: str) -> str:
    """Devuelve 'pbkdf2_sha256$iteraciones$sal$hash'. La sal es aleatoria:
    dos usuarios con la misma contraseña quedan con hashes distintos."""
    sal = secrets.token_hex(16)
    hash_bytes = hashlib.pbkdf2_hmac(
        "sha256", password.encode("utf-8"), bytes.fromhex(sal), _ITERACIONES
    )
    return f"pbkdf2_sha256${_ITERACIONES}${sal}${hash_bytes.hex()}"


def verificar_password(password: str, guardado: str) -> bool:
    """Cifra la contraseña escrita con la misma sal y compara los resultados."""
    try:
        _, iteraciones, sal, hash_guardado = guardado.split("$")
        hash_nuevo = hashlib.pbkdf2_hmac(
            "sha256", password.encode("utf-8"), bytes.fromhex(sal), int(iteraciones)
        )
        # compare_digest compara sin dar pistas por el tiempo que tarda.
        return hmac.compare_digest(hash_nuevo.hex(), hash_guardado)
    except (ValueError, TypeError):
        return False


# -------------------------------------------------------------
# Usuarios
# -------------------------------------------------------------

class UsuarioService:

    def __init__(self, db: Session):
        self.repository = UsuarioRepository(db)

    def registrar(self, dto: UsuarioRegistroDTO) -> UsuarioResponseDTO:
        correo = dto.correo.lower()  # "Pablo@Mail.com" y "pablo@mail.com" son el mismo.
        if self.repository.obtener_por_correo(correo) is not None:
            raise ConflictoError("Ya existe una cuenta con ese correo.")

        usuario = UsuarioModel(
            nombre=dto.nombre,
            correo=correo,
            password_hash=cifrar_password(dto.password),
        )
        guardado = self.repository.crear(usuario)
        return UsuarioResponseDTO.model_validate(guardado)

    def iniciar_sesion(self, dto: UsuarioLoginDTO) -> UsuarioResponseDTO:
        usuario = self.repository.obtener_por_correo(dto.correo.lower())
        # Mismo mensaje si el correo no existe o si la contraseña está mal:
        # así nadie puede averiguar qué correos están registrados.
        if usuario is None or not verificar_password(dto.password, usuario.password_hash):
            raise CredencialesInvalidasError("Correo o contraseña incorrectos.")
        return UsuarioResponseDTO.model_validate(usuario)

    def verificar_existe(self, usuario_id: int) -> None:
        if self.repository.obtener_por_id(usuario_id) is None:
            raise NoEncontradoError("El usuario no existe.")


# -------------------------------------------------------------
# Personas
# -------------------------------------------------------------

class PersonaService:

    def __init__(self, db: Session):
        self.repository = PersonaRepository(db)
        self.deudas = DeudaRepository(db)
        self.usuarios = UsuarioService(db)

    def _persona_del_usuario(self, usuario_id: int, persona_id: int) -> PersonaModel:
        """Regla: un usuario solo puede tocar SUS personas."""
        persona = self.repository.obtener_por_id(persona_id)
        if persona is None or persona.usuario_id != usuario_id:
            raise NoEncontradoError("La persona no existe.")
        return persona

    def listar(self, usuario_id: int) -> List[PersonaResponseDTO]:
        self.usuarios.verificar_existe(usuario_id)
        personas = self.repository.listar_por_usuario(usuario_id)
        return [PersonaResponseDTO.from_orm_model(p) for p in personas]

    def crear(self, usuario_id: int, dto: PersonaCreateDTO) -> PersonaResponseDTO:
        self.usuarios.verificar_existe(usuario_id)
        persona = PersonaModel(
            usuario_id=usuario_id,
            nombre=dto.nombre,
            telefono=dto.telefono or None,  # "" se guarda como vacío (NULL).
        )
        guardada = self.repository.crear(persona)
        return PersonaResponseDTO.from_orm_model(guardada)

    def actualizar(
        self, usuario_id: int, persona_id: int, dto: PersonaCreateDTO
    ) -> PersonaResponseDTO:
        persona = self._persona_del_usuario(usuario_id, persona_id)
        persona.nombre = dto.nombre
        persona.telefono = dto.telefono or None
        actualizada = self.repository.actualizar(persona)
        return PersonaResponseDTO.from_orm_model(actualizada)

    def eliminar(self, usuario_id: int, persona_id: int) -> None:
        persona = self._persona_del_usuario(usuario_id, persona_id)
        self.repository.eliminar(persona)

    def saldar(self, usuario_id: int, persona_id: int) -> PersonaResponseDTO:
        """Marca como pagadas todas las deudas pendientes: quedan a mano."""
        self._persona_del_usuario(usuario_id, persona_id)
        self.deudas.marcar_todas_pagadas(persona_id)
        self.repository.db.expire_all()  # Olvida los datos viejos en memoria.
        persona = self.repository.obtener_por_id(persona_id)
        return PersonaResponseDTO.from_orm_model(persona)


# -------------------------------------------------------------
# Deudas
# -------------------------------------------------------------

class DeudaService:

    def __init__(self, db: Session):
        self.repository = DeudaRepository(db)
        self.personas = PersonaService(db)

    def _deuda_del_usuario(self, usuario_id: int, deuda_id: int) -> DeudaModel:
        """Regla: un usuario solo puede tocar las deudas de SUS personas."""
        deuda = self.repository.obtener_por_id(deuda_id)
        if deuda is None or deuda.persona.usuario_id != usuario_id:
            raise NoEncontradoError("La deuda no existe.")
        return deuda

    def listar(self, usuario_id: int, persona_id: int) -> List[DeudaResponseDTO]:
        self.personas._persona_del_usuario(usuario_id, persona_id)
        deudas = self.repository.listar_por_persona(persona_id)
        return [DeudaResponseDTO.model_validate(d) for d in deudas]

    def crear(
        self, usuario_id: int, persona_id: int, dto: DeudaCreateDTO
    ) -> DeudaResponseDTO:
        self.personas._persona_del_usuario(usuario_id, persona_id)
        deuda = DeudaModel(
            persona_id=persona_id,
            tipo=dto.tipo,
            monto=dto.monto,
            concepto=dto.concepto,
            fecha=dto.fecha,
            pagada=dto.pagada,
        )
        guardada = self.repository.crear(deuda)
        return DeudaResponseDTO.model_validate(guardada)

    def actualizar(
        self, usuario_id: int, deuda_id: int, dto: DeudaCreateDTO
    ) -> DeudaResponseDTO:
        deuda = self._deuda_del_usuario(usuario_id, deuda_id)
        deuda.tipo = dto.tipo
        deuda.monto = dto.monto
        deuda.concepto = dto.concepto
        deuda.fecha = dto.fecha
        deuda.pagada = dto.pagada
        actualizada = self.repository.actualizar(deuda)
        return DeudaResponseDTO.model_validate(actualizada)

    def eliminar(self, usuario_id: int, deuda_id: int) -> None:
        deuda = self._deuda_del_usuario(usuario_id, deuda_id)
        self.repository.eliminar(deuda)


# -------------------------------------------------------------
# Respaldo de movimientos
# -------------------------------------------------------------

class RespaldoService:

    def __init__(self, db: Session):
        self.repository = RespaldoRepository(db)
        self.usuarios = UsuarioService(db)

    def subir(self, usuario_id: int, dto: RespaldoCreateDTO) -> RespaldoResponseDTO:
        """El respaldo nuevo reemplaza por completo al anterior."""
        self.usuarios.verificar_existe(usuario_id)
        modelos = [
            MovimientoRespaldoModel(
                usuario_id=usuario_id,
                id_local=m.id_local,
                tipo=m.tipo,
                monto=m.monto,
                categoria=m.categoria,
                descripcion=m.descripcion,
                fecha=m.fecha,
                latitud=m.latitud,
                longitud=m.longitud,
            )
            for m in dto.movimientos
        ]
        self.repository.reemplazar(usuario_id, modelos)
        return self.obtener(usuario_id)

    def obtener(self, usuario_id: int) -> RespaldoResponseDTO:
        self.usuarios.verificar_existe(usuario_id)
        movimientos = self.repository.listar(usuario_id)
        return RespaldoResponseDTO(
            total=len(movimientos),
            respaldado_en=self.repository.fecha_ultimo_respaldo(usuario_id),
            movimientos=[MovimientoRespaldoDTO.model_validate(m) for m in movimientos],
        )
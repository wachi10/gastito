# =============================================================
# schemas.py - DTO con Pydantic v2 (S27 y S28).
#
# Validan los datos que manda la app (entrada) y definen qué responde
# la API (salida), para no exponer nunca los modelos de la base de datos.
# =============================================================

from datetime import date, datetime
from typing import Any, List, Literal, Optional

from pydantic import BaseModel, ConfigDict, Field


class BaseDTO(BaseModel):
    """Configuración común para todos los DTO."""

    model_config = ConfigDict(
        str_strip_whitespace=True,  # Quita espacios al inicio y al final: " Ana " -> "Ana".
        from_attributes=True,       # Permite crear el DTO desde un modelo ORM (S28).
    )


# -------------------------------------------------------------
# Usuarios
# -------------------------------------------------------------

class UsuarioRegistroDTO(BaseDTO):
    """Datos para crear una cuenta."""

    nombre: str = Field(..., min_length=2, max_length=100)
    correo: str = Field(
        ...,
        max_length=150,
        pattern=r"^[^@\s]+@[^@\s]+\.[^@\s]+$",  # Forma básica de un correo: algo@algo.algo
        description="Correo electrónico",
    )
    password: str = Field(..., min_length=6, max_length=72, description="Mínimo 6 caracteres")


class UsuarioLoginDTO(BaseDTO):
    """Datos para iniciar sesión."""

    correo: str = Field(..., max_length=150)
    password: str = Field(..., min_length=1, max_length=72)


class UsuarioResponseDTO(BaseDTO):
    """Lo que la API responde de un usuario. NO incluye la contraseña."""

    id: int
    nombre: str
    correo: str


# -------------------------------------------------------------
# Personas
# -------------------------------------------------------------

class PersonaCreateDTO(BaseDTO):
    """Datos para agregar o editar una persona."""

    nombre: str = Field(..., min_length=2, max_length=100)
    telefono: Optional[str] = Field(None, max_length=20)


class PersonaResponseDTO(BaseDTO):
    """Una persona con su saldo calculado.

    saldo > 0  -> la persona ME DEBE ese dinero.
    saldo < 0  -> YO LE DEBO ese dinero.
    saldo = 0  -> están a mano.
    """

    id: int
    nombre: str
    telefono: Optional[str]
    saldo: float
    deudas_pendientes: int

    @classmethod
    def from_orm_model(cls, persona: Any) -> "PersonaResponseDTO":
        # Transformación explícita del modelo ORM al DTO (igual que en S28).
        # Solo cuentan las deudas que NO están pagadas.
        saldo = 0.0
        pendientes = 0
        for deuda in persona.deudas:
            if deuda.pagada:
                continue
            pendientes += 1
            if deuda.tipo == "me_debe":
                saldo += float(deuda.monto)
            else:
                saldo -= float(deuda.monto)

        return cls(
            id=persona.id,
            nombre=persona.nombre,
            telefono=persona.telefono,
            saldo=round(saldo, 2),
            deudas_pendientes=pendientes,
        )


# -------------------------------------------------------------
# Deudas
# -------------------------------------------------------------

class DeudaCreateDTO(BaseDTO):
    """Datos para registrar o editar una deuda."""

    # Literal: solo acepta exactamente uno de estos dos textos.
    tipo: Literal["me_debe", "le_debo"]
    monto: float = Field(..., gt=0, le=1_000_000, description="Mayor a cero")
    concepto: str = Field(..., min_length=2, max_length=150)
    fecha: date  # Formato "2026-11-29"
    pagada: bool = False


class DeudaResponseDTO(BaseDTO):
    """Lo que la API responde de una deuda."""

    id: int
    persona_id: int
    tipo: str
    monto: float
    concepto: str
    fecha: date
    pagada: bool


# -------------------------------------------------------------
# Respaldo de movimientos
# -------------------------------------------------------------

class MovimientoRespaldoDTO(BaseDTO):
    """Un movimiento del celular, tal como se sube o se descarga."""

    id_local: int
    tipo: Literal["ingreso", "egreso"]
    monto: float = Field(..., gt=0)
    categoria: str = Field(..., min_length=1, max_length=50)
    descripcion: str = Field("", max_length=255)
    fecha: datetime  # Formato "2026-11-29T16:35:00"
    latitud: Optional[float] = Field(None, ge=-90, le=90)
    longitud: Optional[float] = Field(None, ge=-180, le=180)


class RespaldoCreateDTO(BaseDTO):
    """Lo que la app sube: la lista completa de sus movimientos."""

    movimientos: List[MovimientoRespaldoDTO] = Field(..., max_length=10_000)


class RespaldoResponseDTO(BaseDTO):
    """Lo que la API responde al subir o descargar un respaldo."""

    total: int
    respaldado_en: Optional[datetime]  # Fecha del último respaldo (None si nunca se hizo).
    movimientos: List[MovimientoRespaldoDTO]
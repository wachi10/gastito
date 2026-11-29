# =============================================================
# models.py - Entidades ORM (S28).
#
# Cada clase representa una tabla de MySQL y cada atributo, una columna.
# Deben coincidir con las tablas creadas por database/gastito_db.sql.
# =============================================================

from sqlalchemy import (
    Boolean,
    Column,
    Date,
    DateTime,
    Float,
    ForeignKey,
    Integer,
    Numeric,
    String,
    func,
)
from sqlalchemy.orm import relationship

from database import Base


class UsuarioModel(Base):
    """Una cuenta de la app."""

    __tablename__ = "usuarios"

    id = Column(Integer, primary_key=True, index=True)
    nombre = Column(String(100), nullable=False)
    correo = Column(String(150), nullable=False, unique=True)
    password_hash = Column(String(255), nullable=False)  # Nunca la contraseña real.
    creado_en = Column(DateTime, nullable=False, server_default=func.now())

    # Relación uno a muchos: un usuario tiene muchas personas.
    # passive_deletes=True deja que MySQL borre en cascada (ON DELETE CASCADE).
    personas = relationship(
        "PersonaModel", back_populates="usuario", passive_deletes=True
    )
    respaldos = relationship(
        "MovimientoRespaldoModel", back_populates="usuario", passive_deletes=True
    )


class PersonaModel(Base):
    """Alguien con quien el usuario tiene préstamos o deudas (ej. Carlos)."""

    __tablename__ = "personas"

    id = Column(Integer, primary_key=True, index=True)
    usuario_id = Column(
        Integer, ForeignKey("usuarios.id", ondelete="CASCADE"), nullable=False
    )
    nombre = Column(String(100), nullable=False)
    telefono = Column(String(20), nullable=True)  # Opcional.
    creado_en = Column(DateTime, nullable=False, server_default=func.now())

    # Muchos a uno: cada persona pertenece a un usuario.
    usuario = relationship("UsuarioModel", back_populates="personas")

    # Uno a muchos: una persona tiene muchas deudas.
    deudas = relationship(
        "DeudaModel", back_populates="persona", passive_deletes=True
    )


class DeudaModel(Base):
    """Un préstamo o una deuda con una persona."""

    __tablename__ = "deudas"

    # Valores permitidos para "tipo" (los mismos del CHECK del script SQL).
    TIPO_ME_DEBE = "me_debe"  # La persona me debe dinero a mí.
    TIPO_LE_DEBO = "le_debo"  # Yo le debo dinero a la persona.

    id = Column(Integer, primary_key=True, index=True)
    persona_id = Column(
        Integer, ForeignKey("personas.id", ondelete="CASCADE"), nullable=False
    )
    tipo = Column(String(10), nullable=False)
    monto = Column(Numeric(10, 2), nullable=False)  # DECIMAL: exacto para dinero.
    concepto = Column(String(150), nullable=False)
    fecha = Column(Date, nullable=False)
    pagada = Column(Boolean, nullable=False, default=False)
    creado_en = Column(DateTime, nullable=False, server_default=func.now())

    # Muchos a uno: cada deuda pertenece a una persona.
    persona = relationship("PersonaModel", back_populates="deudas")


class MovimientoRespaldoModel(Base):
    """Copia en la nube de un movimiento guardado en el SQLite del celular."""

    __tablename__ = "movimientos_respaldo"

    id = Column(Integer, primary_key=True, index=True)
    usuario_id = Column(
        Integer, ForeignKey("usuarios.id", ondelete="CASCADE"), nullable=False
    )
    id_local = Column(Integer, nullable=False)  # El id que tenía en el celular.
    tipo = Column(String(10), nullable=False)  # 'ingreso' o 'egreso'
    monto = Column(Numeric(10, 2), nullable=False)
    categoria = Column(String(50), nullable=False)
    descripcion = Column(String(255), nullable=False, default="")
    fecha = Column(DateTime, nullable=False)
    latitud = Column(Float, nullable=True)
    longitud = Column(Float, nullable=True)
    respaldado_en = Column(DateTime, nullable=False, server_default=func.now())

    usuario = relationship("UsuarioModel", back_populates="respaldos")
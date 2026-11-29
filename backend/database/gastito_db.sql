-- =============================================================
-- Gastito - Script de base de datos (MySQL 8)
-- Crea la base de datos y las tablas que usa la API.
-- Se puede ejecutar varias veces sin borrar datos.
-- =============================================================

CREATE DATABASE IF NOT EXISTS gastito_db
  CHARACTER SET utf8mb4          -- Acepta acentos, ñ y emojis.
  COLLATE utf8mb4_unicode_ci;

USE gastito_db;

-- -------------------------------------------------------------
-- Usuarios de la app
-- -------------------------------------------------------------
CREATE TABLE IF NOT EXISTS usuarios (
  id             INT          NOT NULL AUTO_INCREMENT,
  nombre         VARCHAR(100) NOT NULL,
  correo         VARCHAR(150) NOT NULL,
  password_hash  VARCHAR(255) NOT NULL,   -- Nunca guardamos la contraseña real.
  creado_en      DATETIME     NOT NULL DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (id),
  UNIQUE KEY uq_usuarios_correo (correo)  -- No puede haber dos cuentas con el mismo correo.
);

-- -------------------------------------------------------------
-- Personas con las que el usuario tiene deudas o préstamos
-- -------------------------------------------------------------
CREATE TABLE IF NOT EXISTS personas (
  id          INT          NOT NULL AUTO_INCREMENT,
  usuario_id  INT          NOT NULL,
  nombre      VARCHAR(100) NOT NULL,
  telefono    VARCHAR(20)  NULL,
  creado_en   DATETIME     NOT NULL DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (id),
  CONSTRAINT fk_personas_usuario
    FOREIGN KEY (usuario_id) REFERENCES usuarios (id)
    ON DELETE CASCADE                     -- Si se borra el usuario, se borran sus personas.
);

-- -------------------------------------------------------------
-- Deudas: lo que una persona me debe o lo que yo le debo
-- -------------------------------------------------------------
CREATE TABLE IF NOT EXISTS deudas (
  id          INT           NOT NULL AUTO_INCREMENT,
  persona_id  INT           NOT NULL,
  tipo        VARCHAR(10)   NOT NULL,     -- 'me_debe' o 'le_debo'
  monto       DECIMAL(10,2) NOT NULL,     -- DECIMAL: exacto para dinero.
  concepto    VARCHAR(150)  NOT NULL,
  fecha       DATE          NOT NULL,
  pagada      BOOLEAN       NOT NULL DEFAULT FALSE,
  creado_en   DATETIME      NOT NULL DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (id),
  CONSTRAINT fk_deudas_persona
    FOREIGN KEY (persona_id) REFERENCES personas (id)
    ON DELETE CASCADE,                    -- Si se borra la persona, se borran sus deudas.
  CONSTRAINT chk_deudas_tipo  CHECK (tipo IN ('me_debe', 'le_debo')),
  CONSTRAINT chk_deudas_monto CHECK (monto > 0)
);

-- -------------------------------------------------------------
-- Respaldo en la nube de los movimientos guardados en el celular
-- -------------------------------------------------------------
CREATE TABLE IF NOT EXISTS movimientos_respaldo (
  id             INT           NOT NULL AUTO_INCREMENT,
  usuario_id     INT           NOT NULL,
  id_local       INT           NOT NULL,  -- El id que tenía en el SQLite del celular.
  tipo           VARCHAR(10)   NOT NULL,  -- 'ingreso' o 'egreso'
  monto          DECIMAL(10,2) NOT NULL,
  categoria      VARCHAR(50)   NOT NULL,
  descripcion    VARCHAR(255)  NOT NULL DEFAULT '',
  fecha          DATETIME      NOT NULL,
  latitud        DOUBLE        NULL,
  longitud       DOUBLE        NULL,
  respaldado_en  DATETIME      NOT NULL DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (id),
  CONSTRAINT fk_respaldo_usuario
    FOREIGN KEY (usuario_id) REFERENCES usuarios (id)
    ON DELETE CASCADE,
  CONSTRAINT chk_respaldo_tipo CHECK (tipo IN ('ingreso', 'egreso'))
);
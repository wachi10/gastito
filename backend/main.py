# =============================================================
# main.py - Punto de entrada de la API (S28).
#
# Crea la aplicación, registra las rutas, convierte los errores de
# negocio en respuestas HTTP y arranca el servidor con Uvicorn.
# =============================================================

import uvicorn
from fastapi import FastAPI, Request, status
from fastapi.responses import JSONResponse
from sqlalchemy.exc import SQLAlchemyError

from database import Base, engine
from router import deudas_router, personas_router, respaldo_router, usuarios_router
from service import ConflictoError, CredencialesInvalidasError, NoEncontradoError

# Crea las tablas si no existen (igual que en S28). Como ya las creamos con
# el script SQL, aquí no hace nada; es solo una red de seguridad.
Base.metadata.create_all(bind=engine)

app = FastAPI(
    title="Gastito API",
    description="API RESTful de Gastito con FastAPI, Pydantic v2, SQLAlchemy 2.0 y MySQL",
    version="1.0.0",
)


# -------------------------------------------------------------
# Manejo de errores: cada error de negocio se convierte en su código HTTP.
# Así los servicios no necesitan saber nada de HTTP.
# -------------------------------------------------------------

@app.exception_handler(NoEncontradoError)
async def manejar_no_encontrado(request: Request, error: NoEncontradoError):
    return JSONResponse(status_code=status.HTTP_404_NOT_FOUND, content={"detail": str(error)})


@app.exception_handler(ConflictoError)
async def manejar_conflicto(request: Request, error: ConflictoError):
    return JSONResponse(status_code=status.HTTP_409_CONFLICT, content={"detail": str(error)})


@app.exception_handler(CredencialesInvalidasError)
async def manejar_credenciales(request: Request, error: CredencialesInvalidasError):
    return JSONResponse(status_code=status.HTTP_401_UNAUTHORIZED, content={"detail": str(error)})


@app.exception_handler(SQLAlchemyError)
async def manejar_error_bd(request: Request, error: SQLAlchemyError):
    # Se registra el detalle técnico en la consola, pero a la app solo le
    # llega un mensaje general (no se exponen detalles internos).
    print(f"[ERROR BD] {error}")
    return JSONResponse(
        status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
        content={"detail": "Error en la base de datos. Intenta de nuevo más tarde."},
    )


# -------------------------------------------------------------
# Rutas
# -------------------------------------------------------------

@app.get("/", tags=["General"], summary="Comprobar que el servidor funciona")
def estado():
    # La app usará esta ruta para el botón "Probar conexión".
    return {"mensaje": "Gastito API funcionando", "documentacion": "/docs"}


app.include_router(usuarios_router)
app.include_router(personas_router)
app.include_router(deudas_router)
app.include_router(respaldo_router)


if __name__ == "__main__":
    # host="0.0.0.0": el servidor escucha en todas las redes de la laptop,
    # no solo en ella misma. Así el celular podrá conectarse por Wi-Fi.
    uvicorn.run("main:app", host="0.0.0.0", port=8000, reload=True)
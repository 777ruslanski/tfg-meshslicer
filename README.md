# MeshSlicer

Plataforma web de triaje geométrico, laminado desatendido (_headless slicing_) y presupuestación automatizada para fabricación aditiva (FDM), desarrollada bajo **Arquitectura Hexagonal** y **Domain-Driven Design (DDD)**.

## Estructura del Proyecto

- `apps/api`: Backend en TypeScript (`domain`, `application`, `infrastructure`).
- `apps/web`: Cliente web interactivo con visor 3D (React + Three.js).
- `docker/slicer`: Entorno contenerizado con motor de laminado CLI.
- `docs/`: Decisiones arquitectónicas (`adr/`) y diagramas (`diagrams/`).

## PoC de laminado headless

Para construir la imagen `meshslicer-slicer:bambu-poc`, laminar el cubo de muestra y mostrar el filamento consumido y el tiempo estimado:

- Windows PowerShell: `.\docker\slicer\test-poc.ps1`
- Linux/macOS: `sh docker/slicer/test-poc.sh`

La imagen fija Bambu Studio CLI 2.9.2.62 y verifica en el G-code que el skirt está desactivado y que los soportes automáticos tipo árbol usan el umbral predeterminado de 30°. También lamina un voladizo de validación para comprobar que se crean trayectorias de soporte. El G-code de la muestra se genera en `docker/slicer/output/cube.gcode`. Si faltan las muestras binarias, los scripts las crean mediante los generadores de `docs/samples`.

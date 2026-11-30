# MeshSlicer

Plataforma web de triaje geométrico, laminado desatendido (_headless slicing_) y presupuestación automatizada para fabricación aditiva (FDM), desarrollada bajo **Arquitectura Hexagonal** y **Domain-Driven Design (DDD)**.

## Estructura del Proyecto

- `apps/api`: Backend en TypeScript (`domain`, `application`, `infrastructure`).
- `apps/web`: Cliente web interactivo con visor 3D (React + Three.js).
- `docker/slicer`: Entorno contenerizado con motor de laminado CLI.
- `docs/`: Decisiones arquitectónicas (`adr/`) y diagramas (`diagrams/`).

## PoC de laminado headless

Para construir la imagen `meshslicer-slicer:poc`, laminar el cubo de muestra y mostrar el filamento consumido y el tiempo estimado:

- Windows PowerShell: `.\docker\slicer\test-poc.ps1`
- Linux/macOS: `sh docker/slicer/test-poc.sh`

El G-code se genera en `docker/slicer/output/cube.gcode`. Si falta la muestra binaria, los scripts la crean mediante `docs/samples/generate-cube.js`.

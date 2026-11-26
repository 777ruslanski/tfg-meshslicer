# MeshSlicer

Plataforma web de triaje geométrico, laminado desatendido (_headless slicing_) y presupuestación automatizada para fabricación aditiva (FDM), desarrollada bajo **Arquitectura Hexagonal** y **Domain-Driven Design (DDD)**.

## Estructura del Proyecto

- `apps/api`: Backend en TypeScript (`domain`, `application`, `infrastructure`).
- `apps/web`: Cliente web interactivo con visor 3D (React + Three.js).
- `docker/slicer`: Entorno contenerizado con motor de laminado CLI.
- `docs/`: Decisiones arquitectónicas (`adr/`) y diagramas (`diagrams/`).

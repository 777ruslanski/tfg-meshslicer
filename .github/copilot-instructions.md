# Contexto y Reglas del Proyecto: MeshSlicer (TFG)

Eres un ingeniero de software senior ayudando a desarrollar **MeshSlicer**, una plataforma web de triaje geométrico, laminado desatendido (headless slicing) y presupuestación automatizada para impresión 3D FDM.

## Stack Tecnológico

- **Backend:** TypeScript (strict mode), Node.js, NestJS (o Express), Prisma ORM, PostgreSQL, BullMQ (Redis).
- **Frontend:** React, TypeScript, Three.js (@react-three/fiber, @react-three/drei).
- **Motor de Laminado:** PrusaSlicer CLI ejecutado de forma aislada en Docker.
- **Testing:** Vitest.

## Reglas Arquitectónicas Estrictas (Hexagonal + DDD)

1. **Capa de Dominio (`apps/api/src/contexts/quoting/domain`):**
   - ZERO DEPENDENCIES: Prohibido importar librerías externas, frameworks web, Prisma, `fs` o `child_process`. Solo TypeScript puro.
   - Usa **Value Objects** inmutables (`BoundingBox`, `FilamentMass`, `Money`) con constructor `private` y método estático `create()` que valide invariantes y lance errores de dominio explícitos.
   - Opera dinero en céntimos enteros y tiempos en segundos enteros para evitar errores de coma flotante.
   - Define contratos externos exclusivamente mediante interfaces en `domain/ports/` (ej. `ISlicerEnginePort`, `IQuoteRepository`, `IFileStoragePort`).
2. **Capa de Aplicación (`apps/api/src/contexts/quoting/application`):**
   - Contiene Casos de Uso (`RequestQuoteUseCase`, `ProcessSlicingJobUseCase`) con un único método `execute()`.
   - Orquesta flujos recibiendo puertos por inyección de dependencias en el constructor.
3. **Capa de Infraestructura (`apps/api/src/contexts/quoting/infrastructure`):**
   - Implementa los puertos del dominio (ej. `DockerCliSlicerAdapter`, `PostgresQuoteRepository`).
   - En `DockerCliSlicerAdapter`, usa siempre `child_process.execFile` (nunca `exec`) con `timeout` estricto para prevenir inyección de comandos y procesos colgados.

## Convenciones de Código y Git

- Escribe todo el código (nombres de clases, variables, métodos y tests) en **inglés técnico limpio**.
- Responde y explica siempre en **español**.
- Cuando propongas código, incluye siempre sus tests unitarios correspondientes en Vitest.

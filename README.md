## Description
Este proyecto constituye un marco integral de administración de sistemas de gestión de bases de datos (SGBD), enfocado específicamente en la arquitectura y gestión avanzada de **Oracle Database**. El repositorio cubre desde la configuración del nivel físico hasta la implementación de lógica de negocio mediante automatización.

## Key Modules

### 1. Storage Architecture (Logical & Physical)
* **Physical Level**: Administración de `Datafiles` y estructuras de almacenamiento físico.
* **Logical Level**: Gestión de `Tablespaces`, segmentos, extensiones y bloques de datos para una organización eficiente de la información.
* **Dictionary Management**: Uso de vistas dinámicas de rendimiento (V$ views) para la monitorización en tiempo real.

### 2. Instance Architecture & Processes
* **Memory Structures**: Configuración y optimización de la `SGA` (System Global Area) y `PGA` (Program Global Area).
* **Background Processes**: Control e interacción de procesos críticos como `DBWn`, `LGWR`, `CKPT`, `SMON` y `PMON`.
* **Lifecycle**: Procedimientos detallados de inicio (`Startup`) y cierre (`Shutdown`) de la instancia.

### 3. Database Security & Governance
* **Access Control**: Gestión de usuarios, perfiles y jerarquías de roles.
* **Privilege Management**: Implementación de seguridad granular mediante comandos `GRANT` y `REVOKE`.
* **Advanced Security**: Configuración de Transparent Data Encryption (TDE), Virtual Private Database (VPD) y auditoría de sistemas.
* **Schema Objects**: Diseño y gestión de tablas (IOT, clusters), índices (B-Tree, Bitmap), vistas y sinónimos.

### 4. Programming & Automation (PL/SQL)
* **Logic Implementation**: Desarrollo de procedimientos almacenados, funciones y paquetes robustos.
* **Database Triggers**: Automatización de acciones basadas en eventos de DML y DDL.
* **Job Scheduling**: Programación de tareas administrativas y mantenimientos automáticos.

## Administrative Tools
* **Oracle Enterprise Manager**: Monitorización de rendimiento y gestión de configuración.
* **SQL*Plus / SQL Developer**: Interfaz de línea de comandos y entorno de desarrollo para tareas de administración directa.

## Project Scope
El objetivo final de este repositorio es demostrar la capacidad de administrar una base de datos Oracle de manera completa, garantizando la **integridad de los datos**, la **seguridad del acceso** y la **optimización del rendimiento** del sistema.
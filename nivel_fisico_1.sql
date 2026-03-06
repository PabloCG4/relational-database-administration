-- ============================================
-- CREACIÓN DE TABLESPACES -Desde SYSTEM
-- ============================================
CREATE TABLESPACE TS_PLYTIX DATAFILE 'ts_plytix.dbf' SIZE 100M AUTOEXTEND ON;

CREATE TABLESPACE TS_INDICES DATAFILE 'ts_indices.dbf' SIZE 50M AUTOEXTEND ON;

-- ==============================================================
-- CREACIÓN DEL USUARIO Y ASIGNACIÓN DE PRIVILEGIOS -Desde SYSTEM
-- ==============================================================
CREATE USER PLYTIX IDENTIFIED BY PLYTIXFINAL
  DEFAULT TABLESPACE TS_PLYTIX
  TEMPORARY TABLESPACE TEMP;

-- Asignación de cuotas necesarias
ALTER USER PLYTIX QUOTA UNLIMITED ON TS_PLYTIX;
ALTER USER PLYTIX QUOTA 50M ON TS_INDICES;

-- Privilegios requeridos
GRANT CONNECT, RESOURCE TO PLYTIX;
GRANT CREATE TABLE, CREATE VIEW, CREATE MATERIALIZED VIEW, CREATE SEQUENCE, CREATE PROCEDURE TO PLYTIX;

-- CONECTARSE COMO PLYTIX ANTES DE CREAR EL ESQUEMA
-- ----------------------------------------------------
-- CON PLYTIX/PLYTIXFINAL;


-- =========================================
-- CREACI�N DE TABLAS
-- =========================================

-- PLAN
-- Esta tabla almacena los diferentes planes comerciales o suscripciones que una cuenta puede contratar.
-- Contiene límites y características del plan, como número máximo de productos, activos, categorías y precio anual.
CREATE TABLE Plan (
    Plan_Id NUMBER(*,0) PRIMARY KEY,
    Nombre VARCHAR2(100) NOT NULL,
    Productos NUMBER NOT NULL,
    Activos NUMBER NOT NULL,
    Almacenamiento VARCHAR2(100) NOT NULL,
    CategoriasProducto NUMBER NOT NULL,
    CategoriasActivos NUMBER NOT NULL,
    Relaciones NUMBER NOT NULL,
    PrecioAnual NUMBER NOT NULL
) TABLESPACE TS_PLYTIX;

-- CUENTA
-- Representa una organización o cliente que utiliza la plataforma.
-- Contiene datos fiscales, fecha de alta, el plan contratado y referencia al usuario principal responsable.
CREATE TABLE Cuenta (
    Cuenta_Id NUMBER(*,0) PRIMARY KEY,
    Nombre VARCHAR2(100) NOT NULL,
    DireccionFiscal VARCHAR2(200) NOT NULL,
    NIF VARCHAR2(20) NOT NULL,
    FechaAlta DATE NOT NULL,
    Plan_Id NUMBER(*,0) NOT NULL,
    Usuario_Principal_Id NUMBER,
    CONSTRAINT FK_Cuenta_Plan FOREIGN KEY (Plan_Id) REFERENCES Plan(Plan_Id),
    --CONSTRAINT FK_Cuenta_UsuarioPrincipal FOREIGN KEY (Usuario_Principal_Id) REFERENCES Usuario(Usuario_Id) ON DELETE SET NULL,
    CONSTRAINT UQ_Cuenta_UsuarioPrincipal UNIQUE (Usuario_Principal_Id)
) TABLESPACE TS_PLYTIX;

-- USUARIO
-- Guarda los datos de los usuarios que trabajan dentro de cada cuenta.
-- Incluye información personal y la referencia a la cuenta a la que pertenecen.
CREATE TABLE Usuario (
    Usuario_Id NUMBER(*,0) PRIMARY KEY,
    NombreUsuario VARCHAR2(100) NOT NULL,
    NombreCompleto VARCHAR2(100) NOT NULL,
    Avatar VARCHAR2(500),
    Email VARCHAR2(200),
    Telefono VARCHAR2(100),
    Cuenta_Id NUMBER(*,0) NOT NULL
    --CONSTRAINT FK_Usuario_Cuenta FOREIGN KEY (Cuenta_Id) REFERENCES Cuenta(Cuenta_Id) ON DELETE CASCADE
) TABLESPACE TS_PLYTIX;

-- CATEGORIA_ACTIVO
-- Define categorías para clasificar los activos digitales (imágenes, documentos, etc.) asociados a las cuentas.
-- Permite organizar los activos según su tipo o función.
CREATE TABLE Categoria_Activo (
    Categoria_Activo_Id NUMBER(*,0) PRIMARY KEY,
    Nombre VARCHAR2(255) NOT NULL,
    Cuenta_Id NUMBER(*,0) NOT NULL,
    CONSTRAINT FK_CategoriaActivo_Cuenta FOREIGN KEY (Cuenta_Id) REFERENCES Cuenta(Cuenta_Id) ON DELETE CASCADE,
    CONSTRAINT UQ_Categoria_Activo UNIQUE (Categoria_Activo_Id, Cuenta_Id)
) TABLESPACE TS_PLYTIX;

-- CATEGORIA
-- Categorías para clasificar productos dentro de una cuenta.
-- Ayuda a organizar y segmentar los productos según criterios definidos por el cliente.
CREATE TABLE Categoria (
    Categoria_Id NUMBER(*,0),
    Nombre VARCHAR2(255) NOT NULL,
    Cuenta_Id NUMBER(*,0) NOT NULL,
    CONSTRAINT PK_Categoria PRIMARY KEY (Categoria_Id, Cuenta_Id),
    CONSTRAINT FK_Categoria_Cuenta FOREIGN KEY (Cuenta_Id) REFERENCES Cuenta(Cuenta_Id) ON DELETE CASCADE
) TABLESPACE TS_PLYTIX;

-- PRODUCTO
-- Almacena la información básica de cada producto gestionado por una cuenta.
-- Incluye identificadores, descripciones, fechas de creación/modificación y la cuenta propietaria.
CREATE TABLE Producto (
    GTIN NUMBER(*,0),
    SKU VARCHAR2(100) NOT NULL,
    Nombre VARCHAR2(255) NOT NULL,
    Miniatura VARCHAR2(500),
    TextoCorto VARCHAR2(500),
    Creado DATE NOT NULL,
    Modificado DATE,
    Cuenta_Id NUMBER(*,0) NOT NULL,
    CONSTRAINT PK_Producto PRIMARY KEY (GTIN, Cuenta_Id),
    CONSTRAINT FK_Producto_Cuenta FOREIGN KEY (Cuenta_Id) REFERENCES Cuenta(Cuenta_Id) ON DELETE CASCADE
) TABLESPACE TS_PLYTIX;

-- PROD_CAT (relación N:M Producto ? Categoria)
-- Tabla intermedia para la relación muchos a muchos entre productos y categorías.
-- Permite asignar múltiples categorías a un producto y viceversa dentro de la misma cuenta.
CREATE TABLE PROD_CAT (
    Producto_GTIN NUMBER(*,0),
    Categoria_Id NUMBER(*,0),
    Cuenta_Id NUMBER(*,0),
    CONSTRAINT PK_Prod_Cat PRIMARY KEY (Producto_GTIN, Categoria_Id, Cuenta_Id),
    CONSTRAINT FK_ProdCat_Producto FOREIGN KEY (Producto_GTIN, Cuenta_Id) REFERENCES Producto(GTIN, Cuenta_Id) ON DELETE CASCADE,
    CONSTRAINT FK_ProdCat_Categoria FOREIGN KEY (Categoria_Id, Cuenta_Id) REFERENCES Categoria(Categoria_Id, Cuenta_Id) ON DELETE CASCADE
) TABLESPACE TS_PLYTIX;

-- ACTIVO
-- Representa activos digitales vinculados a una cuenta, como imágenes o documentos.
-- Incluye metadatos y relación con la cuenta propietaria.
CREATE TABLE Activo (
    Activo_Id NUMBER(*,0),
    Nombre VARCHAR2(50) NOT NULL,
    Tamaño NUMBER NOT NULL CHECK (Tamaño >= 0),
    Tipo VARCHAR2(100),
    URL VARCHAR2(500),
    Cuenta_Id NUMBER(*,0) NOT NULL,
    CONSTRAINT PK_Activo PRIMARY KEY (Activo_Id, Cuenta_Id),
    CONSTRAINT FK_Activo_Cuenta FOREIGN KEY (Cuenta_Id) REFERENCES Cuenta(Cuenta_Id) ON DELETE CASCADE
) TABLESPACE TS_PLYTIX;

-- PRODUCTO_ACTIVO (relación N:M Producto ? Activo)
-- Tabla intermedia que relaciona productos con activos digitales.
-- Permite asignar múltiples activos a productos y viceversa en la misma cuenta.
CREATE TABLE Producto_Activo (
    GTIN NUMBER(*,0),
    Activo_Id NUMBER(*,0),
    Cuenta_Id NUMBER(*,0),
    CONSTRAINT PK_Producto_Activo PRIMARY KEY (GTIN, Activo_Id, Cuenta_Id),
    CONSTRAINT FK_ProductoActivo_Producto FOREIGN KEY (GTIN, Cuenta_Id) REFERENCES Producto(GTIN, Cuenta_Id) ON DELETE CASCADE,
    CONSTRAINT FK_ProductoActivo_Activo FOREIGN KEY (Activo_Id, Cuenta_Id) REFERENCES Activo(Activo_Id, Cuenta_Id) ON DELETE CASCADE
) TABLESPACE TS_PLYTIX;

-- ACTIVO_CATEGORIA_ACTIVO (relación N:M Activo ? Categoria_Activo)
-- Tabla intermedia que relaciona activos con sus categorías de activos.
-- Facilita la clasificación de activos según su tipo o categoría dentro de la cuenta.
CREATE TABLE Activo_Categoria_Activo (
    Activo_Id NUMBER(*,0),
    Categoria_Activo_Id NUMBER(*,0),
    Cuenta_Id NUMBER(*,0),
    CONSTRAINT PK_Activo_Categoria_Activo PRIMARY KEY (Activo_Id, Categoria_Activo_Id, Cuenta_Id),
    CONSTRAINT FK_ACA_Activo FOREIGN KEY (Activo_Id, Cuenta_Id) REFERENCES Activo(Activo_Id, Cuenta_Id) ON DELETE CASCADE,
    CONSTRAINT FK_ACA_CategoriaActivo FOREIGN KEY (Categoria_Activo_Id) REFERENCES Categoria_Activo(Categoria_Activo_Id) ON DELETE CASCADE
) TABLESPACE TS_PLYTIX;

-- ATRIBUTO
-- Define atributos personalizados que pueden asignarse a productos.
-- Cada atributo pertenece a una cuenta y tiene un tipo y fecha de creación.
CREATE TABLE Atributo (
    Atributo_Id NUMBER(*,0),
    Nombre VARCHAR2(255) NOT NULL,
    Tipo VARCHAR2(100),
    Creado DATE NOT NULL,
    Cuenta_Id NUMBER(*,0) NOT NULL,
    CONSTRAINT PK_Atributo PRIMARY KEY (Atributo_Id, Cuenta_Id),
    CONSTRAINT FK_Atributo_Cuenta FOREIGN KEY (Cuenta_Id) REFERENCES Cuenta(Cuenta_Id) ON DELETE CASCADE
) TABLESPACE TS_PLYTIX;

-- ATRIBUTO_PRODUCTO
-- Relación que asigna valores específicos de atributos a productos.
-- Permite múltiples valores de atributos para un producto en una cuenta.
CREATE TABLE Atributo_Producto (
    Valor VARCHAR2(255),
    GTIN NUMBER(*,0),
    Atributo_Id NUMBER(*,0),
    Cuenta_Id NUMBER(*,0),
    CONSTRAINT PK_Atributo_Producto PRIMARY KEY (GTIN, Atributo_Id, Cuenta_Id),
    CONSTRAINT FK_AP_Producto FOREIGN KEY (GTIN, Cuenta_Id) REFERENCES Producto(GTIN, Cuenta_Id) ON DELETE CASCADE,
    CONSTRAINT FK_AP_Atributo FOREIGN KEY (Atributo_Id, Cuenta_Id) REFERENCES Atributo(Atributo_Id, Cuenta_Id) ON DELETE CASCADE
) TABLESPACE TS_PLYTIX;

-- RELACIONADO (relación doble débil entre productos)
-- Representa relaciones entre pares de productos dentro de la misma cuenta,
-- como productos complementarios o sustitutos.
CREATE TABLE Relacionado (
    Nombre VARCHAR2(255) NOT NULL,
    Sentido VARCHAR2(50), --DIRECTO O INVERSO
    GTIN_1 NUMBER(*,0),
    GTIN_2 NUMBER(*,0),
    Cuenta_Id NUMBER(*,0),
    CONSTRAINT PK_Relacionado PRIMARY KEY (GTIN_1, GTIN_2, Cuenta_Id),
    CONSTRAINT FK_Relacionado_1 FOREIGN KEY (GTIN_1, Cuenta_Id) REFERENCES Producto(GTIN, Cuenta_Id) ON DELETE CASCADE,
    CONSTRAINT FK_Relacionado_2 FOREIGN KEY (GTIN_2, Cuenta_Id) REFERENCES Producto(GTIN, Cuenta_Id) ON DELETE CASCADE
) TABLESPACE TS_PLYTIX;


-- Añadir la clave foránea en Cuenta que referencia a Usuario (usuario principal)
ALTER TABLE Cuenta
ADD CONSTRAINT FK_Cuenta_UsuarioPrincipal
FOREIGN KEY (Usuario_Principal_Id)
REFERENCES Usuario(Usuario_Id)
ON DELETE SET NULL;

-- Añadir la clave foránea en Usuario que referencia a Cuenta
ALTER TABLE Usuario
ADD CONSTRAINT FK_Usuario_Cuenta
FOREIGN KEY (Cuenta_Id)
REFERENCES Cuenta(Cuenta_Id)
ON DELETE CASCADE;


-- SCRIPT DE BORRADO COMPLETO
-- ------------------------------
-- Ejecutar desde un usuario con permisos para ver las tablas del esquema (ej: SYSTEM)

-- Borrado de todas las tablas del esquema PLYTIX
BEGIN
  FOR t IN (SELECT table_name FROM user_tables) LOOP
    EXECUTE IMMEDIATE 'DROP TABLE ' || t.table_name || ' CASCADE CONSTRAINTS';
  END LOOP;
END;
/

-- Alternativamente, borrar el usuario entero (usado solo si quieres limpiar por completo)
-- DROP USER PLYTIX CASCADE;

-- ==========================================
-- CONSULTAS DE VERIFICACI�N (desde system)
-- ==========================================

-- Tablespaces
SELECT TABLESPACE_NAME FROM DBA_TABLESPACES WHERE TABLESPACE_NAME IN ('TS_PLYTIX', 'TS_INDICES');

-- Usuario y tablespace por defecto
SELECT USERNAME, DEFAULT_TABLESPACE FROM DBA_USERS WHERE USERNAME = 'PLYTIX';

-- Datafiles asociados
SELECT TABLESPACE_NAME, FILE_NAME FROM DBA_DATA_FILES WHERE TABLESPACE_NAME IN ('TS_PLYTIX', 'TS_INDICES');

-- �ndices
SELECT INDEX_NAME, TABLE_NAME, TABLESPACE_NAME FROM USER_INDEXES;

--======================================
-- CONSULTAS DESDE PLYTIX
--======================================

-- Muestra unas cuantas filas de ejemplo para inspecci�n visual
SELECT * FROM CUENTA   FETCH FIRST 5 ROWS ONLY;
SELECT * FROM PLAN  FETCH FIRST 5 ROWS ONLY;
SELECT * FROM USUARIO  FETCH FIRST 5 ROWS ONLY;
SELECT * FROM PRODUCTO FETCH FIRST 5 ROWS ONLY;

-- ============================================
-- TABLA EXTERNA -Desde PLYTIX
-- ============================================

-- Desde SYSTEM:
-- Creamos el directorio externo y asignamos permisos a PLYTIX
CREATE OR REPLACE DIRECTORY directorio_ext AS 'C:\app\alumnos\admin\orcl\dpdump';
GRANT READ, WRITE ON DIRECTORY directorio_ext TO PLYTIX;

-- Desde PLYTIX:
CREATE TABLE productos_ext (
  -- Columnas visibles desde SQL, corresponden a las columnas del archivo CSV
    SKU           VARCHAR2(100),
    Nombre        VARCHAR2(255),
    TextoCorto    VARCHAR2(500),
    Creado        DATE,
    Cuenta_id     NUMBER
)
ORGANIZATION EXTERNAL (
    TYPE ORACLE_LOADER
    DEFAULT DIRECTORY directorio_ext
    ACCESS PARAMETERS (
        RECORDS DELIMITED BY NEWLINE -- Cada fila del archivo es una fila de la tabla
        SKIP 1 -- Omitir la primera l�nea (cabecera del CSV)
        CHARACTERSET UTF8
        -- Interpretaci�n de los campos
        FIELDS TERMINATED BY ';'
        OPTIONALLY ENCLOSED BY '"'
        MISSING FIELD VALUES ARE NULL
        (
            -- Mapeo entre los datos del archivo y los campos SQL.
            SKU         CHAR(100),
            Nombre      CHAR(255),
            TextoCorto  CHAR(500),
            Creado      CHAR(10) DATE_FORMAT DATE MASK "dd/mm/yyyy",
            Cuenta_id   CHAR(10)
        )
    )
    -- Nombre del archivo dentro del directorio especificado
    LOCATION ('productos.csv')
);
-- L�mite de errores aceptado antes de abortar el acceso 
-- REJECT LIMIT UNLIMITED;

-- Verificamos los datos de la tabla externa
SELECT * FROM productos_ext; 
-- El error se produce porque la cl�usula ACCESS PARAMETERS contiene una sintaxis inv�lida: se ha usado DATE_FORMAT en vez de la sintaxis correcta para especificar fechas. Esto impide que Oracle pueda acceder al archivo CSV y leer los datos, lanzando un error al intentar consultar la tabla externa.

-- Intentamos insertar en la tabla externa (no es posible)
INSERT INTO PRODUCTOS_EXT (SKU, NOMBRE, TEXTOCORTO, CREADO, CUENTA_ID)
VALUES ('SKU_000101', 'Electrodomestico', 'nevera', 30/05/2024, 13);


-- ============================================
-- �NDICES �Desde PLYTIX pARA ATRIBUTOS A LOS QUE SE LES HACE MUCHAS CONSULTAS.
-- ============================================
-- �ndices convencionales
CREATE INDEX idx_usuario_correo ON Usuario (email) TABLESPACE TS_INDICES;
CREATE INDEX idx_usuario_telefono ON Usuario (Telefono) TABLESPACE TS_INDICES;

-- �ndice funcional (funci�n UPPER sobre NombreCompleto)-IMPORTANTE. HACER CONSULTAS SOBRE EL NOMBRE SIN IMPORTAR MAYÚSCULAS O MINUS
CREATE INDEX idx_usuario_upper_nombre ON Usuario (UPPER(NombreCompleto)) TABLESPACE TS_INDICES;

-- �ndice BITMAP sobre Cuenta_Id --IMPORTANTE. COLUMNAS CON VALORES REPETIDOS.
CREATE BITMAP INDEX idx_usuario_cuenta_bitmap ON Usuario (Cuenta_Id) TABLESPACE TS_INDICES;

-- Verificaci�n de �ndices
SELECT INDEX_NAME, TABLE_NAME, TABLESPACE_NAME, INDEX_TYPE
FROM USER_INDEXES
WHERE TABLE_NAME = 'USUARIO';

-- Verificaci�n del tablespace de la tabla USUARIO
SELECT TABLE_NAME, TABLESPACE_NAME
FROM USER_TABLES
WHERE TABLE_NAME = 'USUARIO';

-- ============================================
-- VISTA MATERIALIZADA -Desde PLYTIX (No me va)
-- ============================================

CREATE MATERIALIZED VIEW VM_PRODUCTOS
BUILD IMMEDIATE
REFRESH FORCE START WITH TO_DATE('28-03-2025 00:00:00', 'DD-MM-YYYY HH24:MI:SS')
NEXT SYSDATE + 1 --cada dia a las 12 am
AS
SELECT * FROM PRODUCTOS_EXT; 

-- ============================================
-- SIN�NIMOS �Desde SYSTEM y PLYTIX
-- ============================================
-- Damos permiso desde SYSTEM para crear sin�nimos p�blicos
GRANT CREATE PUBLIC SYNONYM TO PLYTIX; 

-- Creamos el sin�nimo desde PLYTIX:
CREATE PUBLIC SYNONYM S_PRODUCTOS FOR VM_PRODUCTOS; 

-- Verificar sin�nimos
SELECT * FROM ALL_SYNONYMS WHERE SYNONYM_NAME = 'S_PRODUCTOS';

-- ============================================
-- SECUENCIA Y TRIGGER �Desde PLYTIX
-- ============================================
-- Damos permiso para crear triggers y secuencias desde SYSTEM
GRANT CREATE SEQUENCE, CREATE TRIGGER TO PLYTIX;

-- Crear secuencia para productos
CREATE SEQUENCE SEQ_PRODUCTOS
START WITH 1000
INCREMENT BY 1
NOCACHE;

-- Creamos el trigger desde PLYTIX. SI EL GTIN ES NULO AL INSERTAR UN PRODUCTO, SE LE ASIGNA UN GTIN DE LA SECUENCIA QUE EMPIEZA EN 1000.
CREATE OR REPLACE TRIGGER TR_PRODUCTOS
BEFORE INSERT ON PRODUCTO FOR EACH ROW
BEGIN
 IF :new.GTIN IS NULL THEN
   :new.GTIN := SEQ_PRODUCTOS.NEXTVAL;
 END IF;
END tr_PRODUCTOS;
/

-- Insertamos en PRODUCTO los datos de la vista materializada
INSERT INTO PRODUCTO (SKU, Nombre, TextoCorto, Creado, Cuenta_Id)
SELECT SKU, Nombre, TextoCorto, CREADO, Cuenta_id
FROM S_PRODUCTOS;


-- =====================================================================
-- INSERTAMOS DATOS PARA LAS PRUEBAS
-- =====================================================================
INSERT INTO Producto (GTIN, SKU, NOMBRE, TEXTOCORTO, CREADO, CUENTA_ID) VALUES (1001, '1001SKU_000001','Fitness Tracker','Next-gen gaming console',TO_DATE('2023-02-24', 'YYYY-MM-DD'),1);
INSERT INTO Producto (GTIN, SKU, NOMBRE, TEXTOCORTO, CREADO, CUENTA_ID) VALUES (1002, '1002SKU_000002','Bluetooth Speaker','Professional laptop for all your needs',TO_DATE('2024-10-31', 'YYYY-MM-DD'),1);

INSERT INTO Categoria (Categoria_Id, Nombre, Cuenta_Id) VALUES (1, 'Electr�nica', 1);
INSERT INTO Categoria (Categoria_Id, Nombre, Cuenta_Id) VALUES (2, 'Ropa', 1);

-- Categor�as de activos (a�adiendo Cuenta_Id, requerido ahora)
INSERT INTO Categoria_Activo (Categoria_Activo_Id, Nombre, Cuenta_Id) VALUES (1, 'Imagen', 1);
INSERT INTO Categoria_Activo (Categoria_Activo_Id, Nombre, Cuenta_Id) VALUES (2, 'Documento', 1);

-- Activos (sin GTIN ni Categoria_Activo_Id directamente)
INSERT INTO Activo (Activo_Id, Nombre, Tama�o, Tipo, URL, Cuenta_Id)  VALUES (1, 'Foto producto', 2048, 'jpg', 'https://ejemplo.com/foto1.jpg', 1);
INSERT INTO Activo (Activo_Id, Nombre, Tama�o, Tipo, URL, Cuenta_Id)  VALUES (2, 'Manual', 1024, 'pdf', 'https://ejemplo.com/manual.pdf', 1);

-- Relaci�n Producto - Activo
INSERT INTO Producto_Activo (GTIN, Activo_Id, Cuenta_Id) VALUES (1001, 1, 1);
INSERT INTO Producto_Activo (GTIN, Activo_Id, Cuenta_Id) VALUES (1001, 2, 1);

-- Relaci�n Activo - Categoria_Activo
INSERT INTO Activo_Categoria_Activo (Activo_Id, Categoria_Activo_Id, Cuenta_Id) VALUES (1, 1, 1);
INSERT INTO Activo_Categoria_Activo (Activo_Id, Categoria_Activo_Id, Cuenta_Id) VALUES (2, 2, 1);

-- Atributos
INSERT INTO Atributo (Atributo_Id, Nombre, Tipo, Creado, Cuenta_Id) VALUES (1, 'Color', 'Texto', TO_DATE('2023-01-01', 'YYYY-MM-DD'), 1);
INSERT INTO Atributo (Atributo_Id, Nombre, Tipo, Creado, Cuenta_Id) VALUES (2, 'Peso', 'N�mero', TO_DATE('2023-01-02', 'YYYY-MM-DD'), 1);

-- Valores de atributos por producto
INSERT INTO Atributo_Producto (Valor, GTIN, Atributo_Id, Cuenta_Id) VALUES ('Rojo', 1001, 1, 1);
INSERT INTO Atributo_Producto (Valor, GTIN, Atributo_Id, Cuenta_Id) VALUES ('250', 1001, 2, 1);

-- Relaci�n entre productos
INSERT INTO Relacionado (Nombre, Sentido, GTIN_1, GTIN_2, Cuenta_Id) 
VALUES ('Complemento', 'directo', 1001, 1002, 1);

-- Relaci�n Producto - Categor�a
INSERT INTO PROD_CAT (PRODUCTO_GTIN, CATEGORIA_ID, Cuenta_Id) VALUES (1001, 1, 1);
INSERT INTO PROD_CAT (PRODUCTO_GTIN, CATEGORIA_ID, Cuenta_Id) VALUES (1002, 2, 1);

-- ========================================
-- CONSULTAS DE VALIDACIÓN
-- ========================================

-- Productos con sus categorías (PROD_CAT)
SELECT p.GTIN, p.Nombre, c.Nombre AS Categoria
FROM Producto p
JOIN PROD_CAT pc ON p.GTIN = pc.PRODUCTO_GTIN AND p.Cuenta_Id = pc.Cuenta_Id
JOIN Categoria c ON pc.CATEGORIA_ID = c.Categoria_Id AND pc.Cuenta_Id = c.Cuenta_Id;

-- Activos con su categoría de activo y producto asociado
SELECT a.Activo_Id, a.Nombre, ca.Nombre AS CategoriaActivo, p.Nombre AS Producto
FROM Activo a
LEFT JOIN Producto_Activo pa ON a.Activo_Id = pa.Activo_Id AND a.Cuenta_Id = pa.Cuenta_Id
LEFT JOIN Producto p ON pa.GTIN = p.GTIN AND pa.Cuenta_Id = p.Cuenta_Id
LEFT JOIN Activo_Categoria_Activo aca ON a.Activo_Id = aca.Activo_Id AND a.Cuenta_Id = aca.Cuenta_Id
LEFT JOIN Categoria_Activo ca ON aca.Categoria_Activo_Id = ca.Categoria_Activo_Id AND aca.Cuenta_Id = ca.Cuenta_Id;

-- Atributos y valores asociados a productos
SELECT ap.GTIN, p.Nombre AS Producto, a.Nombre AS Atributo, ap.Valor
FROM Atributo_Producto ap
JOIN Atributo a ON ap.Atributo_Id = a.Atributo_Id AND ap.Cuenta_Id = a.Cuenta_Id
JOIN Producto p ON ap.GTIN = p.GTIN AND ap.Cuenta_Id = p.Cuenta_Id;

-- Relación entre productos
SELECT r.Nombre AS Relacion, p1.Nombre AS Producto_1, p2.Nombre AS Producto_2
FROM Relacionado r
JOIN Producto p1 ON r.GTIN_1 = p1.GTIN AND r.Cuenta_Id = p1.Cuenta_Id
JOIN Producto p2 ON r.GTIN_2 = p2.GTIN AND r.Cuenta_Id = p2.Cuenta_Id;

-- =========================================
-- VISTAS PARA CONSULTA RÁPIDA (ACTUALIZADAS)
-- =========================================

-- Vista de productos con sus atributos y valores
CREATE OR REPLACE VIEW Vista_Producto_Atributos AS
SELECT 
    ap.GTIN, 
    p.Nombre AS Producto, 
    a.Nombre AS Atributo, 
    ap.Valor, 
    ap.Cuenta_Id
FROM Atributo_Producto ap
JOIN Atributo a 
  ON ap.Atributo_Id = a.Atributo_Id AND ap.Cuenta_Id = a.Cuenta_Id
JOIN Producto p 
  ON ap.GTIN = p.GTIN AND ap.Cuenta_Id = p.Cuenta_Id;

-- Vista de productos por cuenta y categoría
CREATE OR REPLACE VIEW Vista_Productos_Categoria AS
SELECT 
    p.GTIN, 
    p.Nombre AS Producto, 
    c.Nombre AS Categoria, 
    p.Cuenta_Id
FROM Producto p
JOIN PROD_CAT pc 
  ON p.GTIN = pc.Producto_GTIN AND p.Cuenta_Id = pc.Cuenta_Id
JOIN Categoria c 
  ON pc.Categoria_Id = c.Categoria_Id AND pc.Cuenta_Id = c.Cuenta_Id;

-- Vista de activos enriquecida (incluye relación con producto y categoría de activo)
CREATE OR REPLACE VIEW Vista_Activos AS
SELECT 
    a.Activo_Id, 
    a.Nombre AS Activo, 
    a.Tipo, 
    a.URL, 
    ca.Nombre AS CategoriaActivo, 
    p.Nombre AS Producto,
    a.Cuenta_Id
FROM Activo a
LEFT JOIN Activo_Categoria_Activo aca 
  ON a.Activo_Id = aca.Activo_Id AND a.Cuenta_Id = aca.Cuenta_Id
LEFT JOIN Categoria_Activo ca 
  ON aca.Categoria_Activo_Id = ca.Categoria_Activo_Id AND aca.Cuenta_Id = ca.Cuenta_Id
LEFT JOIN Producto_Activo pa 
  ON a.Activo_Id = pa.Activo_Id AND a.Cuenta_Id = pa.Cuenta_Id
LEFT JOIN Producto p 
  ON pa.GTIN = p.GTIN AND pa.Cuenta_Id = p.Cuenta_Id;

-- Vista de relaciones entre productos
CREATE OR REPLACE VIEW Vista_Relaciones_Productos AS
SELECT 
    r.Nombre AS TipoRelacion, 
    r.Sentido, 
    p1.Nombre AS ProductoOrigen, 
    p2.Nombre AS ProductoDestino, 
    r.Cuenta_Id
FROM Relacionado r
JOIN Producto p1 
  ON r.GTIN_1 = p1.GTIN AND r.Cuenta_Id = p1.Cuenta_Id
JOIN Producto p2 
  ON r.GTIN_2 = p2.GTIN AND r.Cuenta_Id = p2.Cuenta_Id;


-- =========================================
-- TRIGGERS PARA LÓGICA ADICIONAL
-- =========================================

-- Trigger: actualizar la fecha de modificación de un producto automáticamente al ser editado
CREATE OR REPLACE TRIGGER trg_actualizar_fecha_modificacion
BEFORE UPDATE ON Producto  -- Se activa antes de cualquier UPDATE en la tabla Producto
FOR EACH ROW               -- Se aplica a cada fila modificada individualmente
BEGIN
  :NEW.Modificado := SYSDATE;  -- Asigna la fecha/hora actual al campo Modificado
END;
/

-- Trigger: impide la creación o modificación de atributos con el mismo nombre en una misma cuenta
CREATE OR REPLACE TRIGGER trg_unicidad_nombre_atributo
BEFORE INSERT OR UPDATE ON Atributo  -- Se activa antes de un INSERT o UPDATE en la tabla Atributo
FOR EACH ROW
DECLARE
  v_count INTEGER;  -- Variable para contar cuántos atributos duplicados hay
BEGIN
  -- Cuenta los atributos con el mismo nombre (insensible a mayúsculas/minúsculas) y misma cuenta,
  -- excluyendo el propio si es un UPDATE Y DE QUE SI ES UN INSERT DONDE NO HAY ATRIBUTO PREEXISTENTE NO SE GENERE UN ERROR.
  SELECT COUNT(*) INTO v_count
  FROM Atributo
  WHERE LOWER(TRIM(Nombre)) = LOWER(TRIM(:NEW.Nombre)) --ELIMINAR ESPACIOS EN BLANCO ANTES Y DESPUES DE CADA CADENA.
    AND Cuenta_Id = :NEW.Cuenta_Id
    AND (Atributo_Id != :NEW.Atributo_Id OR :NEW.Atributo_Id IS NULL); --SI ESTOY HACIENDO UPDATE, NO CUENTO EL PROPIO ATRIBUTO AL QUE LE HAGO UPDATE, (evitando que el atributo que se está modificando se cuente como una coincidencia).

  -- Si ya existe uno, lanza un error personalizado
  IF v_count > 0 THEN
    RAISE_APPLICATION_ERROR(-20001, 'Ya existe un atributo con ese nombre en esta cuenta.');
  END IF;
END;
/

-- Tabla: guarda registros de acciones (INSERT o DELETE) realizadas sobre relaciones de productos. IMPORTANTE. UTIL PARA VER TENDENCIAS, YA QUE SI DOS PRODUCTOS DEJAN DE ESTAR RELACIONADOS PUEDE SER PORQUE HAN DEJADO DE COMPRARSE JUNTOS.
CREATE TABLE Log_Relaciones (
    IdLog NUMBER GENERATED BY DEFAULT AS IDENTITY PRIMARY KEY,  -- ID autogenerado
    Operacion VARCHAR2(10),        -- Tipo de operación: 'INSERT' o 'DELETE'
    GTIN_1 NUMBER,                 -- GTIN del primer producto involucrado
    GTIN_2 NUMBER,                 -- GTIN del segundo producto involucrado
    Cuenta_Id NUMBER,              -- Cuenta asociada a la relación
    Fecha TIMESTAMP DEFAULT SYSTIMESTAMP  -- Fecha y hora del evento, por defecto actual
) TABLESPACE TS_PLYTIX;

-- Trigger: registra las inserciones y eliminaciones de relaciones entre productos
CREATE OR REPLACE TRIGGER trg_log_relacionado
AFTER INSERT OR DELETE ON Relacionado  -- Se ejecuta después de insertar o eliminar en la tabla Relacionado
FOR EACH ROW
BEGIN
  -- Si se está insertando, guarda una entrada con 'INSERT'
  IF INSERTING THEN
    INSERT INTO Log_Relaciones (Operacion, GTIN_1, GTIN_2, Cuenta_Id)
    VALUES ('INSERT', :NEW.GTIN_1, :NEW.GTIN_2, :NEW.Cuenta_Id);
  -- Si se está eliminando, guarda una entrada con 'DELETE'
  ELSIF DELETING THEN
    INSERT INTO Log_Relaciones (Operacion, GTIN_1, GTIN_2, Cuenta_Id)
    VALUES ('DELETE', :OLD.GTIN_1, :OLD.GTIN_2, :OLD.Cuenta_Id);
  END IF;
END;
/



-- =================================================
-- RESTRICCIONES CHECK PARA REGLAS SEMÁNTICAS
-- =================================================

-- 1. El tamaño de un activo debe ser mayor o igual a 0
ALTER TABLE Activo ADD CONSTRAINT chk_activo_tamano_pos CHECK (Tamaño >= 0);

-- 2. Si Modificado no es nulo, debe ser mayor o igual que Creado. LA FECHA DE MODIFICACION SEA POSTERIOR.
ALTER TABLE Producto ADD CONSTRAINT chk_producto_fecha_valida
CHECK (Modificado IS NULL OR Modificado >= Creado);

-- 3. Solo se permiten ciertos valores en el campo Tipo de Atributo, o puede ser NULL
ALTER TABLE Atributo ADD CONSTRAINT chk_atributo_tipo_valido
CHECK (Tipo IS NULL OR Tipo IN ('Texto', 'Número', 'Fecha'));

-- 4. El campo 'Sentido' en Relacionado debe ser 'directo', 'inverso' o NULL
ALTER TABLE Relacionado ADD CONSTRAINT chk_sentido_valido
CHECK (Sentido IS NULL OR Sentido IN ('directo', 'inverso'));

-- 5. Precio anual del plan debe ser mayor o igual a 0
ALTER TABLE Plan ADD CONSTRAINT chk_plan_precio_no_negativo
CHECK (PrecioAnual >= 0);

-- 6. Número de activos permitidos en el plan debe ser mayor o igual a 0
ALTER TABLE Plan ADD CONSTRAINT chk_plan_activos_no_negativo
CHECK (Activos >= 0);

-- 7. Número de productos permitidos en el plan debe ser mayor o igual a 0
ALTER TABLE Plan ADD CONSTRAINT chk_plan_productos_no_negativo
CHECK (Productos >= 0);


-- =================================================
-- CONSULTAS DE PRUEBA PARA PROBAR FUNCIONALIDADES
-- =================================================

-- Violación de NOT NULL
-- Intento de insertar un atributo sin nombre (debe fallar por NOT NULL en Nombre)
INSERT INTO Atributo (Atributo_Id, Tipo, Creado, Cuenta_Id)
VALUES (99, 'Texto', TO_DATE('2023-01-01','YYYY-MM-DD'), 1);

-- Violación de UNIQUE (PK compuesta Atributo_Id + Cuenta_Id)
-- Intento de duplicar un atributo con mismo ID y cuenta (debe fallar PUES YA EXISTE)
INSERT INTO Atributo (Atributo_Id, Nombre, Tipo, Creado, Cuenta_Id)
VALUES (1, 'Color', 'Texto', TO_DATE('2023-01-01','YYYY-MM-DD'), 1);

-- Violación de FOREIGN KEY
-- GTIN 9999 no existe en Producto, debe fallar la FK en Atributo_Producto PUES LA FK MIRA SI GTIN 9999 EXISTE EN PRODUCTO, Y NO EXISTE.
INSERT INTO Atributo_Producto (Valor, GTIN, Atributo_Id, Cuenta_Id)
VALUES ('Azul', 9999, 1, 1);

-- Violación de restricción semántica (CHECK)
-- Tamaño negativo (debe fallar el CHECK en Activo)
INSERT INTO Activo (Activo_Id, Nombre, Tamaño, Tipo, URL, Cuenta_Id)
VALUES (3, 'TamañoNegativo', -500, 'txt', 'https://test.com/negativo.txt', 1);

-- PRUEBAS DEL COMPORTAMIENTO ON DELETE CASCADE. BASICAMENTE PARA QUE SE BORREN LOS DATOS DE LAS TABLAS DEPENDIENTES AL BORRAR DATOS EN LA TABLA PADRE.

-- Cuenta → Usuario (usuarios se borran automáticamente)
-- Antes: mostrar usuarios de la cuenta 1
SELECT * FROM Usuario WHERE Cuenta_Id = 1;

-- Eliminar la cuenta (debe eliminar usuarios, productos, categorías, activos, atributos, etc. relacionados)
DELETE FROM Cuenta WHERE Cuenta_Id = 1;

-- Después: verificar que no quedan datos huérfanos relacionados con Cuenta_Id=1
SELECT * FROM Usuario WHERE Cuenta_Id = 1;
SELECT * FROM Producto WHERE Cuenta_Id = 1;
SELECT * FROM Categoria WHERE Cuenta_Id = 1;
SELECT * FROM Activo WHERE Cuenta_Id = 1;
SELECT * FROM Atributo WHERE Cuenta_Id = 1;
SELECT * FROM Categoria_Activo WHERE Cuenta_Id = 1;

-- Producto → Relacionado y Atributo_Producto
-- Ver relaciones del producto 1001 antes de borrarlo
SELECT * FROM Relacionado WHERE GTIN_1 = 1001 OR GTIN_2 = 1001;
SELECT * FROM Atributo_Producto WHERE GTIN = 1001;

-- Borrar el producto (debe eliminar relaciones y atributos asociados automáticamente)
DELETE FROM Producto WHERE GTIN = 1001 AND Cuenta_Id = 1;

-- Comprobación: no debe quedar ninguna relación ni atributo para ese producto
SELECT * FROM Relacionado WHERE GTIN_1 = 1001 OR GTIN_2 = 1001;
SELECT * FROM Atributo_Producto WHERE GTIN = 1001;


-- =========================================
-- TRIGGER para modificación de Planes
-- =========================================

-- Tabla: almacena registros de modificaciones realizadas sobre la tabla PLAN.
-- Incluye qué campo cambió, el valor anterior, el valor nuevo, la fecha y el plan afectado.

CREATE TABLE Log_Modificacion_Plan (
    Log_Id NUMBER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,  -- ID único autogenerado
    Plan_Id NUMBER NOT NULL,                      -- ID del plan que ha sido modificado
    Campo_Modificado VARCHAR2(100) NOT NULL,      -- Nombre del campo que ha cambiado (ej. 'Nombre', 'PrecioAnual')
    Valor_Antiguo VARCHAR2(4000),                 -- Valor anterior del campo (antes del UPDATE)
    Valor_Nuevo VARCHAR2(4000),                   -- Nuevo valor del campo (después del UPDATE)
    Fecha_Modificacion TIMESTAMP DEFAULT SYSTIMESTAMP
) TABLESPACE TS_PLYTIX;

-- Trigger: audita las modificaciones sobre la tabla PLAN.
-- Si cambian los valores de ciertos campos importantes, se guarda un log detallado del cambio.

CREATE OR REPLACE TRIGGER trg_auditar_plan
BEFORE UPDATE ON Plan
FOR EACH ROW
BEGIN
  -- Auditar cambio en 'Nombre'
  IF NVL(:OLD.Nombre, '-') != NVL(:NEW.Nombre, '-') THEN --SI EL VALOR ES NULL, LO REEMPLAZAMOS CON UN -, PUES SQL NO PUEDE COMPARAR ENTRE NULLS.
    INSERT INTO Log_Modificacion_Plan (Plan_Id, Campo_Modificado, Valor_Antiguo, Valor_Nuevo)
    VALUES (:OLD.Plan_Id, 'Nombre', :OLD.Nombre, :NEW.Nombre);
  END IF;

  -- Auditar cambio en 'PrecioAnual'
  IF NVL(:OLD.PrecioAnual, -1) != NVL(:NEW.PrecioAnual, -1) THEN
    INSERT INTO Log_Modificacion_Plan (Plan_Id, Campo_Modificado, Valor_Antiguo, Valor_Nuevo)
    VALUES (:OLD.Plan_Id, 'PrecioAnual', TO_CHAR(:OLD.PrecioAnual), TO_CHAR(:NEW.PrecioAnual));
  END IF;
END;
/

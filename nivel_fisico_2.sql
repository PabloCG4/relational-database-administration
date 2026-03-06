-- ==========================================
-- SEGUNDA PARTE: NIVEL F�SICO Y SEGURIDAD
-- CONFIGURACI�N DEL ROL ADMINISTRADOR DEL SISTEMA
-- ==========================================

-- DAMOS DESDE SYSTEM LOS PERMISOS
GRANT CREATE ROLE TO PLYTIX;
-- Crear el rol administrador con permisos amplios de gesti�n y seguridad
CREATE ROLE administrador_sistema;

-- DESDE SYSTEM
-- Permitir sesiones para el rol administrador
GRANT CREATE SESSION TO administrador_sistema;

-- Permisos para modificar y eliminar cualquier tabla
GRANT ALTER ANY TABLE TO administrador_sistema;
GRANT DROP ANY TABLE TO administrador_sistema;

-- Permisos de lectura sobre todas las tablas
GRANT SELECT ANY TABLE TO administrador_sistema;

-- ==============================
-- CONFIGURACI�N DE TRANSPARENT DATA ENCRYPTION (TDE)
-- ==============================

ALTER SYSTEM SET WALLET_ROOT = '/app/alumnos/admin/orcl/wallet' SCOPE=SPFILE;
ALTER SYSTEM SET TDE_CONFIGURATION = 'KEYSTORE_CONFIGURATION=FILE' SCOPE=BOTH;

-- Para que los cambios surtan efecto, es necesario reiniciar el servicio Oracle y ejecutar las siguientes instrucciones en SQL*Plus con SYSKM:
-- ADMINISTER KEY MANAGEMENT CREATE KEYSTORE IDENTIFIED BY Hapas;
-- ADMINISTER KEY MANAGEMENT CREATE AUTO_LOGIN KEYSTORE FROM KEYSTORE IDENTIFIED BY Hapas;
-- ADMINISTER KEY MANAGEMENT SET KEYSTORE OPEN IDENTIFIED BY Hapas;
-- ADMINISTER KEY MANAGEMENT SET KEY FORCE KEYSTORE IDENTIFIED BY Hapas WITH BACKUP;
ALTER TABLE Usuario MODIFY (Telefono ENCRYPT);

-- ==============================
-- CONFIGURACI�N DE VIRTUAL PRIVATE DATABASE (VPD)
-- ==============================

-- Funci�n para filtrar acceso a filas seg�n el rol y la cuenta del usuario
CREATE OR REPLACE FUNCTION plytix.fn_filtrar_por_cuenta (
  p_schema IN VARCHAR2,
  p_object IN VARCHAR2
) RETURN VARCHAR2
AS
  v_cuenta_id PLYTIX.USUARIO.CUENTA_ID%TYPE;
  v_es_admin NUMBER;
BEGIN
  -- Verificamos si el usuario tiene asignado el rol administrador
  SELECT COUNT(*) INTO v_es_admin
    FROM SESSION_ROLES
   WHERE ROLE = 'ADMINISTRADOR_SISTEMA';

  IF v_es_admin > 0 THEN
    -- Si es administrador, no se aplica filtro (acceso total)
    RETURN '1=1';
  END IF;

  -- Para usuarios no administradores, limitar el acceso a su cuenta
  SELECT CUENTA_ID INTO v_cuenta_id
    FROM PLYTIX.USUARIO
   WHERE NOMBREUSUARIO = SYS_CONTEXT('USERENV', 'SESSION_USER');

  RETURN 'CUENTA_ID = ' || v_cuenta_id;

EXCEPTION
  WHEN NO_DATA_FOUND THEN
    -- Si el usuario no se encuentra, se niega acceso a todo
    RETURN '1=0';
END fn_filtrar_por_cuenta;
/

-- Otorgar permisos necesarios para usar DBMS_RLS al rol administrador
GRANT EXECUTE ON DBMS_RLS TO administrador_sistema;

-- A�adir pol�ticas VPD a las tablas cr�ticas para controlar acceso seg�n la funci�n anterior
BEGIN
  DBMS_RLS.ADD_POLICY(
    object_schema   => 'PLYTIX',
    object_name     => 'CUENTA',
    policy_name     => 'pol_cuenta_vpd',
    function_schema => 'PLYTIX',
    policy_function => 'fn_filtrar_por_cuenta',
    statement_types => 'SELECT,UPDATE,DELETE'
  );

  DBMS_RLS.ADD_POLICY(
    object_schema   => 'PLYTIX',
    object_name     => 'PRODUCTO',
    policy_name     => 'pol_producto_vpd',
    function_schema => 'PLYTIX',
    policy_function => 'fn_filtrar_por_cuenta',
    statement_types => 'SELECT,UPDATE,DELETE'
  );

  DBMS_RLS.ADD_POLICY(
    object_schema   => 'PLYTIX',
    object_name     => 'ACTIVO',
    policy_name     => 'pol_activo_vpd',
    function_schema => 'PLYTIX',
    policy_function => 'fn_filtrar_por_cuenta',
    statement_types => 'SELECT,UPDATE,DELETE'
  );

  DBMS_RLS.ADD_POLICY(
    object_schema   => 'PLYTIX',
    object_name     => 'PLAN',
    policy_name     => 'pol_plan_vpd',
    function_schema => 'PLYTIX',
    policy_function => 'fn_filtrar_por_cuenta',
    statement_types => 'SELECT,UPDATE,DELETE'
  );
END;
/

-- Permitir al rol administrador saltarse las pol�ticas VPD (acceso completo)
GRANT EXEMPT ACCESS POLICY TO administrador_sistema;

-- En caso de necesitar eliminar las pol�ticas (ejemplo para mantenimiento o cambios)
BEGIN
  DBMS_RLS.DROP_POLICY(
    object_schema => 'PLYTIX',
    object_name   => 'CUENTA',
    policy_name   => 'pol_cuenta_vpd'
  );

  DBMS_RLS.DROP_POLICY(
    object_schema => 'PLYTIX',
    object_name   => 'PRODUCTO',
    policy_name   => 'pol_producto_vpd'
  );

  DBMS_RLS.DROP_POLICY(
    object_schema => 'PLYTIX',
    object_name   => 'ACTIVO',
    policy_name   => 'pol_activo_vpd'
  );

  DBMS_RLS.DROP_POLICY(
    object_schema => 'PLYTIX',
    object_name   => 'PLAN',
    policy_name   => 'pol_plan_vpd'
  );
END;
/

-- Otorgar permisos de CRUD completos sobre las tablas principales al rol administrador
GRANT SELECT, INSERT, UPDATE, DELETE ON CUENTA TO administrador_sistema;
GRANT SELECT, INSERT, UPDATE, DELETE ON USUARIO TO administrador_sistema;
GRANT SELECT, INSERT, UPDATE, DELETE ON PRODUCTO TO administrador_sistema;
GRANT SELECT, INSERT, UPDATE, DELETE ON ACTIVO TO administrador_sistema;
GRANT SELECT, INSERT, UPDATE, DELETE ON PLAN TO administrador_sistema;


-- ==========================================
-- CONFIGURACI�N DE ROLES Y PERMISOS POR PERFIL
-- ==========================================

-- ROLE Y PERMISOS PARA USUARIO EST�NDAR
CREATE ROLE usuario_estandar;
GRANT CREATE SESSION TO usuario_estandar;

-- Permisos b�sicos para gestionar su propia informaci�n y consultar objetos relacionados
-- Vista para la tabla USUARIO (solo muestra el propio usuario, nombre en mayúsculas)
CREATE OR REPLACE VIEW Vista_Usuario_Propio AS
SELECT * 
FROM USUARIO
WHERE UPPER(NOMBREUSUARIO) = UPPER(SYS_CONTEXT('USERENV', 'SESSION_USER'));

-- Vista para la tabla PRODUCTO (solo muestra los productos relacionados con el usuario)
CREATE OR REPLACE VIEW Vista_Producto_Propio AS
SELECT * 
FROM PRODUCTO
WHERE CUENTA_ID = (
  SELECT CUENTA_ID 
  FROM USUARIO 
  WHERE UPPER(NOMBREUSUARIO) = UPPER(SYS_CONTEXT('USERENV', 'SESSION_USER'))
);

-- Vista para la tabla ACTIVO (solo muestra los activos relacionados con el usuario)
CREATE OR REPLACE VIEW Vista_Activo_Propio AS
SELECT * 
FROM ACTIVO
WHERE CUENTA_ID = (
  SELECT CUENTA_ID 
  FROM USUARIO 
  WHERE UPPER(NOMBREUSUARIO) = UPPER(SYS_CONTEXT('USERENV', 'SESSION_USER'))
);

-- Vista para la tabla ATRIBUTO (solo muestra los atributos relacionados con el usuario)
CREATE OR REPLACE VIEW Vista_Atributo_Propio AS
SELECT * 
FROM ATRIBUTO
WHERE CUENTA_ID = (
  SELECT CUENTA_ID 
  FROM USUARIO 
  WHERE UPPER(NOMBREUSUARIO) = UPPER(SYS_CONTEXT('USERENV', 'SESSION_USER'))
);

-- Vista para la tabla PLAN (solo muestra el plan relacionado con el usuario)
CREATE OR REPLACE VIEW Vista_Plan_Propio AS
SELECT * 
FROM PLAN
WHERE PLAN_ID = (
  SELECT PLAN_ID 
  FROM CUENTA 
  WHERE CUENTA_ID = (
    SELECT CUENTA_ID 
    FROM USUARIO 
    WHERE UPPER(NOMBREUSUARIO) = UPPER(SYS_CONTEXT('USERENV', 'SESSION_USER'))
  )
);

-- Vista para que el usuario pueda ver solo los activos de su propia cuenta
CREATE OR REPLACE VIEW v_activo AS
SELECT a.*
FROM Activo a
JOIN Usuario u ON a.Cuenta_Id = u.Cuenta_Id
WHERE UPPER(u.NombreUsuario) = UPPER(SYS_CONTEXT('USERENV', 'SESSION_USER'));

-- Vista para la relación de Activos y Categorías de la misma cuenta
CREATE OR REPLACE VIEW v_activo_categoria AS
SELECT aca.*
FROM Activo_Categoria_Activo aca
JOIN Usuario u ON aca.Cuenta_Id = u.Cuenta_Id
WHERE UPPER(u.NombreUsuario) = UPPER(SYS_CONTEXT('USERENV', 'SESSION_USER'));

-- Vista para que el usuario pueda ver solo las categorías de su cuenta
CREATE OR REPLACE VIEW v_categoria AS
SELECT c.*
FROM Categoria c
JOIN Usuario u ON c.Cuenta_Id = u.Cuenta_Id
WHERE UPPER(u.NombreUsuario) = UPPER(SYS_CONTEXT('USERENV', 'SESSION_USER'));

-- Vista para la relación Producto-Categoría de la misma cuenta
CREATE OR REPLACE VIEW v_producto_categoria AS
SELECT pc.*
FROM PROD_CAT pc
JOIN Usuario u ON pc.Cuenta_Id = u.Cuenta_Id
WHERE UPPER(u.NombreUsuario) = UPPER(SYS_CONTEXT('USERENV', 'SESSION_USER'));

-- Vista para que el usuario pueda ver solo los atributos de su cuenta
CREATE OR REPLACE VIEW v_atributo AS
SELECT a.*
FROM Atributo a
JOIN Usuario u ON a.Cuenta_Id = u.Cuenta_Id
WHERE UPPER(u.NombreUsuario) = UPPER(SYS_CONTEXT('USERENV', 'SESSION_USER'));

-- Vista para la relación Atributo-Producto de la misma cuenta
CREATE OR REPLACE VIEW v_atributo_producto AS
SELECT ap.*
FROM Atributo_Producto ap
JOIN Usuario u ON ap.Cuenta_Id = u.Cuenta_Id
WHERE UPPER(u.NombreUsuario) = UPPER(SYS_CONTEXT('USERENV', 'SESSION_USER'));

-- Vista para que el usuario pueda ver solo las relaciones de productos de su cuenta
CREATE OR REPLACE VIEW v_relacionado AS
SELECT r.*
FROM Relacionado r
JOIN Usuario u ON r.Cuenta_Id = u.Cuenta_Id
WHERE UPPER(u.NombreUsuario) = UPPER(SYS_CONTEXT('USERENV', 'SESSION_USER'));

-- Vista para la tabla CUENTA (solo muestra la cuenta del propio usuario)
CREATE OR REPLACE VIEW Vista_Cuenta_Propia AS
SELECT * 
FROM CUENTA
WHERE CUENTA_ID = (
  SELECT CUENTA_ID 
  FROM USUARIO 
  WHERE UPPER(NOMBREUSUARIO) = UPPER(SYS_CONTEXT('USERENV', 'SESSION_USER'))
);

-- Conceder permisos de SELECT sobre la vista de CUENTA
GRANT SELECT ON Vista_Cuenta_Propia TO usuario_estandar;

-- Permisos CRUD sobre categorías
GRANT SELECT, INSERT, UPDATE, DELETE ON v_categoria TO usuario_estandar;

-- Permisos CRUD sobre la tabla Relacionado
GRANT SELECT, INSERT, UPDATE, DELETE ON v_relacionado TO usuario_estandar;

-- Permisos CRUD sobre atributos
GRANT SELECT, INSERT, UPDATE, DELETE ON v_atributo TO usuario_estandar;

-- Permisos CRUD sobre la relación Atributo-Producto
GRANT SELECT, INSERT, UPDATE, DELETE ON v_atributo_producto TO usuario_estandar;

-- Permisos CRUD sobre activos
GRANT SELECT, INSERT, UPDATE, DELETE ON v_activo TO usuario_estandar;

-- Permisos CRUD sobre la relación Activo-Categoría
GRANT SELECT, INSERT, UPDATE, DELETE ON v_activo_categoria TO usuario_estandar;

-- Permisos CRUD sobre la relación Producto-Categoría
GRANT SELECT, INSERT, UPDATE, DELETE ON v_producto_categoria TO usuario_estandar;

-- Conceder permisos de SELECT y UPDATE sobre la vista de USUARIO
GRANT SELECT, UPDATE ON Vista_Usuario_Propio TO usuario_estandar;

-- Conceder permisos de SELECT sobre la vista de ACTIVO
GRANT SELECT ON Vista_Activo_Propio TO usuario_estandar;

-- Conceder permisos de SELECT sobre la vista de ATRIBUTO
GRANT SELECT ON Vista_Atributo_Propio TO usuario_estandar;

-- Conceder permisos de SELECT sobre la vista de PLAN
GRANT SELECT ON Vista_Plan_Propio TO usuario_estandar;

-- A�adir columna para distinguir productos p�blicos/privados, valor por defecto 'S' (p�blico)
ALTER TABLE producto ADD (publico CHAR(1) DEFAULT 'S' NOT NULL);

-- Vista para productos p�blicos, accesible a usuarios est�ndar
CREATE OR REPLACE VIEW v_producto_publico AS
SELECT *
FROM producto
WHERE publico = 'S';

GRANT SELECT ON v_producto_publico TO usuario_estandar;

-- ROLE Y PERMISOS PARA GESTOR DE CUENTAS
CREATE ROLE gestor_cuentas;
GRANT CREATE SESSION TO gestor_cuentas;

-- Permisos completos para gestionar la tabla Cuenta. --IMPORTANTE. TENDRIAMOS QUE HABER CREADO VISTAS PARA GESTOR_CUENTAS Y PLANIFICADOR_SERVICIOS PORQUE SINO AHORA CON LAS POLITICAS SOLO VAN A PODER VER SU INFO, Y QUEREMOS QUE VEAN TODO.
GRANT SELECT, INSERT, UPDATE, DELETE ON cuenta TO gestor_cuentas;

-- Vista que muestra solo datos no sensibles de usuarios, para proteger email y tel�fono
CREATE OR REPLACE VIEW v_usuario_publico AS
SELECT usuario_id, nombrecompleto, nombreusuario, cuenta_id
FROM usuario;

-- Permitir acceso a esta vista para el rol gestor de cuentas
GRANT SELECT ON v_usuario_publico TO gestor_cuentas;

-- ROLE Y PERMISOS PARA PLANIFICADOR DE SERVICIOS
CREATE ROLE planificador_servicios;
GRANT CREATE SESSION TO planificador_servicios;

-- Permisos para administrar planes y objetos relacionados (productos, activos, categor�as)
GRANT SELECT, INSERT, UPDATE, DELETE ON plan TO planificador_servicios;
GRANT SELECT, INSERT, UPDATE, DELETE ON producto TO planificador_servicios;
GRANT SELECT, INSERT, UPDATE, DELETE ON activo TO planificador_servicios;
GRANT SELECT, INSERT, UPDATE, DELETE ON categoria TO planificador_servicios;
GRANT SELECT, INSERT, UPDATE, DELETE ON categoria_activo TO planificador_servicios;

-- ==========================================
-- TRIGGER PARA ASIGNAR CUENTA_ID AUTOM�TICAMENTE AL CREAR PRODUCTO
-- ==========================================
--CUANDO CREAS UN PRODUCTO, SE TIENE QUE CREAR CON EL CUENTA_ID DEL USUARIO QUE ESTA CREANDOLO
CREATE OR REPLACE TRIGGER tr_productos
BEFORE INSERT ON producto
FOR EACH ROW
DECLARE
  v_cuenta_id NUMBER;
BEGIN
  -- Asigna GTIN si no est� definido
  IF :new.gtin IS NULL THEN
    :new.gtin := seq_productos.nextval;
  END IF;

  -- Asigna cuenta_id del usuario actual si no est� definido
  IF :new.cuenta_id IS NULL THEN
    SELECT cuenta_id INTO v_cuenta_id
    FROM plytix.usuario
    WHERE nombreusuario = USER;
    :new.cuenta_id := v_cuenta_id;
  END IF;
END;
/

-- ==========================================
-- TRIGGER PARA VALIDAR QUE EL PRODUCTO Y CATEGOR�A PERTENEZCAN A LA MISMA CUENTA
-- ==========================================
CREATE OR REPLACE TRIGGER tr_producto_categoria
BEFORE INSERT OR UPDATE ON prod_cat
FOR EACH ROW
DECLARE
  v_cuenta_usuario NUMBER;
  v_cuenta_categoria NUMBER;
BEGIN
  -- Obtener cuenta del usuario que realiza la operaci�n
  SELECT cuenta_id INTO v_cuenta_usuario
  FROM plytix.usuario
  WHERE nombreusuario = USER;

  -- Obtener cuenta de la categor�a asignada
  IF :new.categoria_id IS NOT NULL THEN
    SELECT cuenta_id INTO v_cuenta_categoria
    FROM categoria
    WHERE categoria_id = :new.categoria_id;

    -- Validar que las cuentas coincidan
    IF v_cuenta_categoria != v_cuenta_usuario THEN
      RAISE_APPLICATION_ERROR(-20006, 'La categor�a debe pertenecer a la misma cuenta que el producto.');
    END IF;
  END IF;
END;
/

-- =============================================
-- PERMISOS Y VALIDACIONES PARA RELACIONES Y ATRIBUTOS
-- =============================================

-- Trigger que valida que ambos productos relacionados pertenezcan a la cuenta del usuario
--PARA QUE CUANDO EL USUARIO QUIERA RELACIONAR PRODUCTOS, SOLO LO PUEDA HACER DE SU MISMA CUENTA.
CREATE OR REPLACE TRIGGER tr_validar_relacion_cuenta
BEFORE INSERT OR UPDATE ON relacionado
FOR EACH ROW
DECLARE
  v_cuenta_usuario NUMBER;
  v_cuenta_producto1 NUMBER;
  v_cuenta_producto2 NUMBER;
BEGIN
  SELECT cuenta_id INTO v_cuenta_usuario FROM plytix.usuario WHERE nombreusuario = USER;
  SELECT cuenta_id INTO v_cuenta_producto1 FROM producto WHERE gtin = :new.gtin_1;
  SELECT cuenta_id INTO v_cuenta_producto2 FROM producto WHERE gtin = :new.gtin_2;

  IF v_cuenta_producto1 != v_cuenta_usuario OR v_cuenta_producto2 != v_cuenta_usuario THEN
    RAISE_APPLICATION_ERROR(-20004, 'Solo puedes relacionar productos de tu propia cuenta.');
  END IF;
END;  
/


-- Trigger que valida que el producto y atributo pertenezcan a la misma cuenta que el usuario
CREATE OR REPLACE TRIGGER tr_validar_atributo_producto
BEFORE INSERT OR UPDATE ON atributo_producto
FOR EACH ROW
DECLARE
  v_cuenta_usuario NUMBER;
  v_cuenta_producto NUMBER;
  v_cuenta_atributo NUMBER;
BEGIN
  SELECT cuenta_id INTO v_cuenta_usuario FROM plytix.usuario WHERE nombreusuario = USER;
  SELECT cuenta_id INTO v_cuenta_producto FROM producto WHERE gtin = :new.gtin;
  SELECT cuenta_id INTO v_cuenta_atributo FROM atributo WHERE atributo_id = :new.atributo_id;

  IF v_cuenta_producto != v_cuenta_usuario OR v_cuenta_atributo != v_cuenta_usuario THEN
    RAISE_APPLICATION_ERROR(-20005, 'Producto o atributo no pertenecen a tu cuenta.');
  END IF;
END;
/

-- =============================================
-- ASIGNACI�N DE USUARIOS Y ROLES AL SISTEMA
-- =============================================
-- Desde system
-- Usuario administrador del sistema
CREATE USER admin_hugo IDENTIFIED BY hugo DEFAULT TABLESPACE ts_plytix;
GRANT administrador_sistema TO admin_hugo;
GRANT CONNECT TO admin_hugo;

-- Usuario est�ndar
CREATE USER usuario_pablo IDENTIFIED BY pablo DEFAULT TABLESPACE ts_plytix;
GRANT usuario_estandar TO usuario_pablo;

-- Gestor de cuentas
CREATE USER gestor_antonio IDENTIFIED BY antonio DEFAULT TABLESPACE ts_plytix;
GRANT gestor_cuentas TO gestor_antonio;

-- Planificador de servicios
CREATE USER planificador_adrian IDENTIFIED BY adrian DEFAULT TABLESPACE ts_plytix;
GRANT planificador_servicios TO planificador_adrian;

-- ==============================================
-- POL�TICA DE GESTI�N DE CONTRASE�AS CON PERFIL DE SEGURIDAD
-- ==============================================

-- Funci�n para validar complejidad de contrase�a
CREATE OR REPLACE FUNCTION plytix_verify_password (
  p_username     VARCHAR2,
  p_password     VARCHAR2,
  p_old_password VARCHAR2
) RETURN BOOLEAN IS
BEGIN
  -- Validaci�n longitud m�nima
  IF LENGTH(p_password) < 8 THEN
    RAISE_APPLICATION_ERROR(-20001, 'La contrase�a debe tener al menos 8 caracteres.');
  END IF;

  -- Validaci�n letra may�scula
  IF NOT REGEXP_LIKE(p_password, '[A-Z]') THEN
    RAISE_APPLICATION_ERROR(-20002, 'La contrase�a debe contener al menos una letra may�scula.');
  END IF;

  -- Validaci�n al menos un d�gito
  IF NOT REGEXP_LIKE(p_password, '[0-9]') THEN --REGEXP_LIKE ES EXPRESION REGULAR COMO..., ES DECIR, QUE LA CONTRASEÑA SEA COMO LA EXPRESION REGULAR DE LA DERECHA.
    RAISE_APPLICATION_ERROR(-20003, 'La contrase�a debe contener al menos un n�mero.');
  END IF;

  RETURN TRUE;
END;
/

-- Creaci�n de perfil con pol�ticas de seguridad para contrase�as
CREATE PROFILE plytix_profile LIMIT
  FAILED_LOGIN_ATTEMPTS 5             -- Bloquea cuenta tras 5 intentos fallidos
  PASSWORD_LIFE_TIME 90               -- Caducidad de contrase�a en 90 d�as
  PASSWORD_REUSE_TIME 180             -- No permite reutilizar contrase�a antes de 180 d�as
  PASSWORD_REUSE_MAX 5;               -- No permite reutilizar la misma contrase�a 5 veces consecutivas
  --PASSWORD_VERIFY_FUNCTION plytix_verify_password;  -- Aplica funci�n de verificaci�n

-- Asignaci�n del perfil de seguridad a usuarios del sistema, desde system
ALTER USER admin_hugo PROFILE plytix_profile;
ALTER USER usuario_pablo PROFILE plytix_profile;
ALTER USER gestor_antonio PROFILE plytix_profile;
ALTER USER planificador_adrian PROFILE plytix_profile;

-- =======================
-- EJEMPLO DE PRUEBAS DE POL�TICA DESDE SQL*PLUS
-- =======================

-- Conectarse con el usuario
CONNECT usuario_pablo/pablo;

-- Intentar cambiar a una contrase�a muy corta (debe fallar)
ALTER USER usuario_pablo IDENTIFIED BY abc;
-- Resultado esperado: error "La contrase�a debe tener al menos 8 caracteres."

-- Intentar cambiar sin may�sculas (debe fallar)
ALTER USER usuario_pablo IDENTIFIED BY password123;
-- Resultado esperado: error "La contrase�a debe contener al menos una letra may�scula."

-- Intentar cambiar sin n�meros (debe fallar)
ALTER USER usuario_pablo IDENTIFIED BY Password;
-- Resultado esperado: error "La contrase�a debe contener al menos un n�mero."

-- Cambio v�lido de contrase�a
ALTER USER usuario_pablo IDENTIFIED BY Password123;
-- Resultado esperado: contrase�a cambiada correctamente

-- =======================
-- SIMULACI�N DE BLOQUEO POR INTENTOS FALLIDOS
-- =======================

-- Desde otra sesi�n o herramienta SQL*Plus, intentar conectarse 5 veces con contrase�a incorrecta
-- sqlplus usuario_pablo/wrongpass@tu_bd

-- Verificar estado de la cuenta tras bloqueos
SELECT username, account_status FROM dba_users WHERE username = 'USUARIO_PABLO';

-- Desbloquear la cuenta manualmente
ALTER USER usuario_pablo ACCOUNT UNLOCK;


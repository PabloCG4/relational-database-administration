-- ============================================
-- CONTEXTO DE APLICACI�N (PLYTIX_VAC_CONTEXT)
-- ============================================
GRANT CREATE ANY CONTEXT TO PLYTIX;
GRANT EXECUTE ON DBMS_SESSION TO PLYTIX;
GRANT EXECUTE ON DBMS_CRYPTO TO PLYTIX;

CREATE CONTEXT PLYTIX_VAC_CONTEXT USING PKG_CONTEXT;
--IMPORTANTE. posibilidad de definir variables o atributos que estableceremos y serán visibles únicamente para nuestra sesión. Dos sesiones diferentes pueden crear la misma variable para el mismo contexto con valores diferentes
-- Crear la tabla
CREATE TABLE USUARIO_PASS (
  id NUMBER PRIMARY KEY,
  password_hash RAW(64) NOT NULL,
  password_salt RAW(32) NOT NULL,
  rol VARCHAR2(50) NOT NULL
);

CREATE OR REPLACE PACKAGE PKG_CONTEXT AS
  identificacion_invalida EXCEPTION;
  PRAGMA EXCEPTION_INIT(identificacion_invalida, -20001);
  PROCEDURE IDENTIFICA(p_usuario IN VARCHAR2, p_password IN VARCHAR2);
END PKG_CONTEXT;
/

CREATE OR REPLACE PACKAGE BODY PKG_CONTEXT AS

  -- Procedimiento principal: realiza autenticaci�n y establece variables de sesi�n seguras
  PROCEDURE IDENTIFICA(p_usuario IN VARCHAR2, p_password IN VARCHAR2) AS

    -- Variables para recoger los datos de la tabla USUARIO_PASS
    v_hash_almacenado usuario_pass.password_hash%TYPE;   -- Hash guardado en BBDD
    v_pass_salt       usuario_pass.password_salt%TYPE;   -- Salt guardado en BBDD
    v_hash_calculado  usuario_pass.password_hash%TYPE;   -- Hash calculado a partir de la contrase�a introducida

    -- Variables para cargar en el contexto
    v_rol             usuario_pass.rol%TYPE;             -- Rol funcional del usuario (ej. USUARIO_ESTANDAR)
    v_cuenta          usuario.cuenta_id%TYPE;            -- ID de la cuenta del usuario
    v_id              usuario.usuario_id%TYPE;           -- ID del usuario

  BEGIN
    BEGIN
      -- Se busca al usuario en USUARIO y se une con su entrada de credenciales en USUARIO_PASS
      -- Si no se encuentra ninguna fila, se lanza una excepci�n
      SELECT up.password_hash, up.password_salt, up.rol,
             u.cuenta_id, u.usuario_id
      INTO v_hash_almacenado, v_pass_salt, v_rol, v_cuenta, v_id
      FROM usuario u
      JOIN usuario_pass up ON u.usuario_id = up.id
      WHERE u.nombreusuario = p_usuario;
    EXCEPTION
      -- Si el usuario no existe o no tiene entrada en USUARIO_PASS
      WHEN NO_DATA_FOUND THEN
        RAISE identificacion_invalida;
    END;

    -- Se calcula el hash de la contrase�a introducida concatenada con el salt
    -- Debe coincidir con el hash guardado en BBDD
    v_hash_calculado := DBMS_CRYPTO.HASH(
      UTL_I18N.STRING_TO_RAW(p_password, 'UTF8') || v_pass_salt,
      DBMS_CRYPTO.HASH_SH512
    );

    -- Si el hash calculado no coincide con el almacenado, se lanza excepci�n
    IF v_hash_almacenado != v_hash_calculado THEN
      RAISE identificacion_invalida;
    END IF;

    -- Si todo es correcto, se inicializan las variables del contexto para esta sesi�n
    DBMS_SESSION.SET_CONTEXT('PLYTIX_VAC_CONTEXT', 'usuario', p_usuario);           -- nombre de usuario
    DBMS_SESSION.SET_CONTEXT('PLYTIX_VAC_CONTEXT', 'rol', v_rol);                   -- rol funcional
    DBMS_SESSION.SET_CONTEXT('PLYTIX_VAC_CONTEXT', 'cuenta', TO_CHAR(v_cuenta));    -- ID de cuenta como cadena
    DBMS_SESSION.SET_CONTEXT('PLYTIX_VAC_CONTEXT', 'id', TO_CHAR(v_id));            -- ID de usuario como cadena

  EXCEPTION
    -- Si hubo un error de identificaci�n, se lanza un mensaje personalizado
    WHEN identificacion_invalida THEN
      RAISE_APPLICATION_ERROR(-20001, 'Usuario o contrase�a incorrectos');

    -- Captura de cualquier otro error inesperado
    WHEN OTHERS THEN
      RAISE;
  END IDENTIFICA;

END PKG_CONTEXT;
/


-- Usuario compartido (DESDE SYSTEM)
CREATE USER PLYTIX_ESTANDAR IDENTIFIED BY estandar123
DEFAULT TABLESPACE TS_PLYTIX TEMPORARY TABLESPACE TEMP QUOTA UNLIMITED ON TS_PLYTIX;
GRANT CREATE SESSION TO PLYTIX_ESTANDAR;
--IMPORTANTE. Damos permiso de ejecución a PLYTIX_ESTANDAR sobre el paquete PKG_CERRADO, pero no le damos permiso para ver la tabla USUARIO_PASSWORD. De esta forma si desconoce la password no puede inicializar la variable del contexto
GRANT EXECUTE ON PKG_CONTEXT TO PLYTIX_ESTANDAR;

-- Insertar un usuario con rol USUARIO_ESTANDAR
DECLARE
  v_id NUMBER := 1; -- debe existir en USUARIO
  v_password VARCHAR2(100) := 'ana123'; -- la contrase�a real
  v_salt RAW(32) := DBMS_CRYPTO.RANDOMBYTES(32);
  v_hash RAW(64);
BEGIN
  v_hash := DBMS_CRYPTO.HASH(
    UTL_I18N.STRING_TO_RAW(v_password, 'UTF8') || v_salt,
    DBMS_CRYPTO.HASH_SH512
  );

  INSERT INTO USUARIO_PASS (id, password_hash, password_salt, rol)
  VALUES (v_id, v_hash, v_salt, 'USUARIO_ESTANDAR');
END;
/

-- Insertar un usuario con rol GESTOR_CUENTAS
DECLARE
  v_id NUMBER := 2;
  v_password VARCHAR2(100) := 'jose456';
  v_salt RAW(32) := DBMS_CRYPTO.RANDOMBYTES(32);
  v_hash RAW(64);
BEGIN
  v_hash := DBMS_CRYPTO.HASH(
    UTL_I18N.STRING_TO_RAW(v_password, 'UTF8') || v_salt,
    DBMS_CRYPTO.HASH_SH512
  );

  INSERT INTO USUARIO_PASS (id, password_hash, password_salt, rol)
  VALUES (v_id, v_hash, v_salt, 'GESTOR_CUENTAS');
END;
/

-- Insertar sus credenciales seguras en USUARIO_PASS
DECLARE
  v_id NUMBER := 90;
  v_password VARCHAR2(100) := 'maria123'; -- Contrase�a real
  v_salt RAW(32) := DBMS_CRYPTO.RANDOMBYTES(32);
  v_hash RAW(64);
BEGIN
  v_hash := DBMS_CRYPTO.HASH(
    UTL_I18N.STRING_TO_RAW(v_password, 'UTF8') || v_salt,
    DBMS_CRYPTO.HASH_SH512
  );

  INSERT INTO USUARIO_PASS (id, password_hash, password_salt, rol)
  VALUES (v_id, v_hash, v_salt, 'PLANIFICADOR_SERVICIOS');
END;
/
SELECT id, rol FROM USUARIO_PASS WHERE id = 90;

-- ============================================
-- ENCRIPTACI�N TDE
-- ============================================
ALTER SYSTEM SET WALLET_ROOT = 'C:\app\alumnos\admin\orcl\wallet' SCOPE=SPFILE;
ALTER SYSTEM SET TDE_CONFIGURATION = 'KEYSTORE_CONFIGURATION=FILE' SCOPE=BOTH;
SHUTDOWN IMMEDIATE;
STARTUP;

ADMINISTER KEY MANAGEMENT CREATE KEYSTORE 'C:\app\alumnos\admin\orcl\wallet\keystore' IDENTIFIED BY mi_contrase�a;
ADMINISTER KEY MANAGEMENT OPEN KEYSTORE IDENTIFIED BY mi_contrase�a;
ADMINISTER KEY MANAGEMENT SET KEY IDENTIFIED BY mi_contrase�a WITH BACKUP;

ALTER TABLE Usuario MODIFY (Telefono ENCRYPT);

-- ============================================
-- FUNCIONES VPD. Vamos a crear vistas seguras tambi�n, pero para evitar riesgos de acceso (un usuario accede a una tabla directamente en lugar de a una vista),
-- Usaremos funciones VPD.
-- ============================================
CREATE OR REPLACE FUNCTION CTX_f_filtrar_por_cuenta(p_schema IN VARCHAR2, p_object IN VARCHAR2) RETURN VARCHAR2 IS
BEGIN
  RETURN 'cuenta_id = ''' || SYS_CONTEXT('PLYTIX_VAC_CONTEXT', 'cuenta') || '''';
END;
/

CREATE OR REPLACE FUNCTION CTX_f_filtrar_por_usuario(p_schema IN VARCHAR2, p_object IN VARCHAR2) RETURN VARCHAR2 IS
BEGIN
  RETURN 'id = ''' || SYS_CONTEXT('PLYTIX_VAC_CONTEXT', 'id') || '''';
END;
/

CREATE OR REPLACE FUNCTION CTX_f_filtrar_plan_por_usuario(p_schema IN VARCHAR2, p_object IN VARCHAR2) RETURN VARCHAR2 IS
BEGIN
  RETURN 'plan_id = (SELECT plan_id FROM cuenta WHERE cuenta_id = ''' || SYS_CONTEXT('PLYTIX_VAC_CONTEXT', 'cuenta') || ''')';
END;
/

BEGIN
  DBMS_RLS.ADD_POLICY('PLYTIX', 'PRODUCTO', 'vpd_producto_cuenta', 'PLYTIX', 'f_filtrar_por_cuenta', 'SELECT, INSERT, UPDATE', TRUE);
  DBMS_RLS.ADD_POLICY('PLYTIX', 'ACTIVO', 'vpd_activo_cuenta', 'PLYTIX', 'f_filtrar_por_cuenta', 'SELECT, INSERT, UPDATE', TRUE);
  DBMS_RLS.ADD_POLICY('PLYTIX', 'USUARIO', 'vpd_usuario_individual', 'PLYTIX', 'f_filtrar_por_usuario', 'SELECT, UPDATE', TRUE);
  DBMS_RLS.ADD_POLICY('PLYTIX', 'PLAN', 'vpd_plan_asociado', 'PLYTIX', 'f_filtrar_plan_por_usuario', 'SELECT', TRUE);
END;
/

-- Funci�n VPD para PROD_CAT
CREATE OR REPLACE FUNCTION CTX_f_filtrar_prod_cat(p_schema IN VARCHAR2, p_object IN VARCHAR2) RETURN VARCHAR2 IS
BEGIN
  RETURN 'cuenta_id = ''' || SYS_CONTEXT('PLYTIX_VAC_CONTEXT', 'cuenta') || '''';
END;
/

-- Funci�n VPD para ACTIVO_CATEGORIA_ACTIVO
CREATE OR REPLACE FUNCTION CTX_f_filtrar_activo_categoria(p_schema IN VARCHAR2, p_object IN VARCHAR2) RETURN VARCHAR2 IS
BEGIN
  RETURN 'cuenta_id = ''' || SYS_CONTEXT('PLYTIX_VAC_CONTEXT', 'cuenta') || '''';
END;
/

BEGIN
  -- A�adir pol�tica para PROD_CAT
  DBMS_RLS.ADD_POLICY(
    object_schema => 'PLYTIX',
    object_name => 'PROD_CAT',
    policy_name => 'vpd_prod_cat_cuenta',
    function_schema => 'PLYTIX',
    policy_function => 'f_filtrar_prod_cat',
    statement_types => 'SELECT, INSERT, UPDATE, DELETE',
    update_check => TRUE
  );

  -- A�adir pol�tica para ACTIVO_CATEGORIA_ACTIVO
  DBMS_RLS.ADD_POLICY(
    object_schema => 'PLYTIX',
    object_name => 'ACTIVO_CATEGORIA_ACTIVO',
    policy_name => 'vpd_activo_cat_cuenta',
    function_schema => 'PLYTIX',
    policy_function => 'f_filtrar_activo_categoria',
    statement_types => 'SELECT, INSERT, UPDATE, DELETE',
    update_check => TRUE
  );
END;
/

-- Conceder ejecuci�n de las funciones VPD a PLYTIX_ESTANDAR
GRANT EXECUTE ON CTX_f_filtrar_prod_cat TO PLYTIX_ESTANDAR;
GRANT EXECUTE ON CTX_f_filtrar_activo_categoria TO PLYTIX_ESTANDAR;
GRANT EXECUTE ON CTX_f_filtrar_por_cuenta TO PLYTIX_ESTANDAR;
GRANT EXECUTE ON CTX_f_filtrar_por_usuario TO PLYTIX_ESTANDAR;
GRANT EXECUTE ON CTX_f_filtrar_plan_por_usuario TO PLYTIX_ESTANDAR;

-- ============================================
-- VISTAS SEGURAS --IMPORTANTE. Como habréis podido observar en el ejemplo anterior se ha establecido una variable llamada CUENTA con la CUENTA_ID del usuario. Esto facilita la creación de las vistas ya que casi todas las tablas no se fijan al usuario, sino a la cuenta del usuario
-- ============================================

-- Vista segura para PROD_CAT (Producto - Categor�a)
CREATE OR REPLACE VIEW CTX_V_PROD_CAT_ESTANDAR AS
SELECT
  pc.PRODUCTO_GTIN,
  pc.CATEGORIA_ID AS PC_CATEGORIA_ID,
  pc.CUENTA_ID AS PC_CUENTA_ID,
  c.CATEGORIA_ID AS C_CATEGORIA_ID,
  c.NOMBRE AS CATEGORIA_NOMBRE,
  c.CUENTA_ID AS C_CUENTA_ID
FROM PROD_CAT pc
JOIN CATEGORIA c
  ON pc.CATEGORIA_ID = c.CATEGORIA_ID
 AND pc.CUENTA_ID = c.CUENTA_ID
WHERE pc.CUENTA_ID = SYS_CONTEXT('PLYTIX_VAC_CONTEXT', 'cuenta')
WITH CHECK OPTION;

-- Vista segura para Activo_Categoria_Activo (Activo - Categoria_Activo)
CREATE OR REPLACE VIEW CTX_V_ACTIVO_CATEGORIA_ESTANDAR AS
SELECT aca.*
FROM ACTIVO_CATEGORIA_ACTIVO aca
JOIN ACTIVO a ON aca.ACTIVO_ID = a.ACTIVO_ID AND aca.CUENTA_ID = a.CUENTA_ID
WHERE aca.CUENTA_ID = SYS_CONTEXT('PLYTIX_VAC_CONTEXT', 'cuenta')
WITH CHECK OPTION;

-- Vista que muestra �nicamente los productos pertenecientes a la cuenta del usuario autenticado
-- Solo los productos de su cuenta est�n disponibles para ver, insertar o modificar
-- Relevante para: USUARIO_ESTANDAR
CREATE OR REPLACE VIEW CTX_V_PRODUCTO_ESTANDAR AS
SELECT * FROM PRODUCTO
WHERE cuenta_id = SYS_CONTEXT('PLYTIX_VAC_CONTEXT', 'cuenta')
WITH CHECK OPTION;

-- Vista que expone solo los datos no sensibles del usuario (sin email ni tel�fono)
-- Dise�ada para el Gestor de Cuentas, que puede ver y administrar cuentas sin acceder a datos personales
-- Relevante para: GESTOR_CUENTAS
CREATE OR REPLACE VIEW CTX_V_USUARIO_PUBLICO AS
SELECT usuario_id, nombrecompleto, nombreusuario, cuenta_id
FROM usuario;

-- Vista p�blica para consultar productos que han sido marcados como accesibles p�blicamente
-- Visible para cualquier usuario, independientemente de su cuenta
-- Relevante para: TODOS
CREATE OR REPLACE VIEW CTX_V_PRODUCTO_PUBLICO AS
SELECT * FROM PRODUCTO WHERE PUBLICO = 'S';

-- Vista que permite acceso completo a la tabla CUENTA solo a los usuarios con rol de gestor
-- El filtro por rol garantiza que nadie m�s pueda usar esta vista
-- Relevante para: GESTOR_CUENTAS
CREATE OR REPLACE VIEW CTX_V_CUENTA_GESTOR AS
SELECT * FROM CUENTA
WHERE SYS_CONTEXT('PLYTIX_VAC_CONTEXT', 'rol') = 'GESTOR_CUENTAS';

-- Vista para que el Planificador de Servicios pueda acceder y modificar planes
-- El acceso est� restringido exclusivamente a ese rol
-- Relevante para: PLANIFICADOR_SERVICIOS
CREATE OR REPLACE VIEW CTX_V_PLANIFICADOR_SERVICIOS AS
SELECT * FROM PLAN
WHERE SYS_CONTEXT('PLYTIX_VAC_CONTEXT', 'rol') = 'PLANIFICADOR_SERVICIOS';

-- Vista que da acceso a los activos de la cuenta del usuario actual
-- Permite consultar y trabajar con activos exclusivamente asociados a su cuenta
-- Relevante para: USUARIO_ESTANDAR
CREATE OR REPLACE VIEW CTX_V_ACTIVO_ESTANDAR AS
SELECT * FROM ACTIVO
WHERE cuenta_id = SYS_CONTEXT('PLYTIX_VAC_CONTEXT', 'cuenta')
WITH CHECK OPTION;

-- Vista para acceder a los atributos definidos por la cuenta del usuario
-- Solo atributos propios pueden ser consultados, insertados o modificados
-- Relevante para: USUARIO_ESTANDAR
CREATE OR REPLACE VIEW CTX_V_ATRIBUTO_ESTANDAR AS
SELECT * FROM ATRIBUTO
WHERE cuenta_id = SYS_CONTEXT('PLYTIX_VAC_CONTEXT', 'cuenta')
WITH CHECK OPTION;

-- Vista que filtra las categor�as por cuenta
-- Garantiza que el usuario no vea ni relacione productos con categor�as de otras cuentas
-- Relevante para: USUARIO_ESTANDAR
CREATE OR REPLACE VIEW CTX_V_CATEGORIA_ESTANDAR AS
SELECT * FROM CATEGORIA
WHERE cuenta_id = SYS_CONTEXT('PLYTIX_VAC_CONTEXT', 'cuenta')
WITH CHECK OPTION;

-- Vista que filtra la tabla RELACIONADO para garantizar que las relaciones solo sean entre productos propios
-- Se une con los productos para verificar la pertenencia a la cuenta
-- Relevante para: USUARIO_ESTANDAR
CREATE OR REPLACE VIEW CTX_V_RELACIONADO_ESTANDAR AS
SELECT r.*
FROM RELACIONADO r
JOIN PRODUCTO p1 ON r.GTIN_1 = p1.GTIN
JOIN PRODUCTO p2 ON r.GTIN_2 = p2.GTIN
WHERE p1.cuenta_id = SYS_CONTEXT('PLYTIX_VAC_CONTEXT', 'cuenta')
  AND p2.cuenta_id = SYS_CONTEXT('PLYTIX_VAC_CONTEXT', 'cuenta');

-- Vista que permite acceder a la relaci�n entre productos y atributos de la misma cuenta
-- Ambos elementos (producto y atributo) deben pertenecer a la cuenta activa
-- Relevante para: USUARIO_ESTANDAR
CREATE OR REPLACE VIEW CTX_V_ATRIBUTO_PRODUCTO_ESTANDAR AS
SELECT ap.*
FROM ATRIBUTO_PRODUCTO ap
JOIN PRODUCTO p ON ap.GTIN = p.GTIN
JOIN ATRIBUTO a ON ap.ATRIBUTO_ID = a.ATRIBUTO_ID
WHERE p.cuenta_id = SYS_CONTEXT('PLYTIX_VAC_CONTEXT', 'cuenta')
  AND a.cuenta_id = SYS_CONTEXT('PLYTIX_VAC_CONTEXT', 'cuenta');

-- Vista para que el planificador pueda gestionar la relaci�n entre categor�as y activos
-- Visible solo si el rol actual es PLANIFICADOR_SERVICIOS
-- Relevante para: PLANIFICADOR_SERVICIOS
CREATE OR REPLACE VIEW CTX_V_CATEGORIA_ACTIVO_PLANIFICADOR AS
SELECT *
FROM CATEGORIA_ACTIVO
WHERE SYS_CONTEXT('PLYTIX_VAC_CONTEXT', 'rol') = 'PLANIFICADOR_SERVICIOS';

-- Vista para que el Planificador gestione productos de todas las cuentas (o de todas, seg�n pol�tica)
-- Pero restringida solo a rol PLANIFICADOR_SERVICIOS
CREATE OR REPLACE VIEW CTX_V_PRODUCTO_PLANIFICADOR AS
SELECT *
FROM PRODUCTO
WHERE SYS_CONTEXT('PLYTIX_VAC_CONTEXT', 'rol') = 'PLANIFICADOR_SERVICIOS';

-- Vista para que el Planificador gestione activos
CREATE OR REPLACE VIEW CTX_V_ACTIVO_PLANIFICADOR AS
SELECT *
FROM ACTIVO
WHERE SYS_CONTEXT('PLYTIX_VAC_CONTEXT', 'rol') = 'PLANIFICADOR_SERVICIOS';

-- Vista para que el Planificador gestione categor�as de productos
CREATE OR REPLACE VIEW CTX_V_CATEGORIA_PLANIFICADOR AS
SELECT *
FROM CATEGORIA
WHERE SYS_CONTEXT('PLYTIX_VAC_CONTEXT', 'rol') = 'PLANIFICADOR_SERVICIOS';


-- ============================================
-- TRIGGERS DE SEGURIDAD Y CONTROL DE CUENTA. Desde PLYTIX
-- ============================================
-- Estos triggers aseguran que todas las operaciones de inserci�n y modificaci�n
-- sobre las tablas cr�ticas respeten las reglas de negocio relativas a la cuenta
-- del usuario autenticado. Se previene que un usuario pueda manipular registros
-- fuera de su �mbito (cuenta) mediante la aplicaci�n autom�tica del contexto de 
-- aplicaci�n PLYTIX_VAC_CONTEXT, que identifica la cuenta activa del usuario.
-- Esto garantiza la integridad y seguridad de los datos, evitando cruces entre cuentas,
-- y reforzando el modelo de multitenancy (m�ltiples clientes con datos aislados).
-- Adem�s, aseguran que las relaciones (producto-categor�a, producto-producto,
-- producto-atributo) solo se creen dentro del mismo contexto de cuenta.
-- Aplicable principalmente a usuarios con rol USUARIO_ESTANDAR.
-- ============================================

-- 1) Producto: asigna autom�ticamente la cuenta al insertar un producto (no se permite manipular manualmente)
CREATE OR REPLACE TRIGGER CTX_TR_PRODUCTOS
BEFORE INSERT ON PRODUCTO
FOR EACH ROW
BEGIN
  :NEW.CUENTA_ID := TO_NUMBER(SYS_CONTEXT('PLYTIX_VAC_CONTEXT', 'cuenta'));
END;
/

-- 2) Producto: valida que la categor�a asignada pertenezca a la misma cuenta del usuario autenticado
CREATE OR REPLACE TRIGGER CTX_TR_VALIDAR_CATEGORIA_PRODUCTO
BEFORE INSERT OR UPDATE ON PROD_CAT
FOR EACH ROW
DECLARE
  v_cuenta_categoria NUMBER;
BEGIN
  SELECT CUENTA_ID INTO v_cuenta_categoria FROM CATEGORIA WHERE CATEGORIA_ID = :NEW.CATEGORIA_ID;
  IF v_cuenta_categoria != TO_NUMBER(SYS_CONTEXT('PLYTIX_VAC_CONTEXT', 'cuenta')) THEN
    RAISE_APPLICATION_ERROR(-20001, 'La categor�a debe pertenecer a la misma cuenta que el usuario.');
  END IF;
END;
/

-- 3) Relacionado: valida que los productos relacionados pertenezcan a la misma cuenta y a la cuenta del usuario autenticado
CREATE OR REPLACE TRIGGER CTX_TR_VALIDAR_RELACION_CUENTA
BEFORE INSERT OR UPDATE ON RELACIONADO
FOR EACH ROW
DECLARE
  v_c1 NUMBER;
  v_c2 NUMBER;
BEGIN
  SELECT CUENTA_ID INTO v_c1 FROM PRODUCTO WHERE GTIN = :NEW.GTIN_1;
  SELECT CUENTA_ID INTO v_c2 FROM PRODUCTO WHERE GTIN = :NEW.GTIN_2;
  IF v_c1 != v_c2 OR v_c1 != TO_NUMBER(SYS_CONTEXT('PLYTIX_VAC_CONTEXT', 'cuenta')) THEN
    RAISE_APPLICATION_ERROR(-20002, 'Los productos relacionados deben pertenecer a la misma cuenta que el usuario.');
  END IF;
END;
/

-- 4) Atributo_Producto: valida que el producto y el atributo pertenezcan a la cuenta del usuario autenticado
CREATE OR REPLACE TRIGGER CTX_TR_VALIDAR_RELACION_ATRIBUTO_PRODUCTO
BEFORE INSERT OR UPDATE ON ATRIBUTO_PRODUCTO
FOR EACH ROW
DECLARE
  v_cp NUMBER;
  v_ca NUMBER;
BEGIN
  SELECT CUENTA_ID INTO v_cp FROM PRODUCTO WHERE GTIN = :NEW.GTIN;
  SELECT CUENTA_ID INTO v_ca FROM ATRIBUTO WHERE ATRIBUTO_ID = :NEW.ATRIBUTO_ID;
  IF v_cp != TO_NUMBER(SYS_CONTEXT('PLYTIX_VAC_CONTEXT', 'cuenta')) OR v_ca != TO_NUMBER(SYS_CONTEXT('PLYTIX_VAC_CONTEXT', 'cuenta')) THEN
    RAISE_APPLICATION_ERROR(-20003, 'El atributo o producto no pertenece a la cuenta del usuario autenticado.');
  END IF;
END;
/

-- 5) PROD_CAT: valida que el producto y la categor�a pertenezcan a la cuenta del usuario autenticado
CREATE OR REPLACE TRIGGER CTX_TR_VALIDAR_PROD_CAT
BEFORE INSERT OR UPDATE ON PROD_CAT
FOR EACH ROW
DECLARE
  v_c_producto NUMBER;
  v_c_categoria NUMBER;
BEGIN
  SELECT CUENTA_ID INTO v_c_producto FROM PRODUCTO WHERE GTIN = :NEW.Producto_GTIN;
  SELECT CUENTA_ID INTO v_c_categoria FROM CATEGORIA WHERE CATEGORIA_ID = :NEW.Categoria_Id;
  IF v_c_producto != TO_NUMBER(SYS_CONTEXT('PLYTIX_VAC_CONTEXT', 'cuenta')) OR v_c_categoria != TO_NUMBER(SYS_CONTEXT('PLYTIX_VAC_CONTEXT', 'cuenta')) THEN
    RAISE_APPLICATION_ERROR(-20004, 'Producto o categor�a no pertenece a la cuenta del usuario autenticado.');
  END IF;
END;
/

-- 6) ACTIVO: asigna autom�ticamente la cuenta al insertar un activo (no se puede manipular manualmente)
CREATE OR REPLACE TRIGGER CTX_TR_ACTIVOS
BEFORE INSERT ON ACTIVO
FOR EACH ROW
BEGIN
  :NEW.CUENTA_ID := TO_NUMBER(SYS_CONTEXT('PLYTIX_VAC_CONTEXT', 'cuenta'));
END;
/

-- 7) ACTIVO_CATEGORIA_ACTIVO: valida que el activo y la categor�a de activo pertenezcan a la misma cuenta que el usuario
CREATE OR REPLACE TRIGGER CTX_TR_VALIDAR_ACTIVO_CATEGORIA_ACTIVO
BEFORE INSERT OR UPDATE ON ACTIVO_CATEGORIA_ACTIVO
FOR EACH ROW
DECLARE
  v_c_activo NUMBER;
  v_c_cat_activo NUMBER;
BEGIN
  SELECT CUENTA_ID INTO v_c_activo FROM ACTIVO WHERE ACTIVO_ID = :NEW.ACTIVO_ID;
  SELECT CUENTA_ID INTO v_c_cat_activo FROM CATEGORIA_ACTIVO WHERE CATEGORIA_ACTIVO_ID = :NEW.CATEGORIA_ACTIVO_ID;
  IF v_c_activo != TO_NUMBER(SYS_CONTEXT('PLYTIX_VAC_CONTEXT', 'cuenta')) OR v_c_cat_activo != TO_NUMBER(SYS_CONTEXT('PLYTIX_VAC_CONTEXT', 'cuenta')) THEN
    RAISE_APPLICATION_ERROR(-20005, 'Activo o categor�a de activo no pertenece a la cuenta del usuario autenticado.');
  END IF;
END;
/

-- 8) PRODUCTO_ACTIVO: valida que el producto y el activo pertenezcan a la cuenta del usuario autenticado
CREATE OR REPLACE TRIGGER CTX_TR_VALIDAR_PRODUCTO_ACTIVO
BEFORE INSERT OR UPDATE ON PRODUCTO_ACTIVO
FOR EACH ROW
DECLARE
  v_c_producto NUMBER;
  v_c_activo NUMBER;
BEGIN
  SELECT CUENTA_ID INTO v_c_producto FROM PRODUCTO WHERE GTIN = :NEW.GTIN;
  SELECT CUENTA_ID INTO v_c_activo FROM ACTIVO WHERE ACTIVO_ID = :NEW.ACTIVO_ID;
  IF v_c_producto != TO_NUMBER(SYS_CONTEXT('PLYTIX_VAC_CONTEXT', 'cuenta')) OR v_c_activo != TO_NUMBER(SYS_CONTEXT('PLYTIX_VAC_CONTEXT', 'cuenta')) THEN
    RAISE_APPLICATION_ERROR(-20006, 'Producto o activo no pertenece a la cuenta del usuario autenticado.');
  END IF;
END;
/

-- ============================================
-- GRANTS SOBRE VISTAS
-- ============================================
GRANT SELECT, INSERT, UPDATE ON CTX_V_PRODUCTO_ESTANDAR TO PLYTIX_ESTANDAR;
GRANT SELECT ON CTX_V_PRODUCTO_PUBLICO TO PLYTIX_ESTANDAR;
GRANT SELECT ON CTX_V_USUARIO_PUBLICO TO PLYTIX_ESTANDAR;
GRANT SELECT, INSERT, UPDATE, DELETE ON CTX_V_CUENTA_GESTOR TO PLYTIX_ESTANDAR;
GRANT SELECT, INSERT, UPDATE, DELETE ON CTX_V_PLANIFICADOR_SERVICIOS TO PLYTIX_ESTANDAR;
GRANT SELECT, INSERT, UPDATE, DELETE ON CTX_V_ACTIVO_ESTANDAR TO PLYTIX_ESTANDAR;
GRANT SELECT, INSERT, UPDATE, DELETE ON CTX_V_ATRIBUTO_ESTANDAR TO PLYTIX_ESTANDAR;
GRANT SELECT, INSERT, UPDATE, DELETE ON CTX_V_CATEGORIA_ESTANDAR TO PLYTIX_ESTANDAR;
GRANT SELECT, INSERT, UPDATE, DELETE ON CTX_V_RELACIONADO_ESTANDAR TO PLYTIX_ESTANDAR;
GRANT SELECT, INSERT, UPDATE, DELETE ON CTX_V_ATRIBUTO_PRODUCTO_ESTANDAR TO PLYTIX_ESTANDAR;
GRANT SELECT, INSERT, UPDATE, DELETE ON CTX_V_CATEGORIA_ACTIVO_PLANIFICADOR TO PLYTIX_ESTANDAR;
GRANT SELECT, INSERT, UPDATE, DELETE ON CTX_V_PRODUCTO_PLANIFICADOR TO PLYTIX_ESTANDAR;
GRANT SELECT, INSERT, UPDATE, DELETE ON CTX_V_ACTIVO_PLANIFICADOR TO PLYTIX_ESTANDAR;
GRANT SELECT, INSERT, UPDATE, DELETE ON CTX_V_CATEGORIA_PLANIFICADOR TO PLYTIX_ESTANDAR;
GRANT SELECT, INSERT, UPDATE, DELETE ON CTX_V_PROD_CAT_ESTANDAR TO PLYTIX_ESTANDAR;
GRANT SELECT, INSERT, UPDATE, DELETE ON CTX_V_ACTIVO_CATEGORIA_ESTANDAR TO PLYTIX_ESTANDAR;

-- ============================================
-- MODIFICACIONES ESTRUCTURALES
-- ============================================
ALTER TABLE PRODUCTO ADD PUBLICO CHAR(1) DEFAULT 'S' CHECK (PUBLICO IN ('S','N'));


--PROBAR
--1. Nos conectamos como PLYTIX_ESTANDAR
--2. Ejecutamos el procedimiento de identificaci�n PARA ESTABLECER EL CONTEXTO.
BEGIN
  PLYTIX.PKG_CONTEXT.IDENTIFICA('maricela83', 'maria123');
END;
--3. Verificar qu� usuario y rol tiene la sesi�n en contexto de aplicaci�n
SELECT
  SYS_CONTEXT('PLYTIX_VAC_CONTEXT', 'usuario') AS usuario,
  SYS_CONTEXT('PLYTIX_VAC_CONTEXT', 'rol') AS rol,
  SYS_CONTEXT('PLYTIX_VAC_CONTEXT', 'cuenta') AS cuenta,
  SYS_CONTEXT('PLYTIX_VAC_CONTEXT', 'id') AS usuario_id
FROM dual;

--Comprobamos que existe un usuario con nombre de usuario maricela83, cuyo id es 90.
SELECT usuario_id, nombreusuario
FROM usuario
WHERE nombreusuario = 'maricela83';

SELECT u.usuario_id, u.nombreusuario, up.id AS pass_id
FROM usuario u
JOIN usuario_pass up ON u.usuario_id = up.id
WHERE u.nombreusuario = 'maricela83';

SELECT * FROM usuario_pass WHERE id = 90;

-- ===================================================
-- CONSULTAS ESPEC�FICAS PARA CADA ROL
-- ===================================================

-- USUARIO_ESTANDAR
-- 1. SELECT: Productos de su cuenta
SELECT * FROM CTX_V_PRODUCTO_ESTANDAR;

-- 2. SELECT: Productos p�blicos (visibles para todos)
SELECT * FROM CTX_V_PRODUCTO_PUBLICO;

-- 3. INSERT: Crear nuevo producto en su cuenta (trigger asigna cuenta autom�ticamente)
INSERT INTO PRODUCTO (GTIN, SKU, NOMBRE, MINIATURA, TEXTOCORTO, CREADO, PUBLICO)
VALUES (1234567890123, 'SKU123', 'Producto Nuevo', 'url_miniatura', 'Descripci�n corta', SYSDATE, 'S');

-- 4. UPDATE: Modificar producto propio
UPDATE PRODUCTO
SET NOMBRE = 'Producto Modificado', PUBLICO = 'N'
WHERE GTIN = 1234567890123 AND CUENTA_ID = SYS_CONTEXT('PLYTIX_VAC_CONTEXT', 'cuenta');

-- 5. DELETE: Eliminar producto propio
DELETE FROM PRODUCTO
WHERE GTIN = 1234567890123 AND CUENTA_ID = SYS_CONTEXT('PLYTIX_VAC_CONTEXT', 'cuenta');

-- 6. SELECT: Activos de su cuenta
SELECT * FROM V_ACTIVO_ESTANDAR;

-- 7. INSERT: Crear nuevo activo
INSERT INTO ACTIVO (ACTIVO_ID, NOMBRE, TAMA�O, TIPO, URL, CUENTA_ID)
VALUES (999, 'Activo Nuevo', 500, 'Archivo', 'url_archivo', SYS_CONTEXT('PLYTIX_VAC_CONTEXT', 'cuenta'));

-- 8. UPDATE: Modificar activo propio
UPDATE ACTIVO
SET NOMBRE = 'Activo Modificado'
WHERE ACTIVO_ID = 999 AND CUENTA_ID = SYS_CONTEXT('PLYTIX_VAC_CONTEXT', 'cuenta');

-- 9. DELETE: Eliminar activo propio
DELETE FROM ACTIVO
WHERE ACTIVO_ID = 999 AND CUENTA_ID = SYS_CONTEXT('PLYTIX_VAC_CONTEXT', 'cuenta');

-- 10. SELECT: Categor�as de su cuenta
SELECT * FROM V_CATEGORIA_ESTANDAR;

-- 11. INSERT: Crear nueva categor�a (debe ser de su cuenta)
INSERT INTO CATEGORIA (CATEGORIA_ID, NOMBRE, CUENTA_ID)
VALUES (10, 'Categor�a Nueva', SYS_CONTEXT('PLYTIX_VAC_CONTEXT', 'cuenta'));

-- 12. UPDATE: Modificar categor�a propia
UPDATE CATEGORIA
SET NOMBRE = 'Categor�a Modificada'
WHERE CATEGORIA_ID = 10 AND CUENTA_ID = SYS_CONTEXT('PLYTIX_VAC_CONTEXT', 'cuenta');

-- 13. DELETE: Eliminar categor�a propia
DELETE FROM CATEGORIA
WHERE CATEGORIA_ID = 10 AND CUENTA_ID = SYS_CONTEXT('PLYTIX_VAC_CONTEXT', 'cuenta');

-- 14. SELECT: Relaciones entre productos de su cuenta
SELECT * FROM V_RELACIONADO_ESTANDAR;

-- 15. INSERT: Crear relaci�n entre productos de su cuenta
INSERT INTO RELACIONADO (NOMBRE, SENTIDO, GTIN_1, GTIN_2, CUENTA_ID)
VALUES ('Relacionado', 'directo', 1234567890123, 9876543210987, SYS_CONTEXT('PLYTIX_VAC_CONTEXT', 'cuenta'));

-- 16. UPDATE: Modificar relaci�n propia
UPDATE RELACIONADO
SET NOMBRE = 'Relacionado Modificado'
WHERE GTIN_1 = 1234567890123 AND GTIN_2 = 9876543210987 AND CUENTA_ID = SYS_CONTEXT('PLYTIX_VAC_CONTEXT', 'cuenta');

-- 17. DELETE: Eliminar relaci�n propia
DELETE FROM RELACIONADO
WHERE GTIN_1 = 1234567890123 AND GTIN_2 = 9876543210987 AND CUENTA_ID = SYS_CONTEXT('PLYTIX_VAC_CONTEXT', 'cuenta');

-- 18. SELECT: Relaci�n entre atributos y productos de su cuenta
SELECT * FROM V_ATRIBUTO_PRODUCTO_ESTANDAR;

-- 19. INSERT: Asociar atributo a producto propio
INSERT INTO ATRIBUTO_PRODUCTO (VALOR, GTIN, ATRIBUTO_ID, CUENTA_ID)
VALUES ('Valor Atributo', 1234567890123, 1, SYS_CONTEXT('PLYTIX_VAC_CONTEXT', 'cuenta'));

-- 20. UPDATE: Modificar relaci�n atributo-producto
UPDATE ATRIBUTO_PRODUCTO
SET VALOR = 'Valor Modificado'
WHERE GTIN = 1234567890123 AND ATRIBUTO_ID = 1 AND CUENTA_ID = SYS_CONTEXT('PLYTIX_VAC_CONTEXT', 'cuenta');

-- 21. DELETE: Eliminar relaci�n atributo-producto
DELETE FROM ATRIBUTO_PRODUCTO
WHERE GTIN = 1234567890123 AND ATRIBUTO_ID = 1 AND CUENTA_ID = SYS_CONTEXT('PLYTIX_VAC_CONTEXT', 'cuenta');

-- 22. SELECT: Informaci�n p�blica de usuarios (sin datos sensibles)
SELECT * FROM V_USUARIO_PUBLICO;

-- 23. SELECT: Plan asociado al usuario (solo lectura)
SELECT * FROM V_PLANIFICADOR_SERVICIOS
WHERE SYS_CONTEXT('PLYTIX_VAC_CONTEXT', 'rol') = 'USUARIO_ESTANDAR';

-- GESTOR_CUENTAS
-- 1. SELECT: Consultar todas las cuentas disponibles para administrar
-- Deber�a devolver todas las cuentas existentes
SELECT * FROM V_CUENTA_GESTOR;

-- 2. INSERT: Crear una nueva cuenta
-- Deber�a insertar una cuenta con datos v�lidos
INSERT INTO CUENTA (CUENTA_ID, NOMBRE, DIRECCIONFISCAL, NIF, FECHAALTA, PLAN_ID, USUARIO_PRINCIPAL_ID)
VALUES (100, 'Cuenta Nueva', 'Calle Falsa 123', 'NIF123456', SYSDATE, 1, NULL);

-- 3. UPDATE: Modificar datos de una cuenta existente
-- Deber�a actualizar solo las columnas permitidas (Nombre, Direcci�nFiscal, NIF)
UPDATE CUENTA
SET NOMBRE = 'Cuenta Modificada', DIRECCIONFISCAL = 'Av. Siempre Viva 742', NIF = 'NIF654321'
WHERE CUENTA_ID = 100;

-- 4. DELETE: Eliminar una cuenta
-- Deber�a eliminar la cuenta y afectar en cascada (usuarios, productos, etc.) si est�n ligados
DELETE FROM CUENTA WHERE CUENTA_ID = 100;

-- 5. SELECT: Consultar usuarios p�blicos (sin email ni tel�fono)
-- Deber�a devolver usuarios sin datos sensibles (para visualizaci�n, no modificaci�n)
SELECT * FROM V_USUARIO_PUBLICO;

-- 6. Intento de SELECT para ver email o tel�fono (debe dar error o no devolver datos)
-- Ejemplo de consulta que deber�a fallar o no devolver datos para proteger la privacidad
SELECT USUARIO_ID, NOMBRECOMPLETO, EMAIL, TELEFONO FROM USUARIO;
-- Esto deber�a fallar o devolver NULLs para email y tel�fono, ya que el gestor no tiene permiso

-- 7. Intento de INSERT o UPDATE sobre tabla USUARIO (debe fallar o no estar permitido)
-- Ejemplo: modificar datos sensibles del usuario deber�a estar prohibido
UPDATE USUARIO SET EMAIL = 'nuevo_email@example.com' WHERE USUARIO_ID = 1;
-- Se espera error de permisos o restricci�n VPD

-- 8. Consultar planes asociados a cuentas (solo lectura)
-- El gestor puede consultar planes asociados, pero no modificarlos
SELECT * FROM PLAN WHERE PLAN_ID IN (SELECT PLAN_ID FROM CUENTA);

-- 9. Intento de modificar planes (deber�a fallar)
UPDATE PLAN SET PRECIOANUAL = 999 WHERE PLAN_ID = 1;
-- No deber�a permitirse

-- 10. Consultar atributos asociados a usuarios o cuentas permitidas
-- Dependiendo de requisitos, puede consultar atributos que no son sensibles
SELECT * FROM ATRIBUTO WHERE CUENTA_ID IN (SELECT CUENTA_ID FROM CUENTA);

--PLANIFICADOR_SERVICIOS
-- 1. SELECT: Consultar todos los planes
-- Deber�a devolver todos los planes disponibles para gesti�n
SELECT * FROM CTX_V_PLANIFICADOR_SERVICIOS;

-- 2. INSERT: Crear un nuevo plan
-- Deber�a insertar un plan v�lido con todos los campos requeridos
INSERT INTO PLAN (PLAN_ID, NOMBRE, PRODUCTOS, ACTIVOS, ALMACENAMIENTO, CATEGORIASPRODUCTO, CATEGORIASACTIVOS, RELACIONES, PRECIOANUAL)
VALUES (10, 'Plan Premium', 100, 50, '100GB', 10, 5, 20, 1200);

-- 3. UPDATE: Modificar un plan existente
-- Deber�a actualizar los campos que definen el plan sin restricciones adicionales
UPDATE PLAN
SET NOMBRE = 'Plan Premium Plus', PRECIOANUAL = 1500
WHERE PLAN_ID = 10;

-- 4. DELETE: Eliminar un plan
-- Deber�a eliminar el plan seleccionado sin afectar cuentas directamente
DELETE FROM PLAN WHERE PLAN_ID = 10;

-- 5. SELECT: Consultar productos asociados a planes (para gesti�n)
-- Deber�a devolver solo los productos relacionados con planes administrados
SELECT p.*
FROM PRODUCTO p
JOIN CUENTA c ON p.CUENTA_ID = c.CUENTA_ID
JOIN PLAN pl ON c.PLAN_ID = pl.PLAN_ID
WHERE pl.PLAN_ID = SYS_CONTEXT('PLYTIX_VAC_CONTEXT', 'plan');

-- 6. SELECT: Consultar activos asociados a planes
-- Deber�a devolver activos asociados a las cuentas con el plan que gestiona
SELECT a.*
FROM ACTIVO a
JOIN CUENTA c ON a.CUENTA_ID = c.CUENTA_ID
WHERE c.PLAN_ID = SYS_CONTEXT('PLYTIX_VAC_CONTEXT', 'plan');

-- 7. SELECT: Consultar categor�as de productos y activos asociados a planes
-- Deber�a devolver solo categor�as relacionadas con las cuentas que tienen el plan
SELECT cat.*
FROM CATEGORIA cat
JOIN CUENTA c ON cat.CUENTA_ID = c.CUENTA_ID
WHERE c.PLAN_ID = SYS_CONTEXT('PLYTIX_VAC_CONTEXT', 'plan');

SELECT cact.*
FROM CATEGORIA_ACTIVO cact
JOIN CUENTA c ON cact.CUENTA_ID = c.CUENTA_ID
WHERE c.PLAN_ID = SYS_CONTEXT('PLYTIX_VAC_CONTEXT', 'plan');

-- 8. INSERT, UPDATE, DELETE: Gesti�n sobre productos, activos, categor�as
-- Deber�a permitir insertar, modificar o eliminar solo elementos vinculados a las cuentas bajo el plan gestionado

-- Ejemplo: Insertar un producto (deber� asignar CUENTA_ID autom�ticamente por contexto)
INSERT INTO PRODUCTO (GTIN, SKU, NOMBRE, MINIATURA, TEXTOCORTO, CREADO, CUENTA_ID, PUBLICO)
VALUES (123456, 'SKU123', 'Producto Plan', NULL, NULL, SYSDATE, SYS_CONTEXT('PLYTIX_VAC_CONTEXT', 'cuenta'), 'S');

-- 9. Intento de acceso a datos de usuarios o cuentas (deber�a ser restringido)
SELECT * FROM USUARIO;
-- No deber�a poder acceder ni modificar datos sensibles de usuarios ni cuentas directamente

-- 10. Consultar planes asociados a la cuenta de usuario (solo para ver su propio plan)
SELECT * FROM PLAN WHERE PLAN_ID = SYS_CONTEXT('PLYTIX_VAC_CONTEXT', 'plan');

-- ============================================
-- ADMINISTRADOR DEL SISTEMA: USUARIO + ROL COMPLETO
-- ============================================

-- Crear el rol con todos los privilegios necesarios
CREATE ROLE ROL_ADMINISTRADOR;

-- Permisos de sesi�n y administraci�n de usuarios/roles
GRANT CREATE SESSION TO ROL_ADMINISTRADOR;
GRANT CREATE USER, ALTER USER, DROP USER TO ROL_ADMINISTRADOR;
GRANT CREATE ROLE, DROP ROLE, GRANT ANY ROLE TO ROL_ADMINISTRADOR;
GRANT GRANT ANY PRIVILEGE TO ROL_ADMINISTRADOR;

-- Permisos sobre objetos (tablas, �ndices, secuencias, vistas, procedimientos)
GRANT CREATE ANY TABLE, ALTER ANY TABLE, DROP ANY TABLE TO ROL_ADMINISTRADOR;
GRANT SELECT ANY TABLE, INSERT ANY TABLE, UPDATE ANY TABLE, DELETE ANY TABLE TO ROL_ADMINISTRADOR;
GRANT CREATE ANY INDEX, DROP ANY INDEX TO ROL_ADMINISTRADOR;
GRANT CREATE ANY SEQUENCE TO ROL_ADMINISTRADOR;
GRANT CREATE ANY VIEW TO ROL_ADMINISTRADOR;
GRANT CREATE ANY PROCEDURE, EXECUTE ANY PROCEDURE TO ROL_ADMINISTRADOR;

-- Permisos especiales: seguridad, auditor�a, VPD, TDE
GRANT EXECUTE ON DBMS_RLS TO ROL_ADMINISTRADOR;
GRANT AUDIT SYSTEM, AUDIT ANY TO ROL_ADMINISTRADOR;
GRANT SELECT ON SYS.DBA_AUDIT_TRAIL TO ROL_ADMINISTRADOR;
GRANT ADMINISTER KEY MANAGEMENT TO ROL_ADMINISTRADOR;

-- Directorios y vistas del sistema
GRANT CREATE ANY DIRECTORY TO ROL_ADMINISTRADOR;
GRANT READ, WRITE ON DIRECTORY directorio_ext TO ROL_ADMINISTRADOR;
GRANT SELECT ON DBA_USERS, DBA_TABLES, DBA_TAB_PRIVS, DBA_ROLES TO ROL_ADMINISTRADOR;

-- ============================================
-- CREACI�N DE USUARIOS ADMINISTRADORES EJEMPLO
-- ============================================

-- Admin 1: Paco
CREATE USER ADMIN_PACO IDENTIFIED BY paco123
DEFAULT TABLESPACE TS_PLYTIX TEMPORARY TABLESPACE TEMP
QUOTA UNLIMITED ON TS_PLYTIX;
GRANT ROL_ADMINISTRADOR TO ADMIN_PACO;

-- Admin 2: Luc�a
CREATE USER ADMIN_LUCIA IDENTIFIED BY lucia123
DEFAULT TABLESPACE TS_PLYTIX TEMPORARY TABLESPACE TEMP
QUOTA UNLIMITED ON TS_PLYTIX;
GRANT ROL_ADMINISTRADOR TO ADMIN_LUCIA;

-- ============================================
-- NOTAS IMPORTANTES
-- ============================================
-- Estos usuarios trabajan directamente como administradores Oracle
-- NO pasan por el contexto de aplicaci�n ni por las vistas seguras
-- Tienen acceso directo a todas las tablas, procedimientos y configuraci�n del sistema
-- Son los responsables de TDE, VPD, creaci�n y mantenimiento de cuentas y objetos
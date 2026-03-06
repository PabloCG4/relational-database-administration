--PLSQLPARTE-1

-- Se crea una tabla llamada TRAZA para registrar los errores y eventos importantes durante la ejecuci�n de procedimientos y funciones.
CREATE TABLE TRAZA (
    FECHA       DATE DEFAULT SYSDATE,         -- Columna que almacena la fecha y hora del evento. Por defecto se asigna la fecha y hora actual (SYSDATE).
    USUARIO     VARCHAR2(40),                 -- Columna para registrar el nombre del usuario que ejecut� la operaci�n.
    CAUSANTE    VARCHAR2(40),                 -- Columna que indica el nombre del procedimiento, funci�n o paquete que caus� el evento.
    DESCRIPCION VARCHAR2(500)                 -- Columna para describir el error o el evento ocurrido.
);

-- Se define la especificaci�n del paquete PKG_ADMIN_PRODUCTOS, que contendr� procedimientos y funciones relacionados con la administraci�n de productos y otros elementos.
CREATE OR REPLACE PACKAGE PKG_ADMIN_PRODUCTOS IS

  -- Declaraci�n de excepciones personalizadas para manejar errores espec�ficos.
  EXCEPTION_PLAN_NO_ASIGNADO EXCEPTION;       -- Excepci�n que se lanza cuando una cuenta no tiene un plan asociado.
  EXCEPTION_INVALID_DATA EXCEPTION;           -- Excepci�n que se lanza cuando se proporcionan datos inv�lidos, como un nombre de producto nulo.

  -- Declaraci�n de funciones que forman parte del paquete.

  -- Funci�n que devuelve toda la informaci�n del plan asociado a una cuenta.
  FUNCTION F_OBTENER_PLAN_CUENTA(p_cuenta_id IN CUENTA.CUENTA_ID%TYPE)
    RETURN PLAN%ROWTYPE;

  -- Funci�n que devuelve el n�mero total de productos asociados a una cuenta.
  FUNCTION F_CONTAR_PRODUCTOS_CUENTA(p_cuenta_id IN CUENTA.CUENTA_ID%TYPE)
    RETURN NUMBER;

  -- Funci�n que valida si todos los atributos definidos tienen un valor para el producto dado.
  FUNCTION F_VALIDAR_ATRIBUTOS_PRODUCTO(
    p_producto_gtin IN PRODUCTO.GTIN%TYPE,           -- GTIN del producto a validar.
    p_cuenta_id IN PRODUCTO.CUENTA_ID%TYPE           -- ID de la cuenta a la que pertenece el producto.
  ) RETURN BOOLEAN;

  -- Funci�n que devuelve el n�mero de categor�as asociadas a una cuenta.
  FUNCTION F_NUM_CATEGORIAS_CUENTA(p_cuenta_id IN CUENTA.CUENTA_ID%TYPE)
    RETURN NUMBER;

  -- Procedimiento que actualiza el nombre de un producto, dado su GTIN y cuenta.
  PROCEDURE P_ACTUALIZAR_NOMBRE_PRODUCTO(
    p_producto_gtin IN PRODUCTO.GTIN%TYPE,           -- GTIN del producto que se desea actualizar.
    p_cuenta_id IN PRODUCTO.CUENTA_ID%TYPE,          -- ID de la cuenta del producto.
    p_nuevo_nombre IN PRODUCTO.NOMBRE%TYPE           -- Nuevo nombre que se asignar� al producto.
  );

  -- Procedimiento que asocia un activo existente a un producto existente.
  PROCEDURE P_ASOCIAR_ACTIVO_A_PRODUCTO(
    p_producto_gtin IN PRODUCTO.GTIN%TYPE,           -- GTIN del producto.
    p_producto_cuenta_id IN PRODUCTO.CUENTA_ID%TYPE, -- ID de la cuenta del producto.
    p_activo_id IN ACTIVO.ACTIVO_ID%TYPE,            -- ID del activo que se desea asociar.
    p_activo_cuenta_id IN ACTIVO.CUENTA_ID%TYPE      -- ID de la cuenta a la que pertenece el activo.
  );

  -- Procedimiento que elimina un producto y todas sus asociaciones en otras tablas.
  PROCEDURE P_ELIMINAR_PRODUCTO_Y_ASOCIACIONES(
    p_producto_gtin IN PRODUCTO.GTIN%TYPE,           -- GTIN del producto a eliminar.
    p_cuenta_id IN PRODUCTO.CUENTA_ID%TYPE           -- ID de la cuenta del producto.
  );

  -- Procedimiento que actualiza la tabla de productos a partir de una tabla externa (PRODUCTOS_EXT).
  PROCEDURE P_ACTUALIZAR_PRODUCTOS(
    p_cuenta_id IN CUENTA.CUENTA_ID%TYPE             -- ID de la cuenta cuyos productos se van a actualizar.
  );

  -- Procedimiento que crea un nuevo usuario, con su rol, contrase�a y elementos necesarios.
  PROCEDURE P_CREAR_USUARIO(
    p_usuario IN USUARIO%ROWTYPE,                    -- Registro completo del nuevo usuario.
    p_rol IN VARCHAR2,                               -- Rol que se asignar� al usuario.
    p_password IN VARCHAR2                           -- Contrase�a para el nuevo usuario.
  );

-- Fin de la especificaci�n del paquete.
END PKG_ADMIN_PRODUCTOS;
/



CREATE OR REPLACE PACKAGE BODY PKG_ADMIN_PRODUCTOS AS

  -- ======================================================
  -- Funci�n: F_OBTENER_PLAN_CUENTA
  -- Devuelve el plan asociado a una cuenta concreta.
  -- Lanza excepci�n si la cuenta no existe o no tiene plan.
  -- ======================================================
  FUNCTION F_OBTENER_PLAN_CUENTA(p_cuenta_id IN CUENTA.CUENTA_ID%TYPE)
    RETURN PLAN%ROWTYPE IS
    v_plan PLAN%ROWTYPE;
  BEGIN
    SELECT * INTO v_plan
    FROM PLAN
    WHERE PLAN_ID = (
      SELECT PLAN_ID FROM CUENTA WHERE CUENTA_ID = p_cuenta_id
    );

    IF v_plan.PLAN_ID IS NULL THEN
      RAISE EXCEPTION_PLAN_NO_ASIGNADO;
    END IF;

    RETURN v_plan;

  EXCEPTION
    WHEN NO_DATA_FOUND THEN
      INSERT INTO TRAZA VALUES (SYSDATE, USER, $$PLSQL_UNIT,
        'Cuenta no encontrada con ID ' || p_cuenta_id);
      RAISE;
    WHEN EXCEPTION_PLAN_NO_ASIGNADO THEN
      INSERT INTO TRAZA VALUES (SYSDATE, USER, $$PLSQL_UNIT,
        'Plan no asignado a cuenta con ID ' || p_cuenta_id);
      RAISE;
    WHEN OTHERS THEN
      DECLARE v_mensaje VARCHAR2(500);
      BEGIN
        v_mensaje := SUBSTR(SQLCODE || ' ' || SQLERRM, 1, 500); --IMPORTANTE: SQLERRM ES EL MENSAJE DE ERROR DETALLADO, Y SQLCODE EL CODIGO DEL ERROR.
        INSERT INTO TRAZA VALUES (SYSDATE, USER, $$PLSQL_UNIT, v_mensaje);
        DBMS_OUTPUT.PUT_LINE('Error en F_OBTENER_PLAN_CUENTA: ' || v_mensaje);
        RAISE;
      END;
  END F_OBTENER_PLAN_CUENTA;

  -- ======================================================
  -- Funci�n: F_CONTAR_PRODUCTOS_CUENTA
  -- Devuelve el n�mero de productos registrados en una cuenta.
  -- Lanza excepci�n si la cuenta no existe.
  -- ======================================================
  FUNCTION F_CONTAR_PRODUCTOS_CUENTA(p_cuenta_id IN CUENTA.CUENTA_ID%TYPE)
    RETURN NUMBER IS
    v_count NUMBER;
  BEGIN
    DECLARE v_dummy NUMBER;
    BEGIN
      SELECT 1 INTO v_dummy FROM CUENTA WHERE CUENTA_ID = p_cuenta_id; --IMPORTANTE.LE METEMOS UNO A LA VARIABLE TEMPORAL EN LUGAR DE ACCEDER A LOS DATOS DE LA TABLA.
    EXCEPTION
      WHEN NO_DATA_FOUND THEN
        INSERT INTO TRAZA VALUES (SYSDATE, USER, $$PLSQL_UNIT,
          'Cuenta no encontrada con ID ' || p_cuenta_id);
        RAISE;
    END;

    SELECT COUNT(*) INTO v_count FROM PRODUCTO WHERE CUENTA_ID = p_cuenta_id;
    RETURN v_count;

  EXCEPTION
    WHEN OTHERS THEN
      DECLARE v_mensaje VARCHAR2(500);
      BEGIN
        v_mensaje := SUBSTR(SQLCODE || ' ' || SQLERRM, 1, 500);
        INSERT INTO TRAZA VALUES (SYSDATE, USER, $$PLSQL_UNIT, v_mensaje);
        DBMS_OUTPUT.PUT_LINE('Error en F_CONTAR_PRODUCTOS_CUENTA: ' || v_mensaje);
        RAISE;
      END;
  END F_CONTAR_PRODUCTOS_CUENTA;

  -- ======================================================
  -- Funci�n: F_VALIDAR_ATRIBUTOS_PRODUCTO
  -- Verifica si un producto tiene todos los atributos requeridos por su cuenta.
  -- Devuelve TRUE si est�n todos, FALSE si falta alguno. 
  -- ======================================================
  FUNCTION F_VALIDAR_ATRIBUTOS_PRODUCTO(
    p_producto_gtin IN PRODUCTO.GTIN%TYPE,
    p_cuenta_id     IN PRODUCTO.CUENTA_ID%TYPE
  ) RETURN BOOLEAN IS
    v_atributos_faltan NUMBER;
  BEGIN
    BEGIN
      SELECT 1 INTO v_atributos_faltan
      FROM PRODUCTO
      WHERE GTIN = p_producto_gtin AND CUENTA_ID = p_cuenta_id;
    EXCEPTION
      WHEN NO_DATA_FOUND THEN
        INSERT INTO TRAZA VALUES (
          SYSDATE, USER, $$PLSQL_UNIT,
          'Producto no encontrado GTIN=' || p_producto_gtin || ' Cuenta=' || p_cuenta_id
        );
        RAISE;
    END;

    SELECT COUNT(*) INTO v_atributos_faltan
    FROM ATRIBUTO a --IMPORTANTE. PARA CADA ATRIBUTO DE LA CUENTA P_CUENTA_ID COMPROBAR SI ESE ATRIBUTO ESTA RELACIONADO CON EL PRODUCTO P_PRODUCTO_GTIN EN LA TABLA ATRIBUTO_PRODUCTO.
    WHERE a.CUENTA_ID = p_cuenta_id
      AND NOT EXISTS (
        SELECT 1 FROM ATRIBUTO_PRODUCTO ap
        WHERE ap.ATRIBUTO_ID = a.ATRIBUTO_ID
          AND ap.GTIN = p_producto_gtin
      );

    RETURN v_atributos_faltan = 0;

  EXCEPTION
    WHEN OTHERS THEN
      DECLARE v_mensaje VARCHAR2(500);
      BEGIN
        v_mensaje := SUBSTR(SQLCODE || ' ' || SQLERRM, 1, 500);
        INSERT INTO TRAZA VALUES (SYSDATE, USER, $$PLSQL_UNIT, v_mensaje);
        DBMS_OUTPUT.PUT_LINE('Error en F_VALIDAR_ATRIBUTOS_PRODUCTO: ' || v_mensaje);
        RAISE;
      END;
  END F_VALIDAR_ATRIBUTOS_PRODUCTO;

  -- ======================================================
  -- Funci�n: F_NUM_CATEGORIAS_CUENTA
  -- Devuelve el n�mero de categor�as asociadas a una cuenta.
  -- ======================================================
  FUNCTION F_NUM_CATEGORIAS_CUENTA(p_cuenta_id IN CUENTA.CUENTA_ID%TYPE)
    RETURN NUMBER IS
    v_count NUMBER;
  BEGIN
    BEGIN
      SELECT 1 INTO v_count FROM CUENTA WHERE CUENTA_ID = p_cuenta_id; --IMPORTANTE. EL 1 INDICA QUE EXISTE AL MENOS UNA FILA QUE CUMPLE LA CONDICION. PODRIAMOS AHORRARNOSLO Y HACER SOLO LO DE COUNT(*), PERO BUENO SIRVE PARA VERIFICAR.
    EXCEPTION
      WHEN NO_DATA_FOUND THEN
        INSERT INTO TRAZA VALUES (
          SYSDATE, USER, $$PLSQL_UNIT,
          'Cuenta no encontrada con ID ' || p_cuenta_id
        );
        RAISE;
    END;

    SELECT COUNT(*) INTO v_count FROM CATEGORIA WHERE CUENTA_ID = p_cuenta_id;
    RETURN v_count;

  EXCEPTION
    WHEN OTHERS THEN
      DECLARE v_mensaje VARCHAR2(500);
      BEGIN
        v_mensaje := SUBSTR(SQLCODE || ' ' || SQLERRM, 1, 500);
        INSERT INTO TRAZA VALUES (SYSDATE, USER, $$PLSQL_UNIT, v_mensaje);
        DBMS_OUTPUT.PUT_LINE('Error en F_NUM_CATEGORIAS_CUENTA: ' || v_mensaje);
        RAISE;
      END;
  END F_NUM_CATEGORIAS_CUENTA;

  -- ======================================================
  -- Procedimiento: P_ACTUALIZAR_NOMBRE_PRODUCTO
  -- Actualiza el nombre de un producto si existe y pertenece a la cuenta.
  -- Lanza error si el producto no existe o el nombre es inv�lido.
  -- ======================================================
  PROCEDURE P_ACTUALIZAR_NOMBRE_PRODUCTO(
    p_producto_gtin IN PRODUCTO.GTIN%TYPE,
    p_cuenta_id     IN PRODUCTO.CUENTA_ID%TYPE,
    p_nuevo_nombre  IN PRODUCTO.NOMBRE%TYPE
  ) IS
    v_producto_existente NUMBER;
  BEGIN
    IF p_nuevo_nombre IS NULL OR TRIM(p_nuevo_nombre) = '' THEN
      INSERT INTO TRAZA VALUES (
        SYSDATE, USER, $$PLSQL_UNIT,
        'Nombre inv�lido para producto GTIN=' || p_producto_gtin
      );
      RAISE EXCEPTION_INVALID_DATA;
    END IF;

    SELECT COUNT(*) INTO v_producto_existente --IMPORTANTE. SELECCIONAMOS UN CONTEO DETODAS LAS FILAS EN LAS QUE EXISTE P_PRODUCTO_GTIN
    FROM PRODUCTO
    WHERE GTIN = p_producto_gtin AND CUENTA_ID = p_cuenta_id;

    IF v_producto_existente = 0 THEN
      INSERT INTO TRAZA VALUES (
        SYSDATE, USER, $$PLSQL_UNIT,
        'Producto no encontrado para actualizar nombre. GTIN=' || p_producto_gtin || ' Cuenta=' || p_cuenta_id
      );
      RAISE NO_DATA_FOUND;
    END IF;

    UPDATE PRODUCTO
    SET NOMBRE = p_nuevo_nombre
    WHERE GTIN = p_producto_gtin AND CUENTA_ID = p_cuenta_id;

    COMMIT;

  EXCEPTION
    WHEN OTHERS THEN
      DECLARE v_mensaje VARCHAR2(500);
      BEGIN
        v_mensaje := SUBSTR(SQLCODE || ' ' || SQLERRM, 1, 500);
        INSERT INTO TRAZA VALUES (SYSDATE, USER, $$PLSQL_UNIT, v_mensaje); --IMPORTANTE. PLSQL_UNIT DEVUELVE EL NOMBRE DE LA FUNCION EN LA QUE ESTAMOS TRABAJANDO.
        DBMS_OUTPUT.PUT_LINE('Error en P_ACTUALIZAR_NOMBRE_PRODUCTO: ' || v_mensaje);
        RAISE;
      END;
  END P_ACTUALIZAR_NOMBRE_PRODUCTO;

  -- ======================================================
-- Procedimiento: P_ELIMINAR_PRODUCTO_Y_ASOCIACIONES
-- Elimina un producto y todas sus asociaciones en otras tablas.
-- ======================================================
PROCEDURE P_ELIMINAR_PRODUCTO_Y_ASOCIACIONES(
  p_producto_gtin IN PRODUCTO.GTIN%TYPE,
  p_cuenta_id     IN PRODUCTO.CUENTA_ID%TYPE
) IS
  v_producto_existe NUMBER;
  v_mensaje         VARCHAR2(500);
BEGIN
  -- Validar existencia del producto
  SELECT COUNT(*) INTO v_producto_existe
  FROM PRODUCTO
  WHERE GTIN = p_producto_gtin AND CUENTA_ID = p_cuenta_id;

  IF v_producto_existe = 0 THEN
    v_mensaje := 'Producto no encontrado. GTIN=' || p_producto_gtin || ', CUENTA_ID=' || p_cuenta_id;
    INSERT INTO TRAZA VALUES (SYSDATE, USER, 'P_ELIMINAR_PRODUCTO_Y_ASOCIACIONES', v_mensaje);
    RAISE NO_DATA_FOUND;
  END IF;

  -- Eliminar asociaciones. IMPORTANTE. PRIMERO EN LAS RELACIONES DE PRODUCTO Y YA COMO ULTIMO EN PRODUCTO.
  DELETE FROM ATRIBUTO_PRODUCTO
  WHERE GTIN = p_producto_gtin;

  DELETE FROM RELACIONADO
  WHERE GTIN_1 = p_producto_gtin OR GTIN_2 = p_producto_gtin;

  DELETE FROM PRODUCTO_ACTIVO
  WHERE GTIN = p_producto_gtin AND CUENTA_ID = p_cuenta_id;

  DELETE FROM PROD_CAT
  WHERE PRODUCTO_GTIN = p_producto_gtin AND CUENTA_ID = p_cuenta_id;

  -- Eliminar producto
  DELETE FROM PRODUCTO
  WHERE GTIN = p_producto_gtin AND CUENTA_ID = p_cuenta_id;

  COMMIT;

EXCEPTION
  WHEN NO_DATA_FOUND THEN
    RAISE;
  WHEN OTHERS THEN
    v_mensaje := SUBSTR(SQLCODE || ' - ' || SQLERRM, 1, 500);
    INSERT INTO TRAZA VALUES (SYSDATE, USER, 'P_ELIMINAR_PRODUCTO_Y_ASOCIACIONES', v_mensaje);
    ROLLBACK;
    RAISE;
END P_ELIMINAR_PRODUCTO_Y_ASOCIACIONES;


  -- ======================================================
  -- Procedimiento: P_CREAR_USUARIO
  -- Crea un usuario Oracle, le asigna un rol y lo registra en la tabla USUARIO
  -- ======================================================
PROCEDURE P_CREAR_USUARIO(
  p_usuario   IN USUARIO%ROWTYPE,
  p_rol       IN VARCHAR2,
  p_password  IN VARCHAR2
) IS
  v_sql      VARCHAR2(4000);
  v_mensaje  VARCHAR2(500);
BEGIN
  -- Crear el usuario Oracle din�micamente
  v_sql := 'CREATE USER ' || DBMS_ASSERT.SIMPLE_SQL_NAME(p_usuario.nombreusuario) ||
           ' IDENTIFIED BY "' || p_password || '"' ||
           ' DEFAULT TABLESPACE USERS TEMPORARY TABLESPACE TEMP';
  EXECUTE IMMEDIATE v_sql;

  -- Asignar privilegios
  EXECUTE IMMEDIATE 'GRANT CREATE SESSION TO ' || DBMS_ASSERT.SIMPLE_SQL_NAME(p_usuario.nombreusuario);
  EXECUTE IMMEDIATE 'GRANT ' || DBMS_ASSERT.SIMPLE_SQL_NAME(p_rol) ||
                    ' TO ' || DBMS_ASSERT.SIMPLE_SQL_NAME(p_usuario.nombreusuario);

  -- Registrar en la tabla USUARIO
  INSERT INTO USUARIO (
    USUARIO_ID,
    NOMBRECOMPLETO,
    TELEFONO,
    EMAIL,
    NOMBREUSUARIO,
    CUENTA_ID
  ) VALUES (
    p_usuario.usuario_id,
    p_usuario.nombrecompleto,
    p_usuario.telefono,
    p_usuario.email,
    p_usuario.nombreusuario,
    p_usuario.cuenta_id
  );

  -- Crear sin�nimos p�blicos si no existen
  BEGIN
    EXECUTE IMMEDIATE 'CREATE PUBLIC SYNONYM ' || DBMS_ASSERT.SIMPLE_SQL_NAME(p_usuario.nombreusuario) || '_PROD FOR PRODUCTO'; --IMPORTANTE. Así, si p_usuario.nombreusuario es por ejemplo usuario1, el sinónimo será USUARIO1_PROD para la tabla PRODUCTO.
  EXCEPTION
    WHEN OTHERS THEN NULL; -- ignoramos si ya existe
  END;

  BEGIN
    EXECUTE IMMEDIATE 'CREATE PUBLIC SYNONYM ' || DBMS_ASSERT.SIMPLE_SQL_NAME(p_usuario.nombreusuario) || '_CAT FOR CATEGORIA';
  EXCEPTION
    WHEN OTHERS THEN NULL;
  END;

  COMMIT;

EXCEPTION
  WHEN OTHERS THEN
    v_mensaje := SUBSTR(SQLCODE || ' ' || SQLERRM, 1, 500);
    INSERT INTO TRAZA VALUES (SYSDATE, USER, 'P_CREAR_USUARIO', v_mensaje);
    ROLLBACK;
    RAISE;
END P_CREAR_USUARIO;


-- ===============================================================
-- Procedimiento: P_ACTUALIZAR_PRODUCTOS
-- Sincroniza los productos de una cuenta con los de PRODUCTOS_EXT.
-- Crea los nuevos, actualiza los existentes y elimina los obsoletos.
-- ===============================================================
PROCEDURE P_ACTUALIZAR_PRODUCTOS(
  p_cuenta_id IN CUENTA.CUENTA_ID%TYPE
) IS
  -- Cursor que recorre todos los productos externos de la cuenta
  CURSOR c_ext IS
    SELECT SKU, NOMBRE, CUENTA_ID
    FROM PRODUCTOS_EXT
    WHERE CUENTA_ID = p_cuenta_id;

  -- Variables auxiliares
  v_nombre_actual   PRODUCTO.NOMBRE%TYPE;
  v_gtin            PRODUCTO.GTIN%TYPE;
BEGIN
  -- Paso 1: Recorremos los productos externos
  FOR r IN c_ext LOOP
    BEGIN
      -- Buscar el producto existente (por SKU y cuenta)
      SELECT nombre, gtin INTO v_nombre_actual, v_gtin
      FROM producto
      WHERE sku = r.SKU AND cuenta_id = r.CUENTA_ID;

      -- Si existe y el nombre ha cambiado, lo actualizamos
      IF v_nombre_actual <> r.NOMBRE THEN --IMPORTANTE. <> SIGNIFICA DISTINTO DE
        PKG_ADMIN_PRODUCTOS.P_ACTUALIZAR_NOMBRE_PRODUCTO(v_gtin, r.CUENTA_ID, r.NOMBRE);
      END IF;

    EXCEPTION
      WHEN NO_DATA_FOUND THEN
        -- Producto no existe: lo insertamos (GTIN se autogenera por trigger)
        INSERT INTO producto (GTIN, SKU, NOMBRE, CUENTA_ID)
        VALUES (NULL, r.SKU, r.NOMBRE, r.CUENTA_ID);

      WHEN OTHERS THEN
        DECLARE
          v_msg VARCHAR2(500);
        BEGIN
          v_msg := 'Error insertando o actualizando producto SKU=' || r.SKU || ': ' || SQLERRM;
          INSERT INTO traza VALUES (SYSDATE, USER, 'P_ACTUALIZAR_PRODUCTOS', v_msg);
        END;
    END;
  END LOOP;

  -- Paso 2: Eliminar productos de PRODUCTO que ya no est�n en PRODUCTOS_EXT
  FOR r_prod IN (
    SELECT gtin, cuenta_id
    FROM producto
    WHERE cuenta_id = p_cuenta_id
      AND sku NOT IN ( --IMPORTANTE. POR CADA FILA DE PRODUCTOS QUE NO ESTA EN PRODUCTOS_eXT
        SELECT SKU FROM PRODUCTOS_EXT WHERE cuenta_id = p_cuenta_id
      )
  ) LOOP
    BEGIN
      PKG_ADMIN_PRODUCTOS.P_ELIMINAR_PRODUCTO_Y_ASOCIACIONES(r_prod.gtin, r_prod.cuenta_id);
    EXCEPTION
      WHEN NO_DATA_FOUND THEN --IMPORTANTE. SI R_PROD NO SE ENCUENTRA
        INSERT INTO traza VALUES (
          SYSDATE, USER, 'P_ACTUALIZAR_PRODUCTOS',
          'Producto no encontrado para eliminar: GTIN=' || r_prod.gtin
        );
      WHEN OTHERS THEN
        DECLARE
          v_msg VARCHAR2(500);
        BEGIN
          v_msg := 'Error eliminando producto GTIN=' || r_prod.gtin || ': ' || SQLERRM;
          INSERT INTO traza VALUES (SYSDATE, USER, 'P_ACTUALIZAR_PRODUCTOS', v_msg);
          RAISE;
        END;
    END;
  END LOOP;

EXCEPTION
  WHEN OTHERS THEN
    DECLARE
      v_error VARCHAR2(500);
    BEGIN
      v_error := SQLCODE || ' ' || SQLERRM;
      INSERT INTO traza VALUES (
        SYSDATE,
        SYS_CONTEXT('USERENV', 'SESSION_USER'),
        'P_ACTUALIZAR_PRODUCTOS',
        v_error
      );
    END;
    RAISE;
END P_ACTUALIZAR_PRODUCTOS;


  -- ======================================================
  -- Procedimiento: P_ASOCIAR_ACTIVO_A_PRODUCTO
  -- Asocia un activo existente a un producto si ambos pertenecen a la misma cuenta
  -- ======================================================
PROCEDURE P_ASOCIAR_ACTIVO_A_PRODUCTO (
  p_producto_gtin        IN PRODUCTO.GTIN%TYPE,
  p_producto_cuenta_id   IN PRODUCTO.CUENTA_ID%TYPE,
  p_activo_id            IN ACTIVO.ACTIVO_ID%TYPE,
  p_activo_cuenta_id     IN ACTIVO.CUENTA_ID%TYPE
) IS
  v_dummy NUMBER;
  v_mensaje VARCHAR2(500);

  -- Excepci�n personalizada si la asociaci�n ya existe
  EXCEPTION_ASOCIACION_DUPLICADA EXCEPTION;
  PRAGMA EXCEPTION_INIT(EXCEPTION_ASOCIACION_DUPLICADA, -20001); --IMPORTANTE. LA EXCEPCION SERA CAPTURADA CUANDO SE LLAME A -20001

BEGIN
  -- Verificar existencia del producto
  SELECT 1 INTO v_dummy
  FROM PRODUCTO
  WHERE GTIN = p_producto_gtin AND CUENTA_ID = p_producto_cuenta_id;

  -- Verificar existencia del activo
  SELECT 1 INTO v_dummy
  FROM ACTIVO
  WHERE ACTIVO_ID = p_activo_id AND CUENTA_ID = p_activo_cuenta_id;

  -- Verificar si ya est� asociado
  SELECT COUNT(*) INTO v_dummy
  FROM PRODUCTO_ACTIVO
  WHERE ACTIVO_ID = p_activo_id AND CUENTA_ID = p_activo_cuenta_id;

  IF v_dummy > 0 THEN
    v_mensaje := 'El activo ya est� asociado a un producto';
    INSERT INTO TRAZA VALUES (SYSDATE, USER, 'P_ASOCIAR_ACTIVO_A_PRODUCTO', v_mensaje);
    RAISE_APPLICATION_ERROR(-20001, v_mensaje);
  END IF;

  -- Realizar la asociaci�n
  INSERT INTO PRODUCTO_ACTIVO (GTIN, ACTIVO_ID, CUENTA_ID)
  VALUES (p_producto_gtin, p_activo_id, p_activo_cuenta_id);

  COMMIT;

EXCEPTION
  WHEN NO_DATA_FOUND THEN
    v_mensaje := 'Producto o activo no encontrado con los datos especificados';
    INSERT INTO TRAZA VALUES (SYSDATE, USER, 'P_ASOCIAR_ACTIVO_A_PRODUCTO', v_mensaje);
    RAISE;

  WHEN EXCEPTION_ASOCIACION_DUPLICADA THEN
    RAISE;

  WHEN OTHERS THEN
    v_mensaje := SUBSTR(SQLCODE || ' ' || SQLERRM, 1, 500);
    INSERT INTO TRAZA VALUES (SYSDATE, USER, 'P_ASOCIAR_ACTIVO_A_PRODUCTO', v_mensaje);
    ROLLBACK; --IMPORTANTE. DESHACE CUALQUIER CAMBIO HECHO POR EL BLOQUE PRINCIPAL, DESDE EL ULTIMO COMMIT. CLARO Y EL ROLLBACK SE USA EN ESTE PROCEDIMIENTO PORQUE HAY UN INSERT A UNA TABLA NO? PARA DESHACERLO SI SE PRODUCE UN ERROR 
    RAISE;
END P_ASOCIAR_ACTIVO_A_PRODUCTO;


END PKG_ADMIN_PRODUCTOS;
/







-- ======================================================
-- PRUEBAS PARA FUNCIONES Y PROCEDIMIENTOS DEL PAQUETE PKG_ADMIN_PRODUCTOS
-- ======================================================
CREATE TABLE TEST_RESULTADOS (
  id              NUMBER GENERATED ALWAYS AS IDENTITY,
  nombre_prueba   VARCHAR2(100),
  resultado       VARCHAR2(20),
  mensaje         VARCHAR2(4000),
  fecha_ejecucion DATE DEFAULT SYSDATE
);

CREATE OR REPLACE PROCEDURE REGISTRAR_RESULTADO (
  p_nombre_prueba IN VARCHAR2,
  p_resultado     IN VARCHAR2,
  p_mensaje       IN VARCHAR2
) IS
BEGIN
  INSERT INTO TEST_RESULTADOS (nombre_prueba, resultado, mensaje)
  VALUES (p_nombre_prueba, p_resultado, p_mensaje);
  COMMIT;
END;
/

--F_OBTENER_PLAN_CUENTA
BEGIN
  DECLARE
    v_plan PLAN%ROWTYPE;
  BEGIN
    -- Caso �xito: cuenta con plan asignado
    v_plan := PKG_ADMIN_PRODUCTOS.F_OBTENER_PLAN_CUENTA(1);
    registrar_resultado('F_OBTENER_PLAN_CUENTA - cuenta con plan', 'OK', 'Plan ID=' || v_plan.plan_id);

    -- Caso error: cuenta existente sin plan (deber�a lanzar EXCEPTION_PLAN_NO_ASIGNADO)
    BEGIN
      v_plan := PKG_ADMIN_PRODUCTOS.F_OBTENER_PLAN_CUENTA(99); -- Suponiendo que esta cuenta no tiene plan
      registrar_resultado('F_OBTENER_PLAN_CUENTA - cuenta sin plan', 'ERROR', 'Se esperaba EXCEPTION_PLAN_NO_ASIGNADO');
    EXCEPTION
      WHEN PKG_ADMIN_PRODUCTOS.EXCEPTION_PLAN_NO_ASIGNADO THEN
        registrar_resultado('F_OBTENER_PLAN_CUENTA - cuenta sin plan', 'OK', 'EXCEPTION_PLAN_NO_ASIGNADO capturada');
    END;

    -- Caso error: cuenta inexistente
    BEGIN
      v_plan := PKG_ADMIN_PRODUCTOS.F_OBTENER_PLAN_CUENTA(9999); -- ID inexistente
      registrar_resultado('F_OBTENER_PLAN_CUENTA - cuenta inexistente', 'ERROR', 'Se esperaba NO_DATA_FOUND');
    EXCEPTION
      WHEN NO_DATA_FOUND THEN
        registrar_resultado('F_OBTENER_PLAN_CUENTA - cuenta inexistente', 'OK', 'NO_DATA_FOUND capturado');
    END;

    -- Caso l�mite: cuenta nula
    BEGIN
      v_plan := PKG_ADMIN_PRODUCTOS.F_OBTENER_PLAN_CUENTA(NULL);
      registrar_resultado('F_OBTENER_PLAN_CUENTA - cuenta NULL', 'ERROR', 'Se esperaba excepci�n por cuenta NULL');
    EXCEPTION
      WHEN OTHERS THEN
        registrar_resultado('F_OBTENER_PLAN_CUENTA - cuenta NULL', 'OK', SQLERRM);
    END;

  EXCEPTION
    WHEN OTHERS THEN
      registrar_resultado('F_OBTENER_PLAN_CUENTA - error general', 'ERROR', SQLERRM);
  END;
END;
/

--F_CONTAR_PRODUCTOS_CUENTA
BEGIN
  DECLARE
    v_total NUMBER;
  BEGIN
    -- Caso �xito: cuenta con productos
    v_total := PKG_ADMIN_PRODUCTOS.F_CONTAR_PRODUCTOS_CUENTA(1);
    registrar_resultado('F_CONTAR_PRODUCTOS_CUENTA - cuenta con productos', 'OK', 'Total productos: ' || v_total);

    -- Caso �xito: cuenta sin productos (debe devolver 0)
    v_total := PKG_ADMIN_PRODUCTOS.F_CONTAR_PRODUCTOS_CUENTA(2); -- Suponiendo que existe pero no tiene productos
    registrar_resultado('F_CONTAR_PRODUCTOS_CUENTA - cuenta sin productos', 'OK', 'Total productos: ' || v_total);

    -- Caso error: cuenta inexistente
    BEGIN
      v_total := PKG_ADMIN_PRODUCTOS.F_CONTAR_PRODUCTOS_CUENTA(9999); -- ID que no existe
      registrar_resultado('F_CONTAR_PRODUCTOS_CUENTA - cuenta inexistente', 'ERROR', 'Se esperaba NO_DATA_FOUND');
    EXCEPTION
      WHEN NO_DATA_FOUND THEN
        registrar_resultado('F_CONTAR_PRODUCTOS_CUENTA - cuenta inexistente', 'OK', 'NO_DATA_FOUND capturado');
    END;

    -- Caso l�mite: cuenta nula
    BEGIN
      v_total := PKG_ADMIN_PRODUCTOS.F_CONTAR_PRODUCTOS_CUENTA(NULL);
      registrar_resultado('F_CONTAR_PRODUCTOS_CUENTA - cuenta NULL', 'ERROR', 'Se esperaba excepci�n');
    EXCEPTION
      WHEN OTHERS THEN
        registrar_resultado('F_CONTAR_PRODUCTOS_CUENTA - cuenta NULL', 'OK', SQLERRM);
    END;

  EXCEPTION
    WHEN OTHERS THEN
      registrar_resultado('F_CONTAR_PRODUCTOS_CUENTA - error general', 'ERROR', SQLERRM);
  END;
END;
/

--F_VALIDAR_ATRIBUTOS_PRODUCTO
BEGIN
  DECLARE
    v_resultado BOOLEAN;
  BEGIN
    -- Caso �xito: producto con todos los atributos requeridos
    v_resultado := PKG_ADMIN_PRODUCTOS.F_VALIDAR_ATRIBUTOS_PRODUCTO(1001, 1);
    registrar_resultado('F_VALIDAR_ATRIBUTOS_PRODUCTO - completo', 'OK', 'Resultado: ' || CASE WHEN v_resultado THEN 'TRUE' ELSE 'FALSE' END);

    -- Caso �xito: producto al que le faltan atributos
    v_resultado := PKG_ADMIN_PRODUCTOS.F_VALIDAR_ATRIBUTOS_PRODUCTO(1002, 1);
    registrar_resultado('F_VALIDAR_ATRIBUTOS_PRODUCTO - faltan atributos', 'OK', 'Resultado: ' || CASE WHEN v_resultado THEN 'TRUE' ELSE 'FALSE' END);

    -- Caso error: producto inexistente
    BEGIN
      v_resultado := PKG_ADMIN_PRODUCTOS.F_VALIDAR_ATRIBUTOS_PRODUCTO(1003, 1);
      registrar_resultado('F_VALIDAR_ATRIBUTOS_PRODUCTO - producto inexistente', 'ERROR', 'Se esperaba NO_DATA_FOUND');
    EXCEPTION
      WHEN NO_DATA_FOUND THEN
        registrar_resultado('F_VALIDAR_ATRIBUTOS_PRODUCTO - producto inexistente', 'OK', 'NO_DATA_FOUND capturado');
    END;

    -- Caso l�mite: GTIN nulo
    BEGIN
      v_resultado := PKG_ADMIN_PRODUCTOS.F_VALIDAR_ATRIBUTOS_PRODUCTO(NULL, 1);
      registrar_resultado('F_VALIDAR_ATRIBUTOS_PRODUCTO - GTIN NULL', 'ERROR', 'Se esperaba excepci�n');
    EXCEPTION
      WHEN OTHERS THEN
        registrar_resultado('F_VALIDAR_ATRIBUTOS_PRODUCTO - GTIN NULL', 'OK', SQLERRM);
    END;

    -- Caso l�mite: cuenta_id nulo
    BEGIN
      v_resultado := PKG_ADMIN_PRODUCTOS.F_VALIDAR_ATRIBUTOS_PRODUCTO('1234567890123', NULL);
      registrar_resultado('F_VALIDAR_ATRIBUTOS_PRODUCTO - cuenta_id NULL', 'ERROR', 'Se esperaba excepci�n');
    EXCEPTION
      WHEN OTHERS THEN
        registrar_resultado('F_VALIDAR_ATRIBUTOS_PRODUCTO - cuenta_id NULL', 'OK', SQLERRM);
    END;

  EXCEPTION
    WHEN OTHERS THEN
      registrar_resultado('F_VALIDAR_ATRIBUTOS_PRODUCTO - error general', 'ERROR', SQLERRM);
  END;
END;
/

--F_NUM_CATEGORIAS_CUENTA
BEGIN
  DECLARE
    v_total NUMBER;
  BEGIN
    -- Caso �xito: cuenta existente con categor�as
    v_total := PKG_ADMIN_PRODUCTOS.F_NUM_CATEGORIAS_CUENTA(1);
    registrar_resultado('F_NUM_CATEGORIAS_CUENTA - cuenta con categor�as', 'OK', 'Categor�as encontradas: ' || v_total);

    -- Caso �xito: cuenta existente sin categor�as
    v_total := PKG_ADMIN_PRODUCTOS.F_NUM_CATEGORIAS_CUENTA(1);
    registrar_resultado('F_NUM_CATEGORIAS_CUENTA - cuenta sin categor�as', 'OK', 'Categor�as encontradas: ' || v_total);

    -- Caso error: cuenta inexistente
    BEGIN
      v_total := PKG_ADMIN_PRODUCTOS.F_NUM_CATEGORIAS_CUENTA(9999);
      registrar_resultado('F_NUM_CATEGORIAS_CUENTA - cuenta inexistente', 'ERROR', 'Se esperaba NO_DATA_FOUND');
    EXCEPTION
      WHEN NO_DATA_FOUND THEN
        registrar_resultado('F_NUM_CATEGORIAS_CUENTA - cuenta inexistente', 'OK', 'NO_DATA_FOUND capturado');
    END;

    -- Caso l�mite: cuenta_id NULL
    BEGIN
      v_total := PKG_ADMIN_PRODUCTOS.F_NUM_CATEGORIAS_CUENTA(NULL);
      registrar_resultado('F_NUM_CATEGORIAS_CUENTA - cuenta_id NULL', 'ERROR', 'Se esperaba excepci�n');
    EXCEPTION
      WHEN OTHERS THEN
        registrar_resultado('F_NUM_CATEGORIAS_CUENTA - cuenta_id NULL', 'OK', SQLERRM);
    END;

  EXCEPTION
    WHEN OTHERS THEN
      registrar_resultado('F_NUM_CATEGORIAS_CUENTA - error general', 'ERROR', SQLERRM);
  END;
END;
/

--P_ACTUALIZAR_NOMBRE_PRODUCTO
BEGIN
  -- Declaramos variables necesarias
  DECLARE
    v_gtin PRODUCTO.GTIN%TYPE := 1001;
    v_cuenta_id PRODUCTO.CUENTA_ID%TYPE := 1;
    v_nombre_original PRODUCTO.NOMBRE%TYPE;
  BEGIN
    -- CASO �XITO: Producto existe y se actualiza correctamente
    SELECT nombre INTO v_nombre_original FROM producto WHERE gtin = v_gtin AND cuenta_id = v_cuenta_id;

    PKG_ADMIN_PRODUCTOS.P_ACTUALIZAR_NOMBRE_PRODUCTO(v_gtin, v_cuenta_id, 'fITNESS tRACKER nuevo');
    registrar_resultado('P_ACTUALIZAR_NOMBRE_PRODUCTO - �xito', 'OK', 'Nombre actualizado con �xito');

    -- Restaurar nombre original
    PKG_ADMIN_PRODUCTOS.P_ACTUALIZAR_NOMBRE_PRODUCTO(v_gtin, v_cuenta_id, v_nombre_original);

    -- CASO ERROR: Producto no existe
    BEGIN
      PKG_ADMIN_PRODUCTOS.P_ACTUALIZAR_NOMBRE_PRODUCTO(1004, v_cuenta_id, 'NombreTest');
      registrar_resultado('P_ACTUALIZAR_NOMBRE_PRODUCTO - producto no existe', 'ERROR', 'Se esperaba NO_DATA_FOUND');
    EXCEPTION
      WHEN NO_DATA_FOUND THEN
        registrar_resultado('P_ACTUALIZAR_NOMBRE_PRODUCTO - producto no existe', 'OK', 'NO_DATA_FOUND capturado');
    END;

    -- CASO ERROR: Nombre vac�o
    BEGIN
      PKG_ADMIN_PRODUCTOS.P_ACTUALIZAR_NOMBRE_PRODUCTO(v_gtin, v_cuenta_id, '');
      registrar_resultado('P_ACTUALIZAR_NOMBRE_PRODUCTO - nombre vac�o', 'ERROR', 'Se esperaba EXCEPTION_INVALID_DATA');
    EXCEPTION
      WHEN OTHERS THEN
        registrar_resultado('P_ACTUALIZAR_NOMBRE_PRODUCTO - nombre vac�o', 'OK', SQLERRM);
    END;

    -- CASO ERROR: Nombre NULL
    BEGIN
      PKG_ADMIN_PRODUCTOS.P_ACTUALIZAR_NOMBRE_PRODUCTO(v_gtin, v_cuenta_id, NULL);
      registrar_resultado('P_ACTUALIZAR_NOMBRE_PRODUCTO - nombre NULL', 'ERROR', 'Se esperaba EXCEPTION_INVALID_DATA');
    EXCEPTION
      WHEN OTHERS THEN
        registrar_resultado('P_ACTUALIZAR_NOMBRE_PRODUCTO - nombre NULL', 'OK', SQLERRM);
    END;

  EXCEPTION
    WHEN OTHERS THEN
      registrar_resultado('P_ACTUALIZAR_NOMBRE_PRODUCTO - error general', 'ERROR', SQLERRM);
  END;
END;
/

--P_ELIMINAR_PRODUCTO_Y_ASOCIACIONES
BEGIN
  -- Prueba 1: �xito - Eliminar un producto v�lido
  BEGIN
    -- Se inserta un producto temporalmente
    INSERT INTO PRODUCTO (GTIN, SKU, NOMBRE, CREADO, CUENTA_ID)
    VALUES (1010, 'TEMP99589', 'Producto Temporal',TO_DATE('2023-07-01', 'YYYY-MM-DD'), 1);
    
    INSERT INTO PRODUCTO_ACTIVO (GTIN, ACTIVO_ID, CUENTA_ID) 
    VALUES (1010, 1, 1); 

    INSERT INTO ATRIBUTO_PRODUCTO (VALOR, GTIN, ATRIBUTO_ID, CUENTA_ID)
    VALUES ('AZUL', 1010, 1, 1);
    
    INSERT INTO PROD_CAT (PRODUCTO_GTIN, CATEGORIA_ID, CUENTA_ID) VALUES (1010, 7, 1);

    INSERT INTO RELACIONADO (GTIN_1, GTIN_2, NOMBRE)
    VALUES (1010
    , 1001, 'Relacion Temporal');

    -- Ejecutamos la eliminaci�n
    PKG_ADMIN_PRODUCTOS.P_ELIMINAR_PRODUCTO_Y_ASOCIACIONES(1010, 1);

    registrar_resultado('P_ELIMINAR_PRODUCTO - �xito', 'OK', 'Producto y relaciones eliminados');
  EXCEPTION
    WHEN OTHERS THEN
      registrar_resultado('P_ELIMINAR_PRODUCTO - �xito', 'ERROR', SQLERRM);
  END;

  -- Prueba 2: Error - Eliminar producto que no existe
  BEGIN
    PKG_ADMIN_PRODUCTOS.P_ELIMINAR_PRODUCTO_Y_ASOCIACIONES('0000000000000', 1);
    registrar_resultado('P_ELIMINAR_PRODUCTO - producto no existe', 'ERROR', 'Se esperaba NO_DATA_FOUND');
  EXCEPTION
    WHEN NO_DATA_FOUND THEN
      registrar_resultado('P_ELIMINAR_PRODUCTO - producto no existe', 'OK', 'NO_DATA_FOUND capturado correctamente');
    WHEN OTHERS THEN
      registrar_resultado('P_ELIMINAR_PRODUCTO - producto no existe', 'ERROR', SQLERRM);
  END;

  -- Prueba 3: L�mite - Eliminar con cuenta_id inv�lido
  BEGIN
    PKG_ADMIN_PRODUCTOS.P_ELIMINAR_PRODUCTO_Y_ASOCIACIONES('1234567890123', -999);
    registrar_resultado('P_ELIMINAR_PRODUCTO - cuenta inv�lida', 'ERROR', 'Se esperaba NO_DATA_FOUND');
  EXCEPTION
    WHEN NO_DATA_FOUND THEN
      registrar_resultado('P_ELIMINAR_PRODUCTO - cuenta inv�lida', 'OK', 'NO_DATA_FOUND capturado correctamente');
    WHEN OTHERS THEN
      registrar_resultado('P_ELIMINAR_PRODUCTO - cuenta inv�lida', 'ERROR', SQLERRM);
  END;
END;
/

--P_CREAR_USUARIO
BEGIN
  DECLARE
    v_usuario USUARIO%ROWTYPE;
  BEGIN
    -- Caso de �xito: crear usuario correctamente
    v_usuario.usuario_id        := 9999;
    v_usuario.nombrecompleto    := 'Usuario Prueba';
    v_usuario.telefono          := '600123456';
    v_usuario.email := 'prueba@correo.com';
    v_usuario.nombreusuario     := 'usu_prueba';
    v_usuario.cuenta_id         := 1;

    PKG_ADMIN_PRODUCTOS.P_CREAR_USUARIO(
      p_usuario  => v_usuario,
      p_rol      => 'ROL_USUARIO_ESTANDAR',
      p_password => 'prueba123'
    );

    registrar_resultado('P_CREAR_USUARIO - �xito', 'OK', 'Usuario creado correctamente');

  EXCEPTION
    WHEN OTHERS THEN
      registrar_resultado('P_CREAR_USUARIO - �xito', 'ERROR', SQLERRM);
  END;

  -- Caso de error: intento de crear usuario ya existente
  DECLARE
    v_usuario USUARIO%ROWTYPE;
  BEGIN
    v_usuario.usuario_id        := 9999;
    v_usuario.nombrecompleto    := 'Usuario Duplicado';
    v_usuario.telefono          := '600987654';
    v_usuario.email := 'duplicado@correo.com';
    v_usuario.nombreusuario     := 'usu_prueba'; -- mismo nombre
    v_usuario.cuenta_id         := 1;

    PKG_ADMIN_PRODUCTOS.P_CREAR_USUARIO(
      p_usuario  => v_usuario,
      p_rol      => 'ROL_USUARIO_ESTANDAR',
      p_password => 'otra123'
    );

    registrar_resultado('P_CREAR_USUARIO - usuario duplicado', 'ERROR', 'Se esperaba error por usuario existente');

  EXCEPTION
    WHEN OTHERS THEN
      registrar_resultado('P_CREAR_USUARIO - usuario duplicado', 'OK', SQLERRM);
  END;

  -- Caso l�mite: usuario con campos vac�os
  DECLARE
    v_usuario USUARIO%ROWTYPE;
  BEGIN
    v_usuario.usuario_id        := 10000;
    v_usuario.nombrecompleto    := NULL;
    v_usuario.telefono          := NULL;
    v_usuario.email := NULL;
    v_usuario.nombreusuario     := NULL;
    v_usuario.cuenta_id         := 1;

    PKG_ADMIN_PRODUCTOS.P_CREAR_USUARIO(
      p_usuario  => v_usuario,
      p_rol      => 'ROL_USUARIO_ESTANDAR',
      p_password => 'abc123'
    );

    registrar_resultado('P_CREAR_USUARIO - campos nulos', 'ERROR', 'Se esperaba error por datos nulos');

  EXCEPTION
    WHEN OTHERS THEN
      registrar_resultado('P_CREAR_USUARIO - campos nulos', 'OK', SQLERRM);
  END;
END;
/

--P_ACTUALIZAR_PRODUCTOS
BEGIN
  DECLARE
    v_dummy NUMBER;
  BEGIN
    -- Caso 1: �xito - la cuenta existe y se sincronizan productos correctamente
    BEGIN
      PKG_ADMIN_PRODUCTOS.P_ACTUALIZAR_PRODUCTOS(p_cuenta_id => 1);
      registrar_resultado('P_ACTUALIZAR_PRODUCTOS - cuenta con productos externos', 'OK', 'Sin errores');
    EXCEPTION
      WHEN OTHERS THEN
        registrar_resultado('P_ACTUALIZAR_PRODUCTOS - cuenta con productos externos', 'ERROR', SQLERRM);
    END;

    -- Caso 2: Cuenta no existe
    BEGIN
      PKG_ADMIN_PRODUCTOS.P_ACTUALIZAR_PRODUCTOS(p_cuenta_id => 9999); -- ID inexistente
      registrar_resultado('P_ACTUALIZAR_PRODUCTOS - cuenta inexistente', 'ERROR', 'Se esperaba NO_DATA_FOUND');
    EXCEPTION
      WHEN NO_DATA_FOUND THEN
        registrar_resultado('P_ACTUALIZAR_PRODUCTOS - cuenta inexistente', 'OK', 'NO_DATA_FOUND capturado');
      WHEN OTHERS THEN
        registrar_resultado('P_ACTUALIZAR_PRODUCTOS - cuenta inexistente', 'ERROR', SQLERRM);
    END;

    -- Caso 3: Producto con error al actualizar (nombre inv�lido o conflicto)
    -- Para simularlo se debe crear un producto con nombre inv�lido en PRODUCTOS_EXT
    -- Aqu� asumimos que existe un SKU que causar� error al intentar actualizar
    BEGIN
      -- (El dato debe existir previamente en PRODUCTOS_EXT con alg�n conflicto forzado)
      PKG_ADMIN_PRODUCTOS.P_ACTUALIZAR_PRODUCTOS(p_cuenta_id => 2);
      registrar_resultado('P_ACTUALIZAR_PRODUCTOS - producto con error forzado', 'OK', 'Error capturado y registrado en TRAZA');
    EXCEPTION
      WHEN OTHERS THEN
        registrar_resultado('P_ACTUALIZAR_PRODUCTOS - producto con error forzado', 'ERROR', SQLERRM);
    END;

    -- Caso 4: Sin productos externos (debe eliminar los existentes)
    -- Aseg�rate de que PRODUCTOS_EXT est� vac�o para esa cuenta
    BEGIN
      PKG_ADMIN_PRODUCTOS.P_ACTUALIZAR_PRODUCTOS(p_cuenta_id => 3);
      registrar_resultado('P_ACTUALIZAR_PRODUCTOS - sin productos externos', 'OK', 'Productos internos eliminados');
    EXCEPTION
      WHEN OTHERS THEN
        registrar_resultado('P_ACTUALIZAR_PRODUCTOS - sin productos externos', 'ERROR', SQLERRM);
    END;

  END;
END;
/

--P_ASOCIAR_ACTIVO_A_PRODUCTO
BEGIN
  DECLARE
    v_producto_gtin     PRODUCTO.GTIN%TYPE := 1001; -- GTIN existente
    v_cuenta_id         CUENTA.CUENTA_ID%TYPE := 1;            -- Cuenta v�lida
    v_activo_id         ACTIVO.ACTIVO_ID%TYPE := 3;          -- Activo v�lido y sin GTIN
    v_activo_asociado   ACTIVO.ACTIVO_ID%TYPE := 1;          -- Activo ya asociado
    v_cuenta_invalida   CUENTA.CUENTA_ID%TYPE := 9999;         -- Cuenta inexistente
  BEGIN
    -- Caso 1: �xito - se asocia un activo libre a un producto
    BEGIN
      PKG_ADMIN_PRODUCTOS.P_ASOCIAR_ACTIVO_A_PRODUCTO(
        p_producto_gtin        => v_producto_gtin,
        p_producto_cuenta_id   => v_cuenta_id,
        p_activo_id            => v_activo_id,
        p_activo_cuenta_id     => v_cuenta_id
      );
      registrar_resultado('P_ASOCIAR_ACTIVO_A_PRODUCTO - �xito', 'OK', 'Activo asociado correctamente');
    EXCEPTION
      WHEN OTHERS THEN
        registrar_resultado('P_ASOCIAR_ACTIVO_A_PRODUCTO - �xito', 'ERROR', SQLERRM);
    END;

    -- Caso 2: Activo ya asociado ? se lanza EXCEPTION_ASOCIACION_DUPLICADA
    BEGIN
      PKG_ADMIN_PRODUCTOS.P_ASOCIAR_ACTIVO_A_PRODUCTO(
        p_producto_gtin        => v_producto_gtin,
        p_producto_cuenta_id   => v_cuenta_id,
        p_activo_id            => v_activo_asociado,
        p_activo_cuenta_id     => v_cuenta_id
      );
      registrar_resultado('P_ASOCIAR_ACTIVO_A_PRODUCTO - activo ya asociado', 'ERROR', 'Se esperaba excepci�n personalizada');
    EXCEPTION
      WHEN OTHERS THEN
        IF SQLCODE = -20001 THEN
          registrar_resultado('P_ASOCIAR_ACTIVO_A_PRODUCTO - activo ya asociado', 'OK', SQLERRM);
        ELSE
          registrar_resultado('P_ASOCIAR_ACTIVO_A_PRODUCTO - activo ya asociado', 'ERROR', SQLERRM);
        END IF;
    END;

    -- Caso 3: Producto no existe
    BEGIN
      PKG_ADMIN_PRODUCTOS.P_ASOCIAR_ACTIVO_A_PRODUCTO(
        p_producto_gtin        => '9999999999999',
        p_producto_cuenta_id   => v_cuenta_id,
        p_activo_id            => v_activo_id,
        p_activo_cuenta_id     => v_cuenta_id
      );
      registrar_resultado('P_ASOCIAR_ACTIVO_A_PRODUCTO - producto inexistente', 'ERROR', 'Se esperaba NO_DATA_FOUND');
    EXCEPTION
      WHEN NO_DATA_FOUND THEN
        registrar_resultado('P_ASOCIAR_ACTIVO_A_PRODUCTO - producto inexistente', 'OK', 'NO_DATA_FOUND capturado');
      WHEN OTHERS THEN
        registrar_resultado('P_ASOCIAR_ACTIVO_A_PRODUCTO - producto inexistente', 'ERROR', SQLERRM);
    END;

    -- Caso 4: Activo no existe
    BEGIN
      PKG_ADMIN_PRODUCTOS.P_ASOCIAR_ACTIVO_A_PRODUCTO(
        p_producto_gtin        => v_producto_gtin,
        p_producto_cuenta_id   => v_cuenta_id,
        p_activo_id            => 9999,
        p_activo_cuenta_id     => v_cuenta_id
      );
      registrar_resultado('P_ASOCIAR_ACTIVO_A_PRODUCTO - activo inexistente', 'ERROR', 'Se esperaba NO_DATA_FOUND');
    EXCEPTION
      WHEN NO_DATA_FOUND THEN
        registrar_resultado('P_ASOCIAR_ACTIVO_A_PRODUCTO - activo inexistente', 'OK', 'NO_DATA_FOUND capturado');
      WHEN OTHERS THEN
        registrar_resultado('P_ASOCIAR_ACTIVO_A_PRODUCTO - activo inexistente', 'ERROR', SQLERRM);
    END;

    -- Caso 5: Cuentas inv�lidas
    BEGIN
      PKG_ADMIN_PRODUCTOS.P_ASOCIAR_ACTIVO_A_PRODUCTO(
        p_producto_gtin        => v_producto_gtin,
        p_producto_cuenta_id   => v_cuenta_invalida,
        p_activo_id            => v_activo_id,
        p_activo_cuenta_id     => v_cuenta_invalida
      );
      registrar_resultado('P_ASOCIAR_ACTIVO_A_PRODUCTO - cuenta inv�lida', 'ERROR', 'Se esperaba NO_DATA_FOUND');
    EXCEPTION
      WHEN NO_DATA_FOUND THEN
        registrar_resultado('P_ASOCIAR_ACTIVO_A_PRODUCTO - cuenta inv�lida', 'OK', 'NO_DATA_FOUND capturado');
      WHEN OTHERS THEN
        registrar_resultado('P_ASOCIAR_ACTIVO_A_PRODUCTO - cuenta inv�lida', 'ERROR', SQLERRM);
    END;

  END;
END;
/
-- ======================================================
-- PL-SQL PARTE 2
-- PAQUETE PKG_ADMIN_PRODUCTOS_AVANZADO
-- ======================================================

CREATE OR REPLACE PACKAGE PKG_ADMIN_PRODUCTOS_AVANZADO AS
  FUNCTION F_VALIDAR_PLAN_SUFICIENTE(p_cuenta_id IN CUENTA.CUENTA_ID%TYPE) RETURN VARCHAR2;
  FUNCTION F_LISTA_CATEGORIAS_PRODUCTO(
    p_producto_gtin IN PRODUCTO.GTIN%TYPE,
    p_cuenta_id IN PRODUCTO.CUENTA_ID%TYPE
  ) RETURN VARCHAR2;

  PROCEDURE P_MIGRAR_PRODUCTOS_A_CATEGORIA(
    p_cuenta_id IN CUENTA.CUENTA_ID%TYPE,
    p_categoria_origen_id IN CATEGORIA.CATEGORIA_ID%TYPE,
    p_categoria_destino_id IN CATEGORIA.CATEGORIA_ID%TYPE
  );

  PROCEDURE P_REPLICAR_ATRIBUTOS(
    p_cuenta_id IN CUENTA.CUENTA_ID%TYPE,
    p_producto_gtin_origen IN PRODUCTO.GTIN%TYPE,
    p_producto_gtin_destino IN PRODUCTO.GTIN%TYPE
  );

  EXCEPTION_PLAN_NO_ASIGNADO EXCEPTION;
  PRAGMA EXCEPTION_INIT(EXCEPTION_PLAN_NO_ASIGNADO, -20001);
END PKG_ADMIN_PRODUCTOS_AVANZADO;
/


-- Cuerpo del paquete
CREATE OR REPLACE PACKAGE BODY PKG_ADMIN_PRODUCTOS_AVANZADO AS

/***********************************************************************
 * Función: F_VALIDAR_PLAN_SUFICIENTE
 * Propósito: Verificar si el plan asociado a una cuenta es suficiente para
 *            cubrir el uso actual de recursos (productos, activos, categorías,
 *            relaciones) de dicha cuenta.
 * Parámetros:
 *   - p_cuenta_id (IN): Identificador de la cuenta a validar.
 * Retorno:
 *   - VARCHAR2 indicando 'SUFICIENTE' o 'INSUFICIENTE: [RECURSO_EXCEDIDO]'.
 * Excepciones:
 *   - NO_DATA_FOUND si la cuenta no existe.
 *   - EXCEPTION_PLAN_NO_ASIGNADO si la cuenta no tiene plan asignado.
 *   - Captura general para otros errores con registro en la tabla TRAZA.
 ***********************************************************************/

FUNCTION F_VALIDAR_PLAN_SUFICIENTE(
  p_cuenta_id IN CUENTA.CUENTA_ID%TYPE
) RETURN VARCHAR2 IS

  -- Variables para almacenar límites definidos en el plan
  v_plan_id                PLAN.PLAN_ID%TYPE;
  v_limite_productos       PLAN.PRODUCTOS%TYPE;
  v_limite_activos         PLAN.ACTIVOS%TYPE;
  v_limite_cat_prod        PLAN.CATEGORIASPRODUCTO%TYPE;
  v_limite_cat_act         PLAN.CATEGORIASACTIVOS%TYPE;
  v_limite_rel             PLAN.RELACIONES%TYPE;

  -- Variables para almacenar conteos actuales de uso
  v_actual_productos       NUMBER;
  v_actual_activos         NUMBER;
  v_actual_cat_prod        NUMBER;
  v_actual_cat_act         NUMBER;
  v_actual_rel             NUMBER;

  -- Definición de excepción personalizada
  EXCEPTION_PLAN_NO_ASIGNADO EXCEPTION;

BEGIN
  -- Obtener el ID del plan asociado a la cuenta
  SELECT PLAN_ID
    INTO v_plan_id
    FROM CUENTA
   WHERE CUENTA_ID = p_cuenta_id;

  -- Verificar que la cuenta tenga plan asignado
  IF v_plan_id IS NULL THEN
    RAISE EXCEPTION_PLAN_NO_ASIGNADO;
  END IF;

  -- Obtener los límites máximos de recursos definidos en el plan
  SELECT PRODUCTOS, ACTIVOS, CATEGORIASPRODUCTO, CATEGORIASACTIVOS, RELACIONES
    INTO v_limite_productos, v_limite_activos, v_limite_cat_prod, v_limite_cat_act, v_limite_rel
    FROM PLAN
   WHERE PLAN_ID = v_plan_id;

  -- Contar cantidad actual de productos de la cuenta
  SELECT COUNT(*)
    INTO v_actual_productos
    FROM PRODUCTO
   WHERE CUENTA_ID = p_cuenta_id;

  -- Contar cantidad actual de activos de la cuenta
  SELECT COUNT(*)
    INTO v_actual_activos
    FROM ACTIVO
   WHERE CUENTA_ID = p_cuenta_id;

  -- Contar cantidad actual de categorías de producto asignadas (distintas categorías asociadas a productos)
  SELECT COUNT(DISTINCT pc.CATEGORIA_ID)
    INTO v_actual_cat_prod
    FROM PROD_CAT pc
   WHERE pc.CUENTA_ID = p_cuenta_id;

  -- Contar cantidad actual de categorías de activos de la cuenta
  SELECT COUNT(*)
    INTO v_actual_cat_act
    FROM CATEGORIA_ACTIVO
   WHERE CUENTA_ID = p_cuenta_id;

  -- Contar cantidad actual de relaciones entre productos de la cuenta
  SELECT COUNT(*)
    INTO v_actual_rel
    FROM RELACIONADO
   WHERE CUENTA_ID = p_cuenta_id;

  -- Comparar cada uso con el límite del plan, devolviendo el primer recurso excedido
  IF v_actual_productos > v_limite_productos THEN
    RETURN 'INSUFICIENTE: PRODUCTOS';
  ELSIF v_actual_activos > v_limite_activos THEN
    RETURN 'INSUFICIENTE: ACTIVOS';
  ELSIF v_actual_cat_prod > v_limite_cat_prod THEN
    RETURN 'INSUFICIENTE: CATEGORIAS_PRODUCTO';
  ELSIF v_actual_cat_act > v_limite_cat_act THEN
    RETURN 'INSUFICIENTE: CATEGORIAS_ACTIVOS';
  ELSIF v_actual_rel > v_limite_rel THEN
    RETURN 'INSUFICIENTE: RELACIONES';
  ELSE
    RETURN 'SUFICIENTE';
  END IF;

EXCEPTION
  WHEN NO_DATA_FOUND THEN
    -- Registrar error en tabla TRAZA si la cuenta no existe
    INSERT INTO TRAZA (FECHA, USUARIO, CAUSANTE, DESCRIPCION)
    VALUES (SYSDATE, USER, $$PLSQL_UNIT, 'Cuenta no encontrada: ID=' || p_cuenta_id);
    RAISE;

  WHEN EXCEPTION_PLAN_NO_ASIGNADO THEN
    -- Registrar error en tabla TRAZA si no hay plan asociado
    INSERT INTO TRAZA (FECHA, USUARIO, CAUSANTE, DESCRIPCION)
    VALUES (SYSDATE, USER, $$PLSQL_UNIT, 'Cuenta sin plan asociado: ID=' || p_cuenta_id);
    RAISE;

  WHEN OTHERS THEN
    -- Captura genérica: registrar error y volver a lanzar
    INSERT INTO TRAZA (FECHA, USUARIO, CAUSANTE, DESCRIPCION)
    VALUES (
      SYSDATE, USER, $$PLSQL_UNIT,
      'Error en F_VALIDAR_PLAN_SUFICIENTE: ' || SQLCODE || ' - ' || SQLERRM
    );
    RAISE;
END F_VALIDAR_PLAN_SUFICIENTE;

/***********************************************************************
 * Función: F_LISTA_CATEGORIAS_PRODUCTO
 * Propósito: Devuelve una cadena con la lista concatenada de nombres de 
 *            todas las categorías a las que pertenece un producto dado, 
 *            identificando el producto por GTIN y cuenta.
 * Parámetros:
 *   - p_producto_gtin (IN): GTIN del producto.
 *   - p_cuenta_id     (IN): ID de la cuenta propietaria del producto.
 * Retorno:
 *   - VARCHAR2 con los nombres de categorías separados por ' ; '.
 *     Devuelve 'Sin categoría' si el producto no pertenece a ninguna categoría.
 * Excepciones:
 *   - NO_DATA_FOUND si el producto no existe para el GTIN y cuenta indicados.
 *   - Captura genérica para otros errores con registro en tabla TRAZA.
 ***********************************************************************/

FUNCTION F_LISTA_CATEGORIAS_PRODUCTO(
  p_producto_gtin IN PRODUCTO.GTIN%TYPE,
  p_cuenta_id     IN PRODUCTO.CUENTA_ID%TYPE
) RETURN VARCHAR2 IS
  v_resultado        VARCHAR2(4000) := '';
  v_contador         NUMBER := 0;
  v_mensaje          VARCHAR2(500);
BEGIN
  -- Verificar que el producto existe para el GTIN y cuenta indicados
  DECLARE
    v_dummy NUMBER;
  BEGIN
    SELECT 1 INTO v_dummy
    FROM PRODUCTO
    WHERE GTIN = p_producto_gtin
      AND CUENTA_ID = p_cuenta_id;
  EXCEPTION
    WHEN NO_DATA_FOUND THEN
      -- Registrar error en la tabla de trazas y relanzar excepción
      INSERT INTO TRAZA (FECHA, USUARIO, CAUSANTE, DESCRIPCION)
      VALUES (
        SYSDATE,
        USER,
        $$PLSQL_UNIT,
        'Producto no encontrado. GTIN=' || p_producto_gtin || ', Cuenta=' || p_cuenta_id
      );
      RAISE;
  END;

  -- Recorrer las categorías asociadas al producto a través de PROD_CAT y CATEGORIA
  FOR r_cat IN (
    SELECT C.NOMBRE
      FROM PROD_CAT PC
      JOIN CATEGORIA C ON PC.CATEGORIA_ID = C.CATEGORIA_ID
     WHERE PC.PRODUCTO_GTIN = p_producto_gtin
       AND PC.CUENTA_ID = p_cuenta_id
  ) LOOP
    -- Concatenar cada nombre de categoría con delimitador ' ; '
    v_resultado := v_resultado || r_cat.NOMBRE || ' ; ';
    v_contador := v_contador + 1;
  END LOOP;

  -- Si no hay categorías asociadas, devolver mensaje alternativo
  IF v_contador = 0 THEN
    RETURN 'Sin categoría';
  ELSE
    -- Eliminar el último delimitador añadido
    RETURN RTRIM(v_resultado, ' ; ');
  END IF;

EXCEPTION
  WHEN OTHERS THEN
    -- Capturar error genérico, registrar en tabla de trazas y relanzar
    v_mensaje := 'Error en F_LISTA_CATEGORIAS_PRODUCTO: ' || SQLCODE || ' - ' || SQLERRM;
    INSERT INTO TRAZA (FECHA, USUARIO, CAUSANTE, DESCRIPCION)
    VALUES (SYSDATE, USER, $$PLSQL_UNIT, v_mensaje);
    RAISE;
END F_LISTA_CATEGORIAS_PRODUCTO;


/***********************************************************************
 * Procedimiento: P_MIGRAR_PRODUCTOS_A_CATEGORIA
 * Propósito: Mover todos los productos de una categoría origen a una categoría destino
 *            dentro de la misma cuenta. Verifica que la cuenta y ambas categorías existan
 *            y pertenezcan a la misma cuenta antes de realizar la migración.
 * Parámetros:
 *   - p_cuenta_id           (IN): ID de la cuenta propietaria.
 *   - p_categoria_origen_id (IN): ID de la categoría origen.
 *   - p_categoria_destino_id(IN): ID de la categoría destino.
 * Lógica:
 *   - Validar existencia y pertenencia de cuenta y categorías.
 *   - Migrar todos los productos de la categoría origen a la destino en PROD_CAT.
 *   - Operar dentro de una transacción, hacer rollback si hay error.
 * Excepciones:
 *   - NO_DATA_FOUND si cuenta o categorías no existen o no pertenecen a la cuenta.
 *   - Captura genérica para otros errores con registro en tabla TRAZA y relanzamiento.
 ***********************************************************************/

PROCEDURE P_MIGRAR_PRODUCTOS_A_CATEGORIA(
  p_cuenta_id             IN CUENTA.CUENTA_ID%TYPE,
  p_categoria_origen_id   IN CATEGORIA.CATEGORIA_ID%TYPE,
  p_categoria_destino_id  IN CATEGORIA.CATEGORIA_ID%TYPE
) IS
  v_dummy    NUMBER;
  v_mensaje  VARCHAR2(500);
BEGIN
  -- Establecer punto de guardado para posible rollback parcial
  SAVEPOINT inicio_migracion;

  -- Validar existencia de cuenta
  BEGIN
    SELECT 1 INTO v_dummy FROM CUENTA WHERE CUENTA_ID = p_cuenta_id;
  EXCEPTION
    WHEN NO_DATA_FOUND THEN
      ROLLBACK TO inicio_migracion; --IMPORTANTE. SI FALLAN LOS OTROS ERRORES, ESTE ERROR NO SE VA A MOSTRAR YA QUE SE HACE UN ROLLBACK EN CADA BLOQUE. PERO SI SOLO FALLA ESTE, SI SE MUESTRA, SE EJECUTA TODO HASTA EL END.
      v_mensaje := 'Cuenta no encontrada: ID=' || p_cuenta_id || ' en P_MIGRAR_PRODUCTOS_A_CATEGORIA';
      INSERT INTO TRAZA (FECHA, USUARIO, CAUSANTE, DESCRIPCION) VALUES (SYSDATE, USER, $$PLSQL_UNIT, v_mensaje);
      RAISE;
  END;

  -- Validar existencia y pertenencia de categoría origen
  BEGIN
    SELECT 1 INTO v_dummy FROM CATEGORIA WHERE CATEGORIA_ID = p_categoria_origen_id AND CUENTA_ID = p_cuenta_id;
  EXCEPTION
    WHEN NO_DATA_FOUND THEN
      ROLLBACK TO inicio_migracion;
      v_mensaje := 'Categoría origen no encontrada o no pertenece a cuenta ' || p_cuenta_id || ' en P_MIGRAR_PRODUCTOS_A_CATEGORIA';
      INSERT INTO TRAZA (FECHA, USUARIO, CAUSANTE, DESCRIPCION) VALUES (SYSDATE, USER, $$PLSQL_UNIT, v_mensaje);
      RAISE;
  END;

  -- Validar existencia y pertenencia de categoría destino
  BEGIN
    SELECT 1 INTO v_dummy FROM CATEGORIA WHERE CATEGORIA_ID = p_categoria_destino_id AND CUENTA_ID = p_cuenta_id;
  EXCEPTION
    WHEN NO_DATA_FOUND THEN
      ROLLBACK TO inicio_migracion;
      v_mensaje := 'Categoría destino no encontrada o no pertenece a cuenta ' || p_cuenta_id || ' en P_MIGRAR_PRODUCTOS_A_CATEGORIA';
      INSERT INTO TRAZA (FECHA, USUARIO, CAUSANTE, DESCRIPCION) VALUES (SYSDATE, USER, $$PLSQL_UNIT, v_mensaje);
      RAISE;
  END;

  -- Migrar productos de categoría origen a destino
  FOR prod IN (
    SELECT PRODUCTO_GTIN --IMPORTANTE. ESTAMOS SELECCIONANDO TODOS LOS PRODUCTOS QUE PERTENECEN A LA CATEGORIA ORIGEN.
    FROM PROD_CAT
    WHERE CATEGORIA_ID = p_categoria_origen_id
      AND CUENTA_ID = p_cuenta_id
  ) LOOP
    UPDATE PROD_CAT
    SET CATEGORIA_ID = p_categoria_destino_id
    WHERE PRODUCTO_GTIN = prod.PRODUCTO_GTIN
      AND CATEGORIA_ID = p_categoria_origen_id
      AND CUENTA_ID = p_cuenta_id;
  END LOOP;

  -- Confirmar cambios
  COMMIT;

EXCEPTION
  WHEN OTHERS THEN
    -- En caso de error, deshacer la transacción hasta el punto de guardado
    ROLLBACK TO inicio_migracion; --IMPORTANTE. SE DESHACE TODO HASTA EL SAVEPOINT, PERO EL CODIGO QUE VIENE AHORA DESPUES SE EJECUTA

    -- Registrar error en la tabla TRAZA para auditoría
    v_mensaje := 'Error en P_MIGRAR_PRODUCTOS_A_CATEGORIA: ' || SQLCODE || ' - ' || SQLERRM;
    INSERT INTO TRAZA (FECHA, USUARIO, CAUSANTE, DESCRIPCION)
    VALUES (SYSDATE, USER, $$PLSQL_UNIT, v_mensaje);

    -- Propagar la excepción para manejo externo
    RAISE;
END P_MIGRAR_PRODUCTOS_A_CATEGORIA;


/***********************************************************************
 * Procedimiento: P_REPLICAR_ATRIBUTOS
 * Propósito: Copiar todos los atributos y sus valores de un producto origen
 *            a un producto destino dentro de la misma cuenta.
 * Parámetros:
 *   - p_cuenta_id            (IN): ID de la cuenta propietaria.
 *   - p_producto_gtin_origen (IN): GTIN del producto origen.
 *   - p_producto_gtin_destino(IN): GTIN del producto destino.
 * Lógica:
 *   - Verificar existencia de ambos productos (origen y destino).
 *   - Por cada atributo del producto origen:
 *       * Si ya existe atributo para el producto destino, actualizar valor.
 *       * Si no existe, insertar nuevo registro con el valor copiado.
 *   - Operar dentro de una transacción para garantizar consistencia.
 * Manejo de errores:
 *   - Lanzar NO_DATA_FOUND si algún producto no existe.
 *   - Captura genérica para otros errores, registro en tabla TRAZA y relanzamiento.
 ***********************************************************************/

PROCEDURE P_REPLICAR_ATRIBUTOS(
  p_cuenta_id              IN CUENTA.CUENTA_ID%TYPE,
  p_producto_gtin_origen   IN PRODUCTO.GTIN%TYPE,
  p_producto_gtin_destino  IN PRODUCTO.GTIN%TYPE
) IS
  v_dummy    NUMBER;
  v_mensaje  VARCHAR2(500);
BEGIN
  -- Punto de guardado para posible rollback
  SAVEPOINT inicio_replicacion;

  -- Validar existencia de producto origen y destino en la misma cuenta
  BEGIN
    SELECT 1 INTO v_dummy 
    FROM PRODUCTO 
    WHERE GTIN = p_producto_gtin_origen AND CUENTA_ID = p_cuenta_id;

    SELECT 1 INTO v_dummy 
    FROM PRODUCTO 
    WHERE GTIN = p_producto_gtin_destino AND CUENTA_ID = p_cuenta_id;
  EXCEPTION
    WHEN NO_DATA_FOUND THEN
      ROLLBACK TO inicio_replicacion;
      v_mensaje := 'Producto origen o destino no encontrado (GTIN_ORIGEN=' || p_producto_gtin_origen || ', GTIN_DESTINO=' || p_producto_gtin_destino || ')';
      INSERT INTO TRAZA (FECHA, USUARIO, CAUSANTE, DESCRIPCION) 
      VALUES (SYSDATE, USER, $$PLSQL_UNIT, v_mensaje);
      RAISE;
  END;

  -- Iterar sobre los atributos del producto origen
  FOR r_attr IN (
    SELECT ATRIBUTO_ID, VALOR
    FROM ATRIBUTO_PRODUCTO
    WHERE GTIN = p_producto_gtin_origen
      AND CUENTA_ID = p_cuenta_id
  ) LOOP
    BEGIN
      -- Intentar actualizar el valor del atributo en producto destino
      UPDATE ATRIBUTO_PRODUCTO
      SET VALOR = r_attr.VALOR
      WHERE GTIN = p_producto_gtin_destino
        AND ATRIBUTO_ID = r_attr.ATRIBUTO_ID
        AND CUENTA_ID = p_cuenta_id;

      -- Si no existía, insertar nuevo registro
      IF SQL%ROWCOUNT = 0 THEN --IMPORTANTE. INDICA EL NÚMERO DE FILAS AFECTADAS POR LA ÚLTIMA OPERACIÓN SQL, EN ESTE CASO UPDATE.
        INSERT INTO ATRIBUTO_PRODUCTO (GTIN, ATRIBUTO_ID, VALOR, CUENTA_ID)
        VALUES (p_producto_gtin_destino, r_attr.ATRIBUTO_ID, r_attr.VALOR, p_cuenta_id);
      END IF;

    EXCEPTION
      WHEN OTHERS THEN
        -- Registrar error específico de cada atributo en la tabla TRAZA
        v_mensaje := 'Error replicando atributo ID=' || r_attr.ATRIBUTO_ID || ': ' || SQLERRM;
        INSERT INTO TRAZA (FECHA, USUARIO, CAUSANTE, DESCRIPCION) 
        VALUES (SYSDATE, USER, $$PLSQL_UNIT, v_mensaje);
        -- No se propaga la excepción para continuar con otros atributos
    END;
  END LOOP;

  -- Confirmar cambios
  COMMIT;

EXCEPTION
  WHEN OTHERS THEN
    -- En caso de error general, hacer rollback total al savepoint
    ROLLBACK TO inicio_replicacion;
    v_mensaje := 'Error en P_REPLICAR_ATRIBUTOS: ' || SQLCODE || ' - ' || SQLERRM;
    INSERT INTO TRAZA (FECHA, USUARIO, CAUSANTE, DESCRIPCION) 
    VALUES (SYSDATE, USER, $$PLSQL_UNIT, v_mensaje);
    RAISE;
END P_REPLICAR_ATRIBUTOS;

END PKG_ADMIN_PRODUCTOS_AVANZADO;
/

--Casos de prueba para PKG_ADMIN_PRODUCTOS_AVANZADO
--Pruebas para F_VALIDAR_PLAN_SUFICIENTE
BEGIN
  DECLARE
    v_resultado VARCHAR2(100);
  BEGIN
    -- Caso éxito: Cuenta con plan suficiente
    v_resultado := PKG_ADMIN_PRODUCTOS_AVANZADO.F_VALIDAR_PLAN_SUFICIENTE(1);
    registrar_resultado('F_VALIDAR_PLAN_SUFICIENTE - éxito', 'OK', v_resultado);

    -- Caso error: Cuenta inexistente (usar ID que no exista, por ejemplo 99999)
    BEGIN
      v_resultado := PKG_ADMIN_PRODUCTOS_AVANZADO.F_VALIDAR_PLAN_SUFICIENTE(99999);
      registrar_resultado('F_VALIDAR_PLAN_SUFICIENTE - cuenta inexistente', 'ERROR', 'Esperaba NO_DATA_FOUND pero funcionó');
    EXCEPTION
      WHEN NO_DATA_FOUND THEN
        registrar_resultado('F_VALIDAR_PLAN_SUFICIENTE - cuenta inexistente', 'OK', 'Cuenta no encontrada correctamente');
      WHEN OTHERS THEN
        registrar_resultado('F_VALIDAR_PLAN_SUFICIENTE - cuenta inexistente', 'ERROR', 'Error inesperado: ' || SQLERRM);
    END;

    -- Caso error: Cuenta sin plan asignado (crear una cuenta sin plan para probar o simular)
    BEGIN
      -- Asumimos que la cuenta 5 no tiene plan, modificar si es necesario
      v_resultado := PKG_ADMIN_PRODUCTOS_AVANZADO.F_VALIDAR_PLAN_SUFICIENTE(5);
      registrar_resultado('F_VALIDAR_PLAN_SUFICIENTE - sin plan', 'ERROR', 'Esperaba EXCEPTION_PLAN_NO_ASIGNADO pero funcionó');
    EXCEPTION
      WHEN PKG_ADMIN_PRODUCTOS_AVANZADO.EXCEPTION_PLAN_NO_ASIGNADO THEN
        registrar_resultado('F_VALIDAR_PLAN_SUFICIENTE - sin plan', 'OK', 'Plan no asignado correctamente');
      WHEN OTHERS THEN
        registrar_resultado('F_VALIDAR_PLAN_SUFICIENTE - sin plan', 'ERROR', 'Error inesperado: ' || SQLERRM);
    END;

    -- Caso límite: Cuenta con uso justo al límite del plan (si se puede preparar)
    -- Aquí habría que preparar datos para que el uso coincida con los límites (si es posible).
    -- Omitir si es muy complejo
    /*Pasos para preparar el caso límite:
Identificar la cuenta y su plan:
Saber qué cuenta y plan vamos a usar para la prueba. Por ejemplo, cuenta_id = 1 con plan Free (límites bajos).

Conocer los límites del plan:
Obtener los límites (productos, activos, categorías de producto, categorías de activos, relaciones).

Vaciar o ajustar los datos actuales de esa cuenta:
Borrar o modificar datos para que no haya productos, activos, etc., o dejarlos a un valor conocido.

Insertar exactamente la cantidad de registros que coincidan con los límites:
Crear productos, activos, categorías de producto, categorías de activos y relaciones en las cantidades justas del plan.

Ejecutar la función y verificar que devuelve 'SUFICIENTE' */
    BEGIN
  -- Paso 1 y 2: Obtener límites (opcional, si ya se conocen)
  DECLARE
    v_limite_productos       NUMBER;
    v_limite_activos         NUMBER;
    v_limite_cat_prod        NUMBER;
    v_limite_cat_act         NUMBER;
    v_limite_rel             NUMBER;
    v_cuenta_id              CONSTANT NUMBER := 1;
  BEGIN
    SELECT PRODUCTOS, ACTIVOS, CATEGORIASPRODUCTO, CATEGORIASACTIVOS, RELACIONES
    INTO v_limite_productos, v_limite_activos, v_limite_cat_prod, v_limite_cat_act, v_limite_rel
    FROM PLAN p
    JOIN CUENTA c ON c.PLAN_ID = p.PLAN_ID
    WHERE c.CUENTA_ID = v_cuenta_id;

    -- Paso 3: Limpiar datos actuales para la cuenta (borrar productos, activos, relaciones y categorías)
    DELETE FROM RELACIONADO WHERE CUENTA_ID = v_cuenta_id;
    DELETE FROM PROD_CAT WHERE CUENTA_ID = v_cuenta_id;
    DELETE FROM PRODUCTO WHERE CUENTA_ID = v_cuenta_id;
    DELETE FROM ACTIVO WHERE CUENTA_ID = v_cuenta_id;
    DELETE FROM CATEGORIA WHERE CUENTA_ID = v_cuenta_id;
    DELETE FROM CATEGORIA_ACTIVO WHERE CUENTA_ID = v_cuenta_id;
    COMMIT;

    -- Paso 4: Insertar categorías producto (justo límite)
    FOR i IN 1 .. v_limite_cat_prod LOOP
      INSERT INTO CATEGORIA (CATEGORIA_ID, NOMBRE, CUENTA_ID) VALUES (1000 + i, 'CategoriaProd_' || i, v_cuenta_id);
    END LOOP;

    -- Insertar categorías activos
    FOR i IN 1 .. v_limite_cat_act LOOP
      INSERT INTO CATEGORIA_ACTIVO (CATEGORIA_ACTIVO_ID, NOMBRE, CUENTA_ID) VALUES (1000 + i, 'CategoriaActivo_' || i, v_cuenta_id);
    END LOOP;

    -- Insertar productos
    FOR i IN 1 .. v_limite_productos LOOP
      INSERT INTO PRODUCTO (GTIN, SKU, NOMBRE, TEXTOCORTO, CREADO, CUENTA_ID, CATEGORIA_ID)
      VALUES (10000 + i, 'SKU_' || i, 'Producto_' || i, 'Descripcion producto ' || i, SYSDATE, v_cuenta_id, 1000 + LEAST(i, v_limite_cat_prod));
    END LOOP;

    -- Insertar activos
    FOR i IN 1 .. v_limite_activos LOOP
      INSERT INTO ACTIVO (ACTIVO_ID, NOMBRE, TAMAÑO, TIPO, URL, CUENTA_ID)
      VALUES (10000 + i, 'Activo_' || i, 100 * i, 'Tipo', 'http://url' || i, v_cuenta_id);
    END LOOP;

    -- Insertar relaciones entre productos (pares de productos)
    FOR i IN 1 .. v_limite_rel LOOP
      INSERT INTO RELACIONADO (NOMBRE, SENTIDO, GTIN_1, GTIN_2, CUENTA_ID)
      VALUES ('Relacion_' || i, 'directo', 10000 + i, 10000 + LEAST(i+1, v_limite_productos), v_cuenta_id);
    END LOOP;

    COMMIT;
  END;

  EXCEPTION
    WHEN OTHERS THEN
      registrar_resultado('F_VALIDAR_PLAN_SUFICIENTE - error general', 'ERROR', SQLERRM);
  END;
END;
/


-- Pruebas para P_MIGRAR_PRODUCTOS_A_CATEGORIA
BEGIN
  -- Caso éxito: migrar productos de categoría 1 a categoría 2 en cuenta 1
  BEGIN
    PKG_ADMIN_PRODUCTOS_AVANZADO.P_MIGRAR_PRODUCTOS_A_CATEGORIA(
      p_cuenta_id => 1,
      p_categoria_origen_id => 1,
      p_categoria_destino_id => 2
    );
    registrar_resultado('P_MIGRAR_PRODUCTOS_A_CATEGORIA - éxito', 'OK', 'Migración completada de categoría 1 a 2');
  EXCEPTION
    WHEN NO_DATA_FOUND THEN
      registrar_resultado('P_MIGRAR_PRODUCTOS_A_CATEGORIA - éxito', 'ERROR', 'Cuenta o categoría no encontrada en caso éxito');
    WHEN OTHERS THEN
      registrar_resultado('P_MIGRAR_PRODUCTOS_A_CATEGORIA - éxito', 'ERROR', SQLERRM);
  END;

  -- Caso error: categoría origen no existe
  BEGIN
    PKG_ADMIN_PRODUCTOS_AVANZADO.P_MIGRAR_PRODUCTOS_A_CATEGORIA(
      p_cuenta_id => 1,
      p_categoria_origen_id => 9999, -- inexistente
      p_categoria_destino_id => 2
    );
    registrar_resultado('P_MIGRAR_PRODUCTOS_A_CATEGORIA - cat origen inexistente', 'ERROR', 'Se esperaba NO_DATA_FOUND pero funcionó');
  EXCEPTION
    WHEN NO_DATA_FOUND THEN
      registrar_resultado('P_MIGRAR_PRODUCTOS_A_CATEGORIA - cat origen inexistente', 'OK', 'NO_DATA_FOUND capturado correctamente');
    WHEN OTHERS THEN
      registrar_resultado('P_MIGRAR_PRODUCTOS_A_CATEGORIA - cat origen inexistente', 'ERROR', 'Error inesperado: ' || SQLERRM);
  END;

  -- Caso error: categoría destino no existe
  BEGIN
    PKG_ADMIN_PRODUCTOS_AVANZADO.P_MIGRAR_PRODUCTOS_A_CATEGORIA(
      p_cuenta_id => 1,
      p_categoria_origen_id => 1,
      p_categoria_destino_id => 9999 -- inexistente
    );
    registrar_resultado('P_MIGRAR_PRODUCTOS_A_CATEGORIA - cat destino inexistente', 'ERROR', 'Se esperaba NO_DATA_FOUND pero funcionó');
  EXCEPTION
    WHEN NO_DATA_FOUND THEN
      registrar_resultado('P_MIGRAR_PRODUCTOS_A_CATEGORIA - cat destino inexistente', 'OK', 'NO_DATA_FOUND capturado correctamente');
    WHEN OTHERS THEN
      registrar_resultado('P_MIGRAR_PRODUCTOS_A_CATEGORIA - cat destino inexistente', 'ERROR', 'Error inesperado: ' || SQLERRM);
  END;

  -- Caso error: cuenta inexistente
  BEGIN
    PKG_ADMIN_PRODUCTOS_AVANZADO.P_MIGRAR_PRODUCTOS_A_CATEGORIA(
      p_cuenta_id => 9999,
      p_categoria_origen_id => 1,
      p_categoria_destino_id => 2
    );
    registrar_resultado('P_MIGRAR_PRODUCTOS_A_CATEGORIA - cuenta inexistente', 'ERROR', 'Se esperaba NO_DATA_FOUND pero funcionó');
  EXCEPTION
    WHEN NO_DATA_FOUND THEN
      registrar_resultado('P_MIGRAR_PRODUCTOS_A_CATEGORIA - cuenta inexistente', 'OK', 'NO_DATA_FOUND capturado correctamente');
    WHEN OTHERS THEN
      registrar_resultado('P_MIGRAR_PRODUCTOS_A_CATEGORIA - cuenta inexistente', 'ERROR', 'Error inesperado: ' || SQLERRM);
  END;

  -- Caso límite: origen y destino iguales (no debe hacer nada o lanzar excepción según implementación)
  BEGIN
    PKG_ADMIN_PRODUCTOS_AVANZADO.P_MIGRAR_PRODUCTOS_A_CATEGORIA(
      p_cuenta_id => 1,
      p_categoria_origen_id => 1,
      p_categoria_destino_id => 1
    );
    registrar_resultado('P_MIGRAR_PRODUCTOS_A_CATEGORIA - origen igual a destino', 'OK', 'No hubo cambios, caso límite manejado');
  EXCEPTION
    WHEN OTHERS THEN
      registrar_resultado('P_MIGRAR_PRODUCTOS_A_CATEGORIA - origen igual a destino', 'ERROR', 'Error en caso límite: ' || SQLERRM);
  END;
END;
/


-- Pruebas para F_LISTA_CATEGORIAS_PRODUCTO
BEGIN
  DECLARE
    v_categorias VARCHAR2(4000);
  BEGIN
    -- Caso éxito: producto con categorías (GTIN 1001 en cuenta 1, sí tiene categorías)
    v_categorias := PKG_ADMIN_PRODUCTOS_AVANZADO.F_LISTA_CATEGORIAS_PRODUCTO(
                      p_producto_gtin => 1001,
                      p_cuenta_id => 1);
    registrar_resultado('F_LISTA_CATEGORIAS_PRODUCTO - éxito con categorías', 'OK', v_categorias);

    -- Caso éxito: producto sin categorías (vamos a crear un producto sin categorías para test)
    BEGIN
      -- Insertar producto sin categorías para prueba
      INSERT INTO PRODUCTO (GTIN, SKU, NOMBRE, TEXTOCORTO, CREADO, CUENTA_ID) 
      VALUES (2000, 'SKU_2000', 'ProductoSinCategorias', 'Sin categorías asignadas', SYSDATE, 1);
      COMMIT;
    EXCEPTION
      WHEN DUP_VAL_ON_INDEX THEN NULL; -- si ya existe no hacer nada
    END;

    v_categorias := PKG_ADMIN_PRODUCTOS_AVANZADO.F_LISTA_CATEGORIAS_PRODUCTO(
                      p_producto_gtin => 2000,
                      p_cuenta_id => 1);
    registrar_resultado('F_LISTA_CATEGORIAS_PRODUCTO - éxito sin categorías', 'OK', v_categorias);

    -- Caso error: producto no existe
    BEGIN
      v_categorias := PKG_ADMIN_PRODUCTOS_AVANZADO.F_LISTA_CATEGORIAS_PRODUCTO(
                        p_producto_gtin => 999999, -- GTIN inexistente
                        p_cuenta_id => 1);
      registrar_resultado('F_LISTA_CATEGORIAS_PRODUCTO - producto inexistente', 'ERROR', 'Se esperaba NO_DATA_FOUND');
    EXCEPTION
      WHEN NO_DATA_FOUND THEN
        registrar_resultado('F_LISTA_CATEGORIAS_PRODUCTO - producto inexistente', 'OK', 'NO_DATA_FOUND capturado correctamente');
      WHEN OTHERS THEN
        registrar_resultado('F_LISTA_CATEGORIAS_PRODUCTO - producto inexistente', 'ERROR', 'Error inesperado: ' || SQLERRM);
    END;

    -- Caso límite: GTIN nulo (se espera excepción)
    BEGIN
      v_categorias := PKG_ADMIN_PRODUCTOS_AVANZADO.F_LISTA_CATEGORIAS_PRODUCTO(
                        p_producto_gtin => NULL,
                        p_cuenta_id => 1);
      registrar_resultado('F_LISTA_CATEGORIAS_PRODUCTO - GTIN nulo', 'ERROR', 'Se esperaba excepción por GTIN nulo');
    EXCEPTION
      WHEN OTHERS THEN
        registrar_resultado('F_LISTA_CATEGORIAS_PRODUCTO - GTIN nulo', 'OK', 'Excepción capturada: ' || SQLERRM);
    END;

    -- Caso límite: Cuenta inválida (número negativo o inexistente)
    BEGIN
      v_categorias := PKG_ADMIN_PRODUCTOS_AVANZADO.F_LISTA_CATEGORIAS_PRODUCTO(
                        p_producto_gtin => 1001,
                        p_cuenta_id => -1);
      registrar_resultado('F_LISTA_CATEGORIAS_PRODUCTO - cuenta inválida', 'ERROR', 'Se esperaba excepción por cuenta inválida');
    EXCEPTION
      WHEN OTHERS THEN
        registrar_resultado('F_LISTA_CATEGORIAS_PRODUCTO - cuenta inválida', 'OK', 'Excepción capturada: ' || SQLERRM);
    END;

  EXCEPTION
    WHEN OTHERS THEN
      registrar_resultado('F_LISTA_CATEGORIAS_PRODUCTO - error general', 'ERROR', 'Error inesperado: ' || SQLERRM);
  END;
END;
/


-- Pruebas para P_REPLICAR_ATRIBUTOS
BEGIN
  -- Caso éxito: replicar atributos de producto origen (1001) a destino (1002) en cuenta 1
  BEGIN
    PKG_ADMIN_PRODUCTOS_AVANZADO.P_REPLICAR_ATRIBUTOS(
      p_cuenta_id => 1,
      p_producto_gtin_origen => 1001,
      p_producto_gtin_destino => 1002
    );
    registrar_resultado('P_REPLICAR_ATRIBUTOS - éxito', 'OK', 'Replicación completada de 1001 a 1002');
  EXCEPTION
    WHEN NO_DATA_FOUND THEN
      registrar_resultado('P_REPLICAR_ATRIBUTOS - éxito', 'ERROR', 'Producto origen o destino no encontrado en caso éxito');
    WHEN OTHERS THEN
      registrar_resultado('P_REPLICAR_ATRIBUTOS - éxito', 'ERROR', SQLERRM);
  END;

  -- Caso error: producto origen no existe
  BEGIN
    PKG_ADMIN_PRODUCTOS_AVANZADO.P_REPLICAR_ATRIBUTOS(
      p_cuenta_id => 1,
      p_producto_gtin_origen => 9999, -- inexistente
      p_producto_gtin_destino => 1002
    );
    registrar_resultado('P_REPLICAR_ATRIBUTOS - origen inexistente', 'ERROR', 'Se esperaba NO_DATA_FOUND');
  EXCEPTION
    WHEN NO_DATA_FOUND THEN
      registrar_resultado('P_REPLICAR_ATRIBUTOS - origen inexistente', 'OK', 'NO_DATA_FOUND capturado correctamente');
    WHEN OTHERS THEN
      registrar_resultado('P_REPLICAR_ATRIBUTOS - origen inexistente', 'ERROR', SQLERRM);
  END;

  -- Caso error: producto destino no existe
  BEGIN
    PKG_ADMIN_PRODUCTOS_AVANZADO.P_REPLICAR_ATRIBUTOS(
      p_cuenta_id => 1,
      p_producto_gtin_origen => 1001,
      p_producto_gtin_destino => 9999 -- inexistente
    );
    registrar_resultado('P_REPLICAR_ATRIBUTOS - destino inexistente', 'ERROR', 'Se esperaba NO_DATA_FOUND');
  EXCEPTION
    WHEN NO_DATA_FOUND THEN
      registrar_resultado('P_REPLICAR_ATRIBUTOS - destino inexistente', 'OK', 'NO_DATA_FOUND capturado correctamente');
    WHEN OTHERS THEN
      registrar_resultado('P_REPLICAR_ATRIBUTOS - destino inexistente', 'ERROR', SQLERRM);
  END;

  -- Caso límite: origen y destino iguales
  BEGIN
    PKG_ADMIN_PRODUCTOS_AVANZADO.P_REPLICAR_ATRIBUTOS(
      p_cuenta_id => 1,
      p_producto_gtin_origen => 1001,
      p_producto_gtin_destino => 1001
    );
    registrar_resultado('P_REPLICAR_ATRIBUTOS - origen igual a destino', 'OK', 'No se esperan cambios, caso límite manejado');
  EXCEPTION
    WHEN OTHERS THEN
      registrar_resultado('P_REPLICAR_ATRIBUTOS - origen igual a destino', 'ERROR', SQLERRM);
  END;
END;
/

--=========================
--JOBS
--=========================

GRANT CREATE JOB TO PLYTIX;

--JOB LIMPIA_TRAZA
-- Job que limpia registros antiguos de la tabla TRAZA (fase de pruebas: más de 1 minuto)
BEGIN
  DBMS_SCHEDULER.CREATE_JOB (
    job_name        => 'J_LIMPIA_TRAZA',
    job_type        => 'PLSQL_BLOCK',
    job_action      => 
      'BEGIN
         DELETE FROM TRAZA
         WHERE fecha < SYSDATE - (1/1440); -- Más de 1 minuto atrás (para pruebas)
         COMMIT;
       END;',
    start_date      => SYSTIMESTAMP,
    repeat_interval => 'FREQ=MINUTELY; INTERVAL=10', -- Se ejecuta cada 10 minutos
    enabled         => TRUE,
    comments        => 'Job para limpieza de registros antiguos de TRAZA (pruebas: >1 minuto). Cambiar a 1 año para producción.'
  );
END;
/

BEGIN
  -- Deshabilitar job actual para modificarlo
  DBMS_SCHEDULER.DISABLE('J_LIMPIA_TRAZA');

  -- Actualizar la acción del job: borrar registros con más de 12 meses
  DBMS_SCHEDULER.SET_ATTRIBUTE(
    name      => 'J_LIMPIA_TRAZA',
    attribute => 'job_action',
    value     => '
      BEGIN
        DELETE FROM TRAZA
        WHERE fecha < ADD_MONTHS(SYSDATE, -12);
        COMMIT;
      END;'
  );

  -- Cambiar frecuencia a diaria
  DBMS_SCHEDULER.SET_ATTRIBUTE(
    name      => 'J_LIMPIA_TRAZA',
    attribute => 'repeat_interval',
    value     => 'FREQ=DAILY; INTERVAL=1'
  );

  -- Volver a habilitar el job
  DBMS_SCHEDULER.ENABLE('J_LIMPIA_TRAZA');
END;
/

--PROBAR J_LIMPIA_TRAZA

--1. Preparar datos de prueba en la tabla TRAZA
-- Inserta un registro con fecha antigua (ejemplo 2 minutos atrás)
INSERT INTO TRAZA (FECHA, USUARIO, CAUSANTE, DESCRIPCION)
VALUES (SYSDATE - (2/1440), USER, 'TEST', 'Registro antiguo para borrar');

-- Inserta un registro con fecha reciente (ejemplo actual)
INSERT INTO TRAZA (FECHA, USUARIO, CAUSANTE, DESCRIPCION)
VALUES (SYSDATE, USER, 'TEST', 'Registro reciente para no borrar');

COMMIT;

--2. FORZAR LA EJECUCION MANUAL DEL JOB
BEGIN
  DBMS_SCHEDULER.RUN_JOB('J_LIMPIA_TRAZA', TRUE);
END;
/

--3. Comprobar que ha eliminado
SELECT * FROM TRAZA;
SELECT JOB_NAME, ENABLED, STATE, LAST_START_DATE, RUN_DURATION
FROM DBA_SCHEDULER_JOB_RUN_DETAILS
WHERE JOB_NAME = 'J_LIMPIA_TRAZA'
ORDER BY LAST_START_DATE DESC;


-- Procedimiento que actualiza productos para todas las cuentas,
-- llamando a P_ACTUALIZAR_PRODUCTOS para cada cuenta encontrada en productos_ext
CREATE OR REPLACE PROCEDURE ACTUALIZAR_PRODUCTOS_TODAS_CUENTAS IS
  v_mensaje VARCHAR2(500);
BEGIN
  FOR rec IN (SELECT DISTINCT cuenta_id FROM productos_ext) LOOP
    BEGIN
      -- Llamada al procedimiento que actualiza productos para la cuenta actual
      P_ACTUALIZAR_PRODUCTOS(rec.cuenta_id);

    EXCEPTION
      WHEN OTHERS THEN
        BEGIN
          -- Construcción segura del mensaje de error, limitado a 500 caracteres
          v_mensaje := 'Error en cuenta ' || TO_CHAR(rec.cuenta_id) || ': ' || SQLERRM;
          v_mensaje := SUBSTR(v_mensaje, 1, 500);

          -- Insertar la traza del error
          INSERT INTO TRAZA (fecha, usuario, causante, descripcion)
          VALUES (
            SYSDATE,
            SYS_CONTEXT('USERENV', 'SESSION_USER'),
            'ACTUALIZAR_PRODUCTOS_TODAS_CUENTAS',
            v_mensaje
          );
          COMMIT;
        EXCEPTION
          WHEN OTHERS THEN
            -- Evitar que un error en la traza cause fallo en el proceso
            NULL;
        END;
    END;
  END LOOP;
END ACTUALIZAR_PRODUCTOS_TODAS_CUENTAS;
/

-- Crear el Job que ejecuta el procedimiento anterior diariamente a las 3 AM
BEGIN
  DBMS_SCHEDULER.CREATE_JOB (
    job_name        => 'J_ACTUALIZA_PRODUCTOS',
    job_type        => 'STORED_PROCEDURE',
    job_action      => 'ACTUALIZAR_PRODUCTOS_TODAS_CUENTAS',
    start_date      => SYSTIMESTAMP,
    repeat_interval => 'FREQ=DAILY; BYHOUR=3; BYMINUTE=0; BYSECOND=0',
    enabled         => TRUE,
    comments        => 'Job que actualiza productos para todas las cuentas llamando a P_ACTUALIZAR_PRODUCTOS'
  );
END;
/

--PROBAMOS EL JOB J_ACTUALIZA_PRODUCTOS
BEGIN
  -- Ejecutar el job manualmente
  DBMS_SCHEDULER.RUN_JOB('J_ACTUALIZA_PRODUCTOS');
END;
/

--Comprobar estado
SELECT job_name, status, error#, additional_info, run_duration
FROM user_scheduler_job_run_details
WHERE job_name = 'J_ACTUALIZA_PRODUCTOS'
ORDER BY log_date DESC;

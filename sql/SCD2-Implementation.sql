USE DATABASE EMPLOYEE_DB;

CREATE OR REPLACE PROCEDURE GOLD.PROCESS_SCD2()

RETURNS VARCHAR

LANGUAGE SQL

EXECUTE AS OWNER

AS

$$

BEGIN

    BEGIN TRANSACTION;

    -- STEP 1: Expire old versions of updated employees

    UPDATE GOLD.DIM_EMPLOYEE T

    SET

        END_DATE = S.EFFECTIVE_DATE,

        IS_CURRENT = FALSE

    FROM SILVER.EMPLOYEE_STREAM S

    WHERE T.EMPLOYEE_ID = S.EMPLOYEE_ID

        AND T.IS_CURRENT = TRUE

        AND S.METADATA$ACTION = 'INSERT'

        AND S.METADATA$ISUPDATE = TRUE;


    -- STEP 2: Expire physically deleted employees

    UPDATE GOLD.DIM_EMPLOYEE T

    SET

        END_DATE = CURRENT_DATE(),

        IS_CURRENT = FALSE

    FROM SILVER.EMPLOYEE_STREAM S

    WHERE T.EMPLOYEE_ID = S.EMPLOYEE_ID

        AND T.IS_CURRENT = TRUE

        AND S.METADATA$ACTION = 'DELETE'

        AND S.METADATA$ISUPDATE = FALSE;


    -- STEP 3: Insert new employees and updated versions

    INSERT INTO GOLD.DIM_EMPLOYEE (

        EMPLOYEE_ID,

        FIRST_NAME,

        LAST_NAME,

        DEPARTMENT,

        JOB_TITLE,

        CITY,

        ANNUAL_SALARY,

        HIRE_DATE,

        EMPLOYMENT_STATUS,

        START_DATE,

        END_DATE,

        IS_CURRENT,

        SOURCE_FILE,

        LOAD_TIMESTAMP

    )

    SELECT

        EMPLOYEE_ID,

        FIRST_NAME,

        LAST_NAME,

        DEPARTMENT,

        JOB_TITLE,

        CITY,

        ANNUAL_SALARY,

        HIRE_DATE,

        EMPLOYMENT_STATUS,

        EFFECTIVE_DATE,

        NULL,

        TRUE,

        SOURCE_FILE,

        CURRENT_TIMESTAMP()

    FROM SILVER.EMPLOYEE_STREAM

    WHERE METADATA$ACTION = 'INSERT';


    -- STEP 4: Commit changes and advance stream offset

    COMMIT;

    RETURN 'SCD Type 2 processed successfully';


-- STEP 5: Handle failures

EXCEPTION

    WHEN OTHER THEN

        ROLLBACK;

        RAISE;

END;

$$;

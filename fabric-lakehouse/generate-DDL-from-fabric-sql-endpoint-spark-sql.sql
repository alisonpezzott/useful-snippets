/* ============================================================
   GERADOR DE DDL — FORMATO SPARK SQL

   Executar no SQL Analytics Endpoint do Lakehouse.

   O resultado deve ser executado em um Notebook usando:
   %%sql
============================================================ */

WITH ColumnDefinitions AS
(
    SELECT
        s.name AS SchemaName,
        t.name AS TableName,
        c.column_id,

        CAST(
            '`' +
            REPLACE(c.name, '`', '``') +
            '` ' +

            CASE
                /* Textos */
                WHEN ty.name IN
                (
                    'varchar',
                    'nvarchar',
                    'char',
                    'nchar',
                    'text',
                    'ntext',
                    'xml',
                    'uniqueidentifier'
                )
                    THEN 'STRING'

                /* Inteiros */
                WHEN ty.name = 'tinyint'
                    THEN 'TINYINT'

                WHEN ty.name = 'smallint'
                    THEN 'SMALLINT'

                WHEN ty.name = 'int'
                    THEN 'INT'

                WHEN ty.name = 'bigint'
                    THEN 'BIGINT'

                /* Booleano */
                WHEN ty.name = 'bit'
                    THEN 'BOOLEAN'

                /* Ponto flutuante */
                WHEN ty.name = 'real'
                    THEN 'FLOAT'

                WHEN ty.name = 'float'
                    THEN 'DOUBLE'

                /* Decimal */
                WHEN ty.name IN
                (
                    'decimal',
                    'numeric'
                )
                THEN
                    'DECIMAL(' +
                    CAST(c.precision AS VARCHAR(10)) +
                    ',' +
                    CAST(c.scale AS VARCHAR(10)) +
                    ')'

                WHEN ty.name = 'money'
                    THEN 'DECIMAL(19,4)'

                WHEN ty.name = 'smallmoney'
                    THEN 'DECIMAL(10,4)'

                /* Data */
                WHEN ty.name = 'date'
                    THEN 'DATE'

                /* Data e hora */
                WHEN ty.name IN
                (
                    'datetime',
                    'smalldatetime',
                    'datetime2',
                    'datetimeoffset'
                )
                    THEN 'TIMESTAMP'

                /*
                   Spark não possui um tipo TIME equivalente
                   ao TIME do SQL Server.
                */
                WHEN ty.name = 'time'
                    THEN 'STRING'

                /* Binários */
                WHEN ty.name IN
                (
                    'binary',
                    'varbinary',
                    'image',
                    'timestamp',
                    'rowversion'
                )
                    THEN 'BINARY'

                /* Fallback */
                ELSE UPPER(ty.name)
            END +

            /*
               Colunas Spark são nullable por padrão.
               NOT NULL é preservado apenas quando existir
               explicitamente no metadado.
            */
            CASE
                WHEN c.is_nullable = 0
                    THEN ' NOT NULL'
                ELSE ''
            END

            AS VARCHAR(MAX)
        ) AS ColumnDefinition

    FROM sys.tables AS t

    INNER JOIN sys.schemas AS s
        ON s.schema_id = t.schema_id

    INNER JOIN sys.columns AS c
        ON c.object_id = t.object_id

    INNER JOIN sys.types AS ty
        ON ty.user_type_id = c.user_type_id

    WHERE
        t.is_ms_shipped = 0
        AND s.name NOT IN
        (
            'sys',
            'INFORMATION_SCHEMA'
        )
),

SchemaDefinitions AS
(
    SELECT DISTINCT
        s.name AS SchemaName,

        CAST(
            'CREATE SCHEMA IF NOT EXISTS `' +
            REPLACE(s.name, '`', '``') +
            '`;'
            AS VARCHAR(MAX)
        ) AS DDLStatement

    FROM sys.schemas AS s

    INNER JOIN sys.tables AS t
        ON t.schema_id = s.schema_id

    WHERE
        t.is_ms_shipped = 0
        AND s.name NOT IN
        (
            'sys',
            'INFORMATION_SCHEMA'
        )
),

TableDefinitions AS
(
    SELECT
        SchemaName,
        TableName,

        CAST(
            'CREATE TABLE IF NOT EXISTS `' +
            REPLACE(SchemaName, '`', '``') +
            '`.`' +
            REPLACE(TableName, '`', '``') +
            '`' +
            CHAR(13) + CHAR(10) +

            '(' +
            CHAR(13) + CHAR(10) +

            STRING_AGG(
                CAST(
                    '    ' + ColumnDefinition
                    AS VARCHAR(MAX)
                ),
                ',' + CHAR(13) + CHAR(10)
            ) WITHIN GROUP
            (
                ORDER BY column_id
            ) +

            CHAR(13) + CHAR(10) +
            ')' +
            CHAR(13) + CHAR(10) +
            'USING DELTA;'

            AS VARCHAR(MAX)
        ) AS DDLStatement

    FROM ColumnDefinitions

    GROUP BY
        SchemaName,
        TableName
),

CompleteScript AS
(
    SELECT
        1 AS SectionOrder,
        SchemaName,
        '' AS TableName,
        DDLStatement

    FROM SchemaDefinitions

    UNION ALL

    SELECT
        2 AS SectionOrder,
        SchemaName,
        TableName,
        DDLStatement

    FROM TableDefinitions
)

SELECT
    STRING_AGG(
        CAST(DDLStatement AS VARCHAR(MAX)),
        CHAR(13) + CHAR(10) + CHAR(13) + CHAR(10)
    ) WITHIN GROUP
    (
        ORDER BY
            SectionOrder,
            SchemaName,
            TableName
    ) AS Script
FROM CompleteScript;

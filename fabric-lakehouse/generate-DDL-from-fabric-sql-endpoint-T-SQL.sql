/* ============================================================
   GERADOR DE DDL — FORMATO T-SQL

   Executar no SQL Analytics Endpoint do Lakehouse.

   O resultado pode ser executado em:
   - Fabric Warehouse
   - Fabric SQL Database
   - SQL Server
============================================================ */

WITH ColumnDefinitions AS
(
    SELECT
        s.name AS SchemaName,
        t.name AS TableName,
        c.column_id,

        CAST(
            QUOTENAME(c.name) + ' ' +

            CASE
                /* Strings não Unicode */
                WHEN ty.name IN
                (
                    'varchar',
                    'char',
                    'varbinary',
                    'binary'
                )
                THEN
                    ty.name +
                    CASE
                        WHEN c.max_length = -1
                            THEN '(MAX)'
                        ELSE
                            '(' + CAST(c.max_length AS VARCHAR(10)) + ')'
                    END

                /* Strings Unicode */
                WHEN ty.name IN
                (
                    'nvarchar',
                    'nchar'
                )
                THEN
                    ty.name +
                    CASE
                        WHEN c.max_length = -1
                            THEN '(MAX)'
                        ELSE
                            '(' + CAST(c.max_length / 2 AS VARCHAR(10)) + ')'
                    END

                /* Numéricos */
                WHEN ty.name IN
                (
                    'decimal',
                    'numeric'
                )
                THEN
                    ty.name +
                    '(' +
                    CAST(c.precision AS VARCHAR(10)) +
                    ',' +
                    CAST(c.scale AS VARCHAR(10)) +
                    ')'

                /* Datas e horas com precisão */
                WHEN ty.name IN
                (
                    'datetime2',
                    'datetimeoffset',
                    'time'
                )
                THEN
                    ty.name +
                    '(' +
                    CAST(c.scale AS VARCHAR(10)) +
                    ')'

                ELSE
                    ty.name
            END +

            CASE
                WHEN c.is_nullable = 1
                    THEN ' NULL'
                ELSE
                    ' NOT NULL'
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
            'IF SCHEMA_ID(''' +
            REPLACE(s.name, '''', '''''') +
            ''') IS NULL' +
            CHAR(13) + CHAR(10) +
            'BEGIN' +
            CHAR(13) + CHAR(10) +
            '    EXEC(''CREATE SCHEMA ' +
            QUOTENAME(s.name) +
            ''');' +
            CHAR(13) + CHAR(10) +
            'END;' +
            CHAR(13) + CHAR(10) +
            'GO'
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
            'IF OBJECT_ID(''' +
            QUOTENAME(SchemaName) + '.' +
            QUOTENAME(TableName) +
            ''', ''U'') IS NULL' +
            CHAR(13) + CHAR(10) +

            'BEGIN' +
            CHAR(13) + CHAR(10) +

            '    CREATE TABLE ' +
            QUOTENAME(SchemaName) + '.' +
            QUOTENAME(TableName) +
            CHAR(13) + CHAR(10) +

            '    (' +
            CHAR(13) + CHAR(10) +

            STRING_AGG(
                CAST(
                    '        ' + ColumnDefinition
                    AS VARCHAR(MAX)
                ),
                ',' + CHAR(13) + CHAR(10)
            ) WITHIN GROUP
            (
                ORDER BY column_id
            ) +

            CHAR(13) + CHAR(10) +
            '    );' +
            CHAR(13) + CHAR(10) +

            'END;' +
            CHAR(13) + CHAR(10) +
            'GO'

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

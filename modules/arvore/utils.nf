process StackJSON {

    tag "${meta.id}${filename ? " -> ${filename}" : null}"

    publishDir(
        "${params.outputs}/${meta.id}", 
        mode: 'copy',
        saveAs: { v -> filename ?: null },
    )

    input:
    tuple val( meta ), path( json, stageAs: 'eval-?????/*.json' )
    val filename

    output:
    tuple val( meta ), path( "data.tsv" )

    script:
    """
    set -eoux pipefail

    mkdir duckdb

    duckdb -bail << 'EOF'

    SET temp_directory = 'duckdb';
    SET threads = ${task.cpus};

    CREATE TEMP VIEW data AS
    SELECT *
    FROM read_json(
        'eval-*/*.json'
    );

    COPY data TO 'data.csv' (
        FORMAT csv,
        DELIMITER '\\t'
    )

    EOF

    rm -r duckdb

    """

}
process MetaToJSON {

    tag "${meta.id}${filename ? " -> ${filename}" : null}"

    publishDir(
        "${params.outputs}/${meta.id}", 
        mode: 'copy',
        saveAs: { v -> filename ?: null },
    )

    input:
    tuple val( id ), val( meta )
    val filename

    output:
    tuple val( id ), val( meta ), path( "meta.json" )

    script:
    def json = groovy.json.JsonBuilder(meta).toPrettyString()
    """
    set -eoux pipefail

    echo "${json}" > meta.json

    """

}


process MergeJSON {

    tag "${meta.id}${filename ? " -> ${filename}" : null}"

    publishDir(
        "${params.outputs}/${meta.id}", 
        mode: 'copy',
        saveAs: { v -> filename ?: null },
    )

    input:
    tuple val( id ), val( meta ), path( json1 ), path( json2 )
    val filename

    output:
    tuple val( id ), val( meta ), path( "meta.json" )

    script:
    """
    #!/usr/bin/env python

    import json

    with open("${json1}") as f:
        d1 = json.load(f)

    with open("${json2}") as f:
        d2 = json.load(f)

    with open("meta.json", "w") as f:
        json.dump(d1 | d2, f, sort_keys=True, indent=2)

    """

}


process StackJSON {

    tag "${id}${filename ? " -> ${filename}" : null}"

    publishDir(
        "${params.outputs}/${id}", 
        mode: 'copy',
        saveAs: { v -> filename ?: null },
    )

    input:
    tuple val( id ), path( json, stageAs: 'eval-?????/*.json' )
    val filename

    output:
    tuple val( id ), path( "data.tsv" )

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

    COPY data TO 'data.tsv' (
        FORMAT csv,
        DELIMITER '\\t'
    )

    EOF

    rm -r duckdb

    """

}
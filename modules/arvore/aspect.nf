process ChunkData {

    tag "${meta.id}.${meta.rep}:k=${meta.fold}:${meta.split_name}"

    input:
    tuple val( meta ),
        val( dataset )
    val n_chunks

    output:
    tuple val( meta ),
        path( "chunk_id=*/*.parquet" )

    script:
    """
    set -eoux pipefail

    mkdir duckdb

    duckdb -bail << 'EOF'

    SET temp_directory = 'duckdb';
    SET threads = ${task.cpus};

    CREATE TEMP VIEW data AS
    SELECT
        rowid % ${n_chunks} AS chunk_id,
        *
    FROM read_parquet(
        '${dataset}'
    );

    COPY data TO 'chunk' (
        FORMAT parquet,
        COMPRESSION zstd,
        PARTITION_BY chunk_id
    )

    EOF

    rm -r duckdb

    """

}



process Aspect {

    tag "${meta.id}.${meta.rep}:k=${meta.fold}:${meta.split_name}.${meta.chunk_i}"
    label "big_time"
    containerOptions { "-v ${cache}:${cache}" }

    publishDir(
        "${params.outputs}/featurized", 
        mode: 'copy',
        saveAs: { "${meta.id}/rep_${meta.rep}/fold_${meta.fold}/${meta.split_name}_${meta.chunk_i}.as" },
    )

    input:
    tuple val( meta ),
        val( dataset ), 
        val( config )
    val cache

    output:
    tuple val( meta ),
        path( "featurized.as" )

    script:
    """
    set -eoux pipefail

    aspect featurize \\
        "${dataset}" \\
        --cache "${cache}" \\
        --checkpoint featurized.as \\
        --force-write-data

    """

}


process StackFeaturized {

    tag "${meta.id}.${meta.rep}:k=${meta.fold}:${meta.split_name}"

    input:
    tuple val( meta ), val( datasets, stageAs: 'data-??????/*.as' )
    val n_chunks

    output:
    tuple val( meta ), path( "data.parquet" )

    script:
    """
    set -eoux pipefail

    mkdir duckdb

    duckdb -bail << 'EOF'

    SET temp_directory = 'duckdb';
    SET threads = ${task.cpus};

    CREATE TEMP VIEW data AS
    SELECT * EXCLUDE chunk_id
    FROM read_parquet(
        'data-*/*.as/*.parquet'
    );

    COPY data TO 'data.parquet' (
        FORMAT parquet,
        COMPRESSION zstd
    )

    EOF

    rm -r duckdb

    """

}

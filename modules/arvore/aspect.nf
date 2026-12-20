process ChunkData {

    tag "${meta.id}.${meta.rep}:k=${meta.fold}:${meta.split_name}"

    input:
    tuple val( meta ), path( dataset )
    val n_chunks

    output:
    tuple val( meta ), path( "chunk/chunk_id=*/*.parquet" )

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
        "${params.outputs}/${meta.id}/featurized", 
        mode: 'copy',
        saveAs: { "rep_${meta.rep}/fold_${meta.fold}/${meta.split_name}_${meta.chunk_i}.as" },
    )

    input:
    tuple val( meta ), path( dataset ), path( config )
    path cache

    output:
    tuple val( meta ), path( "featurized.parquet" ), emit: data
    tuple val( meta ), path( "featurized.as" ), emit: checkpoint

    script:
    """
    set -eoux pipefail

    aspect featurize \\
        "${dataset}" \\
        --config "${config}" \\
        --cache "${cache}" \\
        --checkpoint featurized.as \\
        --output featurized.parquet

    """

}


process StackFeaturized {

    tag "${meta.id}.${meta.rep}:k=${meta.fold}:${meta.split_name}"

    input:
    tuple val( meta ), path( datasets, stageAs: 'data-??????/*.as' )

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

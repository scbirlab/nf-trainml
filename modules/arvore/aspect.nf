process ChunkData {

    tag "${meta.id}.${meta.rep}:k=${meta.fold}:${meta.split_name}"

    input:
    tuple val( meta ), path( dataset )
    val n_chunks

    output:
    tuple val( meta ), 
        path( "chunk/chunk_id=*/*.parquet"),
        optional: true

    script:
    """
    set -eoux pipefail

    mkdir duckdb

    duckdb -bail << 'EOF'

    SET temp_directory = 'duckdb';
    SET threads = ${task.cpus};

    CREATE TEMP VIEW data AS
    SELECT
        (row_number() OVER () - 1) % ${n_chunks} AS chunk_id,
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

    if ! compgen -G 'chunk/chunk_id=*/*.parquet' >/dev/null; then
        echo "Empty partition: ${meta.split_name}" >&2

        if [[ "${meta.split_name}" == "train" ]]; then
            exit 1
        fi
    fi

    """

}



process Aspect {

    tag "${meta.id}.${meta.rep}:k=${meta.fold}:${meta.split_name}.${meta.chunk_i}"
    label "big_time"

    containerOptions {
        switch (workflow.containerEngine) {
            case 'docker':
            case 'podman':
                return "-v '${cache}:${cache}'"

            case 'singularity':
            case 'apptainer':
                return "--bind '${cache}:${cache}'"

            default:
                return ''
        }
    }

    publishDir(
        "${params.outputs}/${meta.id}/featurized", 
        mode: 'copy',
        saveAs: { "rep_${meta.rep}/fold_${meta.fold}/${meta.split_name}_${meta.chunk_i}.as" },
    )

    input:
    tuple val( meta ), path( dataset ), path( config )
    val cache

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
    tuple val( meta ), path( datasets, stageAs: 'data-??????/*.parquet' )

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
    SELECT *
    FROM read_parquet(
        'data-*/*.parquet'
    );

    COPY data TO 'data.parquet' (
        FORMAT parquet,
        COMPRESSION zstd
    )

    EOF

    rm -r duckdb

    """

}

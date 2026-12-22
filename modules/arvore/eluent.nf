process SplitData {

    tag "${id}.${rep}:${split_args.method ?: split_args.groups}"
    label "big_time"

    publishDir(
        "${params.outputs}", 
        mode: 'copy',
        saveAs: { "${id}/${dir}/rep_${rep}/${it}" },
    )

    // id, dataset, structure, split method, split_rep
    input:
    tuple val( id ),
        val( rep ),
        val( remote_dataset ),
        path( local_dataset, stageAs: 'source/*' ), 
        val( split_args )
    val dir

    output:
    tuple val( id ),
        val( rep ),
        path( "data/*fold*_*" ), 
        emit: data
    tuple val( id ), val( rep ), path( "splits.el" ), emit: checkpoint

    script:
    def dataset = remote_dataset ?: local_dataset
    def structure_flag = split_args.structure 
        ? "--structure ${split_args.structure}"
        : ""
    def groups_flag = split_args.groups 
        ? "--group-columns ${split_args.groups.join(' ')}"
        : ""
    def method_flag = split_args.method
        ? "--type ${split_args.method}"
        : ""
    def knn_flag = split_args.knn 
        ? "--n-neighbors ${split_args.knn}"
        : ""
    def seed = split_args.seed + rep
    """
    set -eoux pipefail

    dataset="${remote_dataset ?: local_dataset}"
    del_input=0

    if [ -d "\${dataset}" ]; then

    mkdir duckdb-tmp
    duckdb -bail << 'EOF'
        SET threads = ${task.cpus};
        SET temp_directory = 'duckdb-tmp';

        COPY (
            SELECT *
            FROM read_parquet(
                '${local_dataset}/**/*.parquet',
                hive_partitioning=true
            )
        ) TO 'input.parquet' (
            FORMAT parquet,
            COMPRESSION zstd
        );
    EOF

        dataset=input.parquet
        del_input=1
        rm -r duckdb-tmp
    fi

    mkdir cache-local
    XDG_CACHE_HOME="\$(readlink -f cache-local)" \\
    eluent split \\
        "\${dataset}" \\
        ${structure_flag} ${groups_flag} \\
        --train "${split_args.split_fracs.train}" \\
        --validation "${split_args.split_fracs.val}" \\
        --test "${split_args.split_fracs.test}" \\
        --kfolds ${split_args.n_folds} \\
        ${method_flag} ${knn_flag} \\
        --seed "${seed}" \\
        --force_write_data \\
        --cache cache-local \\
        --checkpoint splits.el \\
        --output data.parquet
    rm -r cache-local
    if [ "\$del_input" == 1 ] && [ -f input.parquet ]
    then 
        rm input.parquet
    fi

    """

}


process PlotSplit {

    tag "${id}.${rep}:${split_args.method}"

    publishDir(
        "${params.outputs}", 
        mode: 'copy',
        saveAs: { "${id}/${dir}/rep_${rep}/${it}" },
    )

    // id, dataset, structure, split method, split_rep
    input:
    tuple val( id ),
        val( rep ),
        path( checkpoint ),
        val( split_args )
    val dir

    output:
    tuple val( id ),
        val( rep ),
        path( "plots" )

    when:
    split_args.structure

    script:
    def structure_flag = split_args.structure 
        ? "--structure ${split_args.structure}"
        : ""
    def seed = split_args.seed + rep
    """
    set -eoux pipefail

    mkdir cache-local
    XDG_CACHE_HOME="\$(readlink -f cache-local)" \\
    eluent plot \\
        "${checkpoint}" ${structure_flag} \\
        --mode split \\
        --seed "${seed}" \\
        --cache cache-local \\
        --output plots/split.png

    rm -r cache-local

    """

}

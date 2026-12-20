process SplitData {

    tag "${id}.${rep}:${split_args.split_method}"
    label "big_time"
    containerOptions { "-v ${cache}:${cache}" }

    publishDir(
        "${params.outputs}/${dir}", 
        mode: 'copy',
        saveAs: { "${id}/${split_args.split_method}/rep_${rep}/${it}" },
    )

    // id, dataset, structure, split method, split_rep
    input:
    tuple val( id ),
        val( rep ),
        val( dataset ), 
        val( split_args )
    val cache
    val dir

    output:
    tuple val( id ),
        val( rep ),
        path( "fold_*" ), 
        emit: data
    tuple val( id ), val( rep ), path( "splits.el" ), emit: checkpoint

    script:
    def structure_flag = split_args.structure 
        ? "--structure ${split_args.structure}"
        : ""
    def groups_flag = split_args.groups 
        ? "--group-columns ${split_args.groups.join(' ')}"
        : ""
    def knn_flag = split_args.knn 
        ? "--n-neighbors ${split_args.knn}"
        : ""
    def seed = split_args.seed + rep
    """
    set -eoux pipefail

    eluent split \\
        "${dataset}" ${structure_flag} ${groups_flag} \\
        --train "${split_args.split_fracs.train}" \\
        --validation "${split_args.split_fracs.val}" \\
        --test "${split_args.split_fracs.test}" \\
        --kfold ${split_args.n_folds} \\
        --type "${split_args.split_method}" ${knn_flag} \\
        --seed "${seed}" \\
        --cache "${cache}" \\
        --checkpoint splits.el \\
        --output data.parquet

    """

}


process PlotSplit {

    tag "${id}.${rep}:${split_args.split_method}"
    label "big_time"
    containerOptions { "-v ${cache}:${cache}" }

    publishDir(
        "${params.outputs}/${dir}", 
        mode: 'copy',
        saveAs: { "${id}/${split_args.split_method}/rep_${rep}/${it}" },
    )

    // id, dataset, structure, split method, split_rep
    input:
    tuple val( id ),
        val( rep ),
        val( checkpoint )
    val cache
    val dir

    output:
    tuple val( id ),
        val( rep ),
        path( "plots" )

    script:
    def structure_flag = split_args.structure 
        ? "--structure ${split_args.structure}"
        : ""
    def seed = split_args.seed + rep
    """
    set -eoux pipefail

    eluent plot \\
        "${checkpoint}" ${structure_flag} \\
        --mode split \\
        --seed "${seed}" \\
        --cache "${cache}" \\
        --output plots/split.png

    """

}

process Train {

    tag "${meta.id}.${meta.rep}:c=${meta.config_i}:k=${meta.fold}"
    label 'train'

    publishDir(
        "${params.outputs}/${meta.id}/models/config_${meta.config_i}/rep_${meta.rep}/fold_${meta.fold}",
        mode: 'copy',
    )

    input:
    tuple val( meta ),
        val( xy ),
        path( train, stageAs: 'train.parquet' ),
        path( validation, stageAs: 'validation.parquet' ),
        path( test, stageAs: 'test.parquet' ),
        path( config )
    path cache

    output:
    tuple val( meta ), path( 'model.ao' )

    script:
    // def targets = xy.target
    //     ? "--set box.target=['${xy.target.join('\', \'')}']"
    //     : ""
    def targets = ""
    """
    set -euox pipefail
    export OMP_NUM_THREADS=${task.cpus}

    arvore train "${train}" \\
        --validation "${validation}" \\
        --config "${config}" ${targets} \\
        --set fit.skip_eval=True \\
        --cache "${cache}" \\
        --checkpoint model.ao

    """
}


process Evaluate {

    tag "${meta.id}.${meta.rep}:c=${meta.config_i}:k=${meta.fold}"

    publishDir(
        "${params.outputs}/${meta.id}/models/config_${meta.config_i}/rep_${meta.rep}/fold_${meta.fold}",
        mode: 'copy',
    )

    input:
    tuple val( meta ),
        path( model ),
        path( validation )
    path cache

    output:
    tuple val( meta ), path( 'metrics.json' ), emit: metrics
    tuple val( meta ), path( 'evaluated.parquet' ), emit: data


    script:
    """
    set -euox pipefail
    export OMP_NUM_THREADS=${task.cpus}

    arvore evaluate \\
        "${model}" \\
        --trust-sklearn-trees \\
        --cache "${cache}" \\
        --data ${validation} \\
        --result metrics.json \\
        --output evaluated.parquet

    """
}

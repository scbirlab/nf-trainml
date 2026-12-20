process Train {

    tag "${meta.id}.${meta.rep}:c=${meta.config_i}:k=${meta.fold}"
    label 'train'

    publishDir(
        "${params.outputs}/${meta.id}/models/config_${meta.config_i}/fold_${meta.fold}",
        mode: 'copy',
    )

    input:
    tuple val( meta ),
        val( xy ),
        path( train ),
        path( validation ),
        path( test ),
        path( config )
    val seed

    output:
    tuple val( meta ), path( 'model.ao' )

    script:
    def features = xy.features 
        ? "--set box.features=['${xy.features.join('\', \'')}']"
        : ""
    def targets = xy.targets 
        ? "--set box.targets=['${xy.targets.join('\', \'')}']"
        : ""
    def seed = meta.rep + seed
    """
    set -euox pipefail
    export OMP_NUM_THREADS=${task.cpus}

    arvore train "${train}" \\
        --validation "${validation}" \\
        --config "${config}" \\
        ${features} ${targets} \\
        --set box.model.init_args.random_state=${seed} \\
        --set fit.skip_eval=True \\
        --checkpoint model.ao

    """
}


process Evaluate {

    tag "${meta.id}:${meta.config_i}:${meta.fold}"
    label 'train'

    publishDir(
        "${params.outputs}/${meta.id}/models/${meta.config_i}/${meta.fold}",
        mode: 'copy',
    )

    input:
    tuple val( meta ),
        path( model ),
        path( validation )

    output:
    tuple val( meta ), path( 'metrics.json' )

    script:
    """
    set -euox pipefail
    export OMP_NUM_THREADS=${task.cpus}

    arvore evaluate \\
        "${model}" \\
        --trust-sklearn-trees \\
        --data ${validation} \\
        --result metrics.json \\
        --output evaluated.csv

    """
}

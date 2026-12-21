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
        saveAs: { "${split_name}-${it}" }
    )

    input:
    tuple val( meta ),
        path( model ),
        val( split_name ),
        path( data )
    path cache

    output:
    tuple val( meta ), val( split_name ), path( 'metrics.json' ), emit: metrics
    tuple val( meta ), val( split_name ), path( 'eval.parquet' ), emit: data


    script:
    """
    set -euox pipefail
    export OMP_NUM_THREADS=${task.cpus}

    arvore evaluate \\
        "${model}" \\
        --trust-sklearn-trees \\
        --cache "${cache}" \\
        --data ${data} \\
        --metric "pearson" "rmse" "spearman" "mae" \\
        --result metrics0.json \\
        --output eval.parquet

    python -c '
    import json

    with open("metrics0.json") as f:
        d = json.load(f)
    
    d["split_name"] = "${split_name}"
    
    with open("metrics.json", "w") as f:
        json.dump(d, f)
    
    '

    """
}

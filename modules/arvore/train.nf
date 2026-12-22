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
        path( config )
    val inner

    output:
    tuple val( meta ), path( 'model.ao' )

    script:
    // def targets = xy.target
    //     ? "--set box.target=['${xy.target.join('\', \'')}']"
    //     : ""
    def targets = ""
    def validation_flag = validation
        ? "--validation '${validation}'"
        : ""
    def save_flags = inner 
        ? "--set save.save_source_data=false --set save.save_transformed=false "
        : ""
    """
    set -euox pipefail
    export OMP_NUM_THREADS=${task.cpus}

    mkdir cache-local
    XDG_CACHE_HOME="\$(readlink -f cache-local)" \\
    arvore train "${train}" ${validation_flag} \\
        --config "${config}" ${targets} \\
        --set fit.skip_eval=True ${save_flags} \\
        --cache cache-local \\
        --checkpoint model.ao

    [ -d cache-local ] && rm -r cache-local

    """
}


process Evaluate {

    tag "${meta.id}.${meta.rep}:c=${meta.config_i}:k=${meta.fold}:s=${split_name}"

    publishDir(
        "${params.outputs}/${meta.id}/models/config_${meta.config_i}/rep_${meta.rep}/fold_${meta.fold}",
        mode: 'copy',
        saveAs: { "${it}" }
    )

    input:
    tuple val( meta ),
        path( model ),
        path( training_data, stageAs: 'train.parquet' ),
        val( split_name ),
        path( data, stageAs: 'eval.parquet' )

    output:
    tuple val( meta ), val( split_name ), path( '*-metrics.json' ), emit: metrics
    tuple val( meta ), val( split_name ), path( '*-eval.parquet' ), emit: data


    script:
    """
    set -euox pipefail
    export OMP_NUM_THREADS=${task.cpus}

    mkdir cache-local
    XDG_CACHE_HOME="\$(readlink -f cache-local)" \\
    arvore evaluate \\
        "${model}" \\
        --trust-sklearn-trees \\
        --cache cache-local \\
        --data ${data} \\
        --metric "pearson" "rmse" "spearman" "mae" \\
        --result metrics0.json \\
        --output "${split_name}"-eval.parquet

    [ -d cache-local ] && rm -r cache-local

    python -c '
    import json

    with open("metrics0.json") as f:
        d = json.load(f)
    
    d["split_name"] = "${split_name}"
    
    with open("${split_name}-metrics.json", "w") as f:
        json.dump(d, f, indent=2)
    
    '

    """
}

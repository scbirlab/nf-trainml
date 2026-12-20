process ExpandConfigs {

    tag "${meta.id}"

    publishDir(
        "${params.outputs}/${meta.id}/experiments",
        mode: 'copy',
    )

    input:
    tuple val(meta),
          path(base_config, stageAs: 'base.json'),
          path(grid, stageAs: 'grid.json')
    path(runner)

    output:
    tuple val(meta), path('configs/config_*.json'), emit: configs
    tuple val(meta), path('grid-manifest.csv'), emit: manifest

    script:
    """
    set -euo pipefail

    python ${runner} expand \
        --config base.json \
        --grid grid.json \
        --output configs
    """
}


process TrainInitial {

    tag "${meta.id}:${config_i}:${fold}"
    label 'train'

    publishDir(
        "${params.outputs}/${meta.id}/models/${config_i}/${fold}",
        mode: 'copy',
    )

    input:
    tuple val( meta ),
          val( fold ),
          val( config_i ),
          path( train ),
          path( validation ),
          path( config ),
          path( override )

    output:
    tuple val( meta ),
          val( fold ),
          val( config_i ),
          path( 'model.ao' )

    script:
    def safe_fold = fold.replaceAll('[^A-Za-z0-9]+', '_')
    def metric_file = "metrics_${config_i}_${safe_fold}.json"

    """
    set -euox pipefail

    "${train}" \\
        --validation ${validation} \\
        --config "${config}" \\
        --set "${override}" \\
        --checkpoint model.ao

    """
}


process Eval {

    tag "${meta.id}:${config_i}:${fold}"
    label 'predict'

    input:
    tuple val(meta),
          val(fold),
          val(config_i),
          path(model)

    output:
    tuple val(meta),
          val(fold),
          val(config_i),
          path('eval.json')

    script:
    def safe_fold = fold.replaceAll('[^A-Za-z0-9]+', '_')
    def metric_file = "metrics_${config_i}_${safe_fold}.json"

    """
    set -euox pipefail

    arvore evaluate \\
        "${model}" \\
        --data test.parquet \\
        --output eval.json
    
    """
}


process Select {

    tag "${meta.id}"
    label 'med_mem'

    publishDir(
        "${params.outputs}/${meta.id}/selection",
        mode: 'copy',
    )

    input:
    tuple val(meta),
          path(metrics, stageAs: 'scores/*'),
          path(configs, stageAs: 'configs/*')
    path(runner)

    output:
    tuple val(meta),
          path('best.json'),
          path('best-config.json'),
          emit: selected

    tuple val(meta), path('summary.csv'), emit: summary

    script:
    """
    set -euo pipefail

    python ${runner} select \
        --scores scores \
        --configs configs \
        --metric '${params.selection_metric}' \
        --direction '${params.selection_direction}'
    """
}


process TrainFinal {

    tag "${meta.id}"
    label 'train'

    publishDir(
        "${params.outputs}/${meta.id}/best-model",
        mode: 'copy',
    )

    input:
    tuple val(meta),
          path(selection, stageAs: 'best.json'),
          path(config, stageAs: 'experiment.json'),
          path(train, stageAs: 'train.parquet'),
          path(validation, stageAs: 'validation.parquet'),
          path(test, stageAs: 'test.parquet')

    output:
    tuple val(meta),
          path('model.ao')

    script:
    """
    set -euox pipefail
    export OMP_NUM_THREADS=${task.cpus}

    arvore train \\
        "${train}" \\
        --validation ${validation} \\
        --test "${test}" \\
        --config "${config}" \\
        --set "${best}" \\
        --checkpoint model.ao

    """
}
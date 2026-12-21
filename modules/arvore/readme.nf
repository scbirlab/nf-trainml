process MakeReadme {
    tag "${id}"
    label 'med_mem'
    time '1h'

    publishDir( 
        "${params.outputs}/${id}/best", 
        mode: 'copy',
        saveAs: { "${it}" },
    )


    input:
    tuple val( id ), 
        path( model ), 
        path( metrics ),
        path( feat_config ),
        path( template, stageAs: 'README_template.md' )

    output:
    tuple val( id ), path( 'repo' )

    script:
    """
    set -euox pipefail

    count_rows () (
        local file="\$1"

        python -c '
        import polars as pl
        nrows = (
            pl.scan_parquet(
                "'"\$file"'",
            )
            .select(pl.len())
            .collect()
            .item()
        )
        print(nrows)
        '
    )

    ntrain=\$(count_rows "${model}"/training-data.as/data.pv/data.parquet)

    mkdir -p repo/eval
    cp -rp "${model}" repo/
    cp -rp ${metrics} repo/eval
    cp -rp "${feat_config}" repo/featurizer.json

    sed '
        s/__NTRAIN__/'"\$ntrain"'/g;
        s/__TODAY__/'"\$(date)"'/g;
    ' README_template.md \\
    | sed '/__CONFIG__/r 'repo/"${model}"/config.json \\
    | sed '/__TRAIN_EVAL__/r 'repo/eval/"train-metrics.json" \\
    | sed '/__VAL_EVAL__/r 'repo/eval/"validation-metrics.json" \\
    | sed '/__VALP_EVAL__/r 'repo/eval/"validation_partial-metrics.json" \\
    | sed '/__TEST_EVAL__/r 'repo/eval/"test-metrics.json" \\
    | sed '
        s/__CONFIG__//g;s/__TRAIN_EVAL__//g;
        s/__VAL_EVAL__//g;s/__TEST_EVAL__//g;
        s/__VALP_EVAL__//g;' \\
    > repo/README.md

    echo scbirlab/nf-trainml-"${id}" > repo/repo-name.txt

    """
    
}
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

    ntrain=\$(count_rows "${model}"/training-data.as/'*.parquet')

    mkdir -p repo/eval repo/"${model}"
    cp -rp "${model}"/* repo/"${model}"

    sed '
        s/__NROWS__/'"\$nrows"'/g;
        s/__NTRAIN__/'"\$ntrain"'/g;
        s/__TODAY__/'"\$(date)"'/g;
    ' README_template.md \\
    | sed '/__CONFIG__/r 'repo/"${model}"/config.json \\
    | sed '/__EVAL__/r 'repo/"${metrics}" \\
    | sed 's/__CONFIG__//g;s/__TRAIN_EVAL__//g;s/__VAL_EVAL__//g;s/__TEST_EVAL__//g;' \\
    > repo/README.md

    echo scbirlab/nf-trainml-"${id}" > repo/repo-name.txt

    """
    
}
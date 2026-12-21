process best_model {
    tag "${id}"
    label 'med_mem'
    time '1h'
    stageInMode 'link'

    publishDir( 
        "${params.outputs}/${id}/summary", 
        mode: 'copy',
        saveAs: { "${it}" },
    )

    input:
    tuple val( id ), path( table )
    val metric
    val direction
    val split_name

    output:
    tuple val( id ), path( 'summary.tsv' ), emit: summary
    tuple val( id ), path( 'best.tsv' ), emit: best

    script:
    def _dir = direction in ["min", "minimum", "minimize"] ? "True" : "False"
    """
    #!/usr/bin/env python

    import sys
    
    import pandas as pd
    
    filter_metric = "${metric}"
    
    df = pd.read_csv(
        "${table}",
        low_memory=False,
        sep="\\t",
    ).assign(id="${id}")
    print(df)

    df_val = df.loc[
        df["split_name"] == "${split_name}"
    ].copy()

    if df_val.empty:
        raise ValueError("No validation evaluations found")

    metric_cols = sorted(set([
        "${metric}", 
        "pearson", "rmse", "spearman"
    ]))

    df_summary = (
        df
        .groupby([
            "id",
            "config_i",
            "split_name",
        ], dropna=False)
    )
    df_summary = (
        df_summary
        [[col for col in metric_cols if col in df]]
        .agg(["count", "mean", "median", "std", "var"])
    )
    print(df_summary)
    df_summary.columns = [f"{col[0]}_{col[1]}" for col in df_summary.columns]
    print(df_summary)
    df_summary.to_csv("summary.tsv", sep="\\t")

    df_best = (
        df_summary
        .query("split_name == '${split_name}'")
        .sort_values(f"{filter_metric}_mean", ascending=${_dir})
        .groupby("id")
        .head(1)
    )
    df_best.to_csv("best.tsv", sep="\\t")
    
    """
}

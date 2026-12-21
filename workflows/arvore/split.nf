include {
  SplitData as SplitDataInner;
  SplitData as SplitDataOuter;
  PlotSplit;
} from '../../modules/arvore/eluent.nf'


workflow Split {

    take:
    sample_ch
    n_reps
    split_args
    seed
    cache_dir

    main:
    split_inputs = sample_ch
        .combine( seed )
        .combine( split_args )

    split_inputs_outer = split_inputs
        .map { v ->
            def is_remote = v[0].dataset.contains("://")
            return [ 
                v[0].id,
                0,
                is_remote ? v[0].dataset : false,
                file( 
                    is_remote
                        ? "placeholder"
                        : "${params.inputs}/${v[0].dataset}",
                    checkIfExists: !is_remote,
                ),
                [
                    structure: v[0].split_structure ?: params.split_structure,
                    method: v[0].split_method ?: params.split_method,
                    seed: v[1],
                    groups: v[0].split_group ?: params.split_group,
                ] + v[2] + [ 
                    n_folds: 1,
                    split_fracs: [
                        train: 1.0 - v[2].split_fracs.test,
                        val: 0.0,
                        test: v[2].split_fracs.test,
                    ],
                ],
            ]
        }

    // Workflow
    SplitDataOuter( 
        split_inputs_outer,
        cache_dir,
        Channel.value( "splits" ),
    )  // id, split_method, [train, val, test]

    if ( ! params.skip_plot ) {
        PlotSplit(
            SplitDataOuter.out.checkpoint
                .combine( 
                    split_inputs_outer
                        .map { v -> [ v[0], v[1], v[-1] ] },
                    by: [0, 1],
                ),
            cache_dir,
            Channel.value( "best/data" ),
        )
    }

    split_data_out = SplitDataOuter.out.data
        .transpose()
        .map { v -> [
            [
                id: v[0], 
                rep: v[1],
                fold: v[2].name.split( "_" )[-1],
            ],
            v[2].listFiles()
                .findAll { it.name.endsWith(".parquet") }
                .collectEntries { f -> [
                    f.name.replaceFirst(/\.parquet$/, ""),
                    f,
                ] },
        ] } // [id, split_rep], [train, val, test]  

    split_inputs_inner = split_data_out
        .map { v -> [ v[0].id ] + v }
        .combine( n_reps )
        .combine ( 
            split_inputs_outer
                .map { v -> [ v[0], v[-1] ] }, 
            by: 0,
        )
        .combine( split_args )
        .flatMap { v -> (1..v[3]).collect { e ->
            def args = v[-2] + v[-1]
            def val_fraction = args.split_fracs.val /
                (1.0 - args.split_fracs.test)
            return [ 
                v[0],
                e,
                false,
                v[2].train,
                args + [ 
                    method: null,
                    groups: ['group'] + (v[-2].groups ?: []),
                    split_fracs: [
                        train: 1.0 - val_fraction,
                        val: val_fraction,
                        test: 0.0,
                    ],
                ],
            ]
        } }

    SplitDataInner(
        split_inputs_inner,
        cache_dir,
        Channel.value( "splits" ),
    )
    split_data_inner_out = SplitDataInner.out.data
        .transpose()
        .map { v -> [
            [
                id: v[0], 
                rep: v[1],
                fold: v[2].name.split( "_" )[-1],
            ],
            v[2].listFiles()
                .findAll { it.name.endsWith(".parquet") }
                .collectEntries { f -> [
                    f.name.replaceFirst(/\.parquet$/, ""),
                    f,
                ] },
        ] } // meta, [train, val, test]  

    emit:
    outer = split_data_out
    inner = split_data_inner_out
}

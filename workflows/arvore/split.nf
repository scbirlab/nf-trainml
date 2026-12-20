include {
  SplitData;
  SplitData as SplitDataFinal;
  PlotSplit;
  PlotSplit as PlotSplitFinal;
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
        .combine( n_reps )
        .combine( seed )
        .combine( split_args )
    
    split_inputs_init = split_inputs
        .flatMap { v -> (1..v[1]).collect { e ->
            def is_remote = v[0].dataset.contains("://")
            return [ 
                v[0].id,
                e,
                is_remote 
                    ? v[0].dataset 
                    : file( 
                        "${params.inputs}/${v[0].dataset}",
                        checkIfExists: !is_remote,
                    ),
                [
                    structure: v[0].split_structure ?: params.split_structure,
                    method: v[0].split_method ?: params.split_method,
                    seed: v[2],
                    groups: v[0].split_group ?: params.split_group, 
                ] + v[3],
            ]
        } }

    // Workflow
    SplitData( 
        split_inputs_init,
        cache_dir,
        Channel.value( "splits" ),
    )  // id, split_method, [train, val, test]

    if ( ! params.skip_plot ) {
        PlotSplit(
            SplitData.out.checkpoint
                .combine( 
                    split_inputs_init
                        .map { v -> [ v[0], v[1], v[-1] ] },
                    by: [0, 1],
                ),
            cache_dir,
            Channel.value( "splits" ),
        )
    }
    split_data_out = SplitData.out.data
        .transpose()
        .map { v -> [
            [
                id: v[0], 
                rep: v[1],
                fold: v[2].name.split( "_" )[-1],
            ],
            [ "train", "validation", "test"].collectEntries { e -> [
                e,
                file( 
                    "${v[2]}/" + v[2].list().find { x -> x.contains( e ) },
                    checkIfExists: true,
                ),
            ] },
        ] } // [id, split_rep], [train, val, test]  

    split_inputs_final = split_inputs
        .map { v -> 
            def is_remote = v[0].dataset.contains("://")
            return [ 
                v[0].id,
                0,
                is_remote 
                    ? v[0].dataset 
                    : file( 
                        "${params.inputs}/${v[0].dataset}",
                        checkIfExists: !is_remote,
                    ),
                [
                    structure: v[0].split_structure ?: params.split_structure,
                    method: v[0].split_method ?: params.split_method,
                    seed: v[2],
                    groups: v[0].split_group ?: params.split_group, 
                ] + v[3]
            ] 
        }

    SplitDataFinal(
        split_inputs_final,
        cache_dir,
        Channel.value( "best/data" ),
    )
    if ( ! params.skip_plot ) {
        PlotSplitFinal(
            SplitDataFinal.out.checkpoint
                .combine( 
                    split_inputs_final
                        .map { v -> [ v[0], v[1], v[-1] ] },
                    by: [0, 1],
                ),
            cache_dir,
            Channel.value( "best/data" ),
        )
    }
    split_data_final_out = SplitDataFinal.out.data
        .transpose()
        .map { v -> [
            [
                id: v[0], 
                rep: v[1],
                fold: v[2].name.split( "_" )[-1],
            ],
            [ "train", "validation", "test"].collectEntries { e -> [
                e, 
                file( 
                    "${v[2]}/" + v[2].list().find { x -> x.contains( e ) },
                    checkIfExists: true,
                ),
            ] },
        ] } // meta, [train, val, test]  

    emit:
    _final = split_data_final_out
    initial = split_data_out
}

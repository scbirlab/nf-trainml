include { 
    MetaToJSON;
    MergeJSON;
    StackJSON;
} from '../../modules/arvore/utils.nf'
include { 
  best_model; 
} from '../../modules/arvore/filter.nf'


workflow FilterBest {

    take:
    eval_ch

    main:
    json_input = eval_ch
        .map { v -> [
            v[0].id,
            v[0] + [ split_name: v[1] ],
            v[2],
        ] }
    MetaToJSON(
        json_input
            .map { v -> v[0..1] }
    )
    MergeJSON(
        MetaToJSON.out
            .combine( 
                json_input, 
                by: [0, 1],
            )
    )
    
    stacked = StackJSON(
        MergeJSON.out
            .map { v -> [ v[0], v[2] ] }
            .groupTuple( by: 0 ),
        Channel.value("metrics/all-training.tsv"),
    ) 
    best_model(
        stacked,
        Channel.value( params.selection_metric ),
        Channel.value( params.selection_direction ),
        Channel.value( "validation" ),
    )

    best_config_ch = best_model.out.best
        .splitCsv( 
            header: true, 
            sep: "\t",
            elem: 1,
        )
        .map { v -> v[1] }

    emit:
    best_config = best_config_ch

}

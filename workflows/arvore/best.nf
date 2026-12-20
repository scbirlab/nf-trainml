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
        .map { v -> [ v[0].id ] + v }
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
        .map { v -> v[1] }
        .splitCsv( header: true )
        .map { v -> [ 
            v.id, 
            new BigDecimal( v.config_i ).round(0).toInteger(),
        ] }

    emit:
    best_config = best_config_ch

}

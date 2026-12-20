include { 
  stack_tables; 
} from '../../modules/utils.nf'
include { 
  best_model; 
} from '../../modules/filter.nf'


workflow FilterBest {

    take:
    model_ch

    main:
    stack_tables(
        model_ch.out.metrics
            .map { v -> [v[0].id, v[2]] }
            .groupTuple( by: 0 ),
        Channel.value("metrics"),
        Channel.value("all-training.tsv"),
    ) 
    best_model(
        stacked,
        Channel.value( params.selection_metric ),
        Channel.value( params.selection_direction ),
    )

    best_config_ch = best_model.out.best
        .map { v -> v[1] }
        .splitCsv( header: true )
        .map { v -> [ 
            v.id, 
            new BigDecimal( v.config_i ).round(0).toInteger() 
        ] }

    emit:
    best_config = best_config_ch

}

include { 
  Train as FitModel;
  Evaluate;
} from '../../modules/arvore/train.nf'


workflow Train {

    take:
    data_ch
    hyperparam_ch
    xy_ch
    is_inner

    main:    
    train_input = data_ch
        .map { v -> [ v[0].id ] + v }
        .combine(
            hyperparam_ch,
            by: 0,
        )  // id, [id, split_rep], [pool, val, test], [config, config_i]
        .combine(
            xy_ch,
            by: 0,
        )  // id, [id, split_rep], [pool, val, test], [config, config_i], feat, targets
        .map { v -> [    
            v[1] + [ config_i: v[3].config_i ],
            [ features: v[4], target: v[5] ],
            v[2].train, 
            v[2].validation ?: [],
            v[3].config,
        ]}
        .unique()

    FitModel(
        train_input,
        is_inner,
    )

    eval_inputs = data_ch
        .flatMap { v -> v[1].keySet().collect { e -> [
            v[0],
            e,
            v[1][e],
        ] } }
    Evaluate(
        FitModel.out
            .map { v -> [
                v[0].findAll { k, x -> k != 'config_i' },
                v[0],
                v[1],
            ] }
            .combine(
                train_input,
                by: 0,
            )
            .combine(
                eval_inputs,
                by: 0,
            )
            .map { v -> [
                v[1],  // complete model metadata
                v[2],  // checkpoint
                v[3],  // partition name
                v[4],  // partition data
            ] },
    )

    emit:
    model = FitModel.out
    eval = Evaluate.out.metrics

}

include { 
  Train as FitModel;
  Evaluate;
} from '../../modules/arvore/train.nf'


workflow Train {

    take:
    data_ch
    hyperparam_ch
    xy_ch
    cache_dir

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
        )  // id, [id, split_rep], [pool, val, test], [config, config_i], [feat, targets]
        .map { v -> [    
            v[1] + [ config_i: v[4].config_i ],
            v[2],
            v[3].train, 
            v[3].validation, 
            v[3].test,
            v[4].config,
        ]}
        .unique()

    FitModel(
        train_input,
        cache_dir,
    )

    Evaluate(
        FitModel.out
            .combine(
                train_input.map { v -> [ v[0], v[3], ] },
                by: 0,
            ),
        cache_dir,
    )

    emit:
    model = FitModel.out
    eval = Evaluate.out.metrics

}

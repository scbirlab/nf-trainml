include { 
  Train;
} from '../../modules/arvore.nf'


workflow Train {

    take:
    data_ch
    hyperparam_ch
    xy_ch
    seed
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
            v[1],
            v[2].train, 
            v[2].validation, 
            v[2].test,
            v[3].config,
        ]}
        .unique()

    Train(
        train_input,
        seed,
        cache_dir,
    )

    emit:
    Train.out

}

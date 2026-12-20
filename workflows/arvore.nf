include { 
  MakeReadme; 
} from '../modules/arvore/readme.nf'

include {
    FilterBest;
} from './workflows/arvore/best.nf'
include {
    Featurize as FeaturizeInitial;
    Featurize as FeaturizeFinal;
} from './workflows/arvore/featurize.nf'
include {
    Setup;
} from './workflows/arvore/setup.nf'
include {
    Split;
} from './workflows/arvore/split.nf'
include { 
  Train as TrainInitial;
  Train as TrainFinal;
} from './workflows/arvore/train.nf'


workflow Arvore {

    take:
    sample_sheet
    split_args
    seed
    n_chunks

    main:
    setup_ch = Setup( sample_sheet )
    xy_ch = setup_ch.samples
        .map { v -> [
            v.id,
            v.features ?: params.features,
            v.target ?: params.target,
        ] }
    split_ch = Split(
        setup_ch.samples,
        split_args.map { v -> v["split_replicates"] },
        split_args.map { v -> v.remove("split_replicates") },
        seed,
        setup_ch.cache_dir,
    )
    
    featurizer_config_ch = setup_ch.samples
        .map { v -> [
            v.id,
            file(
                v.featurizer_config 
                    ?: "${projectDir}/assets/aspect/configs/empty.json",
                checkIfExists: true,
            )
        ] }
    featurized_ch = FeaturizeInitial(
        split_ch.initial,
        featurizer_config_ch,
        n_chunks,
        setup_ch.cache_dir,
    )

    train_init_ch = TrainInitial(
        featurized_ch,
        setup_ch.hyperparams,
        xy_ch,
        setup_ch.cache_dir,
    )

    best_ch = FilterBest(
        train_init_ch.out.eval,
    )

    featurized_final_ch = FeaturizeFinal(
        split_ch._final,
        featurizer_config_ch,
        n_chunks,
        setup_ch.cache_dir,
    )

    TrainFinal(
        featurized_final_ch,
        setup_ch.hyperparams
            .combine(
                best_ch,
                by: 0,
            )
            .filter { v -> v[1].config_i == v[2] },
        xy_ch,
        setup_ch.cache_dir,
    )

    MakeReadme(
        TrainFinal.out.model
        .combine( 
            TrainFinal.out.eval,
            by: 0,
        )
        .combine( 
            setup_ch.samples.map { v -> [ 
                v.id, v.readme_template 
            ] }, 
            by: 0,
        )
    )

    emit:
    MakeReadme.out

}
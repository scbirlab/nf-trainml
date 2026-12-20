include { 
  MakeReadme; 
} from '../modules/arvore/readme.nf'

include {
    FilterBest;
} from './arvore/best.nf'
include {
    Featurize as FeaturizeInitial;
    Featurize as FeaturizeFinal;
} from './arvore/featurize.nf'
include {
    Setup;
} from './arvore/setup.nf'
include {
    Split;
} from './arvore/split.nf'
include { 
  Train as TrainInitial;
  Train as TrainFinal;
} from './arvore/train.nf'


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
        split_args.map { v -> v["split_reps"] },
        split_args.map { v -> v.findAll { key, value -> key != 'split_reps' }  },
        seed,
        setup_ch.cache_dir,
    )
    
    featurizer_config_ch = setup_ch.samples
        .map { v -> [
            v.id,
            file(
                v.featurizer_config 
                    ? "${params.inputs}/${v.featurizer_config}"
                    : "${projectDir}/assets/aspect/configs/empty.json",
                checkIfExists: true,
            )
        ] }
    FeaturizeInitial(
        split_ch.initial,
        featurizer_config_ch,
        n_chunks,
        setup_ch.cache_dir,
    )

    TrainInitial(
        FeaturizeInitial.out,
        setup_ch.hyperparams,
        xy_ch,
        setup_ch.cache_dir,
    )

    FilterBest(
        TrainInitial.out.eval,
    )
    
    FeaturizeFinal(
        split_ch._final,
        featurizer_config_ch,
        n_chunks,
        setup_ch.cache_dir,
    )

    TrainFinal(
        FeaturizeFinal.out,
        setup_ch.hyperparams
            .combine(
                FilterBest.out,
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
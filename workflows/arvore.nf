include { 
  MakeReadme; 
} from '../modules/arvore/readme.nf'

include {
    FilterBest;
} from './arvore/best.nf'
include {
    Featurize as FeaturizeInner;
    Featurize as FeaturizeOuter;
} from './arvore/featurize.nf'
include {
    Setup;
} from './arvore/setup.nf'
include {
    Split;
} from './arvore/split.nf'
include { 
  Train as TrainInner;
  Train as TrainOuter;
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
    FeaturizeInner(
        split_ch.inner,
        featurizer_config_ch,
        n_chunks,
        setup_ch.cache_dir,
    )

    TrainInner(
        FeaturizeInner.out,
        setup_ch.hyperparams,
        xy_ch,
        setup_ch.cache_dir,
    )

    FilterBest(
        TrainInner.out.eval,
    )
    
    FeaturizeOuter(
        split_ch.outer,
        featurizer_config_ch,
        n_chunks,
        setup_ch.cache_dir,
    )

    TrainOuter(
        FeaturizeOuter.out,
        setup_ch.hyperparams
            .map { v -> [ v[0], v[1].config_i.toString(), v[1].config ] }
            .join(
                FilterBest.out
                    .map { v -> [ v.id, v.config_i ] },
                by: [0, 1],
                failOnDuplicate: true,
            )
            .map { v -> [ v[0], [ config_i: v[1], config: v[2] ] ] },
        xy_ch,
        setup_ch.cache_dir,
    )

    readme_input = setup_ch.samples
        .map { v -> [ 
            v.id,
            file( 
                v.readme_template 
                    ? "${params.inputs}/${v.readme_template}"
                    : "${projectDir}/assets/templates/README.md",
                checkIfExists: true,
            ), 
        ] }
    outer_metrics = outer_metrics = TrainOuter.out.eval
        .map { v -> [v[0], v[2]] }
        .groupTuple(by: 0)
    MakeReadme(
        TrainOuter.out.model
            .join(outer_metrics, by: 0)
            .map { v -> [
                v[0].id,
                v[1],
                v[2],
            ] }
            .combine(
                featurizer_config_ch,
                by: 0,
            )
            .combine( 
                readme_input, 
                by: 0,
            )
    )

    emit:
    TrainOuter.out.model
    TrainOuter.out.eval

}
include { 
  ExpandConfigs; 
} from '../../modules/arvore/hyperparams.nf'


workflow Setup {

    take:
    sample_sheet

    main:
    def cache_root = file( params.cache )
        .toAbsolutePath()

    // java.nio.file.Files.createDirectories(
    //     java.nio.file.Paths.get( cache_root )
    // )
    file( cache_root ).mkdirs()

    // cache_dir = Channel.value( file( 
    //     cache_root.toString(), 
    //     checkIfExists: true,
    // ) )
    cache_dir = Channel.value( cache_root.toString() )

    csv_rows = sample_sheet
        .splitCsv( header: true )

    base_ch = csv_rows
        .map { v -> [ 
            v.id, 
            file( 
                v.model_config
                    ? "${params.inputs}/${v.model_config}"
                    : "${projectDir}/assets/arvore/configs/base.json", 
                checkIfExists: true,
            ),
        ] }
        .unique()
    hyperparam_ch = csv_rows
        .map { v -> [ 
            v.id, 
            file( 
                v.hyperparams
                    ? "${params.inputs}/${v.hyperparams}"
                    : "${projectDir}/assets/empty.json", 
                checkIfExists: true,
            ),
        ] }
        .unique()

    ExpandConfigs( 
        base_ch
            .combine( hyperparam_ch, by: 0 ),
    )

    configs_ch = ExpandConfigs.out.configs
        .flatMap { v -> v[1].withIndex().collect { e, i -> [
            v[0],
            [
                config_i: i,
                config: e,
            ]
        ] } } 
        .unique()

    emit:
    hyperparams = configs_ch
    cache_dir = cache_dir
    samples = csv_rows

}
include {
    Aspect;
    ChunkData;
    StackFeaturized;
} from '../../modules/arvore/aspect.nf'

workflow Featurize {

    take:
    data_ch
    feature_ch
    n_chunks
    cache_dir

    main:
    chunk_inputs = data_ch
        .flatMap { v -> v[1].keySet().collect { e ->
            [ 
                v[0] + [ split_name: e ], 
                v[1][e],
            ]
        } }

    ChunkData(
        chunk_inputs,
        n_chunks,
    )

    featurizer_input = ChunkData.out
        .flatMap { v -> v[-1].withIndex().collect { e, i -> [
                v[0] + [ chunk_i: i ], 
                e,
            ] }
        }
        .map { v -> [ v[0].id ] + v }
        .combine( feature_ch, by: 0 )
        .map { v -> v[1..-1] }

    Aspect(
        featurizer_input,
        cache_dir,
    )
    
    Aspect.out.data
        .map { v -> [ v[0].findAll { key, value -> key != 'chunk_i' }, v[1] ] }
        .groupTuple( by: 0 )
        | StackFeaturized

    featurized = StackFeaturized.out
        .map { v -> [ 
            v[0].findAll { key, value -> key != 'split_name' }, 
            v[0].split_name, 
            v[1],
        ] }
        .groupTuple( by: 0 )
        .map { v -> [
            v[0],
            v[1].withIndex().collectEntries { e, i -> [
                e, v[2][i]
            ] }
        ]} // meta, [train, val, test]  

    emit:
    featurized

}
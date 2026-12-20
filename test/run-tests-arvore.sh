 #!/usr/bin/env bash

set -xeuo pipefail

script_dir="$(dirname $0)"
DOCKER=${1:-no}

if [ "$DOCKER" == "gh" ]
then
    docker_flag='-profile gh -with-docker'
elif [ "$DOCKER" == "crick" ]
then
    module load Nextflow
    docker_flag='-profile standard -with-conda'
else
    docker_flag='-profile local -with-conda'
fi

PIPELINE="$(readlink -f "$script_dir"/..)"
ROOT_DIR="$script_dir"/arvore/simple

nextflow run "$PIPELINE" \
    -resume $docker_flag \
    --sample_sheet "$ROOT_DIR"/sample-sheet.csv \
    --inputs "$ROOT_DIR" \
    --outputs "$ROOT_DIR"/outputs \
    --cache "$ROOT_DIR"/outputs/cache \
    -c "$ROOT_DIR"/nextflow.config \
    -work-dir "$ROOT_DIR"/work

ROOT_DIR="$script_dir"/arvore/chem
nextflow run "$PIPELINE" \
    -resume $docker_flag \
    --sample_sheet "$ROOT_DIR"/sample-sheet.csv \
    --inputs "$ROOT_DIR" \
    --outputs "$ROOT_DIR"/outputs \
    --cache "$ROOT_DIR"/outputs/cache \
    -c "$ROOT_DIR"/nextflow.config \
    -work-dir "$ROOT_DIR"/work

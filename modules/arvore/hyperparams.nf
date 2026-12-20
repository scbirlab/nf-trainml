process ExpandConfigs {

    tag "${id}"

    publishDir(
        "${params.outputs}/${id}/experiments",
        mode: 'copy',
    )

    input:
    tuple val( id ), path( config ), path( grid )

    output:
    tuple val( id ), path( 'configs/config_*.json' ), emit: configs
    tuple val( id ), path( 'configs/grid.tsv' ), emit: manifest

    script:
    """
    #!/usr/bin/env python

    import csv
    import hashlib
    import json
    import math
    import shutil
    from itertools import product
    from pathlib import Path

    from arvore import Box
    from arvore.config import parse_model_config
    from arvore.config.instantiate import resolve_experiment_config


    def read_json(path):
        with open(path) as handle:
            return json.load(handle)


    def write_json(path, obj):
        with open(path, "w") as handle:
            json.dump(obj, handle, indent=2, sort_keys=True, allow_nan=False)
            handle.write("\n")


    def canonical_json(obj):
        return json.dumps(
            obj,
            sort_keys=True,
            separators=(",", ":"),
            allow_nan=False,
        )


    def config_hash(obj):
        return hashlib.sha256(
            canonical_json(obj).encode()
        ).hexdigest()


    def clean_scores(scores):
        result = {}
        for key, value in scores.items():
            number = float(value)
            result[key] = number if math.isfinite(number) else None
        return result


    def expand(config, grid, output):
        base = read_json(config)
        grid = read_json(grid)

        if not isinstance(grid, dict):
            raise ValueError("Grid must be a JSON object")

        output = Path(output)
        output.mkdir(parents=True, exist_ok=True)

        keys = list(grid)
        combinations = product(*(grid[key] for key in keys))

        manifest = []

        if not combinations:
            combinations = [{}]

        for index, values in enumerate(combinations):
            overrides = dict(zip(keys, values))

            dotted_overrides = [
                f"{key}={json.dumps(value)}"
                for key, value in overrides.items()
            ]

            config = resolve_experiment_config(
                base,
                overrides=dotted_overrides,
            )

            if "box" not in config:
                raise ValueError("Experiment requires a box section")

            # Canonicalise model specification.
            config["box"]["model"] = parse_model_config(
                config["box"]["model"]
            ).to_dict()

            digest = config_hash(config)
            filename = output / f"config_{index:04d}.json"

            write_json(filename, config)

            manifest.append({
                "config_i": index,
                "config_sha256": digest,
                "overrides": canonical_json(overrides),
            })

        if not manifest:
            raise ValueError("Grid generated no configurations")

        with open(output / "grid.tsv", "w", newline="") as handle:
            writer = csv.DictWriter(
                handle,
                fieldnames=list(manifest[0]),
                sep="\\t",
            )
            writer.writeheader()
            writer.writerows(manifest)

    
    if __name__ == "__main__":
        expand(
            "${config}",
            "${grid}",
            "configs",
        )
        
    """
}
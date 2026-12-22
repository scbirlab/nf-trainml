# Model card

Date: __TODAY__
Number of training rows: __NTRAIN__

E## Eval results

Train

```{json}
__TRAIN_EVAL__

```

Validation

```{json}
__VAL_EVAL__

```

Test

```{json}
__TEST_EVAL__

```

## Usage

Use model with arvore:

```{bash}
arvore predict model.ao \
    --trust-sklearn-trees \
    --pipeline featurizer.json \
    --data candidates.csv \
    --output predictions.parquet
```

## Model configuration

Model config:

```{json}
__CONFIG__

```
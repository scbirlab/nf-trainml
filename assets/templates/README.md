# Model card

Date: __TODAY__
Number of training rows: __NTRAIN__

Eval results:

```{json}
__EVAL__

```

Use model with arvore:

```{bash}
arvore predict model.ao \
    --trust-sklearn-trees \
    --pipeline featurizer.json \
    --data candidates.csv \
    --output predictions.parquet
```

Model config:

```{json}
__CONFIG__

```
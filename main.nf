#!/usr/bin/env nextflow

/*
========================================================================================
   Machine learning Nextflow pipeline
========================================================================================
   Github   : https://github.com/scbirlab/nf-trainml
   Contact  : Eachan Johnson <johnsoe@crick.ac.uk>
----------------------------------------------------------------------------------------
*/

nextflow.enable.dsl=2

/*
========================================================================================
   Help text
========================================================================================
*/

def pipeline_name = """\
         S C B I R   M A C H I N E   L E A R N I N G   P I P E L I N E
         =============================================================
         """.stripIndent()

if ( params.help ) {
   println """${pipeline_name}
         Nextflow pipeline to ....

         Usage:
            nextflow run scbirlab/nf-trainml --sample_sheet <csv> --inputs <dir>
            nextflow run scbirlab/nf-trainml -c <config-file>

         Required parameters:
            sample_sheet      Path to a CSV with information about the samples 
                                 to be processed

         Optional parameters (with defaults):  
            inputs             Directory containing inputs. Default: "./inputs".

         The parameters can be provided either in the `nextflow.config` file or on the `nextflow run` command.
   
   """.stripIndent()
   exit 0
}

/*
========================================================================================
   Check parameters
========================================================================================
*/
if ( !params.sample_sheet ) {
   throw new Exception("!!! PARAMETER MISSING: Please provide a path to sample_sheet")
}

working_dir = params.outputs

log.info """${pipeline_name}
         inputs
            input dir.     : ${params.inputs}
            sample sheet   : ${params.sample_sheet}
         output            : ${params.outputs}
         backend           : ${params.backend}
         cache             : ${params.cache}
         """
         .stripIndent()

/*
========================================================================================
   MAIN Workflow
========================================================================================
*/


include { Arvore } from './workflows/arvore.nf'
include { Duvidnn } from './workflows/duvidnn.nf'

workflow {

   sample_ch = Channel.fromPath(
      params.sample_sheet,
      checkIfExists: true,
   )
   def _val = params.validation_fraction ?: 0.0
   def _train = 1.0 - _val - params.test_fraction

   if (params.inner_folds < 1) {
      throw new IllegalArgumentException(
         "inner_folds must be at least 1"
      )
   }

   if (params.inner_folds > 1 && _val > 0) {
      throw new IllegalArgumentException(
         "validation_fraction cannot be specified with multiple inner folds"
      )
   }

   if (params.inner_folds == 1 && _val <= 0) {
      throw new IllegalArgumentException(
         "Single-fold training requires a positive validation_fraction"
      )
   }

   split_args = Channel.value( [
      split_fracs: [
         train: _train,
         val: _val,
         test: params.test_fraction,
      ],
      knn: params.faiss_neighbors,
      split_reps: params.split_replicates,
      n_folds: params.inner_folds,
   ] )

   if ( params.backend == "arvore" ) {
      Arvore(
         sample_ch,
         split_args,
         Channel.value( params.seed ),
         Channel.value( params.n_partitions ),
      )
   } else if ( params.backend == "duvidnn" ) {
      throw new IllegalArgumentException(
         "Work in progress: ${params.backend}. Use previous version of nf-trainml."
      )
      Duvidnn(
         sample_ch,
         Channel.value([
            train: _train,
            val: _val,
            test: params.test_fraction,
         ]),
         Channel.value( params.k ),
         Channel.value( params.n_partitions ),
         Channel.of( params.split_replicates ),
         Channel.value( params.epochs ),
      )
   } else {
      throw new IllegalArgumentException(
         "Unsupported backend: ${params.backend}"
      )
   }

}

/*
========================================================================================
   Workflow Event Handler
========================================================================================
*/

workflow.onComplete {

   println ( workflow.success ? """
      Pipeline execution summary
      ---------------------------
      Completed at: ${workflow.complete}
      Duration    : ${workflow.duration}
      Success     : ${workflow.success}
      workDir     : ${workflow.workDir}
      exit status : ${workflow.exitStatus}
      """ : """
      Failed: ${workflow.errorReport}
      exit status : ${workflow.exitStatus}
      """
   )
}

/*
========================================================================================
   THE END
========================================================================================
*/

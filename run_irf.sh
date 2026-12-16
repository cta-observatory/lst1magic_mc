#!/bin/bash

here=$(pwd)

configdir=${here}/irf_config

nsbnoises="1.5 2.0 2.5 3.0"

decs0="dec_2276"
#decs0="dec_3476  dec_4822  dec_6166  dec_6676  dec_931  dec_min_413"
#decs0="All" # special keyword

indir0="/storage/gpfs_data/ctalocal/LST1MAGIC/mc/tests/20260910_my_dec2276_ST0323B/DL2"
outdir0="/storage/gpfs_data/ctalocal/LST1MAGIC/mc/tests/20260910_my_dec2276_ST0323B/IRF"

#file with previous iteration of processing, to rerun only the jobs that failed or were not finished
#previous_rcs=/home/CTA/sitarek/sitarek/lst/mcproc/20241103_ST0316test/irf/joblog_st0316/stop*log

period="ST0323B"
version="v0.6.0"

joblogdir=${outdir0}/logs/joblog_${version}_${period}
ssubdir0=${here}/irf/ssub
# -----------------------
mkdir -p $joblogdir $ssubdir0
ln -s $joblogdir ${here}/irf/

script=lst1_magic_create_irf


indir0=$indir0/$period/
outdir0=$outdir0/$period/

particle=GammaTest

configs=$(ls $configdir/config*.yaml)

for noisedim in $nsbnoises; do
    echo "Processing noisedim: "$noisedim
    indir1=$indir0/NSB${noisedim}/$particle/$version/
    if [ "$decs0" = "All" ]; then
	decs=$(basename -a $(ls -d $indir1/dec*))
    else
	decs=$decs0
    fi
    for dec in $decs; do
	echo " processing "$dec

	for config in $configs; do
	    cuts=$(basename $config | sed -e 's/config_//' -e 's/\.yaml//')
	    outputdir=$outdir0/NSB${noisedim}/$particle/$version/$cuts/$dec
	    logdir=$outputdir/logs
	    mkdir -p $outputdir $logdir 

	    tag0=NSB${noisedim}_${cuts}_${dec}
	    
	    startlog=$joblogdir/start_${tag0}.log
	    initlog=$joblogdir/init_${tag0}.log # started running
	    stoplog=$joblogdir/stop_${tag0}.log
	    failedlog=$joblogdir/failed_${tag0}.log
	    ssubdir=${ssubdir0}/${tag0}
	    mkdir -p $ssubdir
	    echo -n "" >$startlog
	    echo -n "" >$initlog
	    echo -n "" >$stoplog
	    echo -n "" >$failedlog

	    config_bn=$(basename $config)

	    for nodefile in $(ls -d $indir1/$dec/dl2_*h5); do
		node=$(basename $nodefile | sed -e 's/dl2_gamma_//' -e 's/_LST-1_MAGIC_run.*//')
		echo "  processing "$node, $cuts
		tag1=${tag0}_${node}
 		ssub=$ssubdir/ssub_${node}.sh
 		htcsub=$ssubdir/htc_${node}_runs${runs}.sub
		ssub_bn=$(basename $ssub)
		if [[ ! -z $previous_rcs ]]; then
		    old_rc=$(grep $ssub_bn $previous_rcs| awk '{print $2}' | tail -n 1)
		    echo "$ssub_bn oldrc='"$old_rc"'"
		fi

		if [ "$old_rc" = "0" ]; then
		    echo "$ssub already processed skipping"
		else
		    echo $ssub >> $startlog

		    cat<<EOF > $htcsub
executable = $ssub
output = irf_${tag1}_${runs}_\$(ClusterId).\$(ProcId)_out
error = irf_${tag1}_${runs}_\$(ClusterId).\$(ProcId)_out
log = irf_${tag1}_${runs}_\$(ClusterId).\$(ProcId)_log

should_transfer_files = yes
transfer_input_files = $HOME/.profile,$config
request_memory = 4.5G
primary_unix_group = cta
+CTAJobType = prod

queue
EOF

cat<<EOF > $ssub
#!/bin/sh

ls -la
source ./.profile

conda activate mcp0.6.0

echo $ssub >> $initlog

time $script \\
--input-file-gamma $nodefile \\
--output-dir $outputdir \\
--config-file $config_bn

rc=\$?
if [ "\$rc" -e "0" ]; then
  echo $ssub \$rc >> $failedlog
fi
echo $ssub \$rc >> $stoplog

EOF

		chmod +x $ssub
		cd $logdir
		condor_submit -name  sn01-htc $htcsub
		cd $here
		fi
	    done
	done
    done
done





.#!/bin/bash

here=$(pwd)

nsbnoises="2.0"  #1.0 1.5 2.0

decs0="All" # special keyword
#decs0="dec_2276 dec_3476  dec_4822  dec_6166  dec_6676  dec_931  dec_min_413"

nodes0="All"
#nodes0=$(cat nodes_test2.txt)

indir0="/storage/gpfs_data/ctalocal/LST1MAGIC/mc/tests/20260910_my_dec2276_ST0323B/DL2"

period="ST0323B"
version="v0.6.0"

indir0=$indir0/$period/

joblogdir=${indir0}/logs/joblog_merge_${version}_${period}
ssubdir0=${here}/dl2merge/ssub
# -----------------------
mkdir -p $joblogdir $ssubdir0
ln -s $joblogdir ${here}/dl2merge/

script=merge_hdf_files


particle=GammaTest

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

	tag0=NSB${noisedim}_${dec}
	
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

	if [ "$nodes0" = "All" ]; then
	    nodes=$(basename -a $(ls -d $indir1/$dec/node*))
	else
	    nodes=$nodes0
	fi

	for node in $nodes; do
	    nodedir=$indir1/$dec/$node
	    echo "  processing "$node
	    tag1=${tag0}_${node}

	    outputdir=$indir1/$dec
	    logdir=$outputdir/logs
	    mkdir -p $outputdir $logdir 
	    echo $outputdir
 	    ssub=$ssubdir/ssub_${node}.sh
 	    htcsub=$ssubdir/htc_${node}_runs${runs}.sub

	    echo $ssub >> $startlog

cat<<EOF > $htcsub
executable = $ssub
output = dl2merge_${tag1}_${runs}_\$(ClusterId).\$(ProcId)_out
error = dl2merge_${tag1}_${runs}_\$(ClusterId).\$(ProcId)_out
log = dl2merge_${tag1}_${runs}_\$(ClusterId).\$(ProcId)_log

should_transfer_files = yes
transfer_input_files = $HOME/.profile
request_memory = 3G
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


time $script --input-dir $nodedir --output-dir $outputdir 
rc=\$?
if [ "\$rc" -ne "0" ]; then
  echo $ssub \$rc >> $failedlog
fi
echo $ssub \$rc >> $stoplog

EOF

            chmod +x $ssub
	    cd $logdir
	    condor_submit -name  sn01-htc $htcsub
	    cd $here
	done
    done
done





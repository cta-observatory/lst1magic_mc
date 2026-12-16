#!/bin/bash

here=$(pwd)

configbase=${here}/config_base.yaml

nsbnoises="2.0" #

#decs0="All"
#decs0="dec_2276 dec_3476 dec_4822 dec_6166 dec_6676 dec_931 dec_min_2924  dec_min_413"
decs0="dec_2276"


nodes0="All"
#nodes0="Needed"
#nodes0=$(cat nodes_test_all.txt)

indir0="/storage/gpfs_data/ctalocal/LST1MAGIC/mc/tests/20260910_my_dec2276_ST0323B/DL1Stereo"

outdir0="/storage/gpfs_data/ctalocal/LST1MAGIC/mc/tests/20260910_my_dec2276_ST0323B/DL2"
rfdir0="/storage/gpfs_data/ctalocal/LST1MAGIC/mc/tests/20260910_my_dec2276_ST0323B/models"

#file with previous iteration of processing, to rerun only the jobs that failed or were not finished
#previous_rcs=/home/julian.sitarek/ws/mc_proc/lstprod2/20230529_dec931_ST0317/all_stop.log

period="ST0323B"
version="v0.6.0"

joblogdir=${outdir0}/logs/joblog_${period}_${version}
ssubdir0=${here}/dl2/ssub
# -----------------------
mkdir -p $outdir0 $joblogdir $ssubdir0
ln -s $joblogdir ${here}/dl2/
script=lst1_magic_dl1_stereo_to_dl2


indir0=$indir0/$period/
rfdir0=$rfdir0/$period/

particle=GammaTest

for noisedim in $nsbnoises; do
    echo "Processing noisedim: "$noisedim
    rfdir1=$rfdir0/NSB${noisedim}/$version/
    if [ "$decs0" = "All" ]; then
	decs=$(basename -a $(ls -d $rfdir1/dec*))
    else
	decs=$decs0
    fi
    for dec in $decs; do
	echo " processing "$dec

	rfdir=$rfdir1/$dec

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
	indir1=$indir0/NSB${noisedim}/$particle/$version/

	if [ "$nodes0" = "All" ]; then
	    nodes=$(basename -a $(ls -d $indir1/node*))
	elif [ "$nodes0" = "Needed" ]; then
	    nodes=$(cat needed_${dec}.txt)
	else
	    nodes=$nodes0
	fi


	for node in $nodes; do
	    nodedir=$indir1/$node
	    echo "  processing "$node
	    tag1=${tag0}_${node}

	    outputdir=$outdir0/$period/NSB$noisedim/$particle/$version/$dec/$node
	    logdir=$outputdir/logs
	    mkdir -p $outputdir $logdir 
	    echo $outputdir
	    for infile in $(ls $nodedir/dl1_*h5); do
		runs=( $(basename $infile | awk -F"_run" '{print $2}' | cut -d'.' -f 1) )
 		ssub=$ssubdir/ssub_${node}_runs${runs}.sh
 		htcsub=$ssubdir/htc_${node}_runs${runs}.sub

		if [[ ! -z $previous_rcs ]]; then
		    old_rc=$(grep $ssub $previous_rcs| awk '{print $2}' | tail -n 1)
		    echo "oldrc='"$old_rc"'"
		fi

		if [ "$old_rc" = "0" ]; then
		    echo "$ssub already processed skipping"
		else
		    echo $ssub >> $startlog

#request_memory = 89G
#request_cpus = 6
cat<<EOF > $htcsub
executable = $ssub
output = dl1st_${tag0}_${node}_${runs}_\$(ClusterId).\$(ProcId)_out
error = dl1st_${tag0}_${node}_${runs}_\$(ClusterId).\$(ProcId)_out
log = dl1st_${tag0}_${node}_${runs}_\$(ClusterId).\$(ProcId)_log

should_transfer_files = yes
transfer_input_files = $HOME/.profile,${configbase}
request_memory = 44.5G
request_cpus = 3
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

time $script --input-file-dl1 $infile --input-dir-rfs $rfdir --output-dir $outputdir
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
		fi
	    done
	done
    done
done





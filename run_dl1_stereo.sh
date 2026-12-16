#!/bin/bash

here=$(pwd)

configbase=${here}/config_base.yaml

nsbnoises="2.0" # 1.0 1.5 2.0

#decs0="dec_2276"
decs0="All"  # special keyword
#decs0="dec_2276 dec_3476 dec_4822 dec_6166 dec_6676 dec_931 dec_min_1802  dec_min_2924  dec_min_413 dec_6166_high_density"

nodes0="All"
#nodes0=$(cat needed_dec_min_2924_missing.txt)

particles="GammaDiffuse Protons"
#particles="GammaTest"  # GammaTest is special names used in ifs later on !!

indir0="/storage/gpfs_data/ctalocal/LST1MAGIC/mc/tests/20260910_my_dec2276_ST0323B/DL1"
outdir0="/storage/gpfs_data/ctalocal/LST1MAGIC/mc/tests/20260910_my_dec2276_ST0323B/DL1Stereo"

#file with previous iteration of processing, to rerun only the jobs that failed or were not finished
#previous_rcs=/home/julian.sitarek/ws/mc_proc/lstprod2/20230425_process_dec_6166_Franca/v1.3/dl1stereo/joblog/stop_NSB2.124__GammaTest.log

period="ST0323B"
version="v0.6.0"
joblogdir=${outdir0}/logs/joblog_${period}_${version}_train
ssubdir0=${here}/dl1stereo/ssub
# -----------------------
mkdir -p $outdir0 $joblogdir $ssubdir0
ln -s $joblogdir ${here}/dl1stereo/

script=lst1_magic_stereo_reco

configbase_bn=$(basename $configbase)

indir0=$indir0/$period/

for noisedim in $nsbnoises; do
    echo "Processing noisedim: "$noisedim
    for particle in $particles; do
	echo "   processing "$particle
	indir1=$indir0/NSB${noisedim}/$particle/$version/
	
	if [ $particle = "GammaTest" ]; then
	    decs="Grid"
	elif [ "$decs0" = "All" ]; then
	    decs=$(basename -a $(ls -d $indir1/dec*))
	else
	    decs=$decs0
	fi
	for dec in $decs; do
	    echo "   processing "$dec
	    indir2=$indir1
	    if [ $particle = "GammaTest" ]; then
		dec=""
	    else
		indir2=$indir1/$dec
	    fi
	    tag0=NSB${noisedim}_${dec}_${particle}
	    
	    startlog=$joblogdir/start_${tag0}.log
	    initlog=$joblogdir/init_${tag0}.log # started running
	    stoplog=$joblogdir/stop_${tag0}.log
	    failedlog=$joblogdir/failed_${tag0}.log
	    ssubdir=${ssubdir0}/${tag0}
	    mkdir -p $ssubdir
	    echo -n "" >>$startlog
	    echo -n "" >>$initlog
	    echo -n "" >>$stoplog
	    echo -n "" >>$failedlog
	    if [ "$nodes0" = "All" ]; then
		nodes=$(basename -a $(ls -d $indir2/node*))
	    else
		nodes=$nodes0
	    fi

	    for node in $nodes; do
		nodedir=$indir2/$node
		echo "      processing "$node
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

cat<<EOF > $htcsub
executable = $ssub
output = dl1st_${tag0}_${node}_${runs}_\$(ClusterId).\$(ProcId)_out
error = dl1st_${tag0}_${node}_${runs}_\$(ClusterId).\$(ProcId)_out
log = dl1st_${tag0}_${node}_${runs}_\$(ClusterId).\$(ProcId)_log

should_transfer_files = yes
transfer_input_files = $HOME/.profile,${configbase}
request_memory = 4G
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

time $script --input-file $infile --output-dir $outputdir --config-file $configbase_bn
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
done





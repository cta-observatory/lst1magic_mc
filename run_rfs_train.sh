#!/bin/bash

here=$(pwd)

configbase=${here}/config_base.yaml

nsbnoises="1.5 2.0 2.5 3.0"

decs0="dec_2276"  ## change node_theta to node_corsika_theta in this line for protons!!
#decs0="dec_3476 dec_4822 dec_6166 dec_6676 dec_931 dec_min_1802  dec_min_2924  dec_min_413"
#decs0="All"

indir0="/storage/gpfs_data/ctalocal/LST1MAGIC/mc/tests/20260910_my_dec2276_ST0323B/DL1Stereo"
outdir0="/storage/gpfs_data/ctalocal/LST1MAGIC/mc/tests/20260910_my_dec2276_ST0323B/models"

period="ST0323B"
version="v0.6.0"

joblogdir=${outdir0}/models/joblog_${period}_${version}
ssubdir0=${here}/models/ssub
# -----------------------
mkdir -p $outdir0 $joblogdir $ssubdir0
ln -s $joblogdir ${here}/models/

script=lst1_magic_train_rfs

indir0=$indir0/$period/


nodeerrors=$joblogdir/node_errors.txt
startlog=$joblogdir/start_.log
initlog=$joblogdir/init_.log # started running
stoplog=$joblogdir/stop_.log
failedlog=$joblogdir/failed_.log
echo -n "" >>$nodeerrors
echo -n "" >>$startlog
echo -n "" >>$initlog
echo -n "" >>$stoplog
echo -n "" >>$failedlog

configbase_bn=$(basename $configbase)


for noisedim in $nsbnoises; do
    echo "Processing noisedim: "$noisedim
    indir1p=$indir0/NSB${noisedim}/Protons/$version/
    indir1g=$indir0/NSB${noisedim}/GammaDiffuse/$version/

    if [ "$decs0" = "All" ]; then
	decs=$(basename -a $(ls -d $indir1p/dec*))
    else
	decs=$decs0
    fi

    for dec in $decs; do
	echo " processing "$dec
	tag0=NSB${noisedim}_${dec}

	outputdir=$outdir0/$period/NSB$noisedim/$version/$dec/
	logdir=$outputdir/logs
	traingdir=$outputdir/train_gamma
	trainpdir=$outputdir/train_proton
	mkdir -p $outputdir $logdir $traingdir $trainpdir

	ssubdir=${ssubdir0}
	mkdir -p $ssubdir

 	ssub_gh=$ssubdir/ssub_${tag0}_gh.sh
 	ssub_en=$ssubdir/ssub_${tag0}_en.sh
 	ssub_dir=$ssubdir/ssub_${tag0}_dir.sh
 	htcsub_gh=$ssubdir/htc_${tag0}_gh.sub
 	htcsub_en=$ssubdir/htc_${tag0}_en.sub
 	htcsub_dir=$ssubdir/htc_${tag0}_dir.sub

	for nodedirp in $(ls -d $indir1p/$dec/node*); do
	    node=$(basename $nodedirp)
	    nodedirg=$indir1g/$dec/$node
	    ngamma=$(ls $nodedirg/dl1_stereo*.h5 | wc -l)
	    nproton=$(ls $nodedirp/dl1_stereo*.h5 | wc -l)

	    echo $node $ngamma $nproton
	    # !! temporary commented out
	    if [ $ngamma -eq 0 ] || [ $nproton -eq 0 ]; then 
		echo "EMPTY/MISSING  NODE, skipping the other one"
		echo $nodedirg $ngamma $nodedirp $nproton >> $nodeerrors		
	    else
		echo "FINE"
		ln -s $nodedirg/dl1_stereo*.h5 $traingdir/
		ln -s $nodedirp/dl1_stereo*.h5 $trainpdir/
	    fi
	done

	echo $ssub_gh >> $startlog
	echo $ssub_en >> $startlog
	echo $ssub_dir >> $startlog

cat<<EOF > $htcsub_gh
executable = $ssub_gh
output = RF_gh_${tag0}_\$(ClusterId).\$(ProcId)_out
error = RF_gh_${tag0}_\$(ClusterId).\$(ProcId)_out
log = RF_gh_${tag0}_\$(ClusterId).\$(ProcId)_log
request_cpus = 8
should_transfer_files = yes
transfer_input_files = $HOME/.profile,${configbase}
request_memory = 83G
primary_unix_group = cta
+CTAJobType = prod

queue
EOF

	cat<<EOF > $ssub_gh
#!/bin/sh
source ./.profile
conda activate mcp0.6.0
echo $ssub_gh >> $initlog

time $script \
--input-dir-gamma $traingdir \
--input-dir-proton $trainpdir \
--output-dir $outputdir \
--config-file  $configbase_bn \
--train-classifier 

rc=\$?
if [ "\$rc" -ne "0" ]; then
  echo $ssub_gh \$rc >> $failedlog
fi
echo $ssub_gh \$rc >> $stoplog

EOF

cat<<EOF > $htcsub_en
executable = $ssub_en
output = RF_en_${tag0}_\$(ClusterId).\$(ProcId)_out
error = RF_en_${tag0}_\$(ClusterId).\$(ProcId)_out
log = RF_en_${tag0}_\$(ClusterId).\$(ProcId)_log
request_cpus = 8
should_transfer_files = yes
transfer_input_files = $HOME/.profile,${configbase}
request_memory = 63G
primary_unix_group = cta
+CTAJobType = prod

queue
EOF
	cat<<EOF > $ssub_en
#!/bin/sh
source ./.profile
conda activate mcp0.6.0
echo $ssub_en >> $initlog

time $script \
--input-dir-gamma $traingdir \
--output-dir $outputdir \
--config-file  $configbase_bn \
--train-energy

rc=\$?
if [ "\$rc" -ne "0" ]; then
  echo $ssub_en \$rc >> $failedlog
fi
echo $ssub_en \$rc >> $stoplog

EOF

cat<<EOF > $htcsub_dir
executable = $ssub_dir
output = RF_dir_${tag0}_\$(ClusterId).\$(ProcId)_out
error = RF_dir_${tag0}_\$(ClusterId).\$(ProcId)_out
log = RF_dir_${tag0}_\$(ClusterId).\$(ProcId)_log
request_cpus = 8
should_transfer_files = yes
transfer_input_files = $HOME/.profile,${configbase}
request_memory = 63G
primary_unix_group = cta
+CTAJobType = prod

queue
EOF
	cat<<EOF > $ssub_dir
#!/bin/sh
source ./.profile
conda activate mcp0.6.0
echo $ssub_dir >> $initlog


time $script \
--input-dir-gamma $traingdir \
--output-dir $outputdir \
--config-file  $configbase_bn \
--train-disp

rc=\$?
if [ "\$rc" -ne "0" ]; then
  echo $ssub_dir \$rc >> $failedlog
fi
echo $ssub_dir \$rc >> $stoplog

EOF

        chmod +x $ssub_gh $ssub_en $ssub_dir
	cd $logdir
	condor_submit -name  sn01-htc $htcsub_gh
	condor_submit -name  sn01-htc $htcsub_en
	condor_submit -name  sn01-htc $htcsub_dir
	cd $here
    done
done



echo "Are there errors ?"
cat $nodeerrors

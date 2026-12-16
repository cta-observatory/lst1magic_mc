#!/bin/bash
here=$(pwd)

module load htc

configdir=${here}/config
configbase=${here}/config_base.yaml

nsbnoises="1.5 2.0" #  1.5 2.0"

decs0="dec_2276" #  
#decs0="All"  # special keyword
#decs0="dec_3476 dec_4822 dec_6166 dec_6166_high_density dec_6676 dec_931 dec_min_2924 dec_min_413"

nodes0="All"
#nodes0=$(cat needed_dec_min_2924_missing.txt)

#file with previous iteration of processing, to rerun only the jobs that failed or were not finished
#previous_rcs=/home/julian.sitarek/ws/mc_proc/lstprod2/20240819_v0.5.0_ST0316/dl0/iter1/joblog/stop_*

# TRAIN SAMPLES
# e.g. /fefs/aswg/workspace/georgios.voutsinas/AllSky/TrainingDataset/GammaDiffuse/dec_2276/sim_telarray/node_corsika_theta_16.087_az_108.090_/output_v1.4
#indir0="/storage/gpfs_data/ctadisk/cta-lst/MC/DL0/LSTProd2/TrainingDataset" # files transfered by Jordi
#indir0="/storage/gpfs_data/ctalocal/sitarek/LST1MAGIC/mc/sim_telarray/CNAF_prod/TrainingDataset"
#particles="GammaDiffuse Protons"


# TEST SAMPLES
# e.g. /fefs/aswg/workspace/georgios.voutsinas/AllSky/TestDataset/sim_telarray/node_theta_10.0_az_102.199_/output_v1.4 
#e.g. /fefs/aswg/data/mc/DL0/LSTProd2/TestDataset/sim_telarray/node_theta_10.0_az_102.199_/output_v1.4
#indir0="/storage/gpfs_data/ctalocal/sitarek/data/MC/TestDataset" # Crab in ST0321
#indir0="/storage/gpfs_data/ctadisk/cta-lst/MC/DL0/LSTProd2/TestDataset"
indir0="/storage/gpfs_data/ctalocal/sitarek/LST1MAGIC/mc/sim_telarray/CNAF_prod/TestDataset"
particles="GammaTest"  # GammaTest is special names used in ifs later on !!

outdir0="/storage/gpfs_data/ctalocal/LST1MAGIC/mc/tests/20260910_my_dec2276_ST0323B/DL1"

#simtel="simtel_v1.4"
simtel="sim_telarray"
period="ST0323B"
simtelperiod="ST0323B"
version="v0.6.0"

runsperjob=50

joblogdir=${outdir0}/logs/joblog_${period}_${version}_train
ssubdir0=${here}/dl0/ssub
# -----------------------
mkdir -p $outdir0 $joblogdir $ssubdir0 $configdir
ln -s $joblogdir ${here}/dl0/
script=lst1_magic_mc_dl0_to_dl1
script2=merge_hdf_files

for noisedim in $nsbnoises; do
    echo "Processing noisedim: "$noisedim
    confignsb=$configdir/config_nsb${noisedim}.yaml
    noisebright=$(echo $noisedim | awk '{print 1.15*$1^1.115}')
    biasdim=$(echo $noisedim | awk '{print 0.358*$1^0.805}')

    noisedim_m1=$(echo $noisedim | awk '{print 0.111*$1^0.634}')
    noisebright_m1=$(echo $noisedim | awk '{print 0.654*$1^0.396}')
    biasdim_m1=$(echo $noisedim | awk '{print 0.495*$1^0.435}')

    noisedim_m2=$(echo $noisedim | awk '{print 0.069*$1^1.167}')
    noisebright_m2=$(echo $noisedim | awk '{print 0.633*$1^0.476}')
    biasdim_m2=$(echo $noisedim | awk '{print 0.065*$1^1.221}')

    awk 'BEGIN{is_lst=0; is_magic1=0; is_magic2=0;} '\
'/LST:/{is_lst=1; is_magic1=0; is_magic2=0;} '\
'/increase_nsb_m1:/{is_magic1=1; is_lst=0; is_magic2=0} '\
'/increase_nsb_m2:/{is_magic2=1; is_lst=0; is_magic1=0} '\
'{if ($0 ~ "extra_noise_in_dim_pixels") {printf ("        extra_noise_in_dim_pixels: "); if (is_lst) print("'$noisedim'"); else if (is_magic1) print("'$noisedim_m1'"); else if (is_magic2) print("'$noisedim_m2'");} '\
'else if ($0 ~ "extra_bias_in_dim_pixels") {printf ("        extra_bias_in_dim_pixels: "); if (is_lst) print("'$biasdim'"); else if (is_magic1) print("'$biasdim_m1'"); else if (is_magic2) print("'$biasdim_m2'");} '\
'else if ($0 ~ "extra_noise_in_bright_pixels") {printf ("        extra_noise_in_bright_pixels: "); if (is_lst) print("'$noisebright'"); else if (is_magic1) print("'$noisebright_m1'"); else if (is_magic2) print("'$noisebright_m2'");} '\
'else print; }' \
	$configbase > $confignsb

    confignsb_bn=$(basename $confignsb)

    for particle in $particles; do
	echo "   processing "$particle
	if [ $particle = "GammaTest" ]; then
	    decs="Grid"
	elif [ "$decs0" = "All" ]; then
	    decs=$(basename -a $(ls -d $indir0/$particle/dec*))
	else
	    decs=$decs0
	fi
	for dec in $decs; do
	    echo "   processing "$dec
	    if [ $particle = "GammaTest" ]; then
		indir1=$indir0/$simtel/${simtelperiod}
		dec=""
	    else
		indir1=$indir0/$particle/$dec/$simtel/${simtelperiod}
	    fi
	    tag0=NSB${noisedim}_${dec}_${particle}
	    
	    startlog=$joblogdir/start_${tag0}.log # submitted
	    initlog=$joblogdir/init_${tag0}.log # started running
	    stoplog=$joblogdir/stop_${tag0}.log # finished running
	    failedlog=$joblogdir/failed_${tag0}.log # errors
	    ssubdir=${ssubdir0}/${tag0}
	    mkdir -p $ssubdir
	    echo -n "" >>$startlog
	    echo -n "" >>$initlog
	    echo -n "" >>$stoplog
	    echo -n "" >>$failedlog

	    if [ "$nodes0" = "All" ]; then
		nodes=$(basename -a $(ls -d $indir1/node*))
	    else
		nodes=$nodes0
	    fi

	    for node in $nodes; do
		nodedir=$indir1/$node
		indir=$nodedir/output
		echo "      processing "$node
		tag1=${tag0}_${node}
		echo $tag

		outputdir=$outdir0/$period/NSB$noisedim/$particle/$version/$dec/$node
		logdir=$outputdir/logs
		bunchdir0=$outputdir/bunchit
		mkdir -p $outputdir $logdir $bunchdir0
		echo $outputdir
		runs=( $(ls $indir/*.simtel.gz | awk -F"_run" '{print $2}' | cut -d'.' -f 1 | sort -n) )
		lastrun=${runs[-1]}
		nruns=${#runs[@]}
		echo "Runs: "${runs[0]} $lastrun", in total:"$nruns
		thisruns=" "
		i=0
		ii=0
		ibunch=0
		while (( $i < nruns ))
		do
		    thisruns="$thisruns${runs[i]} "
		    ii=$(( ii + 1 ))
		    i=$(( i + 1 ))
		    if [ "$ii" -eq "$runsperjob" ] || [ "$i" -eq "$nruns" ]; then
			bunchdir=$bunchdir0/bunch$ibunch
			first=$(echo $thisruns|cut -f1 -d' ')
 			ssub=$ssubdir/ssub_${node}_runs${first}.sh
 			htcsub=$ssubdir/htc_${node}_runs${first}.sub
			if [[ ! -z $previous_rcs ]]; then
			    old_rc=$(grep $ssub $previous_rcs| awk '{print $2}' | tail -n 1)
			    echo "oldrc='"$old_rc"'"
			fi

			if [ "$old_rc" = "0" ]; then
			    echo "$ssub already processed skipping"
			else
			    
			    echo "bunch $ibunch runs: "$thisruns			    
			    echo $ssub >> $startlog
cat<<EOF > $htcsub
executable = $ssub
output = dl0_${tag0}_${node}_${first}_\$(ClusterId).\$(ProcId)_out
error = dl0_${tag0}_${node}_${first}_\$(ClusterId).\$(ProcId)_out
log = dl0_${tag0}_${node}_${first}_\$(ClusterId).\$(ProcId)_log

should_transfer_files = yes
transfer_input_files = $HOME/.profile,${confignsb}
request_memory = 2G
primary_unix_group = cta
+CTAJobType = prod

queue
EOF

			    cat<<EOF > $ssub
#!/bin/sh

ls -la
source ./.profile

conda activate mcp0.6.0

mkdir numba
export NUMBA_CACHE_DIR=\$(pwd)/numba
echo "numba cache: "\$NUMBA_CACHE_DIR 

echo $ssub >> $initlog


mkdir -p $bunchdir /tmp/NSB$noisedim
for run in $thisruns; do
  plik=\$(ls $indir/*_run\${run}.simtel.gz)

  plikname=\$(basename \$plik)
  echo "NSB temp dirs"
  ls -l /tmp/NSB*

  echo "copying \$plikname to /tmp/NSB$noisedim/"
  cp \$plik /tmp/NSB$noisedim/\$plikname
  ls -l /tmp/NSB$noisedim/\$plikname
  echo "done, RC=\$?" 
  bunchdirtemp=${bunchdir}/temp/run_\$run
  mkdir -p \$bunchdirtemp

  time  $script  --input-file /tmp/NSB$noisedim/\$plikname  --output-dir \$bunchdirtemp --config-file $confignsb_bn
  rc=\$?
if [ "\$rc" -ne "0" ]; then
  echo \$plik \$rc >> $failedlog
else
  mv \$bunchdirtemp/* $bunchdir/
  rmdir \$bunchdirtemp
fi
  echo "removing file from temp"
  rm /tmp/NSB$noisedim/\$plikname
done
rmdir ${bunchdir}/temp
time $script2  --input-dir $bunchdir  --output-dir $outputdir/
rc=\$?
echo $ssub \$rc >> $stoplog

EOF
  
                            chmod +x $ssub
			    cd $logdir
			    condor_submit -name  sn01-htc $htcsub
			    cd $here
			fi
			thisruns=""
			ibunch=$(( ibunch + 1 ))
			ii=0
		    fi

		done


	    done
	done
    done
done





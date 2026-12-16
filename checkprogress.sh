#!/bin/bash
#RED="\e[31m"
#GREEN="\e[32m"
#ENDCOLOR="\e[0m"
RED="\033[31m"
GREEN="\033[32m"
ENDCOLOR="\033[0m"

dir=$1
for namestart in $(ls $dir/start*); do
    nall=$(wc -l $namestart | awk '{print $1}')
    namestop=$(echo $namestart | sed 's/start_/stop_/')
    namefail=$(echo $namestart | sed 's/start_/failed_/')
    ndone=$(wc -l $namestop | awk '{print $1}')
    if [ $ndone -eq $nall ] 
    then 
	echo -en $GREEN; 
    fi
    echo $namestart, $ndone "/" $nall
    awk '{print $2}' $namestop | sort | uniq -c | awk '{if ($2 == 0) {print "'${GREEN}'" $0} else {print "'${RED}'" $0}}'
    echo -en $RED
    cat $namefail
    echo -en $ENDCOLOR
done

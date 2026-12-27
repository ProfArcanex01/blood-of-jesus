# Summarise the external ten-minute observation, rejecting incomplete traces.
BEGIN { FS=","; mb=1048576 }
FNR==1 { next }
{
    n++
    if(n==1){ mode=$3; first=$5; min=$5; start=$1 }
    if($3!=mode || $2<t || $4<cpu || $7<energy)bad=1
    if($5>max)max=$5
    if($5<min)min=$5
    if(n>1 && ($4-cpu)/($2-t)>peak)peak=($4-cpu)/($2-t)
    t=$2; cpu=$4; energy=$7; sum+=$5; rss+=$6; wakeups=$8
    if(n<=6)early+=$5
    if(n>55)late+=$5
}
END {
    if(bad || n!=61 || t<600){print "Incomplete or invalid measurement"; exit 1}
    printf "%s %d observations, %.3f s, wall %.3f s\n", mode?"visible":"hidden",n,t,$1-start
    printf "CPU one core %.4f%%, peak 10 s %.4f%%, CPU time %.4f s\n",100*cpu/t,100*peak,cpu
    printf "Footprint MiB mean %.2f, min %.2f, max %.2f, first %.2f, last %.2f, first six %.2f, last six %.2f\n",sum/n/mb,min/mb,max/mb,first/mb,$5/mb,early/6/mb,late/6/mb
    printf "RSS mean %.2f MiB, energy %.6f J, average attributed power %.4f mW, idle wakeups %d\n",rss/n/mb,energy/1e9,energy/t/1e6,wakeups
}

#!/usr/bin/env bash
# Run from any directory. Append a complete batch only after all checks pass.
set -euo pipefail
cd "$(dirname "$0")/.."
p=src/polybench/polybench-c-4.2.1-beta
d=$p/medley/deriche
mkdir -p build
t=$(mktemp -d build/benchmark.XXXXXXXX)
echo "Artifacts: $t"
for wh in 32:32 1024:1032; do
    gcc -O2 -g -m64 -DW="${wh%:*}" -DH="${wh#*:}" -Isrc/perflab \
        -I"$p/utilities" -I"$d" experiments/measure.c src/perflab/kernels.c \
        "$p/utilities/polybench.c" -lm -o "$t/measure-${wh#*:}"
done
python3 - "$t" "$d/deriche.c" <<'PY'
import csv, datetime, fcntl, os, statistics, subprocess, sys, tempfile
from pathlib import Path
from collections import Counter

root=Path(sys.argv[1])
run=root.name
stamp=datetime.datetime.now().astimezone().isoformat(timespec='seconds')
def call(*args):
    return subprocess.check_output(args,text=True).strip()
commit=call('git','rev-parse','HEAD')
cpu=min(os.sched_getaffinity(0))
gcc=call('gcc','-dumpfullversion')
vg=call('valgrind','--version')
common=f'gcc {gcc} -O2 -m64; 4096-byte aligned'
configs={'A':('32768,8,64','8388608,16,64'),'B':('49152,12,64','12582912,12,64')}
variants=['baseline','optimized']
events='Dr Dw D1mr D1mw DLmr DLmw'.split()
rows=[]
cases=[(k,n) for n in (32,1032) for k in ('rotate','smooth','deriche')]
source=Path(sys.argv[2]).read_text().splitlines()
start=next(i for i,s in enumerate(source,1) if 'void naive_kernel_deriche(' in s)
lo=next(i for i,s in enumerate(source,1) if i>start and 'for (j=0; j<_PB_H; j++) {' in s and 'tm1 = SCALAR_VAL' in source[i])
hi=next(i for i,s in enumerate(source,1) if i>lo and 'for (j=0; j<_PB_H; j++) {' in s)
def add(cfg,v,metric,val,unit,tool,note,r=1):
    rows.append([run,stamp,commit,r,cfg,k,v,metric,size,dtype,val,unit,tool,common+'; '+note])
def parse(path):
    fn=''
    part=Counter()
    total=None
    for line in path.read_text().splitlines():
        if line.startswith('events:'): names=line.split()[1:]
        elif line.startswith('fn='): fn=line[3:]
        elif line.startswith('summary:'): total=dict(zip(names,map(int,line.split()[1:])))
        elif fn=='naive_kernel_deriche' and line[:1].isdigit():
            num,*vals=map(int,line.split())
            if lo<=num<hi: part.update(dict(zip(names,vals)))
    if not total or total['Dr']<=0 or total['Dw']<=0: raise RuntimeError(path)
    return total,part
def record(data,prefix,note):
    for e in events: add(cfg,v,prefix+e,data[e],'count',vg,note)
    misses=data['D1mr']+data['D1mw']
    ll=data['DLmr']+data['DLmw']
    add(cfg,v,prefix+'D1_misses',misses,'count',vg,note)
    add(cfg,v,prefix+'LLd_misses',ll,'count',vg,note)
    add(cfg,v,prefix+'D1_miss_rate',round(100*misses/(data['Dr']+data['Dw']),6),'%',vg,note)
    return misses,ll
for k,n in cases:
    exe=root/f'measure-{n}'
    if call(exe,k,'check')!='exact': raise RuntimeError(k)
    print('PASS',k,n,flush=True)
for k,n in cases:
    exe=root/f'measure-{n}'
    size=f'{1024 if k=="deriche" and n==1032 else n}x{n}'
    dtype='float32' if k=='deriche' else 'RGB16x3'
    add('native','optimized','exact_match',1,'bool','memcmp','all output bytes vs baseline')
    for cfg,(d1,ll) in configs.items():
        note=f'D1={d1} LL={ll}; single cold call including dispatch'
        pair=[]
        for v in variants:
            path=root/f'{k}-{n}-{cfg}-{v}.cg'
            with path.with_suffix('.log').open('w') as log:
                subprocess.run(['valgrind','--tool=cachegrind','--cache-sim=yes',
                    '--instr-at-start=no','--D1='+d1,'--LL='+ll,'--cachegrind-out-file='+str(path),
                    exe,k,v],check=True,stdout=log,stderr=log)
            data,part=parse(path)
            pair.append(record(data,'',note))
            if k=='deriche' and v=='baseline':
                if part['Dw']!=(1024 if n==1032 else 32)*n: raise RuntimeError('pass attribution')
                record(part,'pass1_',f'first column pass in context; deriche.c {lo}-{hi-1}; '+note)
        print(k,size,cfg,pair,flush=True)
        for i,m in enumerate(('D1','LLd')):
            add(cfg,'optimized',m+'_reduction',round(100*(1-pair[1][i]/pair[0][i]),6),'%',vg,note+'; vs baseline')
    times=[[],[]]
    note=f'warm; cpu={cpu}; alternating order; calls/sample={1000 if n==32 else 1}'
    for line in call('taskset','-c',str(cpu),exe,k,'time').splitlines():
        r,i,ms=line.split()
        times[int(i)].append(float(ms))
        add('native',variants[int(i)],'time_ms',ms,'ms','CLOCK_MONOTONIC',note,int(r)+1)
    if any(len(x)!=15 or min(x)<=0 for x in times): raise RuntimeError('timing')
    med=list(map(statistics.median,times))
    for v,x in zip(variants,med): add('native',v,'median_ms',x,'ms','CLOCK_MONOTONIC',note,0)
    add('native','optimized','speedup',round(med[0]/med[1],6),'x','CLOCK_MONOTONIC',note,0)
    print('ms',med,flush=True)
target=Path('experiments/results.csv')
header='run_id,timestamp,commit,round,config,kernel,variant,metric,size,dtype,value,unit,tool,notes'.split(',')
with open(root/'batch.csv','w',newline='') as f:
    writer=csv.writer(f,lineterminator='\n')
    writer.writerow(header)
    writer.writerows(rows)
with open('build/benchmark.lock','a') as lock:
    fcntl.flock(lock,fcntl.LOCK_EX)
    old=target.read_bytes()
    if next(csv.reader(old.decode().splitlines()))!=header: raise RuntimeError('unexpected CSV header')
    with tempfile.NamedTemporaryFile(dir=target.parent,delete=False) as f:
        f.write(old)
        if not old.endswith(b'\n'): f.write(b'\n')
        f.write((root/'batch.csv').read_bytes().split(b'\n',1)[1])
    os.chmod(f.name,target.stat().st_mode & 0o777)
    if target.read_bytes()!=old: raise RuntimeError('CSV changed during write')
    os.replace(f.name,target)
print('Saved',len(rows),'rows:',run)
PY

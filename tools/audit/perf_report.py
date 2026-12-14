"""Build tables from pass_bench.py logs. Require the entire campaign and every connected process."""
import json
import statistics
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
MAPS = json.loads((ROOT/'data/gravelight/campaign.json').read_text('utf8'))['chain']
ROUNDS = (1, 15, 30)


def read(tag):
    rows = {}
    errors = {}
    for folder in tag.split(','):
        for log in sorted((ROOT/'.smoke_logs'/folder).glob('p*.log')):
            raw = log.read_text('utf8', errors='replace')
            for line in raw.splitlines():
                if line.startswith('SCRIPT ERROR:'):
                    errors[line] = errors.get(line, 0) + 1
                if line.startswith('BENCH_ROW '):
                    x = json.loads(line.split(' ', 1)[1])
                    rows[x['seats'], x['slot'], x['map'], x['round']] = x
    expected = [(n, i, m, r) for n in range(1,5) for i in range(n) for m in MAPS for r in ROUNDS]
    missing = [key for key in expected if key not in rows]
    if missing:
        raise ValueError(f'{len(missing)} measurements missing, including {missing[:2]}')
    return {k:rows[k] for k in expected}, errors


def role(slot):
    return ['host','client 1','client 2 (headless)','client 3 (headless)'][slot]


def report(tag, comparison=None):
    data, errors = read(tag)
    before = read(comparison)[0] if comparison else {}
    title = 'Results' if comparison else 'Baseline'
    lines = ['# Claude Zombies · '+title,'',
             'Godot 4.7.2 Forward+, Windows, Ryzen 7 7800X3D and RTX 5090. Medium, 1920×1080 offscreen, 90% internal scale, uncapped with VSync disabled, silent audio driver. The host and first client render. Additional processes run headlessly and exercise networking and simulation only. All share one PC with other workloads. Loopback does not simulate internet latency, loss or a mid-range GPU.','',
             'Each campaign scene loads normally. The driver selects rounds 1, 15 and 30 in order and requests 6, 24 and 24 actors from the debug director. Z is the resulting live count, which can change during the sample. A stationary spawn view and short windows of at least 3 seconds and 100 frames test horde load. They do not certify an uninterrupted playthrough or a frame-rate guarantee.','',
             'Mean FPS uses elapsed frame intervals. Low is 1000 divided by the mean of the slowest 1% of frames in milliseconds. Frame, process callbacks, render CPU including setup, viewport GPU and physics callbacks are milliseconds per frame. These spans can overlap and exclude some engine work. They cannot be summed. Memory is Godot static allocation and reported video memory in MiB, per process. Draw calls are frame averages.','',
             'Tick is observed physics Hz. RX and TX are ENet KiB/s at each endpoint, including protocol overhead. Host traffic aggregates peers. RPC columns count outgoing player, world and zombie snapshot batches in the window, measured by send-counter advances or client send cadence. They exclude event RPCs and count a fan-out once. A dash marks unavailable rendering data.','',
             'Reproduce from the project root with `python -I tools/audit/pass_bench.py --run '+tag.split(',')[0]+' --seconds 3 --seats 1 2 3 4 --render 0 1`. Run `python -I tools/audit/perf_report.py '+tag+(' '+comparison if comparison else '')+'` to rebuild these tables.','',
             '## Round 30 with four players','',
             '| Scene | Seat | '+('Before mean | Before low | Before RX | ' if comparison else '')+'Mean FPS | Low FPS | RX KiB/s | TX KiB/s |',
             '|---|---|'+('---:|---:|---:|' if comparison else '')+'---:|---:|---:|---:|']
    for m in MAPS:
        for i in (0,1):
            k = (4,i,m,30)
            x = data[k]
            pre = '{fps:.1f} | {low:.1f} | {rx:.1f} | '.format(**before[k]) if comparison else ''
            lines.append(f'| {m} | {role(i)} | '+pre+'{fps:.1f} | {low:.1f} | {rx:.1f} | {tx:.1f} |'.format(**x))
    for i in (0,1):
        sample = [data[4,i,m,30] for m in MAPS]
        passed = sum(x['fps']>=60 and x['low']>45 for x in sample)
        lines.extend(['', f'{role(i).capitalize()} met both thresholds on {passed} of {len(MAPS)} maps. Median map mean was {statistics.median(x["fps"] for x in sample):.1f} FPS. Median map low was {statistics.median(x["low"] for x in sample):.1f} FPS.'])
    lines.extend(['','## Diagnostics',''])
    if errors:
        for detail,n in errors.items():
            lines.append(f'- {n} occurrences of `{detail}`')
    else:
        lines.append('No GDScript errors reported by the measured processes.')
    for (n,i,m,r), x in data.items():
        if m==MAPS[0] and r==1:
            lines.extend(['', '## '+('Solo' if n==1 else f'{n} players · {role(i)}'),'',
                '| Map | R | Z | s | Frames | FPS | Low | Frame | Process | Render CPU | GPU | Phys | Draws | RAM | VRAM | Tick | RX | TX | RPC P/W/Z |',
                '|---|'+'---:|'*18])
        x = x.copy()
        x['gfx'] = '{render_cpu_ms:.2f} | {gpu_ms:.2f}'.format(**x) if i<2 else '– | –'
        x['video'] = f'{x["vram"]:.0f}' if i<2 else '–'
        x['calls'] = f'{x["draws"]:.0f}' if i<2 else '–'
        lines.append(('| {map} | {round} | {zombies} | {seconds:.2f} | {frames} | {fps:.1f} | {low:.1f} | {ms:.2f} | '
                      '{process_ms:.2f} | {gfx} | {physics_ms:.2f} | {calls} | {ram:.0f} | {video} | {ticks:.1f} | '
                      '{rx:.2f} | {tx:.2f} | {rpc[players]}/{rpc[state]}/{rpc[zombies]} |').format(**x))
    (ROOT/'docs'/('PERF_'+title.upper()+'.md')).write_text('\n'.join(lines)+'\n',encoding='utf8',newline='\n')


if __name__ == '__main__':
    report(*sys.argv[1:])

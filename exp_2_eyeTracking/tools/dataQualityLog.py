#!/usr/bin/env python3
"""Per-session eye-data quality log for r0013. Read-only.

Scans data_r0013/ for sbj_<ID> folders, converts each EDF with edf2asc, and
writes two sheets:

    analysis/results/data_quality_sessions.csv   one row per subject x session
    analysis/results/data_quality_blocks.csv     one row per subject x block

Run it after every participant:

    python3 -I tools/dataQualityLog.py                 # all subjects
    python3 -I tools/dataQualityLog.py 63 64           # just these

What it is for: a poor calibration, and worse a MISSING one, is invisible in the
behavioural files and easy to lose. sbj_64's blocks 4 and 5 ran with no
calibration at all and nothing in the data said so - the only trace is the
absence of a `!CAL CALIBRATION` line in the EDF between two BLOCK_STARTs. The
blocks sheet makes that a column.

Everything is derived from the EDF and from p.screenCal in the saved settings,
so no per-subject constants need editing here. Degrees use each session's own
screenCal.pxPerDeg - never the Host's figure, which is wrong on EEGBETADELLPC1.

Nothing is written inside data_r0013/. ASC conversions are cached under
tempdir/r0013_quality/ and reused, so a rerun is cheap.
"""
import os
import re
import sys
import csv
import math
import glob
import shutil
import tempfile
import subprocess
import statistics as st

MISS = -32768.0
CENTRE = (960.0, 540.0)
AOI_RADIUS_DEG = 1.5            # what an offset has to beat to score AOIs
MIN_BASELINE_SAMPLES = 50       # 100 ms at 500 Hz

# Verdict thresholds. SR Research call < 1.0 deg avg / < 1.5 deg max GOOD; the
# stricter pair is what this paradigm wants, because the AOI radius is 1.5 deg
# and the items sit at 5 deg.
VAL_GOOD = (0.50, 1.00)
VAL_FAIR = (1.00, 1.50)
LOSS_FLAG = 10.0                # per cent
OFFSET_FLAG = 1.5               # deg, median ITI offset


# ----------------------------------------------------------------- locating things

def repo_paths():
    tools = os.path.dirname(os.path.abspath(__file__))
    exp = os.path.dirname(tools)
    return exp, os.path.join(exp, 'data_r0013'), os.path.join(exp, 'analysis', 'results')


def find_edf2asc():
    cands = [
        os.path.join(os.path.expanduser('~'), '.local', 'opt', 'eyelink', 'root', 'usr', 'bin', 'edf2asc'),
        os.path.join(os.path.expanduser('~'), '.local', 'bin', 'edf2asc'),
        '/usr/bin/edf2asc',
        shutil.which('edf2asc') or '',
    ]
    for c in cands:
        if c and os.path.isfile(c) and os.access(c, os.X_OK):
            return c
    raise SystemExit('edf2asc not found. See analysis/pipeline/paths_r0013.m for where it lives.')


def subjects(data_dir, wanted):
    """Exact sbj_<digits> folders only - never the _raw_attempts or old_temp trees."""
    out = []
    for p in sorted(glob.glob(os.path.join(data_dir, 'sbj_*'))):
        name = os.path.basename(p)
        if not os.path.isdir(p) or not re.fullmatch(r'sbj_(\d+)', name):
            continue
        sid = name.split('_')[1]
        if wanted and sid not in wanted:
            continue
        out.append((sid, p))
    return out


def convert(edf, cache, exe, samples):
    tag = os.path.basename(edf)[:-4] + ('_s' if samples else '_e')
    asc = os.path.join(cache, tag + '.asc')
    if os.path.isfile(asc) and os.path.getmtime(asc) >= os.path.getmtime(edf):
        return asc
    cmd = [exe, '-y', '-q'] + ([] if samples else ['-e']) + (['-miss', str(int(MISS))] if samples else []) + [edf, asc]
    r = subprocess.run(cmd, capture_output=True, text=True)
    if r.returncode != 0 or not os.path.isfile(asc):
        sys.stderr.write('edf2asc failed on %s: %s\n' % (edf, (r.stderr or '').strip()[:200]))
        return None
    return asc


# ----------------------------------------------------------------- settings files

def screen_cal(folder, sid, phase):
    """px/deg and viewing distance from the session's own saved settings."""
    try:
        from scipy.io import loadmat
    except ImportError:
        return {}
    f = os.path.join(folder, 'sbj_%s_r0013%sSIandP.mat' % (sid, 'Main' if phase == 'main' else ''))
    if not os.path.isfile(f):
        return {}
    try:
        m = loadmat(f, struct_as_record=True)
    except Exception:
        return {}
    top = 'SIandP_main' if phase == 'main' else 'SIandP'
    if top not in m:
        return {}
    try:
        S = m[top][0, 0]
        p = S['p'][0, 0]
        sc = p['screenCal'][0, 0]
        out = {}
        for k, key in (('pxPerDeg', 'pxPerDeg'), ('distanceCm', 'distanceCm'), ('pxPerMm', 'pxPerMm')):
            try:
                out[key] = float(sc[k].ravel()[0])
            except Exception:
                pass
        for k, key in (('host', 'rig'), ('date', 'screenCalDate')):
            try:
                out[key] = str(sc[k].ravel()[0])
            except Exception:
                pass
        try:
            out['sessionDate'] = str(S['date'].ravel()[0])
        except Exception:
            pass
        return out
    except Exception:
        return {}


# ----------------------------------------------------------------- the EDF parse

def parse_events(asc):
    """Header, configuration, and the calibration/validation sequence."""
    d = dict(serial='', hostsw='', pupil_units='', eyes='', rate='', elclcfg='',
             n_cal=0, n_cal_failed=0, n_val=0, n_val_aborted=0, edf_date='',
             vals=[], blocks=[], new_code_msgs=set())
    block = None
    pending = []      # validations since the last BLOCK_START
    cal_since = 0
    with open(asc, 'r', errors='replace') as f:
        for line in f:
            if line.startswith('**'):
                if 'SERIAL NUMBER:' in line:
                    d['serial'] = line.split(':', 1)[1].strip()
                elif 'EYELINK II CL v' in line:
                    m = re.search(r'v([0-9.]+)', line)
                    if m:
                        d['hostsw'] = m.group(1)
                elif line.startswith('** DATE:'):
                    d['edf_date'] = line.split(':', 1)[1].strip()
                continue
            if line.startswith('PUPIL'):
                d['pupil_units'] = line.split()[-1]
                continue
            if line.startswith('EVENTS') or line.startswith('SAMPLES'):
                p = line.split()
                if 'RATE' in p:
                    d['rate'] = p[p.index('RATE') + 1]
                d['eyes'] = ''.join(x[0] for x in p if x in ('LEFT', 'RIGHT'))
                continue
            if not line.startswith('MSG'):
                continue
            p = line.split()
            if len(p) < 3:
                continue
            t, key = float(p[1]), p[2]
            if key == 'ELCLCFG' and len(p) > 3:
                d['elclcfg'] = p[3]
            elif key in ('CAL_AREA_PROPORTION', 'CAL_AREA_DEG', 'VIEWING_DISTANCE_CM',
                         'CAMERA_DISTANCE_CM', 'CAMERA_FRONT_DISTANCE_CM'):
                d['new_code_msgs'].add(key)
            elif key == 'BLOCK_START':
                if block is not None:
                    d['blocks'].append(dict(block=block, n_cal=cal_since, vals=pending))
                try:
                    block = int(p[3])
                except (IndexError, ValueError):
                    block = None
                pending, cal_since = [], 0
            elif key in ('LUMCONTROL_BLOCK_START', 'EXPERIMENT_END'):
                if block is not None:
                    d['blocks'].append(dict(block=block, n_cal=cal_since, vals=pending))
                    block, pending, cal_since = None, [], 0
            elif key == '!CAL':
                if 'CALIBRATION' in line:
                    d['n_cal'] += 1
                    cal_since += 1
                    if 'FAILED' in line:
                        d['n_cal_failed'] += 1
                elif 'VALIDATION' in line:
                    if 'ABORTED' in line:
                        d['n_val_aborted'] += 1
                        continue
                    try:
                        i = p.index('ERROR')
                        j = p.index('VALIDATION')
                        v = dict(t=t, eye=p[j + 3], grade=p[j + 4],
                                 avg=float(p[i + 1]), max=float(p[i + 3]))
                        d['n_val'] += 1
                        d['vals'].append(v)
                        pending.append(v)
                    except (ValueError, IndexError):
                        pass
    if block is not None:
        d['blocks'].append(dict(block=block, n_cal=cal_since, vals=pending))
    return d


def parse_samples(asc, pxdeg):
    """Loss, blinks, and the ITI-baseline offset / precision, per trial."""
    trials, blinks = [], 0
    cur, inbase, base = None, False, []
    block = None
    nL = nLmiss = 0
    with open(asc, 'r', errors='replace') as f:
        for line in f:
            c = line[0]
            if c.isdigit():
                if cur is None:
                    continue
                p = line.split()
                try:
                    t = float(p[0]); x = float(p[1]); y = float(p[2]); pu = float(p[3])
                except (ValueError, IndexError):
                    continue
                ok = x > MISS + 1 and pu > 0
                nL += 1
                if not ok:
                    nLmiss += 1
                elif inbase:
                    base.append((t, x, y))
                continue
            if line.startswith('EBLINK'):
                blinks += 1
                continue
            if not line.startswith('MSG'):
                continue
            p = line.split()
            if len(p) < 3:
                continue
            key = p[2]
            if key == 'BLOCK' and len(p) > 3:
                try:
                    block = int(p[3])
                except ValueError:
                    pass
            elif key == 'BLOCK_START' and len(p) > 3:
                try:
                    block = int(p[3])
                except ValueError:
                    pass
            elif key == 'TRIAL_START':
                cur = dict(block=block)
                nL = nLmiss = 0
            elif key == 'BASELINE_WINDOW_START':
                inbase, base = True, []
            elif key == 'TRIAL_END':
                if cur is not None:
                    r = dict(block=cur['block'], nL=nL, nLmiss=nLmiss)
                    if len(base) >= MIN_BASELINE_SAMPLES and pxdeg:
                        xs = [b[1] for b in base]; ys = [b[2] for b in base]
                        r['dx'] = (st.median(xs) - CENTRE[0]) / pxdeg
                        r['dy'] = (st.median(ys) - CENTRE[1]) / pxdeg
                        sq = [(base[i][1] - base[i - 1][1]) ** 2 + (base[i][2] - base[i - 1][2]) ** 2
                              for i in range(1, len(base)) if base[i][0] - base[i - 1][0] <= 3]
                        if len(sq) >= 20:
                            r['rms'] = math.sqrt(sum(sq) / len(sq)) / pxdeg
                    trials.append(r)
                cur, inbase = None, False
    return trials, blinks


# ----------------------------------------------------------------- summarising

def med(v):
    v = [x for x in v if x == x]
    return st.median(v) if v else None


def pctl(v, q):
    v = sorted(x for x in v if x == x)
    return v[min(len(v) - 1, int(q * len(v)))] if v else None


def fmt(x, nd=3):
    return '' if x is None else ('%.*f' % (nd, x))


def verdict(val_avg, val_max, missing, loss, offset):
    """One word the sheet can be sorted on, plus why."""
    flags = []
    if missing:
        flags.append('MISSING CAL')
    if val_avg is None:
        flags.append('no validation')
    elif val_avg > VAL_FAIR[0] or (val_max is not None and val_max > VAL_FAIR[1]):
        flags.append('cal POOR')
    elif val_avg > VAL_GOOD[0] or (val_max is not None and val_max > VAL_GOOD[1]):
        flags.append('cal FAIR')
    if loss is not None and loss > LOSS_FLAG:
        flags.append('loss %.0f%%' % loss)
    if offset is not None and offset > OFFSET_FLAG:
        flags.append('offset %.1fdeg' % offset)
    if not flags:
        return 'GOOD', ''
    sev = 'POOR' if ('MISSING CAL' in flags or 'cal POOR' in flags or 'no validation' in flags) else 'FAIR'
    return sev, '; '.join(flags)


SESSION_COLS = [
    'subject', 'session', 'session_date', 'edf_date', 'rig', 'tracker_serial', 'host_sw',
    'distance_cm', 'px_per_deg', 'screencal_date', 'eyes', 'sample_rate_hz', 'pupil_units',
    'mount_cfg', 'rig_geometry_logged', 'n_trials', 'n_blocks', 'blocks_without_calibration',
    'n_calibrations', 'n_cal_failed', 'n_validations', 'n_val_aborted',
    'val_avg_median_deg', 'val_avg_worst_deg', 'val_max_median_deg', 'val_max_worst_deg',
    'n_good', 'n_fair', 'n_poor', 'data_loss_pct', 'blink_events',
    'iti_offset_median_deg', 'iti_offset_p90_deg', 'pct_baselines_over_1p5deg',
    'systematic_ratio', 'precision_rms_deg', 'verdict', 'flags', 'notes',
]

BLOCK_COLS = [
    'subject', 'session', 'block', 'calibrated', 'n_validations',
    'val_avg_deg', 'val_max_deg', 'grade', 'n_trials', 'data_loss_pct',
    'iti_offset_median_deg', 'precision_rms_deg', 'flag',
]


def main(argv):
    wanted = set(argv[1:])
    exp, data_dir, res_dir = repo_paths()
    exe = find_edf2asc()
    cache = os.path.join(tempfile.gettempdir(), 'r0013_quality')
    os.makedirs(cache, exist_ok=True)
    os.makedirs(res_dir, exist_ok=True)

    srows, brows = [], []
    for sid, folder in subjects(data_dir, wanted):
        for phase, prefix in (('learning', 'LP'), ('main', 'MN')):
            edf = os.path.join(folder, '%s%s.edf' % (prefix, sid))
            if not os.path.isfile(edf):
                continue
            cal = screen_cal(folder, sid, phase)
            pxdeg = cal.get('pxPerDeg')
            ev = convert(edf, cache, exe, samples=False)
            sa = convert(edf, cache, exe, samples=True)
            if ev is None or sa is None:
                continue
            E = parse_events(ev)
            T, blinks = parse_samples(sa, pxdeg)

            L = sum(t['nL'] for t in T)
            Lm = sum(t['nLmiss'] for t in T)
            loss = 100.0 * Lm / L if L else None
            offs = [math.hypot(t['dx'], t['dy']) for t in T if 'dx' in t]
            dxs = [t['dx'] for t in T if 'dx' in t]
            dys = [t['dy'] for t in T if 'dy' in t]
            rms = [t['rms'] for t in T if 'rms' in t]
            sysr = None
            if offs:
                mv = math.hypot(st.mean(dxs), st.mean(dys))
                mr = st.mean(offs)
                sysr = mv / mr if mr else None

            # Per-eye medians collapsed: report the worse eye, which is what limits
            # the data. A one-eye recording simply has one.
            per_eye = {}
            for v in E['vals']:
                per_eye.setdefault(v['eye'], []).append(v)
            val_avg_med = med([med([v['avg'] for v in vs]) for vs in per_eye.values()]) if per_eye else None
            if per_eye:
                val_avg_med = max(med([v['avg'] for v in vs]) for vs in per_eye.values())
                val_max_med = max(med([v['max'] for v in vs]) for vs in per_eye.values())
                val_avg_worst = max(v['avg'] for v in E['vals'])
                val_max_worst = max(v['max'] for v in E['vals'])
            else:
                val_max_med = val_avg_worst = val_max_worst = None
            grades = {g: sum(1 for v in E['vals'] if v['grade'] == g) for g in ('GOOD', 'FAIR', 'POOR')}

            missing = [str(b['block']) for b in E['blocks'] if b['n_cal'] == 0]
            offmed = med(offs)
            sev, flags = verdict(val_avg_med, val_max_med, missing, loss, offmed)

            srows.append({
                'subject': sid, 'session': phase,
                'session_date': cal.get('sessionDate', ''), 'edf_date': E['edf_date'],
                'rig': cal.get('rig', ''), 'tracker_serial': E['serial'], 'host_sw': E['hostsw'],
                'distance_cm': fmt(cal.get('distanceCm'), 1), 'px_per_deg': fmt(pxdeg, 3),
                'screencal_date': cal.get('screenCalDate', ''),
                'eyes': E['eyes'], 'sample_rate_hz': E['rate'], 'pupil_units': E['pupil_units'],
                'mount_cfg': E['elclcfg'],
                'rig_geometry_logged': 'yes' if E['new_code_msgs'] else 'no',
                'n_trials': len(T), 'n_blocks': len(E['blocks']),
                'blocks_without_calibration': ','.join(missing),
                'n_calibrations': E['n_cal'], 'n_cal_failed': E['n_cal_failed'],
                'n_validations': E['n_val'], 'n_val_aborted': E['n_val_aborted'],
                'val_avg_median_deg': fmt(val_avg_med, 2), 'val_avg_worst_deg': fmt(val_avg_worst, 2),
                'val_max_median_deg': fmt(val_max_med, 2), 'val_max_worst_deg': fmt(val_max_worst, 2),
                'n_good': grades['GOOD'], 'n_fair': grades['FAIR'], 'n_poor': grades['POOR'],
                'data_loss_pct': fmt(loss, 2), 'blink_events': blinks,
                'iti_offset_median_deg': fmt(offmed, 3),
                'iti_offset_p90_deg': fmt(pctl(offs, 0.9), 3),
                'pct_baselines_over_1p5deg': fmt(100.0 * sum(1 for o in offs if o > AOI_RADIUS_DEG) / len(offs), 1) if offs else '',
                'systematic_ratio': fmt(sysr, 2), 'precision_rms_deg': fmt(med(rms), 4),
                'verdict': sev, 'flags': flags, 'notes': '',
            })

            by_block = {}
            for t in T:
                by_block.setdefault(t['block'], []).append(t)
            for b in E['blocks']:
                g = by_block.get(b['block'], [])
                off = [math.hypot(t['dx'], t['dy']) for t in g if 'dx' in t]
                r = [t['rms'] for t in g if 'rms' in t]
                L = sum(t['nL'] for t in g); Lm = sum(t['nLmiss'] for t in g)
                last = b['vals'][-1] if b['vals'] else None
                brows.append({
                    'subject': sid, 'session': phase, 'block': b['block'],
                    'calibrated': 'yes' if b['n_cal'] else 'NO',
                    'n_validations': len(b['vals']),
                    'val_avg_deg': fmt(last['avg'], 2) if last else '',
                    'val_max_deg': fmt(last['max'], 2) if last else '',
                    'grade': last['grade'] if last else '',
                    'n_trials': len(g),
                    'data_loss_pct': fmt(100.0 * Lm / L if L else None, 2),
                    'iti_offset_median_deg': fmt(med(off), 3),
                    'precision_rms_deg': fmt(med(r), 4),
                    'flag': 'NO CALIBRATION' if not b['n_cal'] else
                            ('no validation' if not b['vals'] else
                             ('POOR' if last['grade'] == 'POOR' else '')),
                })

    for name, cols, rows in (('data_quality_sessions.csv', SESSION_COLS, srows),
                             ('data_quality_blocks.csv', BLOCK_COLS, brows)):
        path = os.path.join(res_dir, name)
        with open(path, 'w', newline='') as f:
            w = csv.DictWriter(f, fieldnames=cols)
            w.writeheader()
            w.writerows(rows)
        print('wrote %s  (%d rows)' % (path, len(rows)))

    print()
    print('%-5s %-9s %-7s %-9s %-9s %-7s %s' % ('sbj', 'session', 'verdict', 'val_avg', 'val_max', 'noCal', 'flags'))
    for r in srows:
        print('%-5s %-9s %-7s %-9s %-9s %-7s %s' % (
            r['subject'], r['session'], r['verdict'], r['val_avg_median_deg'],
            r['val_max_median_deg'], r['blocks_without_calibration'] or '-', r['flags']))


if __name__ == '__main__':
    main(sys.argv)

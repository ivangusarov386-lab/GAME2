#!/usr/bin/env python3
"""Run Godot regression checks without adding the test harness to the playable PCK."""
from pathlib import Path
import argparse
import os
import subprocess
import tempfile
from patch_game import ROOT, pack, unpack

parser = argparse.ArgumentParser()
parser.add_argument('godot', help='Path to the Godot 4.7.2 executable')
parser.add_argument('--suite', choices=['run', 'events', 'training'], default='run')
args = parser.parse_args()
header, entries = unpack((ROOT / 'index.pck').read_bytes())
entries.pop('scripts/main.gd.remap', None)
entries.pop('scripts/main.gdc', None)
suite = {'run': 'run_cycle_regression.gd', 'events': 'new_events_regression.gd', 'training': 'training_regression.gd'}[args.suite]
if args.suite == 'training':
    entries['tests/training_main.gd'] = entries['scripts/main.gd']
entries['scripts/main.gd'] = (ROOT / 'tools' / suite).read_bytes()
with tempfile.TemporaryDirectory(prefix='gto-test-') as folder:
    folder = Path(folder)
    target = folder / 'test.pck'
    target.write_bytes(pack(header, entries))
    env = dict(os.environ, XDG_DATA_HOME=str(folder / 'data'), XDG_CONFIG_HOME=str(folder / 'config'), XDG_CACHE_HOME=str(folder / 'cache'))
    run = subprocess.run([args.godot, '--headless', '--main-pack', str(target), '--quit-after', '120'], capture_output=True, text=True, env=env, timeout=30)
    print(run.stdout, end='')
    if run.stderr:
        print(run.stderr, end='')
    if run.returncode or 'ERROR' in run.stderr or 'PASS:' not in run.stdout:
        raise SystemExit(1)

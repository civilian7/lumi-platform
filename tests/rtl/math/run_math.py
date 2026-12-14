"""System.Math verification suite: builds and runs everything that checks it, prints MATH SUITE OK.

    python tests/rtl/math/run_math.py [--long] [--crt]

  MathCheck     fixed cases (exact values, edges, Delphi behaviour)
  MathAccuracy  dumps results for random and hard inputs; accuracy/check.py measures the error against exact or
                high-precision references (fractions, decimal), for both code paths (FMA and the SSE2 baseline)
  MathProps     properties on many random inputs (monotonic, symmetric, exact cases, special values, finance
                identities, the two code paths within an ulp)
  paths         finance and statistics give the same bits on both code paths
  cross         System.Math compiled again from source at -O1 and -O3 (as MathCross): the dumps must be the
                same bits as the lib's - an optimizer bug shows up as a difference

--long multiplies the random cases (accuracy x5, properties x5); --crt adds the Windows CRT's error table.
Uses the lib in lib\\win64 (build-tools.ps1 first). Outputs go to out\\math."""

import hashlib
import os
import shutil
import subprocess
import sys
from concurrent.futures import ThreadPoolExecutor

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__)))))
PPC = os.path.join(os.environ.get('LUMI_TOOLCHAIN') or os.path.join(os.path.dirname(ROOT), 'MoonCompiler', 'toolchain'), 'bin', 'x86_64-win64', 'ppcx64.exe')
OUT = os.path.join(ROOT, 'out', 'math')
TESTS = os.path.join(ROOT, 'tests', 'rtl', 'math')
LIB = os.path.join(ROOT, 'lib', 'win64')

LONG = '--long' in sys.argv
CRT = '--crt' in sys.argv
SCALE = '5' if LONG else '1'

failures = []


def compile_program(source, out_dir, extra=()):
    os.makedirs(out_dir, exist_ok=True)
    command = [PPC, '-n', '-B', '@' + os.path.join(LIB, 'base.cfg'), '@' + os.path.join(ROOT, 'platform.cfg'),
               '-FU' + out_dir, '-FE' + out_dir, '-vq', '-Fu' + LIB + os.sep, *extra, source]
    result = subprocess.run(command, cwd=ROOT, capture_output=True, text=True, errors='replace')
    exe = os.path.join(out_dir, os.path.splitext(os.path.basename(source))[0] + '.exe')
    if result.returncode != 0 or not os.path.exists(exe):
        print(result.stdout[-3000:], result.stderr[-2000:])
        raise SystemExit(f'FAIL build {source}')
    return exe


def run(name, command, ok_text):
    result = subprocess.run(command, cwd=OUT, capture_output=True, text=True, errors='replace')
    output = result.stdout + result.stderr
    passed = result.returncode == 0 and ok_text in output
    return name, passed, output


def digest(path):
    with open(path, 'rb') as file:
        return hashlib.md5(file.read()).hexdigest()


def cross_build(level):
    """System.Math as MathCross at -O<level>, MathAccuracy against it"""
    out_dir = os.path.join(OUT, f'cross-O{level}')
    shutil.rmtree(out_dir, ignore_errors=True)
    os.makedirs(os.path.join(out_dir, 'src'))
    with open(os.path.join(ROOT, 'source', 'rtl', 'common', 'System.Math.pas'), encoding='utf-8') as file:
        text = file.read()
    assert 'unit System.Math;' in text
    with open(os.path.join(out_dir, 'src', 'MathCross.pas'), 'w', encoding='utf-8', newline='') as file:
        file.write(text.replace('unit System.Math;', 'unit MathCross;', 1))
    return compile_program(os.path.join(TESTS, 'accuracy', 'MathAccuracy.fpr'), out_dir,
                           [f'-O{level}', '-dCROSS', '-Fu' + os.path.join(out_dir, 'src'),
                            '-Fi' + os.path.join(ROOT, 'source', 'rtl', 'common')])


def main():
    os.makedirs(OUT, exist_ok=True)
    print('build ...')
    check_exe = compile_program(os.path.join(TESTS, 'MathCheck.fpr'), os.path.join(OUT, 'check'))
    accuracy_exe = compile_program(os.path.join(TESTS, 'accuracy', 'MathAccuracy.fpr'), os.path.join(OUT, 'accuracy'))
    props_exe = compile_program(os.path.join(TESTS, 'props', 'MathProps.fpr'), os.path.join(OUT, 'props'), ['-O3'])
    cross = {level: cross_build(level) for level in (1, 3)}

    print('dump ...')
    dumps = {}
    for path_name, path_args in (('best', []), ('baseline', ['baseline'])):
        target = os.path.join(OUT, f'accuracy-{path_name}.txt')
        subprocess.run([accuracy_exe, target, *path_args, SCALE], cwd=OUT, check=True, capture_output=True)
        dumps[path_name] = target
        for level, exe in cross.items():
            cross_target = os.path.join(OUT, f'cross-O{level}-{path_name}.txt')
            subprocess.run([exe, cross_target, *path_args, SCALE], cwd=OUT, check=True, capture_output=True)
            if digest(cross_target) != digest(target):
                failures.append(f'cross: -O{level} gives other bits than the lib ({path_name} path), '
                                f'compare {target} and {cross_target}')

    # finance and statistics take exact products either way (Dekker's or FMA's): the same bits on every CPU
    same_kinds = ('fv ', 'pv ', 'pmt ', 'ipmt ', 'ppmt ', 'npv ', 'irr ', 'stats ', 'sln ', 'syd ', 'ddb ')
    with open(dumps['best']) as best_file, open(dumps['baseline']) as baseline_file:
        for line_best, line_baseline in zip(best_file, baseline_file):
            if line_best.startswith(same_kinds) and line_best != line_baseline:
                failures.append(f'paths: the FMA and baseline paths differ: {line_best.strip()[:100]} / '
                                f'{line_baseline.strip()[:100]}')
                break

    print('check ...')
    checker = os.path.join(TESTS, 'accuracy', 'check.py')
    jobs = [('MathCheck', [check_exe], 'MATH OK'),
            ('MathProps', [props_exe, SCALE], 'PROPS OK')]
    for path_name, target in dumps.items():
        jobs.append((f'accuracy ({path_name})', [sys.executable, checker, target] + (['--crt'] if CRT else []),
                     'ACCURACY OK'))
    with ThreadPoolExecutor(max_workers=len(jobs)) as pool:
        results = list(pool.map(lambda job: run(*job), jobs))

    for name, passed, output in results:
        print(f'==== {name}: {"ok" if passed else "FAILED"}')
        print(output.rstrip())
        if not passed:
            failures.append(name)

    for item in failures:
        print('FAIL', item)
    if failures:
        sys.exit(1)
    print('MATH SUITE OK')


if __name__ == '__main__':
    main()

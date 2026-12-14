r"""System.Xml against SC's TestCore.Xml cases (XmlCheck.fpr), built from source on the platform's RTL.
  python -I run_xml.py"""
import os
import subprocess
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__)))))
PPC = os.path.join(os.environ.get('LUMI_TOOLCHAIN') or os.path.join(os.path.dirname(ROOT), 'MoonCompiler', 'toolchain'), 'bin', 'x86_64-win64', 'ppcx64.exe')
OUT = os.path.join(ROOT, 'out', 'xml')
LIB = os.path.join(ROOT, 'lib', 'win64')
SOURCE = os.path.join(ROOT, 'tests', 'rtl', 'xml', 'XmlCheck.fpr')

os.makedirs(OUT, exist_ok=True)
paths = ['-Fu' + os.path.join(ROOT, 'source', folder) for folder in ('system',)]
command = [PPC, '-n', '-B', '@' + os.path.join(LIB, 'base.cfg'), '@' + os.path.join(ROOT, 'platform.cfg'),
           '-FU' + OUT, '-FE' + OUT, '-vq', '-Fu' + LIB + os.sep, *paths, SOURCE]
built = subprocess.run(command, cwd=ROOT, capture_output=True, text=True, errors='replace')
exe = os.path.join(OUT, 'XmlCheck.exe')
if built.returncode != 0 or not os.path.exists(exe):
    print(built.stdout[-3000:], built.stderr[-2000:])
    sys.exit('FAIL build XmlCheck')
ran = subprocess.run([exe], cwd=OUT, capture_output=True, text=True, encoding='utf-8', errors='replace')
print(ran.stdout + ran.stderr)
sys.exit(0 if ran.returncode == 0 and 'XML OK' in ran.stdout else 1)

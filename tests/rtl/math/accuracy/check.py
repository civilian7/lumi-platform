"""compare accuracy.txt from MathAccuracy (function, inputs, result as hex bits) with decimal references: per function
the cases, how many are not correctly rounded and the worst error in ulps; exit code 1 past the limits below"""
import struct, sys, math
from decimal import Decimal, getcontext, localcontext
from collections import defaultdict

getcontext().prec = 70


def f(h):
    return struct.unpack('<d', struct.pack('<Q', int(h, 16)))[0]


def compute_pi(prec):
    with localcontext() as ctx:
        ctx.prec = prec + 10
        # Machin
        def arctan_inv(n):
            x = Decimal(1) / n
            x2 = x * x
            total = term = x
            k = 1
            while True:
                term *= -x2
                delta = term / (2 * k + 1)
                if abs(delta) < Decimal(10) ** (-(prec + 5)):
                    break
                total += delta
                k += 1
            return total
        return +(16 * arctan_inv(5) - 4 * arctan_inv(239))


PI = compute_pi(160)


def reduce(x):
    with localcontext() as ctx:
        ctx.prec = 150
        twopi = 2 * PI
        n = (x / twopi).to_integral_value()
        return +(x - n * twopi)


def dsin(x):
    with localcontext() as ctx:
        ctx.prec = 70
        r = reduce(x)
        term = r
        total = r
        r2 = r * r
        k = 1
        while abs(term) > Decimal(10) ** -80:
            term = -term * r2 / ((2 * k) * (2 * k + 1))
            total += term
            k += 1
        return total


def dcos(x):
    with localcontext() as ctx:
        ctx.prec = 70
        r = reduce(x)
        term = Decimal(1)
        total = Decimal(1)
        r2 = r * r
        k = 1
        while abs(term) > Decimal(10) ** -80:
            term = -term * r2 / ((2 * k - 1) * (2 * k))
            total += term
            k += 1
        return total


LN2 = Decimal(2).ln()


def ref(name, args):
    xs = [Decimal(a) for a in args]
    n = name
    if n == 'sin':
        return dsin(xs[0])
    if n == 'cos':
        return dcos(xs[0])
    if n == 'tan':
        return dsin(xs[0]) / dcos(xs[0])
    if n == 'cot':
        return dcos(xs[0]) / dsin(xs[0])
    if n == 'log10':
        return xs[0].log10()
    if n == 'log2':
        return xs[0].ln() / LN2
    if n == 'hypot':
        return (xs[0] * xs[0] + xs[1] * xs[1]).sqrt()
    if n == 'pow':
        if xs[0] == 0:
            return None
        return (xs[1] * xs[0].ln()).exp()
    raise ValueError(name)


stats = defaultdict(lambda: [0, 0, 0.0, None])  # cases, not correctly rounded, worst ulp, worst input
for line in open(sys.argv[1] if len(sys.argv) > 1 else 'accuracy.txt'):
    parts = line.split()
    name = parts[0]
    args = [f(h) for h in parts[1:-1]]
    got = f(parts[-1])
    if any(math.isnan(a) or math.isinf(a) for a in args):
        continue
    exact = ref(name, args)
    if exact is None:
        continue
    try:
        cr = float(exact)
    except OverflowError:
        continue
    if math.isinf(cr) or cr == 0 or abs(cr) < 2.2250738585072014e-308:
        continue  # overflow / underflow ranges are checked by hand
    if math.isnan(got) or math.isinf(got):
        err = float('inf')
    else:
        err = float(abs(Decimal(got) - exact) / Decimal(math.ulp(cr)))
    s = stats[name]
    s[0] += 1
    if got != cr:
        s[1] += 1
    if err > s[2]:
        s[2] = err
        s[3] = parts[1:-1]

for name in sorted(stats):
    n, bad, worst, at = stats[name]
    print(f'{name:10} cases {n:6}  not correctly rounded {bad:6} ({100.0 * bad / n:5.2f}%)  worst {worst:8.3f} ulp  at {at}')

# worst error allowed (ulps): SinCos as System's Sin/Cos (Cephes), Tan/Cotan past 2^20*pi/2 by Sin/Cos
LIMITS = {'sin': 1.5, 'cos': 1.5, 'tan': 2.5, 'cot': 2.6, 'log10': 1.0, 'log2': 1.0, 'hypot': 1.2, 'pow': 1.0}
failed = [name for name in stats if stats[name][2] > LIMITS[name]]
if failed:
    print('FAIL', ' '.join(failed))
    sys.exit(1)
print('ACCURACY OK')

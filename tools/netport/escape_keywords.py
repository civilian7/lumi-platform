r"""The platform compiler's own keywords (lock, trylock, defer, match, autofree, cppclass) where Delphi code has them
as identifiers: escaped (&Lock) in the code only - strings and comments are left as they are.

  python -I tools\netport\escape_keywords.py <file.pas> ...
"""
import re
import sys

KEYWORDS = {'lock', 'trylock', 'defer', 'match', 'autofree', 'cppclass'}
WORD = re.compile(r'[A-Za-z_][A-Za-z0-9_]*')


def escape(text):
    out = []
    i = 0
    n = len(text)
    while i < n:
        c = text[i]
        # a multi-line string: ''' and the line's end ('''' is a string of one quote)
        if text.startswith("'''", i) and text[i + 3:].lstrip(' ' + chr(9))[:1] in (chr(13), chr(10)):
            j = text.find("'''", i + 3)
            j = n if j < 0 else j + 3
            out.append(text[i:j])
            i = j
        elif c == "'":
            j = i + 1
            while j < n:
                if text[j] == "'":
                    if j + 1 < n and text[j + 1] == "'":
                        j += 2
                        continue
                    break
                if text[j] == '\n':
                    break
                j += 1
            out.append(text[i:j + 1])
            i = j + 1
        elif c == '{':
            j = text.find('}', i)
            j = n if j < 0 else j + 1
            out.append(text[i:j])
            i = j
        elif text.startswith('(*', i):
            j = text.find('*)', i)
            j = n if j < 0 else j + 2
            out.append(text[i:j])
            i = j
        elif text.startswith('//', i):
            j = text.find('\n', i)
            j = n if j < 0 else j
            out.append(text[i:j])
            i = j
        elif c.isalpha() or c == '_':
            m = WORD.match(text, i)
            word = m.group(0)
            before = text[i - 1] if i > 0 else ''
            if word.lower() in KEYWORDS and before != '&' and not before.isdigit():
                out.append('&' + word)
            else:
                out.append(word)
            i = m.end()
        elif c.isdigit():
            # a number, a hex digit run ($FF) or a character code (#13): taken whole
            m = re.compile(r'[0-9A-Za-z_.]+').match(text, i)
            out.append(m.group(0))
            i = m.end()
        elif c in '$#':
            m = re.compile(r'[$#][0-9A-Fa-f$]*').match(text, i)
            out.append(m.group(0))
            i = m.end()
        else:
            out.append(c)
            i += 1
    return ''.join(out)


def main():
    for path in sys.argv[1:]:
        raw = open(path, 'rb').read()
        bom = raw.startswith(b'\xef\xbb\xbf')
        text = raw.decode('utf-8-sig')
        new = escape(text)
        if new != text:
            open(path, 'wb').write((b'\xef\xbb\xbf' if bom else b'') + new.encode('utf-8'))
            print('escaped', path)


if __name__ == '__main__':
    main()

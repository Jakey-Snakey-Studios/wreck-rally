# Pulls named functions/consts out of the web game's index.html (brace-matched) into a reference file.
import sys, re
s = open(sys.argv[1]).read()
def grab(name):
    for pat in ['function %s(' % name, 'const %s=' % name, 'let %s=' % name]:
        i = s.find(pat)
        if i < 0: continue
        j = s.find('{' if pat.startswith('function') else '', i)
        # find first opening bracket of body/value
        k = i + len(pat)
        if pat.startswith('function'):
            k = s.find('{', s.find(')', k))
        else:
            while s[k] not in '{[' and s[k] != ';': k += 1
            if s[k] == ';': return s[i:k + 1]
        op = s[k]; cl = '}' if op == '{' else ']'; d = 0
        for q in range(k, len(s)):
            if s[q] == op: d += 1
            elif s[q] == cl:
                d -= 1
                if d == 0: return s[i:q + 1]
    return '/* NOT FOUND: %s */' % name
out = []
for n in sys.argv[3:]:
    out.append('//// ' + n + '\n' + grab(n))
open(sys.argv[2], 'w').write('\n\n'.join(out))
for n, b in zip(sys.argv[3:], out): print(n, len(b))

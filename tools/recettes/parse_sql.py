import re, sys, pickle
TABLES = sys.argv[2].split(',')
def cols(sql, t):
    m = re.search(r"CREATE TABLE `%s` \((.*?)\n\) ENGINE" % t, sql, re.S)
    return re.findall(r"^\s+`([A-Za-z_0-9]+)`", m.group(1), re.M)
def rows(s):
    i, n = 0, len(s)
    while i < n:
        if s[i] != '(':
            i += 1; continue
        i += 1; row = []; cur = []
        while True:
            c = s[i]
            if c == "'":
                i += 1; buf = []
                while True:
                    c = s[i]
                    if c == '\\': buf.append({'n':'\n','r':'\r','t':'\t','0':'\0'}.get(s[i+1], s[i+1])); i += 2; continue
                    if c == "'":
                        if s[i+1] == "'": buf.append("'"); i += 2; continue
                        i += 1; break
                    buf.append(c); i += 1
                row.append(''.join(buf))
            elif c in ',)':
                if cur:
                    v = ''.join(cur).strip(); cur = []
                    if v == 'NULL': row.append(None)
                    else:
                        try: row.append(int(v))
                        except ValueError: row.append(float(v))
                i += 1
                if c == ')': yield row; break
            else:
                cur.append(c); i += 1
sql = open(sys.argv[1], encoding='utf-8', errors='replace').read()
out = {}
for t in TABLES:
    cs = cols(sql, t); data = []
    for m in re.finditer(r"^INSERT INTO `%s`(?: \([^)]*\))? VALUES\s*(.*?);\s*$" % t, sql, re.M | re.S):
        for r in rows(m.group(1)):
            data.append(dict(zip(cs, r)))
    out[t] = data
    print(t, len(cs), len(data))
pickle.dump(out, open(sys.argv[3], 'wb'))

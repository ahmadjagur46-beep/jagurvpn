#!/bin/bash
python3 - <<PY
import re,json
c=open('/etc/xray/config.json').read()
lines=[l for l in c.split('\n') if not re.match(r'^\s*#',l)]
json.loads('\n'.join(lines))
open('/usr/local/etc/xray/config.json','w').write('\n'.join(lines))
PY
exec /usr/local/bin/xray run -config /usr/local/etc/xray/config.json

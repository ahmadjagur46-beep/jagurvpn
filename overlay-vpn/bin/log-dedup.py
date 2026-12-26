import glob
def clean(p):
    try: c=open(p,errors='ignore').read()
    except: return
    lines=c.splitlines(True)
    idx=[i for i,l in enumerate(lines) if 'Premium Account' in l]
    if len(idx)<=1: return
    start=idx[-1]-1
    open(p,'w').write(''.join(lines[max(start,0):]))
for p in glob.glob('/etc/xray/sshx/akun/log-create-*.log')+['/etc/notifakun']:
    clean(p)

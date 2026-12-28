import datetime,pathlib,subprocess,time,re
root=pathlib.Path.home()/'Library/Application Support/CFORCE810-Public'
start=time.monotonic()
for i in range(15):
    d=subprocess.check_output([str(root/'CFORCE810'),'--status'],text=True)
    lines=d.splitlines()
    assert len([s for s in lines if s.startswith("id=")])==3,d
    p=next(a for a in lines if a.startswith("id=") and "25001.12300 " in a)
    s=next(a for a in lines if a.startswith("id=") and "12434.53268 " in a)
    v=next(a for a in lines if a.startswith("id=") and "23123.2064 " in a)
    assert "2560x1440 @120.0 pixels 5120x2880 rot=0.0 frame=(0.0, 0.0, 2560.0, 1440.0) mirror=0" in p
    assert "810x1440 @60.0 pixels 1620x2880 rot=270.0 frame=(2560.0, 0.0, 810.0, 1440.0) mirror=1" in s
    assert "810x1440 @60.0 pixels 1620x2880 rot=0.0 frame=(2560.0, 0.0, 810.0, 1440.0) mirror=1" in v
    assert "source="+v.split()[0][3:]+" " in s
    assert '"25001.12300": CFORCE810.Signal(w: 3840, h: 2160, hz: 120.0)' in d
    assert '"12434.53268": CFORCE810.Signal(w: 3840, h: 2160, hz: 60.0)' in d
    print(datetime.datetime.now().isoformat(),i+1,"PASS",round(time.monotonic()-start,1),flush=True)
    if i<14:time.sleep(5)
print(d)

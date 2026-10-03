"""
Day 18 helper: list OpenAQ monitoring locations active in one year, from the public OpenAQ S3 archive
(no API key; the v3 API needs one). Written in Python because R's curl multi pool was throttled in testing
(about 25% timeouts), while keep-alive threads gave 100% success at ~45 requests/s.

Pass 1: for each location folder (ids from data/raw/global/openaq/location_ids.json), list the year's daily files.
Pass 2: for locations with >= MIN_DAYS daily files , read the file nearest mid-year for coordinates and pollutants.
Run from the 2026-Scientific/ folder:  python3 scripts/day_18_openaq_crawl.py
"""
import csv, gzip, http.client, io, json, os, re, sys, threading, time
import concurrent.futures as cf

YEAR, MIN_DAYS, THREADS = 2023, int(os.environ.get("MIN_DAYS", 1)), 16
HOST = "openaq-data-archive.s3.amazonaws.com"
D = "data/raw/global/openaq"
ids = json.load(open(f"{D}/location_ids.json"))
f_p1, f_out = f"{D}/pass1_daily_files_{YEAR}.jsonl", f"{D}/openaq_locations_{YEAR}_all.csv"   # every location with any file; filter on the days column later
loc = threading.local()

def get(path):
    err = None
    for _ in range(4):
        try:
            if not hasattr(loc, "c"): loc.c = http.client.HTTPSConnection(HOST, timeout=40)
            loc.c.request("GET", path); r = loc.c.getresponse(); b = r.read()
            if r.status == 200: return b
            err = r.status
        except Exception as e:
            err = str(e)
        try: loc.c.close()
        except Exception: pass
        loc.c = http.client.HTTPSConnection(HOST, timeout=40); time.sleep(1)
    return None

def pass1(i):
    b = get(f"/?prefix=records/csv.gz/locationid={i}/year={YEAR}/&max-keys=1000")
    if b is None: return i, None
    return i, re.findall(r"<Key>([^<]+\.csv\.gz)</Key>", b.decode())

done = {}
if os.path.exists(f_p1):
    for line in open(f_p1):
        r = json.loads(line); done[r[0]] = r[1]
todo = [i for i in ids if i not in done or done[i] is None]
print(len(ids), "locations;", len(todo), "to list", flush=True)
t0 = time.time()
with open(f_p1, "a") as fh, cf.ThreadPoolExecutor(THREADS) as ex:
    for n, (i, keys) in enumerate(ex.map(pass1, todo), 1):
        fh.write(json.dumps([i, keys]) + "\n"); done[i] = keys
        if n % 2000 == 0: print(f"pass 1: {n}/{len(todo)}  {time.time()-t0:.0f}s", flush=True)
failed = [i for i in ids if done.get(i) is None]
print("pass 1 failed:", len(failed), "; with any 2023 file:", sum(1 for v in done.values() if v), "; >= MIN_DAYS:", sum(1 for v in done.values() if v and len(v) >= MIN_DAYS), flush=True)

act = [(i, done[i]) for i in ids if done.get(i) and len(done[i]) >= MIN_DAYS]
def pass2(item):
    i, keys = item
    keys = sorted(keys); k = keys[len(keys) // 2]
    b = get("/" + k)
    if b is None: return None
    try: rows = list(csv.DictReader(io.StringIO(gzip.decompress(b).decode("utf-8", "replace"))))
    except Exception: return None
    rows = [r for r in rows if r.get("lat") and r.get("lon")]
    if not rows: return None
    pm = [float(r["value"]) for r in rows if r["parameter"] == "pm25" and r["value"] not in ("", None) and float(r["value"]) >= 0]
    return dict(location_id=i, name=rows[0]["location"], lat=rows[0]["lat"], lon=rows[0]["lon"], pm25=int(any(r["parameter"] == "pm25" for r in rows)),
                params=";".join(sorted({r["parameter"] for r in rows})), pm25_day_mean=(sum(pm) / len(pm)) if pm else "", days=len(keys))
out = []
with cf.ThreadPoolExecutor(THREADS) as ex:
    for n, r in enumerate(ex.map(pass2, act), 1):
        if r: out.append(r)
        if n % 1000 == 0: print(f"pass 2: {n}/{len(act)}", flush=True)
with open(f_out, "w", newline="") as fh:
    w = csv.DictWriter(fh, fieldnames=["location_id", "name", "lat", "lon", "pm25", "params", "pm25_day_mean", "days"]); w.writeheader(); w.writerows(out)
print(f"Saved {f_out}: {len(out)} locations, {sum(r['pm25'] for r in out)} measure PM2.5", flush=True)

# Honest difficulty regrade after reviewing the whole pool (python -I tools/content/regrade.py)
import re, glob, os
here = os.path.dirname(os.path.abspath(__file__))
TO2 = """seoul-1988 hong-kong-sevens happy-valley-1845 rajadamnern-1945 meydan-dubai-world-cup doha-2019 wanderers-438
santiago-1962 ais-canberra-1981 basin-reserve bikila-rome-1960 helsinki-1952 amsterdam-1928 havana-latinoamericano
edgbaston-birmingham sao-silvestre-1925 murrayfield toulouse-rugby velodrome-marseille dragao-porto san-mames turin-2006
blue-jays-1992 villeneuve-circuit hagler-hearns-1985 salt-lake-2002 alcatraz-triathlon gabba-woolloongabba waca-perth
adelaide-oval dawn-fraser-balmain lang-park-origin olajuwon-lagos ciclovia-bogota kumble-delhi-1999""".split()
TO3 = """fukuoka-marathon chennai-tie-1986 mohun-bagan-1911 colombo-952 jakarta-1962 qingdao-2008-sailing shivaji-park
jahangir-khan medeu-1951 delhi-1951 moutawakel-1984 azumah-nelson-accra harare-1992 asmara-girmay bal-kigali-2021
hopman-cup-perth bayi-christchurch-1974 pajon-medellin parque-central-1930 punta-del-este-eprix kuerten-florianopolis
kronk-detroit newport-casino-1881 phelps-baltimore penn-relays crosby-halifax sabina-park queens-park-oval duran-panama
sheffield-fc-1857 carnoustie-1999 portrush-1951 st-leger-doncaster calcio-storico estoril-1985 clasica-san-sebastian
wielka-krokiew gothia-cup hajos-budapest thomond-park-1978 dhyan-chand-allahabad mirpur-dhaka coventry-harare etoo-nkon""".split()
want = {**{i: 2 for i in TO2}, **{i: 3 for i in TO3}}
done = set()
for f in sorted(glob.glob(os.path.join(here, 'batches', 'b*.txt'))):
    lines = open(f, encoding='utf8').read().split('\n')
    for k, l in enumerate(lines):
        m = re.match(r'^([a-z0-9-]+) \| ([^|]+) \| (\d) \|', l)
        if m and m.group(1) in want:
            lines[k] = l.replace(f' | {m.group(3)} |', f' | {want[m.group(1)]} |', 1)
            done.add(m.group(1))
    open(f, 'w', encoding='utf8').write('\n'.join(lines))
print('regraded', len(done), 'missing', sorted(set(want) - done))

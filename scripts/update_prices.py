"""Build a deterministic v1 snapshot from national pump prices, in local currency."""
import csv
import io
import json
import math
import os
import time
from http.client import HTTPException
from datetime import date, timedelta
from pathlib import Path
from tempfile import NamedTemporaryFile
from urllib.request import urlopen

ROOT = Path(__file__).resolve().parents[1]
URL = "https://raw.githubusercontent.com/PetrolCast/fuel-prices/main/data/fuel_prices.csv"
PATHS = (ROOT / "data/prices_snapshot.json", ROOT / "assets/prices_snapshot.json")
CODES = dict(item.split(":") for item in """
AU:AUS AT:AUT BE:BEL BG:BGR CA:CAN CY:CYP CZ:CZE DE:DEU DK:DNK ES:ESP EE:EST
FI:FIN FR:FRA GB:GBR GR:GRC HK:HKG HR:HRV HU:HUN IE:IRL IT:ITA LT:LTU LV:LVA
MT:MLT MY:MYS NL:NLD NO:NOR NZ:NZL PK:PAK PL:POL PT:PRT RO:ROU SG:SGP SK:SVK
SI:SVN SE:SWE TW:TWN US:USA
""".split())
CREDITS = {
    "eu_oil_bulletin": "European Commission, Weekly Oil Bulletin",
    "eia": "U.S. Energy Information Administration",
    "uk_desnz": "DESNZ, weekly road fuel prices. Contains public sector information licensed under the Open Government Licence v3.0",
    "ca_statcan": "Statistics Canada, table 18-10-0001-01, Statistics Canada Open Licence. No endorsement by Statistics Canada",
    "my_datagov": "Ministry of Finance Malaysia, data.gov.my, CC BY 4.0",
    "nz_mbie": "MBIE New Zealand, Crown copyright, CC BY",
    "sg_singstat": "Contains information from SingStat M213761 under Singapore Open Data Licence 1.0 https://data.gov.sg/open-data-licence",
    "no_ssb": "Statistics Norway table 09654, www.ssb.no, CC BY 4.0",
    "au_aps": "Australian Petroleum Statistics, Commonwealth of Australia (DCCEEW), CC BY 4.0",
    "tw_cpc": "CPC Corporation Taiwan, www.cpc.com.tw, Government Website Open Information Announcement",
    "hk_datagov": "Consumer Council, DATA.GOV.HK. Owned by Hong Kong SAR Government and Consumer Council",
    "pk_ogra": "Oil and Gas Regulatory Authority Pakistan",
    "pk_pso": "Pakistan State Oil, psopk.com",
}


def collect(stream, currencies, today):
    rows = csv.DictReader(stream)
    selected = {}
    for row in rows:
        if (row["region"], row["fuel"], row["unit"]) != ("national", "petrol", "L"):
            continue
        code = CODES.get(row["country_code"])
        publisher = CREDITS.get(row["source"])
        if not code or not publisher or currencies.get(code) != row["currency"]:
            continue
        try:
            day = date.fromisoformat(row["date"])
            value = float(row["price"])
        except (ValueError, TypeError):
            continue
        if not math.isfinite(value) or value <= 0 or not today - timedelta(days=120) <= day <= today:
            continue
        if code in selected and selected[code]["date"] >= day.isoformat():
            continue
        selected[code] = dict(currency=row["currency"], date=day.isoformat(),
                              source=publisher + " · PetrolCast https://petrolcast.com",
                              petrol_l=value)
    return selected


def save(path, content):
    path.parent.mkdir(parents=True, exist_ok=True)
    if path.exists() and path.read_bytes() == content:
        return
    with NamedTemporaryFile(dir=path.parent, delete=False) as tmp:
        tmp.write(content)
    os.replace(tmp.name, path)


def main():
    catalog = json.loads((ROOT / "assets/countries.json").read_text(encoding="utf-8-sig"))
    currencies = {c["iso3"]: c["currency"] for c in catalog}
    for attempt in range(3):
        try:
            with urlopen(URL, timeout=60) as response:
                payload = response.read()
            rows = collect(io.StringIO(payload.decode("utf-8-sig")), currencies, date.today())
            break
        except (OSError, HTTPException):
            if attempt == 2:
                raise
            time.sleep(2 ** attempt)
    old = json.loads(PATHS[0].read_text(encoding="utf-8"))["countries"] if PATHS[0].exists() else {}
    if len(rows) < max(10, len(old) * 0.75):
        raise RuntimeError("Insufficient recent observations. Keeping the last snapshot.")
    for code, row in old.items():
        if code in rows and row["currency"] == currencies.get(code) and row["date"] > rows[code]["date"]:
            rows[code] = row
    content = (json.dumps({"version": 1, "countries": rows}, ensure_ascii=False,
                          sort_keys=True, indent=2, allow_nan=False) + chr(10)).encode()
    for path in PATHS:
        save(path, content)
    print(len(rows), "countries covered, latest observation", max(r["date"] for r in rows.values()))


if __name__ == "__main__":
    main()

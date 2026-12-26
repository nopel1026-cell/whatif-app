"""Update v1 national fuel and food indices, urban prices and OSM route summaries."""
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


def attempt(label, callback, fallback):
    try:
        return callback()
    except Exception as exc:
        print(f"{label} unavailable: {exc}. Retaining previous data.")
        return fallback


def main():
    import argparse
    import price_sources as sources
    cli=argparse.ArgumentParser(description=__doc__)
    cli.add_argument("--cached-routes",action="store_true",help="Use OSM cache without sending route queries")
    options=cli.parse_args()
    catalog = json.loads((ROOT / "assets/countries.json").read_text(encoding="utf-8-sig"))
    currencies = {c["iso3"]: c["currency"] for c in catalog}
    today = date.today()
    old = {}
    for path in reversed(PATHS):
        if path.exists():
            try:
                previous=json.loads(path.read_text(encoding="utf-8-sig"))
                if previous.get("version")!=1 or not isinstance(previous.get("countries"),dict):
                    raise ValueError("Invalid saved price book")
                old.update(previous["countries"])
            except (ValueError,AttributeError,OSError) as exc:
                print("Failed to read",path,exc)
    if not old and any(path.exists() for path in PATHS):
        raise RuntimeError("No valid backup. Check previous snapshots before writing.")
    fuel = attempt("PetrolCast", lambda: collect(io.StringIO(sources.download(URL, 90)), currencies, today), {})
    food = attempt("ICP", lambda: sources.food_index(sources.download(sources.ICP)), {})
    codes = json.loads((ROOT / "scripts/iso_codes.json").read_text())
    world = attempt("World Bank", lambda: sources.mappings(json.loads(sources.download(sources.WB))), {})
    codes.update({k:v for k,v in world.items() if k in currencies and v.isalpha() and k not in codes})
    codes={k:v for k,v in codes.items() if k in currencies and len(v)==2 and v.isalpha()}
    tickets = attempt("CostCompass", lambda: sources.fares(io.StringIO(sources.download(sources.CC)),
                      {v:k for k,v in codes.items()},currencies,json.loads(sources.download(sources.FX)),today,old), {})
    cache = ROOT / "data/transit_cache.json"
    if options.cached_routes:
        transit=json.loads(cache.read_text()) if cache.exists() else {}
    else:
        transit = attempt("Overpass", lambda: sources.routes(codes, cache, today), {})
    rows = sources.merge(old,currencies,fuel,food,transit,tickets)
    for code,estimate in sources.regional_food(rows,catalog).items():
        if code in rows and rows[code].get("food_year",0)>estimate["food_year"]:
            continue
        if currencies[code]:
            rows.setdefault(code,{"currency":currencies[code]}).update(estimate)
    if not cache.exists():
        save(cache,b"{}"+bytes([10]))
    if not rows:
        raise RuntimeError("No usable records")
    content = (json.dumps({"version": 1, "countries": rows}, ensure_ascii=False,
                          sort_keys=True, indent=2, allow_nan=False) + chr(10)).encode()
    for path in PATHS:
        save(path, content)
    for key in ("petrol_l","food_pli","casual_meal","transit_tier","transit_single_ticket","transit_pass_month"):
        print(key,sum(key in row for row in rows.values()))


if __name__ == "__main__":
    main()

"""Open data adapters. Money amounts are national currency units."""
import csv
import io
import json
import math
import time
from datetime import date, timedelta
from urllib.request import Request, urlopen
from urllib.parse import urlencode

OSM = "https://overpass-api.de/api/interpreter"
ICP = "https://api.worldbank.org/v2/sources/90/country/all/series/1101000/classification/PX.WL/time/all/data?format=json&per_page=10000"
WB = "https://api.worldbank.org/v2/country/all?format=json&per_page=300"
CC = "https://costcompass.net/data/prices.csv"
FX = "https://open.er-api.com/v6/latest/USD"


def download(url, timeout=40):
    req = Request(url, headers={"User-Agent": "WhatIf-Prices/1.0 (https://github.com/nopel1026-cell/whatif-app)"})
    with urlopen(req, timeout=timeout) as response:
        return response.read().decode("utf-8-sig")


def tier(bus, tram, subway, trolley):
    if tram + subway > 0 and bus >= 50:
        return "full_network"
    if bus + tram + subway + trolley <= 1:
        return "no_public_transit"
    if tram + subway == 0 and bus < 10 and trolley == 0:
        return "informal_only"
    return "local_network"


def query(codes, *,territory=False):
    boundary = '[boundary=administrative]' if territory else '[admin_level=2]'
    parts = ["[out:json][timeout:90];"]
    for code in codes:
        if len(code) != 2 or not code.isalpha() or not code.isascii():
            raise ValueError("ISO2 required")
        parts.append(f'area["ISO3166-1"="{code}"]{boundary}->.a;.a out count;')
        for mode in ("bus", "tram", "subway", "trolleybus"):
            parts.append(f'rel(area.a)[type=route][route={mode}];out count;')
    return OSM + "?" + urlencode({"data": "".join(parts)})


def counts(raw, codes, today):
    doc = json.loads(raw)
    if doc.get("remark") or len(doc["elements"]) != 5 * len(codes):
        raise ValueError("Incomplete Overpass reply")
    result = {}
    for i, code in enumerate(codes):
        block = doc["elements"][5*i:5*i+5]
        if any(e["type"] != "count" for e in block):
            raise ValueError("Invalid count")
        if int(block[0]["tags"]["areas"]) != 1:
            continue
        numbers = [int(e["tags"]["relations"]) for e in block[1:]]
        if min(numbers) < 0:
            raise ValueError("Negative route count")
        result[code] = dict(transit_tier=tier(*numbers), transit_checked=today.isoformat(),
                            transit_counts=dict(zip(("bus","tram","subway","trolleybus"),numbers)))
    return result


def routes(catalog, cache, today, url_get=download, pause=12, limit=65, territory=False):
    from pathlib import Path
    path = Path(cache)
    path.parent.mkdir(parents=True,exist_ok=True)
    saved = json.loads(path.read_text()) if path.exists() else {}
    due = [code for code in catalog if code not in saved or
           saved[code]["transit_checked"] <= (today - timedelta(days=84)).isoformat()]
    due.sort(key=lambda c: (saved.get(c, {}).get("transit_checked", ""),c))
    failures = 0
    limit_reached=False
    for i in range(0, min(len(due), limit*4), 4):
        if i:
            time.sleep(pause)
        batch = due[i:i+4]
        try:
            result = counts(url_get(query([catalog[c] for c in batch],territory=territory), 105),
                            [catalog[c] for c in batch], today)
            for code in batch:
                if catalog[code] in result:
                    saved[code] = result[catalog[code]]
            if not territory:
                # A territory may have an ISO code on a lower-level boundary.
                missing = [catalog[c] for c in batch if c not in saved]
                if missing:
                    time.sleep(pause)
                    try:
                        more=counts(url_get(query(missing,territory=True),105),missing,today)
                        for code in batch:
                            if catalog[code] in more:
                                saved[code]=more[catalog[code]]
                    except Exception as exc:
                        print("OSM territories",missing,exc,flush=True)
                        if getattr(exc,"code",0)==429:
                            limit_reached=True
            tmp = path.with_suffix(".tmp")
            tmp.write_text(json.dumps(saved, sort_keys=True, indent=2)+"\n", encoding="utf-8")
            tmp.replace(path)
            print("OSM", len(saved), flush=True)
            if limit_reached:break
            failures = 0
        except Exception as exc:
            print("OSM", batch, exc, flush=True)
            failures += 1
            if getattr(exc, "code", 0)==429:
                print("Rate limited. Resume next Monday from the saved cache.")
                break
            if failures >= 3:
                break

    return saved


def mappings(wb):
    return {c["id"]: c["iso2Code"] for c in wb[1] if c["region"]["id"] != "NA" and len(c["iso2Code"]) == 2}


def food_index(payload):
    """ICP publishes world=100, normalise to US=1 for the same benchmark."""
    levels = {}
    for record in json.loads(payload)["source"]["data"]:
        ids = {field["concept"].lower(): field["id"] for field in record["variable"]}
        value = record["value"]
        if ids["series"] != "1101000" or ids["classification"] != "PX.WL":
            continue
        if type(value) in (float, int) and math.isfinite(value) and value > 0:
            levels.setdefault(int(ids["time"].removeprefix("YR")), {})[ids["country"]] = value
    result = {}
    for year, observations in sorted(levels.items()):
        if "USA" not in observations:
            continue
        for code, price in observations.items():
            ratio = price / observations["USA"]
            if 0.02 <= ratio <= 10:
                result[code] = dict(food_pli=round(ratio, 7), food_year=year)
    return result


def regional_food(observations, catalog):
    from statistics import median
    samples={}
    for c in catalog:
        item=observations.get(c["iso3"])
        if item and item.get("food_pli") and item.get("food_year") and not item.get("food_region"):
            samples.setdefault((c["region"],item["food_year"]),[]).append(item["food_pli"])
    result={}
    for c in catalog:
        code=c["iso3"]
        if observations.get(code,{}).get("food_pli") and not observations[code].get("food_region"):
            continue
        for (region,year),values in sorted(samples.items(),reverse=True):
            if region==c["region"] and len(values)>=3:
                result[code]=dict(food_pli=round(median(values),7),food_year=year,food_region=region,food_sample=len(values))
                break
    return result


def fares(stream, mapping, currencies, fx, today, previous):
    if fx.get("result") != "success" or fx["base_code"] != "USD" or fx["rates"]["USD"] != 1:
        raise ValueError("Invalid FX base")
    from datetime import datetime, timezone
    fxday = datetime.fromtimestamp(fx["time_last_update_unix"], timezone.utc).date()
    if not today-timedelta(days=7) <= fxday <= today:
        raise ValueError("Invalid FX date")
    fields = {"restaurant_inexpensive": ("casual_meal","meal",0.1,150), "transport_monthly_pass": ("transit_pass_month","month",1,600),
              "transport_oneway_ticket": ("transit_single_ticket","trip",0.01,30)}
    cities = {}
    meals = {}
    for row in csv.DictReader(stream):
        if row["field"] not in fields or not row["city"].strip():
            continue
        code = mapping.get(row["country_code"])
        currency = currencies.get(code)
        rate = fx["rates"].get(currency)
        key, unit, low, high = fields[row["field"]]
        if row["unit"] != unit or not isinstance(rate,(float,int)) or not 0 < rate < 1e7:
            continue
        try:
            day = date.fromisoformat(row["last_observed"])
            usd = float(row["price_usd"])
        except (ValueError,TypeError):
            continue
        if not currency or not low <= usd <= high or not today-timedelta(days=120) <= day <= today:
            continue
        city = row["city"]
        if key == "casual_meal":
            if (day,city)>meals.get(code,(date.min,"",0))[:2]:
                meals[code]=(day,city,round(usd*rate,6))
            continue
        entry = cities.setdefault(code, {}).setdefault(city, {})
        if key not in entry or entry[key][0] < day:
            entry[key] = (day, round(usd * rate, 6))
    result = {}
    for code, options in cities.items():
        old = previous.get(code,{})
        # Retain a consistent city across weeks. Never join fares across cities.
        def priority(city):
            values = options[city]
            return (len(values), city == old.get("fare_city"), min(v[0] for v in values.values()), city)
        city = max(options, key=priority)
        values = options[city]
        if len(values)==2 and not 1 <= values["transit_pass_month"][1]/values["transit_single_ticket"][1] <= 250:
            continue
        row = dict(fare_city=city, fare_fx_date=fxday.isoformat(), fare_currency=currencies[code],
                   fare_source="CostCompass https://costcompass.net/data · CC BY 4.0 · USD → local via https://www.exchangerate-api.com")
        for key,(day,value) in values.items():
            row[key] = value
            row[key+"_date"] = day.isoformat()
        result[code] = row
    for code,(day,city,price) in meals.items():
        result.setdefault(code,{}).update(casual_meal=price,meal_city=city,meal_date=day.isoformat(),
            meal_fx_date=fxday.isoformat(),meal_currency=currencies[code],
            meal_source="CostCompass https://costcompass.net/data · CC BY 4.0 · USD → local via https://www.exchangerate-api.com")
    return result


def merge(old, currencies, fuel, food, transit, tickets):
    result = {}
    for code, currency in currencies.items():

        prev = old.get(code,{})
        row = dict(prev) if prev.get("currency")==currency else {}
        if code in fuel and fuel[code]["date"] >= row.get("date",""):
            row.update(fuel[code])
        if code in food and food[code]["food_year"] >= row.get("food_year",0):
            row.pop("food_region",None)
            row.pop("food_sample",None)
            row.update(food[code])
        if code in transit and transit[code]["transit_checked"] >= row.get("transit_checked",""):
            row.update(transit[code])
        new = tickets.get(code)
        if new and new.get("meal_currency")==currency and new["meal_date"]>=row.get("meal_date",""):
            row.update({k:v for k,v in new.items() if k.startswith("meal_") or k=="casual_meal"})
        if new and new.get("fare_currency") == currency:
            new={k:v for k,v in new.items() if k.startswith(("fare_","transit_"))}
            keys = ("transit_single_ticket","transit_pass_month")
            if all(new.get(k+"_date","") >= row.get(k+"_date","") for k in keys):
                for key in keys:row.pop(key+"_fx_date",None)
                row.update(new)
            elif new["fare_city"] == row.get("fare_city"):
                for key in keys:
                    if new.get(key+"_date","") > row.get(key+"_date",""):
                        row[key] = new[key]
                        row[key+"_date"] = new[key+"_date"]
                        row[key+"_fx_date"] = new["fare_fx_date"]
        if row:
            row["currency"] = currency
            result[code] = row
    return result

import io
import json
import unittest
from datetime import date, datetime, timezone
from tempfile import TemporaryDirectory
from pathlib import Path
import price_sources as p

DAY = date(2026, 1, 1)
FX = dict(result="success", base_code="USD", rates={"USD":1,"CAD":1.4},
          time_last_update_unix=datetime(2026,1,1,tzinfo=timezone.utc).timestamp())


class PriceTests(unittest.TestCase):
    def test_food_normalizes_same_year(self):
        def point(code,year,value):
            fields={"Country":code,"Time":"YR"+year,"Classification":"PX.WL","Series":"1101000"}
            return dict(variable=[dict(concept=k,id=v) for k,v in fields.items()],value=value)
        raw=json.dumps(dict(source=dict(data=[point("USA","2021",120),point("CAN","2021",90),
                                              point("CAN","2022",130),point("GBR","2021",None)])))
        result=p.food_index(raw)
        self.assertEqual(result["CAN"],dict(food_pli=.75,food_year=2021))
        self.assertNotIn("GBR",result)

    def test_fares(self):
        raw="""city,country_code,field,unit,price_usd,last_observed
Toronto,CA,transport_oneway_ticket,trip,2,2025-12-31
Toronto,CA,transport_monthly_pass,month,50,2025-12-31
Ottawa,CA,transport_oneway_ticket,trip,4,2026-01-01
Toronto,CA,transport_oneway_ticket,trip,999,2026-01-01
Toronto,CA,transport_monthly_pass,day,20,2026-01-01
Montreal,CA,restaurant_inexpensive,meal,12,2026-01-01
"""
        def parse(currency):
            return p.fares(io.StringIO(raw),{"CA":"CAN"},{"CAN":currency},FX,DAY,{})
        self.assertEqual(parse("ZZZ"),{})
        row=parse("CAD")["CAN"]
        self.assertEqual(row["transit_single_ticket"],2.8)
        self.assertEqual(row["transit_pass_month"],70)
        self.assertEqual(row["fare_city"],"Toronto")
        self.assertEqual(row["meal_city"],"Montreal")
        self.assertEqual(row["casual_meal"],16.8)

    def test_osm_counts_and_failure(self):
        elements=[dict(type="count",tags=dict(areas=1,relations=n)) for n in [0,54,0,2,0]]
        data=p.counts(json.dumps(dict(elements=elements)),["PL"],DAY)
        self.assertEqual(data["PL"]["transit_tier"],"full_network")
        self.assertEqual(p.tier(4,0,0,0),"informal_only")
        self.assertEqual(p.tier(0,0,0,0),"no_public_transit")
        self.assertEqual(p.tier(90,0,0,0),"local_network")
        with self.assertRaises(ValueError):
            p.counts(json.dumps(dict(elements=elements,remark="timeout")),["PL"],DAY)
        elements[0]["tags"]["areas"]=0
        self.assertEqual(p.counts(json.dumps(dict(elements=elements)),["PL"],DAY),{})

    def test_outage_and_cache(self):
        with TemporaryDirectory() as directory:
            path=Path(directory)/"cache.json"
            old={"POL":{"transit_checked":"2025-01-01","transit_tier":"full_network"}}
            path.write_text(json.dumps(old))
            def broken(*args):
                raise TimeoutError()
            self.assertEqual(p.routes({"POL":"PL"},path,DAY,broken),old)
            old["POL"]["transit_checked"]=DAY.isoformat()
            path.write_text(json.dumps(old))
            self.assertEqual(p.routes({"POL":"PL"},path,DAY,lambda *_:self.fail("cache ignored")),old)

    def test_preserve_old_fields(self):
        old={"USA":dict(currency="USD",date="2025-12-31",petrol_l=1,food_pli=1,food_year=2021)}
        self.assertEqual(p.merge(old,{"USA":"USD"},{},{},{},{}),old)
        result=p.merge(old,{"USA":"USD"},{"USA":dict(date="2025-01-01",petrol_l=3)}, {},{}, {})
        self.assertEqual(result,old)

class AdditionalSourceTests(unittest.TestCase):
    def test_partial_refresh_preserves_city_and_allows_meal(self):
        previous = {"CAN": dict(currency="CAD", fare_city="Toronto",
                                transit_pass_month=90,transit_pass_month_date="2025-11-01",
                                food_year=2021, food_pli=.9)}
        update = dict(fare_city="Toronto",fare_currency="CAD",fare_fx_date="2026-01-01",
                      transit_single_ticket=3, transit_single_ticket_date="2025-12-30",
                      casual_meal=15,meal_currency="CAD",meal_date="2025-12-30",meal_city="Ottawa")
        result=p.merge(previous,{"CAN":"CAD"},{},{},{},{"CAN":update})["CAN"]
        self.assertEqual(result["transit_pass_month"],90)
        self.assertEqual(result["transit_single_ticket"],3)
        self.assertEqual(result["casual_meal"],15)
        self.assertEqual(result["food_pli"],.9)
        update["fare_city"]="Vancouver"
        result=p.merge(previous,{"CAN":"CAD"},{},{},{},{"CAN":update})["CAN"]
        self.assertNotIn("transit_single_ticket",result)

    def test_food_median_never_recycles_estimates(self):
        rows={code:dict(food_year=2021,food_pli=i) for i,code in enumerate(["CAN","USA","MEX"],1)}
        rows["AAA"]=dict(food_pli=15,food_year=2021,food_region="ABC")
        catalog=[dict(iso3=c,region="ABC") for c in [*rows,"BBB"]]
        estimate=p.regional_food(rows,catalog)["BBB"]
        self.assertEqual(estimate["food_pli"],2)
        self.assertEqual(estimate["food_sample"],3)
        self.assertEqual(p.regional_food({},catalog),{})
        rows['BBB']={'currency':'EUR','transit_single_ticket':2}
        self.assertEqual(p.regional_food(rows,catalog)['BBB']['food_pli'],2)

    def test_currency_and_stale_quotes(self):
        raw="""city,country_code,field,unit,price_usd,last_observed
Ottawa,CA,transport_oneway_ticket,trip,3,2001-01-01
Toronto,CA,transport_monthly_pass,month,NaN,2026-01-01
Toronto,CA,transport_monthly_pass,month,25,2099-01-01
"""
        self.assertEqual(p.fares(io.StringIO(raw),{"CA":"CAN"},{"CAN":"CAD"},FX,DAY,{}),{})
        with self.assertRaises(ValueError):
            p.fares(io.StringIO(raw),{}, {},dict(FX,base_code="GBP"),DAY,{})

    def test_price_pipeline_disconnected(self):
        import update_prices as update
        from unittest.mock import patch
        with TemporaryDirectory() as directory:
            root=Path(directory)
            (root/"assets").mkdir()
            (root/"scripts").mkdir()
            (root/"scripts/iso_codes.json").write_text('{"USA":"US"}')
            (root/"assets/countries.json").write_text('[{"iso3":"USA","currency":"USD","region":"NAC"}]')
            paths=[root/"data/prices_snapshot.json",root/"assets/prices_snapshot.json"]
            sample=dict(version=1,countries={"USA":dict(currency="USD",petrol_l=1.2,date="2025-12-01",food_pli=1,food_year=2021)})
            update.save(paths[0],json.dumps(sample).encode())
            with patch.object(update,"ROOT",root),patch.object(update,"PATHS",paths),patch.object(p,"download",side_effect=OSError("test")),patch.object(p,"routes",side_effect=TimeoutError("test")),patch("sys.argv",["update_prices.py"]):
                update.main()
            self.assertEqual(paths[0].read_bytes(),paths[1].read_bytes())
            self.assertEqual(json.loads(paths[1].read_bytes()),sample)

class CombinedReportTests(unittest.TestCase):
    def test_missing_area_does_not_erase_valid_neighbour(self):
        countries={"AUS":"AU","NZL":"NZ"}
        def output(n):
            return [dict(type="count",tags=dict(areas=n,relations=i)) for i in [0,70,2,3,4]]
        def get(url,timeout):
            if "administrative" in url:
                return json.dumps(dict(elements=output(1)))
            return json.dumps(dict(elements=output(1)+output(0)))
        with TemporaryDirectory() as folder:
            cache=Path(folder)/"last.json"
            saved=p.routes(countries,cache,DAY,get,pause=0)
            self.assertEqual(set(saved),{"AUS","NZL"})
            self.assertEqual(saved["NZL"]["transit_counts"]["bus"],70)
            self.assertEqual(saved,json.loads(cache.read_text()))

    def test_old_dates_and_currency_limits(self):
        sample={"CAN":{"currency":"CAD","transit_pass_month":100,"transit_pass_month_date":"2025-12-31","fare_city":"Ottawa","food_pli":1,"food_year":2021}}
        observed={"CAN":{"fare_currency":"CAD","fare_city":"Ottawa","transit_pass_month":200,"transit_pass_month_date":"2024-01-01"}}
        result=p.merge(sample,{"CAN":"CAD"},{},{"CAN":{"food_year":2017,"food_pli":2}},{},observed)
        self.assertEqual(result,sample)
        self.assertNotIn("CAN",p.merge(sample,{"CAN":"EUR"},{},{},{},observed))
        with self.assertRaises(ValueError):
            p.fares(io.StringIO(""),{}, {},dict(FX,time_last_update_unix=1),DAY,{})

    def test_zero_and_unknown_are_distinct(self):
        items=[dict(type="count",tags=dict(areas=1,relations=0)) for _ in range(5)]
        self.assertEqual(p.counts(json.dumps(dict(elements=items)),["FR"],DAY)["FR"]["transit_tier"],"no_public_transit")
        with self.assertRaises(ValueError):
            p.counts(json.dumps(dict(elements=items[:-1])),["FR"],DAY)
        with self.assertRaises(ValueError):
            p.query(["invalid"])

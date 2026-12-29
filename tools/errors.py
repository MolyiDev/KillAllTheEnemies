#!/usr/bin/env python3
"""The game's error report (Creator Dashboard, Monitoring, Error Report), read through Open Cloud. Reads alone, never a rule.

    python3 tools/errors.py                    # live, the last 24 hours, most often first
    python3 tools/errors.py --hours 72 --test  # the test universe
    python3 tools/errors.py --warnings --count 60

The everyday key (.env) needs `universe.analytics:read` on the universe: 403 until the user adds it on
https://create.roblox.com/dashboard/credentials. Roblox keeps the 500 most frequent errors.
"""
import argparse
import datetime
import json
import time
import urllib.error
import urllib.parse
import urllib.request

import live_key

API = "https://apis.roblox.com"
METRICS = API + "/analytics-query-api/"
DETAILS = API + "/universe-performance-raqi/v1/events/logging/universe/{}/log-details?"
# Hashes asked for at once.
BATCH = 20


def ask(url, key, body=None):
    headers = {"x-api-key": key, "Content-Type": "application/json"}
    data = json.dumps(body).encode() if body else None
    for wait in (3, 10, None):
        try:
            with urllib.request.urlopen(urllib.request.Request(url, data=data, headers=headers), timeout=40) as answer:
                return json.load(answer)
        except urllib.error.HTTPError as error:
            said = error.read().decode(errors="replace")[:300]
            if error.code in (401, 403):
                raise SystemExit(f"{error.code}: the key may not read this universe's analytics (universe.analytics:read). {said}")
            if wait is None or error.code < 429:
                raise SystemExit(f"{error.code}: {said}")
            time.sleep(wait)


def counts(universe, key, start, end, most):
    body = {"metric": "ErrorCount", "granularity": "None", "breakdown": ["MessageHash"], "startTime": start, "endTime": end, "limit": most}
    answer = ask(f"{METRICS}v1/universes/{universe}/metrics", key, body)
    while not answer.get("done"):
        time.sleep(2)
        answer = ask(METRICS + answer["path"], key)
    if "error" in answer:
        raise SystemExit(f"the count: {answer['error']}")
    return {each["breakdowns"][0]["value"]: sum(point["value"] for point in each["dataPoints"])
            for each in answer["response"]["values"] if each["breakdowns"]}


def main():
    options = argparse.ArgumentParser()
    options.add_argument("--hours", type=float, default=24)
    options.add_argument("--count", type=int, default=40)
    options.add_argument("--test", action="store_true")
    options.add_argument("--warnings", action="store_true", help="warnings too")
    chosen = options.parse_args()
    key = live_key.everyday()
    universe = live_key.TEST_UNIVERSE if chosen.test else live_key.LIVE_UNIVERSE
    now = datetime.datetime.now(datetime.timezone.utc)
    start, end = [each.strftime("%Y-%m-%dT%H:%M:%SZ") for each in (now - datetime.timedelta(hours=chosen.hours), now)]
    often = counts(universe, key, start, end, 500)
    hashes = sorted(often, key=often.get, reverse=True)
    shown = 0
    for at in range(0, len(hashes), BATCH):
        query = [("messageHashIds", each) for each in hashes[at : at + BATCH]] + [("startTime", start), ("endTime", end)]
        details = {each["id"]: each for each in ask(DETAILS.format(universe) + urllib.parse.urlencode(query), key)["values"]}
        for one in hashes[at : at + BATCH]:
            each = details.get(one)
            if not each or (each["logSeverity"] != "Error" and not chosen.warnings):
                continue
            print(f"{often[one]:>7.0f}  {each['logSource']} {each['logSeverity']}, first {str(each['firstSeenUtc'])[:16]}, {each['platform']}\n         {each['message']}")
            for line in (each.get("stacktrace") or "").splitlines()[:6]:
                print(f"           {line}")
            shown += 1
            if shown >= chosen.count:
                return
    print(f"{shown} kinds, {sum(often.values()):.0f} in all, warnings counted")


if __name__ == "__main__":
    main()

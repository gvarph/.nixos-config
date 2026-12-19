"""Read-only MCP over Immich photo locations: when was I near a place, and where was I on given days.

Immich's /map/markers has no area filter and no timestamps, so this keeps an in-memory index of
every geotagged asset (id, lat/lon, local time, city/state/country) built from /search/metadata,
refreshed in the background. Needs only an API key with asset.read.
"""

import argparse
import logging
import math
import os
import threading
import time
from collections import defaultdict
from dataclasses import dataclass

import httpx
from mcp.server.mcpserver import MCPServer

log = logging.getLogger("immich-places-mcp")


@dataclass(frozen=True)
class Photo:
    id: str
    lat: float
    lon: float
    local: str  # ISO local date-time, e.g. 2025-07-14T18:02:11.000Z (Immich marks it Z, but it's local)
    city: str
    state: str
    country: str

    @property
    def day(self) -> str:
        return self.local[:10]

    @property
    def place(self) -> str:
        return ", ".join(p for p in (self.city, self.state, self.country) if p) or "unknown"


def km_between(lat1, lon1, lat2, lon2) -> float:
    r = 6371.0088
    p1, p2 = math.radians(lat1), math.radians(lat2)
    dp, dl = p2 - p1, math.radians(lon2 - lon1)
    a = math.sin(dp / 2) ** 2 + math.cos(p1) * math.cos(p2) * math.sin(dl / 2) ** 2
    return 2 * r * math.asin(math.sqrt(a))


class Index:
    def __init__(self, base_url: str, api_key: str, refresh_seconds: int):
        self.http = httpx.Client(base_url=base_url.rstrip("/") + "/api", headers={"x-api-key": api_key}, timeout=60)
        self.refresh_seconds = refresh_seconds
        self.photos: list[Photo] = []
        self.built_at = 0.0
        self.lock = threading.Lock()
        self.ready = threading.Event()

    def build(self) -> None:
        # v4 deprecates `page` for `cursor`; follow nextCursor when present, nextPage otherwise.
        photos, nxt = [], {"page": 1}
        while nxt:
            r = self.http.post("/search/metadata", json={"withExif": True, "size": 1000, **nxt})
            r.raise_for_status()
            assets = r.json()["assets"]
            for a in assets["items"]:
                exif = a.get("exifInfo") or {}
                lat, lon = exif.get("latitude"), exif.get("longitude")
                if lat is None or lon is None:
                    continue
                photos.append(Photo(a["id"], lat, lon, a.get("localDateTime") or a.get("fileCreatedAt") or "",
                                    exif.get("city") or "", exif.get("state") or "", exif.get("country") or ""))
            if assets.get("nextCursor"):
                nxt = {"cursor": assets["nextCursor"]}
            elif assets.get("nextPage"):
                nxt = {"page": int(assets["nextPage"])}
            else:
                nxt = None
        with self.lock:
            self.photos, self.built_at = photos, time.time()
        self.ready.set()
        log.info("indexed %d geotagged photos", len(photos))

    def refresh_forever(self) -> None:
        while True:
            try:
                self.build()
            except Exception as e:  # keep serving the old index
                log.warning("index refresh failed: %s", e)
            time.sleep(self.refresh_seconds if self.ready.is_set() else 60)

    def snapshot(self, after: str | None, before: str | None) -> list[Photo]:
        if not self.ready.wait(timeout=120):
            raise RuntimeError("photo index is still being built; try again shortly")
        with self.lock:
            photos = self.photos
        return [p for p in photos if (not after or p.local >= after) and (not before or p.local < before)]


def main():
    ap = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    ap.add_argument("--immich-url", default="http://127.0.0.1:2283")
    ap.add_argument("--public-url", default="", help="Immich URL for photo links, e.g. https://immich.example.com")
    ap.add_argument("--host", default="127.0.0.1")
    ap.add_argument("--port", type=int, default=8438)
    ap.add_argument("--refresh-seconds", type=int, default=3600)
    args = ap.parse_args()
    logging.basicConfig(level=logging.INFO, format="%(levelname)s %(message)s")

    key_file = os.environ.get("IMMICH_API_KEY_FILE")
    api_key = open(key_file).read().strip() if key_file else os.environ["IMMICH_API_KEY"]
    index = Index(args.immich_url, api_key, args.refresh_seconds)
    threading.Thread(target=index.refresh_forever, daemon=True).start()

    def link(photo_id: str) -> str | None:
        return f"{args.public_url.rstrip('/')}/photos/{photo_id}" if args.public_url else None

    mcp = MCPServer("immich-places", instructions=(
        "Photo-based location history from the user's Immich library. Times are the photo's local "
        "time. Only places where a geotagged photo was taken appear; absence is not proof of absence."))

    @mcp.tool()
    def photos_near(latitude: float, longitude: float, radius_km: float = 1.0,
                    taken_after: str | None = None, taken_before: str | None = None,
                    max_days: int = 60) -> dict:
        """When was the user near a place? Finds geotagged photos within radius_km of the point and
        groups them by local day, newest first. taken_after/taken_before are ISO dates (YYYY-MM-DD),
        local time, before is exclusive."""
        days: dict[str, list[tuple[float, Photo]]] = defaultdict(list)
        for p in index.snapshot(taken_after, taken_before):
            d = km_between(latitude, longitude, p.lat, p.lon)
            if d <= radius_km:
                days[p.day].append((d, p))
        visits = []
        for day in sorted(days, reverse=True)[:max_days]:
            hits = sorted(days[day], key=lambda x: x[1].local)
            nearest = min(hits, key=lambda x: x[0])
            visits.append({
                "date": day,
                "photos": len(hits),
                "first": hits[0][1].local[11:16],
                "last": hits[-1][1].local[11:16],
                "place": nearest[1].place,
                "nearest_km": round(nearest[0], 3),
                "examples": [link(p.id) or p.id for _, p in hits[:3]],
            })
        return {"days_with_photos": len(days), "photos": sum(len(v) for v in days.values()),
                "shown": len(visits), "visits": visits}

    @mcp.tool()
    def places_between(taken_after: str, taken_before: str, max_entries: int = 100) -> dict:
        """Where was the user between two local dates (YYYY-MM-DD, before exclusive)? Lists each
        day's places from geotagged photos with photo counts, time span and a centre point."""
        groups: dict[tuple[str, str], list[Photo]] = defaultdict(list)
        for p in index.snapshot(taken_after, taken_before):
            groups[(p.day, p.place)].append(p)
        entries = []
        for (day, place), ps in sorted(groups.items()):
            ps.sort(key=lambda p: p.local)
            entries.append({
                "date": day, "place": place, "photos": len(ps),
                "first": ps[0].local[11:16], "last": ps[-1].local[11:16],
                "lat": round(sum(p.lat for p in ps) / len(ps), 5),
                "lon": round(sum(p.lon for p in ps) / len(ps), 5),
                "example": link(ps[0].id) or ps[0].id,
            })
        return {"entries": len(entries), "shown": min(len(entries), max_entries), "places": entries[:max_entries]}

    @mcp.tool()
    def index_status() -> dict:
        """How many geotagged photos are indexed and when the index was last refreshed."""
        return {"ready": index.ready.is_set(), "geotagged_photos": len(index.photos),
                "built_at": time.strftime("%Y-%m-%dT%H:%M:%S", time.localtime(index.built_at)) if index.built_at else None}

    mcp.run("streamable-http", host=args.host, port=args.port, stateless_http=True, json_response=True)


if __name__ == "__main__":
    main()

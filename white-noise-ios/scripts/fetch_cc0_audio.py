#!/usr/bin/env python3
"""Fetch, verify, and sleep-master verified CC0 / Public Domain field recordings for StillHum."""

from __future__ import annotations

import json
import shutil
import subprocess
import sys
import time
import urllib.error
import urllib.request
from dataclasses import asdict, dataclass
from pathlib import Path
from typing import Any

USER_AGENT = "StillHumAudioCurator/1.0 (+https://github.com/anhnq996/crawler-tool)"
MIN_DURATION_SECONDS = 5.0
MAX_TRIM_SECONDS = 120.0
TRIM_START_OFFSET_SECONDS = 5.0
CROSSFADE_SECONDS = 2.5
MIN_CROSSFADE_DURATION = 16.0
WIKIMEDIA_DELAY_SECONDS = 1.0


@dataclass(frozen=True)
class TrackSpec:
    """Curated CC0 or Public Domain audio asset metadata."""

    category: str
    filename: str
    title: str
    author: str
    license: str
    source_page: str
    download_url: str
    pre_looped: bool
    notes: str = ""


CATALOG: tuple[TrackSpec, ...] = (
    # 01_rain_storm (8 tracks)
    TrackSpec(
        category="01_rain_storm",
        filename="rain_light_distant_thunder_sennheiser.wav",
        title="Light Rain & Distant Thunder (Sennheiser)",
        author="Wikimedia Commons / CC0 Field Recordist",
        license="CC0",
        source_page="https://commons.wikimedia.org/wiki/File:Light_Rain_Distant_Thunder_July_5th_2016.wav",
        download_url="https://upload.wikimedia.org/wikipedia/commons/b/b6/Light_Rain_Distant_Thunder_July_5th_2016.wav",
        pre_looped=False,
        notes="Marantz PMD661 + 2x Sennheiser field recording",
    ),
    TrackSpec(
        category="01_rain_storm",
        filename="rain_national_park_depo.mp3",
        title="Steady Forest Rain (Devils Postpile NP)",
        author="US National Park Service",
        license="Public Domain",
        source_page="https://www.nps.gov/subjects/sound/sounds-rain.htm",
        download_url="https://www.nps.gov/nps-audiovideo/legacy/mp3/nri/avElement/nri-RainDEPO.mp3",
        pre_looped=False,
        notes="US NPS Natural Sounds Gallery",
    ),
    TrackSpec(
        category="01_rain_storm",
        filename="rain_on_window.ogg",
        title="Rain Against Window",
        author="PDSounds",
        license="Public Domain",
        source_page="https://commons.wikimedia.org/wiki/File:Rain_against_the_window.ogg",
        download_url="https://upload.wikimedia.org/wikipedia/commons/4/41/Rain_against_the_window.ogg",
        pre_looped=False,
        notes="PDSounds Public Domain archive via Wikimedia Commons",
    ),
    TrackSpec(
        category="01_rain_storm",
        filename="rain_heavy_pouring.ogg",
        title="Heavy Pouring Rain",
        author="PDSounds",
        license="Public Domain",
        source_page="https://commons.wikimedia.org/wiki/File:Rain_(1).ogg",
        download_url="https://upload.wikimedia.org/wikipedia/commons/0/0e/Rain_%281%29.ogg",
        pre_looped=False,
        notes="PDSounds #682 via Wikimedia Commons",
    ),
    TrackSpec(
        category="01_rain_storm",
        filename="rain_on_veranda_roof.ogg",
        title="Rain on Veranda Roof",
        author="PDSounds",
        license="Public Domain",
        source_page="https://commons.wikimedia.org/wiki/File:Rain_on_a_veranda_and_t.ogg",
        download_url="https://upload.wikimedia.org/wikipedia/commons/7/7c/Rain_on_a_veranda_and_t.ogg",
        pre_looped=False,
        notes="PDSounds via Wikimedia Commons",
    ),
    TrackSpec(
        category="01_rain_storm",
        filename="thunderstorm_summer_long.ogg",
        title="Summer Evening Thunderstorm",
        author="PDSounds",
        license="Public Domain",
        source_page="https://commons.wikimedia.org/wiki/File:Thunderstorm_after_hot_summer_day_17_minutes_01_of_04.ogg",
        download_url="https://upload.wikimedia.org/wikipedia/commons/c/cd/Thunderstorm_after_hot_summer_day_17_minutes_01_of_04.ogg",
        pre_looped=False,
        notes="PDSounds via Wikimedia Commons",
    ),
    TrackSpec(
        category="01_rain_storm",
        filename="thunder_distant_nps.mp3",
        title="Distant Rolling Thunder (NPS)",
        author="US National Park Service",
        license="Public Domain",
        source_page="https://www.nps.gov/subjects/sound/sounds-thunder.htm",
        download_url="https://www.nps.gov/nps-audiovideo/legacy/mp3/nri/avElement/nri-Thunder.mp3",
        pre_looped=False,
        notes="US NPS Natural Sounds Gallery",
    ),
    TrackSpec(
        category="01_rain_storm",
        filename="thunder_heavy_strike_cc0.mp3",
        title="Heavy Thunderstorm Roll",
        author="BlueDelta (Freesound #446753)",
        license="CC0",
        source_page="https://freesound.org/people/BlueDelta/sounds/446753/",
        download_url="https://raw.githubusercontent.com/rivea0/ambient-sounds-web-components/main/src/assets/thunderstorm/thunderstorm.mp3",
        pre_looped=False,
        notes="Freesound CC0 mirrored in MIT repo rivea0/ambient-sounds-web-components",
    ),
    # 02_ocean_water (7 tracks)
    TrackSpec(
        category="02_ocean_water",
        filename="ocean_surf_olympic_np.mp3",
        title="Pacific Ocean Surf (Olympic NP)",
        author="US National Park Service",
        license="Public Domain",
        source_page="https://www.nps.gov/subjects/sound/sounds-ocean.htm",
        download_url="https://www.nps.gov/nps-audiovideo/legacy/mp3/nri/avElement/nri-OceanOlympicNP.mp3",
        pre_looped=False,
        notes="US NPS Olympic National Park",
    ),
    TrackSpec(
        category="02_ocean_water",
        filename="ocean_pebble_beach.ogg",
        title="Ocean Waves on Pebble Beach",
        author="PDSounds",
        license="Public Domain",
        source_page="https://commons.wikimedia.org/wiki/File:On_a_pebble_beach.ogg",
        download_url="https://upload.wikimedia.org/wikipedia/commons/7/73/On_a_pebble_beach.ogg",
        pre_looped=False,
        notes="PDSounds via Wikimedia Commons",
    ),
    TrackSpec(
        category="02_ocean_water",
        filename="ocean_tide_over_rocks.ogg",
        title="Receding Tide Over Rocks",
        author="PDSounds",
        license="Public Domain",
        source_page="https://commons.wikimedia.org/wiki/File:Water_over_rocks_as_tide_recedes.ogg",
        download_url="https://upload.wikimedia.org/wikipedia/commons/6/60/Water_over_rocks_as_tide_recedes.ogg",
        pre_looped=False,
        notes="PDSounds via Wikimedia Commons",
    ),
    TrackSpec(
        category="02_ocean_water",
        filename="stream_woods_cc0.m4a",
        title="Woodland Stream",
        author="gluckose (Freesound #333987)",
        license="CC0",
        source_page="https://freesound.org/s/333987/",
        download_url="https://raw.githubusercontent.com/codybrom/Blankie/main/Blankie/Resources/Sounds/stream.m4a",
        pre_looped=True,
        notes="Freesound CC0 pre-looped mirror via MIT repo codybrom/Blankie",
    ),
    TrackSpec(
        category="02_ocean_water",
        filename="stream_river_up_close_cc0.wav",
        title="Close River & Stream Flow",
        author="jackthemurray (Freesound #433589)",
        license="CC0",
        source_page="https://commons.wikimedia.org/wiki/File:433589_jackthemurray_stream-river-water-up-close.wav",
        download_url="https://upload.wikimedia.org/wikipedia/commons/5/54/433589_jackthemurray_stream-river-water-up-close.wav",
        pre_looped=False,
        notes="Freesound CC0 via Wikimedia Commons",
    ),
    TrackSpec(
        category="02_ocean_water",
        filename="stream_muir_woods_nps.mp3",
        title="Muir Woods Creek (NPS)",
        author="US National Park Service",
        license="Public Domain",
        source_page="https://www.nps.gov/subjects/sound/sounds-stream.htm",
        download_url="https://www.nps.gov/nps-audiovideo/legacy/mp3/nri/avElement/nri-StreamMUWO.mp3",
        pre_looped=False,
        notes="US NPS Muir Woods",
    ),
    TrackSpec(
        category="02_ocean_water",
        filename="shower_steady_water.ogg",
        title="Steady Shower Spray",
        author="PDSounds",
        license="Public Domain",
        source_page="https://commons.wikimedia.org/wiki/File:Having_a_shower.ogg",
        download_url="https://upload.wikimedia.org/wikipedia/commons/d/d4/Having_a_shower.ogg",
        pre_looped=False,
        notes="PDSounds via Wikimedia Commons",
    ),
    # 03_fire_cozy (5 tracks)
    TrackSpec(
        category="03_fire_cozy",
        filename="fireplace_cozy_cc0.mp3",
        title="Cozy Fireplace Crackle",
        author="inchadney (Freesound #132534)",
        license="CC0",
        source_page="https://freesound.org/people/inchadney/sounds/132534/",
        download_url="https://raw.githubusercontent.com/rivea0/ambient-sounds-web-components/main/src/assets/fire/fire.mp3",
        pre_looped=False,
        notes="Freesound CC0 mirrored in MIT repo rivea0/ambient-sounds-web-components",
    ),
    TrackSpec(
        category="03_fire_cozy",
        filename="woodstove_crackle_nps.m4a",
        title="Cabin Woodstove Crackle",
        author="NPS & MSU Acoustic Atlas",
        license="Public Domain",
        source_page="https://www.nps.gov/media/video/view.htm?id=1E69FA23-BC88-460E-8EFD-8D3BA8B06C53",
        download_url="https://raw.githubusercontent.com/codybrom/Blankie/main/Blankie/Resources/Sounds/fireplace.m4a",
        pre_looped=True,
        notes="NPS Public Domain pre-looped mirror via MIT repo codybrom/Blankie",
    ),
    TrackSpec(
        category="03_fire_cozy",
        filename="coffee_shop_cc0.mp3",
        title="Coffee Shop Ambience",
        author="waweee (Freesound #370973)",
        license="CC0",
        source_page="https://freesound.org/people/waweee/sounds/370973/",
        download_url="https://raw.githubusercontent.com/rivea0/ambient-sounds-web-components/main/src/assets/coffee-shop/coffee-shop.mp3",
        pre_looped=False,
        notes="Freesound CC0 mirrored in MIT repo rivea0/ambient-sounds-web-components",
    ),
    TrackSpec(
        category="03_fire_cozy",
        filename="cat_purring_cc0.mp3",
        title="Purring Happy Cat",
        author="Minscer (Freesound #424355)",
        license="CC0",
        source_page="https://freesound.org/people/Minscer/sounds/424355/",
        download_url="https://raw.githubusercontent.com/rivea0/ambient-sounds-web-components/main/src/assets/cat-purr/cat-purr.mp3",
        pre_looped=False,
        notes="Freesound CC0 mirrored in MIT repo rivea0/ambient-sounds-web-components",
    ),
    TrackSpec(
        category="03_fire_cozy",
        filename="vinyl_record_crackle.ogg",
        title="Warm Vinyl Record Crackle",
        author="PDSounds",
        license="Public Domain",
        source_page="https://commons.wikimedia.org/wiki/File:Plattenknistern_record.ogg",
        download_url="https://upload.wikimedia.org/wikipedia/commons/d/d8/Plattenknistern_record.ogg",
        pre_looped=False,
        notes="PDSounds via Wikimedia Commons",
    ),
    # 04_nature_night (8 tracks)
    TrackSpec(
        category="04_nature_night",
        filename="wind_open_field_cc0.m4a",
        title="Open Field Wind Gusts",
        author="felix.blume (Freesound #217506)",
        license="CC0",
        source_page="https://freesound.org/s/217506/",
        download_url="https://raw.githubusercontent.com/codybrom/Blankie/main/Blankie/Resources/Sounds/wind.m4a",
        pre_looped=True,
        notes="Freesound CC0 pre-looped mirror via MIT repo codybrom/Blankie",
    ),
    TrackSpec(
        category="04_nature_night",
        filename="forest_pine_breeze_cc0.m4a",
        title="Pine Forest Breeze",
        author="sinewave1kHz (Freesound #202989)",
        license="CC0",
        source_page="https://freesound.org/s/202989/",
        download_url="https://raw.githubusercontent.com/codybrom/Blankie/main/Blankie/Resources/Sounds/forest.m4a",
        pre_looped=True,
        notes="Freesound CC0 pre-looped mirror via MIT repo codybrom/Blankie",
    ),
    TrackSpec(
        category="04_nature_night",
        filename="birds_morning_forest_cc0.m4a",
        title="Morning Forest Songbirds",
        author="kvgarlic (Freesound #156826)",
        license="CC0",
        source_page="https://freesound.org/s/156826/",
        download_url="https://raw.githubusercontent.com/codybrom/Blankie/main/Blankie/Resources/Sounds/birds.m4a",
        pre_looped=True,
        notes="Freesound CC0 pre-looped mirror via MIT repo codybrom/Blankie",
    ),
    TrackSpec(
        category="04_nature_night",
        filename="birds_dawn_chorus_nps.mp3",
        title="Bryce Canyon Dawn Chorus (NPS)",
        author="US National Park Service",
        license="Public Domain",
        source_page="https://www.nps.gov/subjects/sound/sounds-dawnchorus_bryce.htm",
        download_url="https://www.nps.gov/nps-audiovideo/legacy/mp3/nri/avElement/nri-DawnchorusinAmphitheater.mp3",
        pre_looped=False,
        notes="US NPS Bryce Canyon",
    ),
    TrackSpec(
        category="04_nature_night",
        filename="crickets_summer_night_pd.m4a",
        title="Summer Night Crickets",
        author="Lisa Redfern (SoundBible)",
        license="Public Domain",
        source_page="https://soundbible.com/2083-Crickets-Chirping-At-Night.html",
        download_url="https://raw.githubusercontent.com/codybrom/Blankie/main/Blankie/Resources/Sounds/summer-night.m4a",
        pre_looped=True,
        notes="Public Domain pre-looped mirror via MIT repo codybrom/Blankie",
    ),
    TrackSpec(
        category="04_nature_night",
        filename="crickets_field_cc0.mp3",
        title="Night Field Crickets",
        author="sengjinn (Freesound #175020)",
        license="CC0",
        source_page="https://freesound.org/people/sengjinn/sounds/175020/",
        download_url="https://raw.githubusercontent.com/rivea0/ambient-sounds-web-components/main/src/assets/crickets-at-night/crickets-at-night.mp3",
        pre_looped=False,
        notes="Freesound CC0 mirrored in MIT repo rivea0/ambient-sounds-web-components",
    ),
    TrackSpec(
        category="04_nature_night",
        filename="frogs_night_everglades_nps.mp3",
        title="Everglades Night Tree Frogs (NPS)",
        author="US National Park Service",
        license="Public Domain",
        source_page="https://www.nps.gov/subjects/sound/sounds-green-treefrog.htm",
        download_url="https://www.nps.gov/nps-audiovideo/legacy/mp3/nri/avElement/nri-GreenTreeFrogEvergladesNP.mp3",
        pre_looped=False,
        notes="US NPS Everglades",
    ),
    TrackSpec(
        category="04_nature_night",
        filename="wind_chimes_pd.ogg",
        title="Gentle Wind Chimes",
        author="PDSounds",
        license="Public Domain",
        source_page="https://commons.wikimedia.org/wiki/File:Windchime.ogg",
        download_url="https://upload.wikimedia.org/wikipedia/commons/2/28/Windchime.ogg",
        pre_looped=False,
        notes="PDSounds via Wikimedia Commons",
    ),
    # 05_fan_travel (6 tracks)
    TrackSpec(
        category="05_fan_travel",
        filename="fan_ac_hum_cc0.m4a",
        title="Air Conditioner Fan Hum",
        author="LilMati (Freesound #515859)",
        license="CC0",
        source_page="https://freesound.org/s/515859/",
        download_url="https://raw.githubusercontent.com/codybrom/Blankie/main/Blankie/Resources/Sounds/fan.m4a",
        pre_looped=True,
        notes="Freesound CC0 pre-looped mirror via MIT repo codybrom/Blankie",
    ),
    TrackSpec(
        category="05_fan_travel",
        filename="fan_table_ventilator_pd.ogg",
        title="Bedroom Table Fan",
        author="PDSounds",
        license="Public Domain",
        source_page="https://commons.wikimedia.org/wiki/File:Table_ventilator.ogg",
        download_url="https://upload.wikimedia.org/wikipedia/commons/7/7f/Table_ventilator.ogg",
        pre_looped=False,
        notes="PDSounds via Wikimedia Commons",
    ),
    TrackSpec(
        category="05_fan_travel",
        filename="airplane_cabin_cc0.m4a",
        title="Airplane Cabin Mid-Flight",
        author="ikbenraar (Freesound #133496)",
        license="CC0",
        source_page="https://freesound.org/s/133496/",
        download_url="https://raw.githubusercontent.com/codybrom/Blankie/main/Blankie/Resources/Sounds/airplane.m4a",
        pre_looped=True,
        notes="Freesound CC0 pre-looped mirror via MIT repo codybrom/Blankie",
    ),
    TrackSpec(
        category="05_fan_travel",
        filename="train_ride_4min_pd.ogg",
        title="Steady Train Ride",
        author="PDSounds",
        license="Public Domain",
        source_page="https://commons.wikimedia.org/wiki/File:Complete_train_ride_4_minutes.ogg",
        download_url="https://upload.wikimedia.org/wikipedia/commons/a/a2/Complete_train_ride_4_minutes.ogg",
        pre_looped=False,
        notes="PDSounds via Wikimedia Commons",
    ),
    TrackSpec(
        category="05_fan_travel",
        filename="laundry_dryer_cc0.m4a",
        title="Laundry Room Dryer",
        author="moviebuffgavin (Freesound #411914)",
        license="CC0",
        source_page="https://freesound.org/s/411914/",
        download_url="https://raw.githubusercontent.com/codybrom/Blankie/main/Blankie/Resources/Sounds/laundry-room.m4a",
        pre_looped=True,
        notes="Freesound CC0 pre-looped mirror via MIT repo codybrom/Blankie",
    ),
    TrackSpec(
        category="05_fan_travel",
        filename="sailboat_night_cc0.m4a",
        title="Night Sailboat Creak",
        author="Falcet (Freesound #439365)",
        license="CC0",
        source_page="https://freesound.org/s/439365/",
        download_url="https://raw.githubusercontent.com/codybrom/Blankie/main/Blankie/Resources/Sounds/boat.m4a",
        pre_looped=True,
        notes="Freesound CC0 pre-looped mirror via MIT repo codybrom/Blankie",
    ),
    # 06_sleep_music (4 tracks)
    TrackSpec(
        category="06_sleep_music",
        filename="warm_piano_lullaby_cc0.m4a",
        title="Warm Upright Piano Lullaby",
        author="Cody Bromley (Freesound #859607)",
        license="CC0",
        source_page="https://freesound.org/people/blankie.rest/sounds/859607/",
        download_url="https://raw.githubusercontent.com/codybrom/Blankie/main/Blankie/Resources/Sounds/warm-piano.m4a",
        pre_looped=True,
        notes="Freesound CC0 pre-looped mirror via MIT repo codybrom/Blankie",
    ),
    TrackSpec(
        category="06_sleep_music",
        filename="acoustic_guitar_open_d_cc0.m4a",
        title="Gentle Open-D Acoustic Guitar",
        author="yunclas (Freesound #653928)",
        license="CC0",
        source_page="https://freesound.org/s/653928/",
        download_url="https://raw.githubusercontent.com/codybrom/Blankie/main/Blankie/Resources/Sounds/acoustic-guitar.m4a",
        pre_looped=True,
        notes="Freesound CC0 pre-looped mirror via MIT repo codybrom/Blankie",
    ),
    TrackSpec(
        category="06_sleep_music",
        filename="ambient_synth_drone_cc0.m4a",
        title="Ambient Synth Drone",
        author="ChristmasKrumble666 (Freesound #742808)",
        license="CC0",
        source_page="https://freesound.org/s/742808/",
        download_url="https://raw.githubusercontent.com/codybrom/Blankie/main/Blankie/Resources/Sounds/ambient-music.m4a",
        pre_looped=True,
        notes="Freesound CC0 pre-looped mirror via MIT repo codybrom/Blankie",
    ),
    TrackSpec(
        category="06_sleep_music",
        filename="lofi_beats_cc0.m4a",
        title="Chill Lo-Fi Beats",
        author="Holizna (Free Music Archive)",
        license="CC0",
        source_page="https://freemusicarchive.org/music/holiznacc0/lazy-summer-lofi-1/laundry-on-the-wiremp3/",
        download_url="https://raw.githubusercontent.com/codybrom/Blankie/main/Blankie/Resources/Sounds/lofi-beats.m4a",
        pre_looped=True,
        notes="FMA CC0 pre-looped mirror via MIT repo codybrom/Blankie",
    ),
)

ALLOWED_LICENSES = {"CC0", "Public Domain"}


def verify_dependencies() -> None:
    """Ensure ffmpeg and ffprobe are available before processing."""
    for tool in ("ffmpeg", "ffprobe"):
        if shutil.which(tool) is None:
            raise RuntimeError(f"Required binary '{tool}' not found in PATH.")


def probe_audio(path: Path) -> dict[str, Any] | None:
    """Inspect an audio file with ffprobe and return format/stream metadata."""
    cmd = [
        "ffprobe",
        "-v",
        "error",
        "-select_streams",
        "a:0",
        "-show_entries",
        "format=duration,size:stream=codec_name,sample_rate,channels",
        "-of",
        "json",
        str(path),
    ]
    proc = subprocess.run(cmd, capture_output=True, text=True, check=False)
    if proc.returncode != 0:
        return None
    try:
        data = json.loads(proc.stdout)
    except json.JSONDecodeError:
        return None

    streams = data.get("streams") or []
    fmt = data.get("format") or {}
    if not streams:
        return None

    try:
        duration = float(fmt.get("duration") or 0.0)
        size = int(fmt.get("size") or path.stat().st_size)
        sample_rate = int(streams[0].get("sample_rate") or 0)
        channels = int(streams[0].get("channels") or 0)
        codec = str(streams[0].get("codec_name") or "unknown")
    except (TypeError, ValueError):
        return None

    if duration < MIN_DURATION_SECONDS or sample_rate <= 0 or channels <= 0:
        return None

    return {
        "duration": round(duration, 2),
        "size": size,
        "sample_rate": sample_rate,
        "channels": channels,
        "codec": codec,
    }


def download_with_retry(url: str, dest: Path, max_attempts: int = 4) -> None:
    """Download URL atomically with User-Agent and exponential backoff on 429/5xx."""
    dest.parent.mkdir(parents=True, exist_ok=True)
    tmp_path = dest.with_suffix(dest.suffix + ".part")

    for attempt in range(1, max_attempts + 1):
        req = urllib.request.Request(url, headers={"User-Agent": USER_AGENT})
        try:
            with urllib.request.urlopen(req, timeout=60) as resp, tmp_path.open("wb") as fh:
                shutil.copyfileobj(resp, fh, length=65536)
            tmp_path.replace(dest)
            return
        except urllib.error.HTTPError as exc:
            tmp_path.unlink(missing_ok=True)
            retryable = exc.code == 429 or 500 <= exc.code < 600
            if not retryable or attempt == max_attempts:
                raise RuntimeError(f"HTTP {exc.code} downloading {url}") from exc
            retry_after = exc.headers.get("Retry-After")
            delay = float(retry_after) if retry_after and retry_after.isdigit() else float(2**attempt)
            time.sleep(min(delay, 20.0))
        except (urllib.error.URLError, TimeoutError, OSError) as exc:
            tmp_path.unlink(missing_ok=True)
            if attempt == max_attempts:
                raise RuntimeError(f"Network error downloading {url}: {exc}") from exc
            time.sleep(float(2**attempt))


def build_master_command(
    raw_path: Path,
    mastered_path: Path,
    raw_duration: float,
    pre_looped: bool,
) -> tuple[str, list[str]]:
    """Build ffmpeg command and mode label for sleep mastering."""
    loudnorm = "loudnorm=I=-18:TP=-1.5:LRA=11"
    output_args = [
        "-vn",
        "-c:a",
        "aac",
        "-b:a",
        "160k",
        "-ar",
        "44100",
        "-ac",
        "2",
        "-movflags",
        "+faststart",
        str(mastered_path),
    ]

    if pre_looped:
        cmd = ["ffmpeg", "-y", "-v", "error", "-i", str(raw_path), "-af", loudnorm, *output_args]
        return "normalize_only", cmd

    if raw_duration > MAX_TRIM_SECONDS + TRIM_START_OFFSET_SECONDS:
        slice_start = TRIM_START_OFFSET_SECONDS
        effective_dur = MAX_TRIM_SECONDS
    else:
        slice_start = 0.0
        effective_dur = raw_duration

    if effective_dur >= MIN_CROSSFADE_DURATION:
        half = effective_dur / 2.0
        second_half_start = slice_start + half
        cmd = [
            "ffmpeg",
            "-y",
            "-v",
            "error",
            "-ss",
            f"{second_half_start:.3f}",
            "-t",
            f"{half:.3f}",
            "-i",
            str(raw_path),
            "-ss",
            f"{slice_start:.3f}",
            "-t",
            f"{half:.3f}",
            "-i",
            str(raw_path),
            "-filter_complex",
            f"[0:a][1:a]acrossfade=d={CROSSFADE_SECONDS:.1f}:c1=tri:c2=tri,{loudnorm}[out]",
            "-map",
            "[out]",
            *output_args,
        ]
        return "split_swap_crossfade_and_loudnorm", cmd

    cmd = ["ffmpeg", "-y", "-v", "error", "-i", str(raw_path), "-af", loudnorm, *output_args]
    return "normalize_only", cmd


def master_audio(raw_path: Path, mastered_path: Path, raw_duration: float, pre_looped: bool) -> str:
    """Convert raw audio to seamless 44.1 kHz stereo AAC 160 kbps .m4a."""
    mastered_path.parent.mkdir(parents=True, exist_ok=True)
    tmp_path = mastered_path.with_name(mastered_path.stem + ".tmp.m4a")
    mode, cmd = build_master_command(
        raw_path=raw_path,
        mastered_path=tmp_path,
        raw_duration=raw_duration,
        pre_looped=pre_looped,
    )

    proc = subprocess.run(cmd, capture_output=True, text=True, check=False)
    if proc.returncode != 0:
        tmp_path.unlink(missing_ok=True)
        raise RuntimeError(f"ffmpeg failed for {raw_path.name}: {proc.stderr.strip()}")
    tmp_path.replace(mastered_path)
    return mode


def write_licenses_markdown(
    output_path: Path,
    entries: list[dict[str, Any]],
    failures: list[dict[str, str]],
) -> None:
    """Write human-readable CC0 / Public Domain provenance table."""
    lines: list[str] = [
        "# StillHum CC0 / Public Domain Audio Assets Manifest",
        "",
        f"- **Verified Tracks Ready:** `{len(entries)}`",
        f"- **Failed / Skipped:** `{len(failures)}`",
        "- **Allowed Licenses Only:** `CC0` (Creative Commons Zero 1.0) & `Public Domain` (US National Park Service / PDSounds).",
        "- **Mastering Spec:** `AAC 160 kbps`, `44.1 kHz`, `Stereo`, `-18 LUFS`, split-and-swap `2.5s` crossfade on non-prelooped recordings.",
        "",
    ]

    categories = sorted({e["category"] for e in entries})
    for cat in categories:
        cat_entries = [e for e in entries if e["category"] == cat]
        lines.extend([
            f"## `{cat}` ({len(cat_entries)} tracks)",
            "",
            "| Title | License | Author | Duration | Mastered Size | Method | Mastered File | Source |",
            "|---|---|---|---:|---:|---|---|---|",
        ])
        for item in cat_entries:
            kb = item["mastered_bytes"] / 1024.0
            dur_s = item["mastered_duration"]
            lines.append(
                f"| {item['title']} | `{item['license']}` | {item['author']} | "
                f"{dur_s:.1f}s | {kb:.0f} KB | `{item['master_mode']}` | "
                f"`{item['mastered_relpath']}` | [Source]({item['source_page']}) |"
            )
        lines.append("")

    if failures:
        lines.extend([
            "## Failed Downloads",
            "",
            "| File | URL | Error |",
            "|---|---|---|",
        ])
        for fail in failures:
            lines.append(f"| `{fail['category']}/{fail['filename']}` | {fail['download_url']} | {fail['error']} |")
        lines.append("")

    output_path.write_text("\n".join(lines), encoding="utf-8")


def main() -> int:
    verify_dependencies()

    project_root = Path(__file__).resolve().parents[1]
    assets_root = project_root / "AudioAssets"
    raw_root = assets_root / "raw"
    mastered_root = assets_root / "mastered"
    assets_root.mkdir(parents=True, exist_ok=True)

    manifest_entries: list[dict[str, Any]] = []
    failures: list[dict[str, str]] = []
    last_wikimedia_ts = 0.0

    for idx, spec in enumerate(CATALOG, start=1):
        if spec.license not in ALLOWED_LICENSES:
            raise ValueError(f"Disallowed license '{spec.license}' on {spec.filename}")

        raw_path = raw_root / spec.category / spec.filename
        stem = Path(spec.filename).stem
        mastered_path = mastered_root / spec.category / f"{stem}.m4a"
        print(f"[{idx}/{len(CATALOG)}] {spec.category}/{spec.filename}")

        try:
            raw_info = probe_audio(raw_path) if raw_path.exists() else None
            if raw_info is None:
                if "upload.wikimedia.org" in spec.download_url:
                    elapsed = time.monotonic() - last_wikimedia_ts
                    if elapsed < WIKIMEDIA_DELAY_SECONDS:
                        time.sleep(WIKIMEDIA_DELAY_SECONDS - elapsed)
                    download_with_retry(spec.download_url, raw_path)
                    last_wikimedia_ts = time.monotonic()
                else:
                    download_with_retry(spec.download_url, raw_path)

                raw_info = probe_audio(raw_path)
                if raw_info is None:
                    raw_path.unlink(missing_ok=True)
                    raise RuntimeError("Invalid or too-short (<5s) audio after download")
            else:
                print("  -> Using cached valid raw file")

            master_info = probe_audio(mastered_path) if mastered_path.exists() else None
            if master_info is None:
                mode = master_audio(
                    raw_path=raw_path,
                    mastered_path=mastered_path,
                    raw_duration=raw_info["duration"],
                    pre_looped=spec.pre_looped,
                )
                master_info = probe_audio(mastered_path)
                if master_info is None:
                    mastered_path.unlink(missing_ok=True)
                    raise RuntimeError("Mastered .m4a failed ffprobe validation")
            else:
                mode, _ = build_master_command(
                    raw_path=raw_path,
                    mastered_path=mastered_path,
                    raw_duration=raw_info["duration"],
                    pre_looped=spec.pre_looped,
                )
                print("  -> Using cached valid mastered file")

            manifest_entries.append({
                **asdict(spec),
                "raw_relpath": str(raw_path.relative_to(assets_root)),
                "mastered_relpath": str(mastered_path.relative_to(assets_root)),
                "raw_duration": raw_info["duration"],
                "raw_bytes": raw_info["size"],
                "raw_codec": raw_info["codec"],
                "raw_sample_rate": raw_info["sample_rate"],
                "raw_channels": raw_info["channels"],
                "mastered_duration": master_info["duration"],
                "mastered_bytes": master_info["size"],
                "mastered_codec": master_info["codec"],
                "mastered_sample_rate": master_info["sample_rate"],
                "mastered_channels": master_info["channels"],
                "master_mode": mode,
            })
        except Exception as exc:  # noqa: BLE001
            print(f"  !! FAILED: {exc}", file=sys.stderr)
            failures.append({
                "category": spec.category,
                "filename": spec.filename,
                "download_url": spec.download_url,
                "error": str(exc),
            })

    manifest_payload = {
        "generated_at_utc": time.strftime("%Y-%m-%dT%H:%M:%SZ", time.gmtime()),
        "total_catalog": len(CATALOG),
        "succeeded": len(manifest_entries),
        "failed": len(failures),
        "tracks": manifest_entries,
        "failures": failures,
    }
    (assets_root / "manifest.json").write_text(
        json.dumps(manifest_payload, indent=2, ensure_ascii=False) + "\n",
        encoding="utf-8",
    )
    write_licenses_markdown(assets_root / "LICENSES_MANIFEST.md", manifest_entries, failures)

    print(
        f"\nCompleted: {len(manifest_entries)}/{len(CATALOG)} mastered tracks ready "
        f"({len(failures)} failed)."
    )
    return 0 if len(manifest_entries) >= 30 else 1


if __name__ == "__main__":
    raise SystemExit(main())

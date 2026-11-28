"""Acquire attributable candidates and contact sheets; no product/cloud writes."""
import argparse
import csv
import concurrent.futures
import hashlib
import json
import re
import time
import threading
import http.client
import urllib.error
import urllib.parse
import urllib.request
from pathlib import Path
from PIL import Image, ImageDraw, ImageFont, ImageOps

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / 'build/catalog-additions-20261119'
UA = 'HealthMate/1.0 (food catalog photo provenance and visual review)'
PACE_LOCK = threading.Lock()
NEXT_REQUEST = 0.0


def read(path):
    return json.loads(path.read_text(encoding='utf-8'))


def save(path, value):
    path.parent.mkdir(parents=True, exist_ok=True)
    temporary = path.with_suffix(path.suffix + '.tmp')
    temporary.write_text(json.dumps(value, ensure_ascii=False, indent=2) + '\n', encoding='utf-8')
    temporary.replace(path)


def get(url):
    global NEXT_REQUEST
    for attempt in range(3):
        with PACE_LOCK:
            wait = max(0, NEXT_REQUEST - time.monotonic())
            NEXT_REQUEST = max(NEXT_REQUEST, time.monotonic()) + .8
        if wait:
            time.sleep(wait)
        try:
            with urllib.request.urlopen(urllib.request.Request(url, headers={'User-Agent': UA}), timeout=40) as r:
                data = r.read(25_000_001)
                if len(data) > 25_000_000:
                    raise ValueError('Image exceeds acquisition limit')
                return data
        except urllib.error.HTTPError as error:
            if error.code == 429 and attempt < 2:
                delay = error.headers.get('Retry-After', '60')
                if delay.isdigit() and int(delay) <= 60:
                    time.sleep(max(30, int(delay)))
                    continue
            if error.code == 503 and attempt < 2:
                time.sleep(15)
                continue
            raise
        except (urllib.error.URLError, TimeoutError, http.client.RemoteDisconnected, http.client.IncompleteRead):
            if attempt == 2:
                raise
            time.sleep(5)


def natural_specs():
    foods = {}
    for file in ['usda-sr-legacy.json', 'usda-current.json']:
        for row in read(ROOT / 'assets/nutrition' / file)['foods']:
            foods[str(row['fdcId'])] = row['id']
    with (ROOT / 'data/food_catalog/additions-natural-selection.tsv').open(encoding='utf-8') as f:
        return [dict(key=foods[r['fdcId']], name=r['name'], query=r['photoQuery']) for r in csv.DictReader(f, delimiter='\t')]


def allowed(row):
    ext = row.get('imageinfo', [{}])[0].get('extmetadata', {})
    license = ext.get('LicenseShortName', {}).get('value', '')
    return license in ['CC0', 'Public domain'] or license.startswith(('CC BY ', 'CC BY-SA '))


def commons():
    specs = natural_specs()
    recipe_path = ROOT / 'data/food_catalog/additions-recipe-selection.tsv'
    if recipe_path.exists():
        with recipe_path.open(encoding='utf-8') as f:
            specs += [dict(key=r['id'], name=r['name'], query=r['photoQuery']) for r in csv.DictReader(f, delimiter='\t')]
    def acquire(spec):
        dest = OUT / 'commons-search-title' / (spec['key'] + '.json')
        if not dest.exists():
            query = re.sub(r'\b(raw|plain|bowl|glass|heads|vegetable|food|block|sliced|cut|kernels)\b', '', spec['query'], flags=re.I)
            query = re.sub(r'\s+', ' ', query).strip()
            params = dict(action='query', format='json', generator='search', gsrsearch='intitle:' + query + ' filetype:bitmap -intitle:page -intitle:book -intitle:calendar -intitle:army',
                          gsrnamespace=6, gsrlimit=4, prop='imageinfo', iiprop='url|size|extmetadata|mime', iiurlwidth=900, maxlag=5)
            payload = json.loads(get('https://commons.wikimedia.org/w/api.php?' + urllib.parse.urlencode(params)))
            if payload.get('error'):
                raise ValueError(payload['error'])
            save(dest, payload)
            time.sleep(.6)
        rows = list(read(dest).get('query', {}).get('pages', {}).values())
        rows.sort(key=lambda r: r.get('index', 999))
        selected = []
        for row in rows:
            info = row.get('imageinfo', [{}])[0]
            if re.search(r'\b(book|calendar|page|illustration|painting|garden|plantation|field|seedling|flower|manuscript|army|market|shop|store)\b', row.get('title', ''), re.I):
                continue
            if not allowed(row) or info.get('mime') not in ['image/jpeg', 'image/png', 'image/webp'] or min(info.get('width', 0), info.get('height', 0)) < 400:
                continue
            image = OUT / 'commons-images' / (str(row['pageid']) + '.jpg')
            if not image.exists():
                image.parent.mkdir(parents=True, exist_ok=True)
                try:
                    # Canonical source supplied by imageinfo; keep the original
                    # pixels for crop review without requesting a server render.
                    image.write_bytes(get(info['url']))
                    time.sleep(2)
                except urllib.error.HTTPError as error:
                    if error.code in [404, 400]:
                        continue
                    raise
            try:
                im = Image.open(image)
                im.load()
                if min(im.size) < 200 or max(im.size) < 480:
                    continue
            except (OSError, ValueError):
                continue
            selected.append(dict(**spec, row=row, path=image.relative_to(ROOT).as_posix()))
            if len(selected) == 2:
                break
        return selected
    entries = []
    with concurrent.futures.ThreadPoolExecutor(max_workers=2) as pool:
        for index, selected in enumerate(pool.map(acquire, specs)):
            entries += selected
            save(OUT / 'commons-candidates.json', entries)
            print(f"{index + 1}/{len(specs)} candidates={len(selected)}", flush=True)
    sheets(entries, 'commons', ['key', 'name'])


def flickr():
    from research_flickr_food_photos import parse
    specs = natural_specs()
    with (ROOT / 'data/food_catalog/additions-recipe-selection.tsv').open(encoding='utf-8') as f:
        specs += [dict(key=r['id'], name=r['name'], query=r['photoQuery']) for r in csv.DictReader(f, delimiter='\t')]

    extra_path = ROOT / 'data/food_catalog/additions-extra-selection.tsv'
    ids = {str(f['fdcId']): f['id'] for filename in ['usda-sr-legacy.json', 'usda-current.json'] for f in read(ROOT / 'assets/nutrition' / filename)['foods']}
    if extra_path.exists():
        with extra_path.open(encoding='utf-8-sig') as f:
            specs += [dict(key=ids[r['fdcId']], name=r['name'], query=r['photoQuery']) for r in csv.DictReader(f, delimiter='\t')]

    def acquire(spec):
        query_text = re.sub(r'\b(raw|plain|bowl|glass|heads|vegetable|food|block|sliced|cut|kernels|spice)\b', '', spec['query'], flags=re.I)
        query_text = re.sub(r'\s+', ' ', query_text).strip()
        directory = 'flickr-search' if query_text == spec['query'] else 'flickr-search-v2'
        dest = OUT / directory / (spec['key'] + '.json')
        if not dest.exists():
            query = urllib.parse.urlencode(dict(text=query_text, license='4,5,9,10,11,12', media='photos'))
            photos = parse(get('https://www.flickr.com/search/?' + query).decode('utf-8'))
            save(dest, photos)
            time.sleep(3)
        photos = read(dest)
        words = set(query_text.lower().split())
        negatives = re.compile(r'\b(person|woman|holding|portrait|painting|illustration|flower|garden|field|seedling|menu|disease|rot|blight)\b', re.I)
        def rank(r):
            text = r['title'] + ' ' + r['description']
            score = sum(w in text.lower() for w in words) + 2 * sum(w in r['title'].lower() for w in words) - 10 * bool(negatives.search(text))
            if 'raw' in spec['query'] and re.search(r'\b(cooked|roast|roasted|boiled|grilled|fried|salad|soup|pasta|stew|cake|sandwich|dinner|lunch)\b', text, re.I):
                score -= 10
            return score
        selected = []
        for row in sorted(photos, key=rank, reverse=True)[:3]:
            image = OUT / 'flickr-images' / (row['id'] + '.jpg')
            if not image.exists():
                image.parent.mkdir(parents=True, exist_ok=True)
                try:
                    image.write_bytes(get(row['previewUrl']))
                    time.sleep(1)
                except urllib.error.HTTPError as error:
                    if error.code == 404:
                        continue
                    raise
            im = Image.open(image)
            im.load()
            selected.append(dict(**spec, row=row, path=image.relative_to(ROOT).as_posix()))
        return selected

    entries = []
    with concurrent.futures.ThreadPoolExecutor(max_workers=4) as pool:
        for i, selected in enumerate(pool.map(acquire, specs)):
            entries += selected
            save(OUT / 'flickr-candidates.json', entries)
            print(f'{i+1}/{len(specs)} Flickr candidates={len(selected)}', flush=True)
    sheets(entries, 'flickr', ['key', 'name'])


def off():
    products = read(OUT / 'off-discovery-union.json')

    def eligible(p):
        n = p.get('nutriments', {})
        keys = ['energy-kcal_100g', 'proteins_100g', 'carbohydrates_100g', 'fat_100g']
        if p.get('nutrition_data_per') != '100g' or not p.get('image_front_url'):
            return False
        if not (p.get('product_name_vi') or p.get('product_name') or p.get('product_name_en')):
            return False
        if re.search(r'\b(ml|cl|litre|liter|liters|litres)\b|\d\s*l\b', p.get('quantity', ''), re.I):
            return False
        if any(not isinstance(n.get(k), (float, int)) or isinstance(n.get(k), bool) or not 0 <= n[k] <= (950 if k.startswith('energy') else 100) for k in keys):
            return False
        if sum(n[k] for k in keys[1:]) > 101 or n[keys[0]] == 0:
            return False
        expected = n[keys[1]] * 4 + n[keys[2]] * 4 + n[keys[3]] * 9
        if abs(n[keys[0]] - expected) > max(50, expected * .22):
            return False
        if p.get('data_quality_errors_tags'):
            return False
        return True

    specs = [p for p in products if eligible(p)][:600]
    print('OFF candidate products', len(specs), flush=True)

    def acquire(spec):
        code = spec['code']
        cache = OUT / 'off-products' / (code + '.json')
        if not cache.exists() and spec.get('_healthmateOfficialSearch') is True:
            # This record already came from the official public production API
            # in this research run. The older staging-discovered IDs still
            # require the separate production lookup below.
            save(cache, dict(status=1, product={k:v for k,v in spec.items() if k != '_healthmateOfficialSearch'}))
        if not cache.exists():
            try:
                raw = json.loads(get('https://world.openfoodfacts.org/api/v2/product/' + code + '.json'))
                save(cache, raw)
                time.sleep(1.5)
            except urllib.error.HTTPError as error:
                if error.code in [404, 503]:
                    return []
                raise
        payload = read(cache)
        p = payload.get('product', {})
        if payload.get('status') != 1 or not eligible(p):
            return []
        dest = OUT / 'off-images' / (code + '.jpg')
        if not dest.exists():
            dest.parent.mkdir(parents=True, exist_ok=True)
            url = p['image_front_url'].replace('.400.', '.full.')
            try:
                dest.write_bytes(get(url))
                time.sleep(.5)
            except urllib.error.HTTPError as error:
                if error.code in [404, 503]:
                    return []
                raise
        im = Image.open(dest)
        im.load()
        if min(im.size) < 200 or max(im.size) < 480:
            return []
        return [dict(code=code, key='off-' + code, name=p.get('product_name_vi') or p.get('product_name') or p.get('product_name_en'),
                     path=dest.relative_to(ROOT).as_posix())]

    def acquire_available(spec):
        try:
            return acquire(spec)
        except (urllib.error.URLError, TimeoutError, http.client.HTTPException, OSError, ValueError) as error:
            print('Skipped unavailable OFF source ' + spec['code'] + ': ' + type(error).__name__, flush=True)
            return []

    entries = []
    with concurrent.futures.ThreadPoolExecutor(max_workers=4) as pool:
        for index, selected in enumerate(pool.map(acquire_available, specs)):
            entries += selected
            if (index+1) % 10 == 0 or index+1 == len(specs):
                save(OUT / 'off-candidates.json', entries)
                print(f'OFF {index+1}/{len(specs)} photo candidates={len(entries)}', flush=True)
    sheets(entries, 'off', ['name'], count=30)


def sheets(entries, prefix, fields, count=30):
    font = ImageFont.truetype(str(ROOT / 'assets/fonts/public_sans/PublicSans-Regular.ttf'), 13)
    for start in range(0, len(entries), count):
        part = entries[start:start + count]
        canvas = Image.new('RGB', (1500, 270 * ((len(part) + 5) // 6)), '#ededed')
        draw = ImageDraw.Draw(canvas)
        for i, item in enumerate(part):
            image = ImageOps.contain(Image.open(ROOT / item['path']).convert('RGB'), (244, 206))
            x, y = (i % 6) * 250 + 3, (i // 6) * 270
            canvas.paste(image, (x + (244 - image.width) // 2, y))
            label = f"#{start + i} " + str(item.get('row', {}).get('pageid', item.get('code', '')))
            lines = [label] + [str(item.get(k, ''))[:35] for k in fields]
            draw.multiline_text((x, y + 210), '\n'.join(lines), font=font, fill='black')
        canvas.save(OUT / f'{prefix}-{start // count + 1:02}.jpg', quality=92)
    print(f'Contact sheets: {prefix}, {len(entries)} candidates', flush=True)


if __name__ == '__main__':
    parser = argparse.ArgumentParser()
    parser.add_argument('mode', choices=['commons', 'flickr', 'off', 'sheets'])
    args = parser.parse_args()
    if args.mode == 'commons':
        commons()
    elif args.mode == 'flickr':
        flickr()
    elif args.mode == 'off':
        off()
    else:
        sheets(read(OUT / 'commons-candidates.json'), 'commons', ['key', 'name'])

"""Render explicit reviewed selections. Default writes review artifacts only."""
import argparse
import hashlib
import json
import shutil
import sys
from pathlib import Path
from PIL import Image, ImageOps
from research_catalog_addition_photos import ROOT, OUT, read, save, get, sheets


def build(release=False):
    selection_path = ROOT / 'data/food_catalog/additions-photo-selection.json'
    selection = read(selection_path)
    flickr = {(c['key'], c['row']['id']): c for c in read(OUT / 'flickr-candidates.json')}
    foods = {f['id']: f for f in read(ROOT / 'assets/nutrition/catalog-additions-2026-11-19.json')['foods']}
    photos, entries = [], []
    dest_dir = OUT / 'rendered'
    dest_dir.mkdir(exist_ok=True)
    for i, s in enumerate(selection['selections']):
        if s['kind'] == 'flickr':
            row = s.get('source') or flickr[s['key'], s['photoId']]['row']
            source = OUT / 'flickr-originals' / (s['photoId'] + '.jpg')
            if not source.exists():
                source.parent.mkdir(exist_ok=True)
                source.write_bytes(get(row['originalUrl']))
            credit = dict(title=row['title'], author=row['author'], sourceUrl=row['sourceUrl'],
                          originalUrl=row['originalUrl'], license=row['license'], licenseUrl=row['licenseUrl'],
                          sourcePhotoKey='flickr:' + row['id'], sourceKind='flickr')
            s['source'] = row
        else:
            p = read(OUT / 'off-products' / (s['barcode'] + '.json'))['product']
            front_key = p['image_front_url'].split('/')[-1].split('.')[0]
            image_id = p.get('images', {}).get(front_key, {}).get('imgid')
            uploader = p.get('images', {}).get(str(image_id), {}).get('uploader')
            if not uploader:
                raise ValueError('Missing photo author ' + s['key'])
            source = OUT / 'off-images' / (s['barcode'] + '.jpg')
            credit = dict(title=p.get('product_name_vi') or p.get('product_name') or p.get('product_name_en'),
                          author=uploader + ' / Open Food Facts contributors',
                          sourceUrl='https://world.openfoodfacts.org/product/' + s['barcode'],
                          originalUrl=p['image_front_url'].replace('.400.', '.full.'),
                          license='CC BY-SA 3.0', licenseUrl='https://creativecommons.org/licenses/by-sa/3.0/',
                          sourcePhotoKey='off:' + s['barcode'] + ':' + front_key,
                          sourceKind='open_food_facts', barcode=s['barcode'])
            s['source'] = credit
        im = ImageOps.exif_transpose(Image.open(source)).convert('RGB')
        if s.get('rotate'):
            im = im.rotate(s['rotate'], expand=True)
        x0, y0, x1, y1 = s['cropNormalized']
        crop = im.crop((round(x0*im.width), round(y0*im.height), round(x1*im.width), round(y1*im.height)))
        if min(crop.size) < 200 or max(crop.size) < 480:
            raise ValueError('Insufficient reviewed crop resolution ' + s['key'] + ' ' + str(crop.size))
        scale = min(1, 492/max(crop.size))
        resized = crop.resize((round(crop.width*scale), round(crop.height*scale)), Image.Resampling.LANCZOS)
        canvas = Image.new('RGB', (512,512), 'white')
        canvas.paste(resized, ((512-resized.width)//2, (512-resized.height)//2))
        dest = dest_dir / (s['key'] + '.webp')
        canvas.save(dest, 'WEBP', quality=90, method=6)
        photo = dict(foodId=s['key'], foodName=foods[s['key']]['name'], assetPath='assets/food_photos/' + dest.name,
                     **credit, retrievedOn='2026-11-19', changes='Explicitly reviewed crop; contained on a white 512×512 canvas without enlarging source pixels; converted to WebP. Original image license retained.',
                     cropNormalized=s['cropNormalized'], sourceCropPixels=list(crop.size), fit='contain', renderScale=scale,
                     width=512,height=512,sha256=hashlib.sha256(dest.read_bytes()).hexdigest(),visualReview=s['visualReview'],releaseVersion=selection['version'])
        photos.append(photo)
        entries.append(dict(name=s['name'], key=s['key'], path=dest.relative_to(ROOT).as_posix()))
        if (i+1)%25 == 0:
            print('Rendered', i+1, '/', len(selection['selections']), flush=True)
    save(selection_path, selection)
    save(OUT / 'rendered-manifest.json', dict(photos=photos))
    sheets(entries, 'final-review', ['name'], count=30)
    if release:
        if len(photos) != 500:
            raise ValueError('Release requires exactly 500 reviewed additions')
        manifest_path = ROOT / 'assets/food_photos/manifest.json'
        manifest = read(manifest_path)
        historical = [p for p in manifest['photos'] if p.get('releaseVersion') != selection['version']]
        if len(historical) != 379 or set(p['foodId'] for p in historical) & set(p['foodId'] for p in photos):
            raise ValueError('Historical manifest changed or addition ID collision')
        for photo in photos:
            shutil.copyfile(dest_dir / Path(photo['assetPath']).name, ROOT / photo['assetPath'])
        manifest['photos'] = historical + photos
        manifest['version'] = 'food-photos-reviewed-2026-11-19'
        save(manifest_path, manifest)
        print('Released 500 photos; retained all 379 historical photos unchanged.', flush=True)


if __name__ == '__main__':
    build('--release' in sys.argv)

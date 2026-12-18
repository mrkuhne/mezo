#!/usr/bin/env python3
"""icons.py <round> <cap> <key>[@<model>][#<version>] … — writes prompts/<round>.batch.json for the small icon objects.

One style sentence for the whole set (prompts/icons.json `_style`), a key only says what the object is. Text only: no
reference picture, no name, no brand.
"""
import json, os, sys, zlib
ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..')
MODELS = {
    'klein': dict(endpoint='blackforestlabs/flux-3/klein/text-to-image', unit_price_usd=0.009, price_usd=0.009,
                  price_source='model page: $0.009 per image at 1K'),
}
ICONS = json.load(open(os.path.join(ROOT, 'prompts/icons.json')))

def main():
    rnd, cap, jobs = sys.argv[1], float(sys.argv[2]), []
    for spec in sys.argv[3:]:
        spec, _, ver = spec.partition('#'); key, _, model = spec.partition('@'); model = model or 'klein'
        s, m = ICONS[key], MODELS[model]
        name = f'pc-ico-{key}-{rnd}' + (f'-{ver}' if ver else '')
        jobs.append(dict(id=name, kind='image', family='PORCELAN', concepts=['porcelan'], screens=[s['screen']], purpose=f'Icon set: {key}',
                         **m, input=dict(prompt=s['what'] + ' ' + ICONS['_style'], image_size=dict(width=1024, height=1024), num_images=1,
                                         seed=zlib.crc32(name.encode()) % 100000, enable_prompt_expansion=False, output_format='png'),
                         out=f'raw/{rnd}/{name}.png'))
    json.dump(dict(round=rnd, round_cap_usd=cap, jobs=jobs), open(os.path.join(ROOT, f'prompts/{rnd}.batch.json'), 'w'), indent=1, ensure_ascii=False)
    print(len(jobs), 'jobs')

if __name__ == '__main__':
    main()

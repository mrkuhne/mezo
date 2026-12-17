#!/usr/bin/env python3
"""scenes.py <round> <cap> <job> [<job> …] — writes prompts/<round>.batch.json for the character pictures (round 8).

A job is `<scene>-<m|f>[@<model>][#<version>]`, e.g. `vall-m@nano#2`. The person, the gaze and the style are the same
sentences for every picture; a scene only says what happens, what the eyes are on, what is worn and what is in the hands.
No name, no personal data, no brand. References are our own generated pictures only.
"""
import json, os, sys
ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..')
MODELS = {
    'flux': dict(endpoint='blackforestlabs/flux-3.1/edit-image', unit_price_usd=0.03, price_usd=0.03,
                 price_source='model page 2026-12-17: $0.03 per image at 1K, any number of references',
                 input=dict(resolution='1k', enable_prompt_expansion=False, output_format='png')),
    # token priced: about 0.04 an image; 0.065 is booked until the measured units are known (1 unit = 1 USD)
    'nano': dict(endpoint='google/nano-banana-3/edit', unit_price_usd=1, price_usd=0.065,
                 price_source='model page 2026-12-17: tokens, example 0.0413 at 1K',
                 input=dict(resolution='1K', output_format='png', background='transparent')),
}
SCENES = json.load(open(os.path.join(ROOT, 'prompts/scenes.json')))
BASE = dict(m='raw/s6/pc-fig-jelolt-b-m.png', f='raw/s6/pc-fig-jelolt-b-f.png')
WHO = dict(m='man', f='woman')
HAIR = dict(m='sandy golden-brown wavy short hair', f='shoulder-length sandy light-brown hair')

def prompt(scene, sex, s, refs, clear=False):
    if sex == 'p':  # the two of them together: where the profile's sex is not known yet
        return ' '.join(['A soft matte 3D character render of the man from image 1 and the woman from image 2 together: exactly the same two faces, hair, skin '
            'tones, ages and builds, and the same sculpted matte clay-and-porcelain 3D style, grown-up, not cartoons, not a photo. Do not keep the bowls, the poses or the clothes of the references.',
            s['action'], 'Clothes: ' + s['wear'] + '.', 'The faces are alive: ' + s['gaze'] + ' Eyes focused on one spot with bright catchlights, never a blank stare.',
            'Correct human anatomy, every hand complete with five natural fingers.', s['frame'], 'Soft key light from the upper left, no cast shadow. Generous empty margin on every side.',
            ('Fully transparent background' if clear else 'Plain flat very light grey background') + ', only these two people, no furniture, no text, no logo.'])
    t = lambda k: (s.get(f'{k}_{sex}') or s.get(k) or '').replace('{who}', WHO[sex]).replace('{His}', 'His' if sex == 'm' else 'Her') \
        .replace('{his}', 'his' if sex == 'm' else 'her').replace('{he}', 'he' if sex == 'm' else 'she').replace('{HIM}', 'him' if sex == 'm' else 'her')
    person = f'the {WHO[sex]} from image {len(refs)}'
    first = (f'Image 1 shows the pose, the clothes and the framing to keep; replace the person in it with {person}. ' if len(refs) > 1 else '')
    return ' '.join(x for x in [
        f'A soft matte 3D character render of {person}: exactly the same face, {HAIR[sex]}, warm skin tone, age and build, and the same '
        'sculpted matte clay-and-porcelain 3D style, grown-up, not a cartoon, not a photo.',
        first, 'Do not keep the bowl, the pose or the clothes of the reference.' if not s.get('keep') and len(refs) == 1 else '',
        t('action'), 'Clothes: ' + t('wear') + '.' if s.get('wear') or s.get(f'wear_{sex}') else '',
        'The face is alive: ' + t('gaze') + ' Both eyes point at exactly the same spot, irises clearly visible with a bright catchlight, '
        'small natural muscle tension around the eyes and mouth. Never a blank or absent stare.' if not s.get('closed') else 'The face is alive: ' + t('gaze'),
        'Correct human anatomy, natural adult proportions, both hands complete with five natural fingers.',
        t('frame'), 'Soft key light from the upper left, no cast shadow. Generous empty margin on every side, nothing cropped by the picture edge'
        + (' except the body at the bottom.' if not s.get('whole') else '.'),
        ('Fully transparent background' if clear else 'Plain flat very light grey background') + ', one person only, no other furniture, no text, no logo.'] if x)

def main():
    rnd, cap, jobs = sys.argv[1], float(sys.argv[2]), []
    for spec in sys.argv[3:]:
        spec, _, ver = spec.partition('#'); spec, _, model = spec.partition('@'); model = model or 'flux'
        spec, _, sib = spec.partition('<')            # `vall-f<raw/s10/x.png` = keep that picture's pose, swap the person
        scene, sex = spec.rsplit('-', 1); s, m = SCENES[scene], MODELS[model]
        refs = [BASE['m'], BASE['f']] if sex == 'p' else ([sib] if sib else []) + [BASE[sex]]
        name = f'pc-fig-{scene}-{sex}-{rnd}' + (f'-{model}' if model != 'flux' else '') + (f'-{ver}' if ver else '')
        jobs.append(dict(id=name, kind='image', family='PORCELAN', concepts=['porcelan'], screens=[s['screen']], purpose=f'Round 8 scene {scene}',
                         **{k: m[k] for k in ('endpoint', 'unit_price_usd', 'price_usd', 'price_source')},
                         input=dict(prompt=prompt(scene, sex, s, refs, model == 'nano'), aspect_ratio=s.get('ratio', '3:4'), **m['input']),
                         files=dict(image_urls=refs), out=f'raw/{rnd}/{name}.png'))
    json.dump(dict(round=rnd, round_cap_usd=cap, jobs=jobs), open(os.path.join(ROOT, f'prompts/{rnd}.batch.json'), 'w'), indent=1, ensure_ascii=False)
    print(len(jobs), 'jobs')
main()

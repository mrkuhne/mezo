#!/usr/bin/env python3
"""fullscreen.py <round> <cap> <res 1k|2k> <job> [<job> …] — writes prompts/<round>.batch.json for the onboarding's
full-screen „Mit tud Atlas" pictures (mezo-r36n9.421.18; owner 2026-12-19: „Rajzolt, 3 dollár").

Unlike scenes.py these are whole worlds, edge to edge: the same man or woman (our own generated reference) inside a
sculpted porcelain landscape, portrait 9:16. The top tenth and the lower third stay calm and simple: the page lays its
progress bar over the top and its text over the bottom. A job is `<scene>-<m|f>[#<version>]`.
No name, no personal data, no brand, no text in the picture.
"""
import json, os, sys
ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..')
BASE = dict(m='raw/s6/pc-fig-jelolt-b-m.png', f='raw/s6/pc-fig-jelolt-b-f.png')
WHO = dict(m='man', f='woman')
HAIR = dict(m='sandy golden-brown wavy short hair', f='shoulder-length sandy light-brown hair')
PRICE = {'1k': (0.03, 'model page 2026-12-17: $0.03 per image at 1K'),
         '2k': (0.06, 'measured 2026-12-19: 2 billable units of $0.03 per image at 2K (account deduction 0.06 each)')}

SCENES = {
    # after „Rólad": the research fact about sleep and eating
    'hajnal': 'The {who} sits relaxed on the top of a soft rounded hill at sunrise, knees drawn up, a warm mug in both hands, '
              'rested and calm, looking out over a wide valley of gently rolling milky-white and mint-green porcelain hills with a '
              'slow winding pale river; a large soft peach sun just above the far hills, a few round soft clouds.',
    # after „A célod": today's training tuned to sleep and meals
    'osszerak': 'The {who} jogs lightly and happily along a winding pale path across rolling porcelain hills; high in the sky in '
                'front of {him} float three glossy porcelain objects, a crescent moon, a small bowl of colourful salad sculpted in '
                'glaze and a small dumbbell, joined by thin softly glowing teal threads into one gentle constellation.',
    # after „Az adataid": Atlas remembers what you told it
    'emlek': 'The {who} stands on a soft porcelain terrace at dusk, one hand lifted a little, looking up with wonder at a gentle '
             'cloud of floating round porcelain discs like soft glowing bubbles, each holding one tiny sculpted keepsake: a running '
             'shoe, a bowl, a crescent moon, a notebook, a small dumbbell; the disc nearest the hand glows warmly and holds a tiny sculpted running shoe. Every disc holds an object, never a sign, symbol or letter. Soft peach and '
             'lavender evening sky.',
    # Atlas's introduction: build a routine by talking
    'beszel': 'The {who} sits relaxed cross-legged on a big smooth porcelain pebble in a calm mint meadow, gesturing with one open '
              'hand while talking to a softly glowing pearl-white orb that floats at eye level beside {him}; from the orb a gentle '
              'spiral of small porcelain tiles rises and stacks itself into a tidy little tower: calendar tiles, a tiny dumbbell, '
              'a small bowl, a crescent moon, like a plan being built.',
    # Átépítés 28, the Rutin wizard's opening page („Építsük fel együtt", mezo-r36n9.421.44)
    'rutin': 'The {who} kneels happily on a soft porcelain meadow at the foot of rolling hills, setting down the last of a short '
             'row of large round porcelain stepping stones that leads off toward a distant hilltop with a small soft pennant; '
             'on the three nearest stones sit tiny sculpted keepsakes: a small dumbbell, a small bowl of colourful salad and a '
             'crescent moon. Calm fresh morning light.',
    # Átépítés 28, „Már ismerlek egy kicsit": what Atlas worked out from his body data
    'ismer': 'The {who}, small in the frame and seen full length, sits relaxed on a big smooth porcelain pebble in a calm mint '
             'porcelain meadow among gently rolling milky-white porcelain hills, smiling at a softly glowing pearl-white orb that '
             'floats at eye level beside {him}; between them hover three small round porcelain discs, each holding one tiny '
             'sculpted object: a coiled tape measure, a small bathroom scale and a little warm flame. Every disc holds an object, '
             'never a sign, symbol or letter. Soft late-morning light.',
}

def prompt(scene, sex):
    t = SCENES[scene].replace('{who}', WHO[sex]).replace('{him}', 'him' if sex == 'm' else 'her')
    return ' '.join([
        f'A full-bleed soft matte 3D illustration in sculpted matte clay-and-porcelain style. The person is the {WHO[sex]} from '
        f'image 1: exactly the same face, {HAIR[sex]}, warm skin tone, age and build, in a slate-blue long-sleeved top and '
        'off-white trousers; grown-up, not a cartoon, not a photo. Do not keep the bowl, the pose or the plain background of image 1.',
        t,
        'The face is alive and the eyes are focused, with bright catchlights. Correct human anatomy, natural adult proportions, '
        'every visible hand with five natural fingers.',
        'Composition for a phone screen: the scene fills the whole frame edge to edge; the person is small to medium, in the '
        'middle band of the picture; the top tenth is open calm sky, and the lower third is calm, simple, softly lit ground with '
        'no objects, so text can sit on it.',
        'Calm pastel palette of milky white, mint green, soft teal and warm peach, glazed surfaces with a faint satin sheen and '
        'soft subsurface glow, gentle atmospheric depth, soft light from the upper left. No text, no letters, no numbers, no logo, '
        'no frame, no border, one person only.'])

def main():
    rnd, cap, res, jobs = sys.argv[1], float(sys.argv[2]), sys.argv[3], []
    price, source = PRICE[res]
    for spec in sys.argv[4:]:
        spec, _, ver = spec.partition('#')
        scene, sex = spec.rsplit('-', 1)
        name = f'pc-ind-{scene}-{sex}-{rnd}' + (f'-{ver}' if ver else '')
        jobs.append(dict(id=name, kind='image', family='PORCELAN', concepts=['porcelan'], screens=['Indulas'],
                         purpose=f'Onboarding full-screen scene {scene}',
                         endpoint='blackforestlabs/flux-3.1/edit-image', unit_price_usd=0.03 if res == '2k' else price, price_usd=price, price_source=source,
                         input=dict(prompt=prompt(scene, sex), aspect_ratio='9:16', resolution=res,
                                    enable_prompt_expansion=False, output_format='png'),
                         files=dict(image_urls=[BASE[sex]]), out=f'raw/{rnd}/{name}.png'))
    json.dump(dict(round=rnd, round_cap_usd=cap, jobs=jobs), open(os.path.join(ROOT, f'prompts/{rnd}.batch.json'), 'w'),
              indent=1, ensure_ascii=False)
    print(len(jobs), 'jobs')

main()

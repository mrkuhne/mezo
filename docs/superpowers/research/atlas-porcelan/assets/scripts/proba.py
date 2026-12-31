#!/usr/bin/env python3
"""proba.py sheets | scenes <cast> [<scene> …] — batches of the proof round mezo-r36n9.611 (round p1, hard cap 1.50 USD).

Two candidate casts in place of today's man and woman: the same person as a one-material porcelain figure (no skin
or hair colour), and a robot that is Atlas himself. `sheets` writes the identity pictures; `scenes <cast>` writes the
four proof scenes with today's picture as the pose (image 1) and the chosen identity picture (image 2).
No name, no personal data, no brand; only our own generated pictures are uploaded.
"""
import json, os, sys
ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..')
FLUX = dict(endpoint='blackforestlabs/flux-3.1/edit-image', unit_price_usd=0.03, price_usd=0.03,
            price_source='model page 2026-12-17: $0.03 per image at 1K, any number of references')
INPUT = dict(resolution='1k', enable_prompt_expansion=False, output_format='png')
STYLE = ('Soft matte 3D render in the same sculpted clay-and-porcelain style and the same soft key light from the upper left as image 1, '
         'grown-up and calm, not a cartoon, not a toy, not a photo. Plain flat very light grey background, no cast shadow, generous empty '
         'margin on every side, no text, no logo.')
EYES = ('The face is alive: the eyes are finely painted like on a porcelain figurine, with clear slate-grey irises, dark pupils and one bright '
        'catchlight each, both pointing at exactly the same spot; a small warm smile with natural tension around the eyes and mouth. Never a blank or absent stare.')
PORC = ('The person is a figure made of one single material: smooth matte unglazed cream-white bisque porcelain. The skin and the hair are the same '
        'cream-white porcelain, with no skin colour and no hair colour at all; the hair is sculpted in soft waves from that same porcelain.')
WEAR = 'The top is matte slate blue and the trousers are off-white, in every scene.'
RING = ('In the middle of the chest sits one small flat ring emblem, woven from five soft pastel bands: turquoise, honey yellow, blue, coral and lavender.')
CAST = {
 # the porcelain figure, clothes kept in the two colours that tie the pictures together
 'porc-a-m': ('raw/s6/pc-fig-jelolt-b-m.png', f'Keep image 1 exactly: the same man, face shape, hairstyle, build, pose, bowl and framing. Change only the material. {PORC} '
              f'The clothes stay matte slate blue and off-white, the bowl of salad stays in colour. {EYES}'),
 'porc-a-f': ('raw/s6/pc-fig-jelolt-b-f.png', f'Keep image 1 exactly: the same woman, face shape, hairstyle, build, pose, bowl and framing. Change only the material. {PORC} '
              f'The clothes stay matte slate blue and off-white, the bowl of salad stays in colour. {EYES}'),
 # the whole statue, clothes too
 'porc-b-m': ('raw/s6/pc-fig-jelolt-b-m.png', f'Keep image 1 exactly: the same man, face shape, hairstyle, build, pose, bowl and framing. Change only the material. {PORC} '
              f'The clothes are sculpted from the same porcelain: the top in a very pale matte slate-blue tint, the trousers cream-white. The bowl of salad stays in colour. {EYES}'),
 # three robots
 'robot-a': ('raw/s6/pc-fig-jelolt-b-m.png', 'Replace the man in image 1 with a friendly humanoid robot of adult human proportions in the same pose, holding the same bowl of '
             'salad in both hands, the same framing. Its body is a smooth rounded cream-white matte porcelain shell with soft slate-blue joints at the neck, shoulders, elbows and '
             f'wrists and a slate-blue panel across the torso. {RING} The head is a soft rounded porcelain shape with a dark glossy oval face screen showing two warm softly glowing '
             'oval eyes that look down at the bowl with a gentle, curious expression. Two complete hands with five rounded fingers each.'),
 'robot-b': ('raw/s6/pc-fig-jelolt-b-m.png', 'Replace the man in image 1 with a calm, elegant android of adult human proportions in the same pose, holding the same bowl of salad '
             'in both hands, the same framing. It has a sculpted cream-white porcelain face with gentle human features, fine seam lines along the jaw and the temples, and no hair: '
             'a smooth porcelain head with a slate-blue band running over the crown. Its eyes are glass with slate-grey irises and a bright catchlight, looking down at the bowl with '
             f'a small warm smile. The body is a cream-white porcelain shell with slate-blue soft panels at the torso and the joints. {RING} Two complete hands with five fingers each.'),
 'robot-c': ('raw/s6/pc-fig-jelolt-b-m.png', 'Replace the man in image 1 with a small friendly companion robot, compact and softly rounded, standing in the same place and holding '
             'the same bowl of salad in both hands, the same framing from the hips up. A large rounded cream-white matte porcelain head with a wide dark glossy visor showing two '
             f'big warm softly glowing round eyes that look down at the bowl happily; a short rounded cream-white body with slate-blue arms and a slate-blue belt. {RING} '
             'Two complete rounded hands with four soft fingers each.'),
}
# what happens in each proof scene (the pose itself comes from image 1, today's picture)
SCENE = dict(
 reggel=('3:4', 'stretches both arms above the head in the morning, hands meeting above the head, eyes softly closed with a content smile'),
 etel=('3:4', 'stands and holds an off-white bowl of colourful salad in both hands at chest height, looking down at the food with appetite'),
 iras=('1:1', 'sits cross-legged on the floor and writes with a wooden pencil in an open off-white notebook resting on the lap, looking at the tip of the pencil'),
 suly=('3:4', 'does a barbell deadlift with correct form, the steel bar at knee height, back flat, both hands gripping the bar, one slate-grey plate on each end, looking ahead and slightly down'),
)
def job(name, refs, prompt, ratio, purpose):
    return dict(id=f'pc-fig-{name}-p1', kind='image', family='PORCELAN', concepts=['porcelan'], screens=['Proba'], purpose=purpose, **FLUX,
                input=dict(prompt=prompt, aspect_ratio=ratio, **INPUT), files=dict(image_urls=refs), out=f'raw/p1/pc-fig-{name}-p1.webp')
def main():
    if sys.argv[1] == 'sheets':
        tag, jobs = 'p1a', [job(k, [ref], f'{text} {STYLE}', '3:4', f'Proof round: identity picture {k}') for k, (ref, text) in CAST.items()]
    else:
        cast, tag = sys.argv[2], 'p1-' + sys.argv[2] + ('-v2' if any('#' in a for a in sys.argv[3:]) else ''); jobs = []
        ident = f'raw/p1/pc-fig-{cast}-p1.webp'
        who = 'the robot' if cast.startswith('robot') else 'the porcelain figure'
        for spec in sys.argv[3:] or SCENE:
            spec, _, ver = spec.partition('#'); ratio, what = SCENE[spec]
            sex = cast[-1] if cast.startswith('porc') else 'm'
            p = (f'Image 1 shows the pose, the props, the clothes and the framing to keep. Replace the person in it with {who} from image 2: exactly the same '
                 f'character, materials, colours, head and face as in image 2, nothing of the person of image 1 remains. {who.capitalize()} {what}. '
                 + (f'{PORC} {EYES} {WEAR} ' if cast.startswith('porc') and spec != 'reggel' else f'{PORC} {WEAR} ' if cast.startswith('porc') else
                    'It wears no clothes at all, no jumper, no trousers, no socks, no shoes of image 1: its whole body, arms, legs and feet are its own porcelain shell and '
                    'slate-blue joints exactly as in image 2. Its eyes are alive and look at what it is doing; the dark visor shows only the two eyes, no mouth and no reflection. Every hand complete. ')
                 + 'Do not keep the bowl of image 2 unless the scene has one. ' + STYLE.replace('as image 1', 'as image 2'))
            jobs.append(job(f'{spec}-{cast}' + (f'-{ver}' if ver else ''), [f'raw/p1/ref-{spec}-{sex}.webp', ident], p, ratio, f'Proof round: {spec} with {cast}'))
    json.dump(dict(round='p1', round_cap_usd=1.5, jobs=jobs), open(os.path.join(ROOT, f'prompts/{tag}.batch.json'), 'w'), indent=1, ensure_ascii=False)
    print(len(jobs), 'jobs ->', f'prompts/{tag}.batch.json')
main()

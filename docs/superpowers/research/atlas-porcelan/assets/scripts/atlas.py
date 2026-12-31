#!/usr/bin/env python3
"""atlas.py sheet | <scene>[#<version>] … — Atlas the small robot in his own roles (mezo-r36n9.611, round p1, cap 1.50 USD).

The owner chose the small round robot as Atlas himself (2026-12-31): he serves, watches, does it with the user, looks at
the user or reacts to an answer (docs/superpowers/research/atlas-porcelan/08-atlas-robot-jelenetek.md). `sheet` writes
his identity pictures; a scene is drawn from the identity picture alone (image 1), no human pose reference, so no
clothes can come over. No name, no personal data, no brand; only our own generated pictures are uploaded.
"""
import json, os, sys
ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..')
FLUX = dict(endpoint='blackforestlabs/flux-3.1/edit-image', unit_price_usd=0.03, price_usd=0.03,
            price_source='model page 2026-12-17: $0.03 per image at 1K, any number of references')
BIG = dict(endpoint='blackforestlabs/flux-3.1/edit-image', unit_price_usd=0.03, price_usd=0.06,
           price_source='measured 2026-12-19: 2 billable units of $0.03 per image at 2K (account deduction 0.06 each)')
IDENT = 'raw/p1/pc-fig-atlas-lap-p1.webp'  # stored as WebP after the run; a new run writes PNG
ATLAS = ('a small friendly companion robot, compact and softly rounded: a large rounded cream-white matte porcelain head with a wide dark glossy visor '
         'that shows only his two warm softly glowing eyes, no mouth, no nose and no reflection in the visor; a short rounded cream-white matte porcelain body '
         'with one slate-blue band round the waist; slate-blue arms with rounded hands of four soft fingers; short cream-white legs with slate-blue knee joints '
         'and rounded cream-white feet; in the middle of his chest one small flat ring emblem woven from five soft pastel bands, turquoise, honey yellow, blue, '
         'coral and lavender. He wears no clothes.')
STYLE = ('Soft matte 3D render in sculpted clay-and-porcelain style, calm and grown-up, not a cartoon, not a toy advert, not a photo. Soft key light from the '
         'upper left, no cast shadow on the ground. Plain flat very light grey background, generous empty margin on every side, nothing cropped by the picture '
         'edge{cut}. One robot only, no person, no furniture that the scene does not name, no text, no logo.')
YOU = 'His two round glowing eyes look straight at the viewer'
SCENES = dict(
 # K — he serves
 etel=('3:4', False, f'He stands and holds out an off-white bowl of colourful salad towards the viewer with both hands, arms a little extended, offering it. {YOU}, '
       'warm and inviting, the lower edge of each eye curved up a little like a smile.', 'Seen from the hips up, body turned three-quarters towards the left of the picture.'),
 este=('3:4', False, f'He holds out a steaming off-white ceramic mug of tea towards the viewer with both hands. {YOU}, calm and gentle, a little sleepy.',
       'Seen from the hips up, body turned three-quarters towards the left of the picture.'),
 # F — he watches, measures, notes
 iras=('1:1', True, 'He sits cross-legged on the floor with an open off-white notebook on his lap and a wooden pencil ready in one hand, the other hand on the page; '
       f'his head is lifted from the notebook. {YOU}, attentive and curious, head tilted a little, waiting to hear what the viewer says.',
       'The whole body is inside the picture, turned slightly to the left.'),
 # V — he does it with you
 reggel=('3:4', False, 'He stretches both arms high above his head in the morning, hands meeting above the head, body long. His eyes are closed in content: '
         'each eye is one soft glowing arc curved downwards like a closed smiling eye.', 'Seen from the upper thighs up, facing the viewer, turned a little to the left.'),
 lab=('3:4', True, 'He does a barbell back squat at the bottom of the movement: knees bent deeply, hips low, back upright, a steel barbell resting across the back of '
      'his shoulders, both hands gripping the bar beside the shoulders, one large slate-grey plate on each end of the bar. His two round glowing eyes look straight '
      'ahead, focused and determined.', 'The whole body and the whole barbell are inside the picture, body turned three-quarters towards the left of the picture.'),
 # R — he looks at you
 beszelget=('3:4', False, 'He leans a little forward towards the viewer and raises one hand, cupped, beside the side of his head as if listening carefully; the other arm '
            f'relaxed at his side. {YOU}, wide and attentive.', 'Seen from the upper thighs up, body turned slightly towards the left of the picture: both legs begin below the waist and are cut off by the lower edge of the picture, the body never ends in the air.'),
 # E — he feels with you
 kihagy=('3:4', True, 'He brings comfort: a folded soft slate-blue blanket hangs over one forearm and with the other hand he holds out a steaming off-white mug towards '
         f'the viewer, his head tilted to one side. {YOU}, large and caring, the outer corners of the eyes drooping a little in concern.',
         'The whole body is inside the picture, turned three-quarters towards the left of the picture.'),
)
HAJNAL = ('A full-bleed soft matte 3D illustration in sculpted matte clay-and-porcelain style. The only character is the robot from image 1, exactly the same character: '
          f'{ATLAS} Do not keep the pose or the plain background of image 1. He sits relaxed on the top of a soft rounded hill at sunrise, a warm steaming mug in both '
          'hands, and has turned his head towards the viewer as if he had been waiting for them; his two round glowing eyes look at the viewer, glad. Behind him a wide '
          'valley of gently rolling milky-white and mint-green porcelain hills with a slow winding pale river; a large soft peach sun just above the far hills, a few '
          'round soft clouds. Composition for a phone screen: the scene fills the whole frame edge to edge; the robot is small to medium, in the middle band of the '
          'picture; the top tenth is open calm sky, and the lower third is calm, simple, softly lit ground with no objects, so text can sit on it. Calm pastel palette '
          'of milky white, mint green, soft teal and warm peach, glazed surfaces with a faint satin sheen and soft subsurface glow, gentle atmospheric depth, soft '
          'light from the upper left. No text, no letters, no numbers, no logo other than the ring on his chest, no frame, no border, one robot only, no person.')
def job(name, refs, prompt, ratio, purpose, big=False):
    return dict(id=f'pc-fig-{name}-p1', kind='image', family='PORCELAN', concepts=['porcelan'], screens=['Proba'], purpose=purpose, **(BIG if big else FLUX),
                input=dict(prompt=prompt, aspect_ratio=ratio, resolution='2k' if big else '1k', enable_prompt_expansion=False, output_format='png'),
                files=dict(image_urls=refs), out=f'raw/p1/pc-fig-{name}-p1.png')
def main():
    if sys.argv[1] == 'sheet':
        refs = ['raw/p1/pc-fig-suly-robot-c-p1.webp', 'raw/p1/pc-fig-robot-c-p1.webp']
        base = (f'The robot of images 1 and 2, exactly the same character, as his identity picture: {ATLAS} Do not keep the barbell, the bowl or the poses of the '
                'references. He stands upright, relaxed, both arms loosely at his sides, both hands empty and open. ')
        jobs = [job('atlas-lap', refs, base + f'{YOU}, friendly. The whole body from head to feet is inside the picture, facing the viewer straight on. '
                    + STYLE.format(cut=''), '3:4', 'Atlas identity picture, front'),
                job('atlas-lap-b', refs, base + f'{YOU}, friendly. The whole body from head to feet is inside the picture, body turned three-quarters towards the '
                    'left of the picture. ' + STYLE.format(cut=''), '3:4', 'Atlas identity picture, three-quarter')]
        tag = 'p1-atlas-lap'
    else:
        jobs, tag = [], 'p1-atlas-' + '-'.join(a.replace('#', 'v') for a in sys.argv[1:])[:60]
        for spec in sys.argv[1:]:
            spec, _, ver = spec.partition('#'); name = f'{spec}-atlas' + (f'-{ver}' if ver else '')
            if spec == 'hajnal': jobs.append(job(name, [IDENT], HAJNAL, '9:16', 'Atlas full-screen scene hajnal', big=True)); continue
            ratio, whole, what, frame = SCENES[spec]
            p = (f'The robot from image 1, exactly the same character, head, visor, eyes, body, colours and chest emblem: {ATLAS} Do not keep the standing pose of '
                 f'image 1. {what} {frame} ' + STYLE.format(cut='' if whole else ' except the body at the bottom'))
            jobs.append(job(name, [IDENT], p, ratio, f'Atlas in his own role: {spec}'))
    json.dump(dict(round='p1', round_cap_usd=1.5, jobs=jobs), open(os.path.join(ROOT, f'prompts/{tag}.batch.json'), 'w'), indent=1, ensure_ascii=False)
    print(len(jobs), 'jobs ->', f'prompts/{tag}.batch.json')
main()

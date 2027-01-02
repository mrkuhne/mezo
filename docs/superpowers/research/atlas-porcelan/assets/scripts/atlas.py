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
# Second proof (owner 2027-01-02, research 09): the face is the risk. a = as approved; b = larger eyes set wide apart with a light point; c = b and a small mouth line.
FACES = dict(a='his two warm softly glowing eyes, no mouth, no nose',
             b='his two large warm softly glowing oval eyes, set wide apart, each with one small bright white highlight dot in its upper part so the direction '
               'of his gaze is clear, no mouth, no nose',
             c='his two large warm softly glowing oval eyes, set wide apart, each with one small bright white highlight dot in its upper part so the direction '
               'of his gaze is clear, and below the eyes one small short softly glowing upward-curved line as a gentle smiling mouth, no nose')
ATLAS = ('a small friendly companion robot, compact and softly rounded: a large rounded cream-white matte porcelain head with a wide dark glossy visor '
         'that shows only {face} and no reflection in the visor; a short rounded cream-white matte porcelain body '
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
 # S — the helper role of the second proof: he never trains, eats, sleeps or tires; he prepares, hands over, holds, times, celebrates
 **{'lab-s': ('3:4', True, 'He prepares the leg day for the viewer: he rolls one large slate-grey weight plate upright along the floor like a wheel, both hands on its rim; '
      'the plate reaches up to his chest. Behind him a short steel barbell rests on a low steel squat stand. His head is turned to the viewer. '
      f'{YOU}, ready and encouraging.', 'The whole body, the plate and the stand are inside the picture, body turned three-quarters towards the left of the picture; '
      'the robot is the largest thing in the picture.'),
 'lab-t': ('3:4', True, 'He stands upright beside one large slate-grey weight plate that stands on its edge on the floor and reaches up to his chest; one hand rests on top '
      f'of the plate, the other hand is held out, palm up, inviting the viewer to begin. {YOU}, ready and encouraging.',
      'The whole body and the plate are inside the picture, body turned three-quarters towards the left of the picture.'),
 'futas-s': ('3:4', True, 'He waits at the start of a run for the viewer: in one raised hand he holds up a round silver stopwatch, thumb on its button; with the other hand '
      f'he holds out a slate-blue sports water bottle towards the viewer; a pair of light grey running shoes stands on the floor beside his feet. {YOU}, eager and glad.',
      'The whole body and the shoes are inside the picture, body turned three-quarters towards the left of the picture.'),
 'reggel-s': ('3:4', False, 'He greets the viewer in the morning: one hand raised beside his head in a small calm wave, in the other hand a clear glass of water with a '
      f'slice of lemon, held out a little towards the viewer. {YOU}, bright and glad, the lower edge of each eye curved up a little like a smile.',
      'Seen from the upper thighs up, facing the viewer, turned a little to the left: both legs begin below the waist and are cut off by the lower edge of the picture.'),
 'piheno-s': ('1:1', True, 'He prepares a place to rest for the viewer: he kneels on the floor beside one big plump off-white floor cushion and pats it with one hand, '
      f'inviting the viewer to sit down; a folded soft slate-blue blanket lies over his other forearm. {YOU}, calm and gentle, head tilted a little.',
      'The whole body and the cushion are inside the picture, body turned slightly towards the left of the picture.')},
 # R — he looks at you
 beszelget=('3:4', False, 'He leans a little forward towards the viewer and raises one hand, cupped, beside the side of his head as if listening carefully; the other arm '
            f'relaxed at his side. {YOU}, wide and attentive.', 'Seen from the upper thighs up, body turned slightly towards the left of the picture: both legs begin below the waist and are cut off by the lower edge of the picture, the body never ends in the air.'),
 # E — he feels with you
 kihagy=('3:4', True, 'He brings comfort: a folded soft slate-blue blanket hangs over one forearm and with the other hand he holds out a steaming off-white mug towards '
         f'the viewer, his head tilted to one side. {YOU}, large and caring, the outer corners of the eyes drooping a little in concern.',
         'The whole body is inside the picture, turned three-quarters towards the left of the picture.'),
)
HAJNAL = ('A full-bleed soft matte 3D illustration in sculpted matte clay-and-porcelain style. The only character is the robot from image 1, exactly the same character: '
          f'{ATLAS.format(face=FACES["a"])} Do not keep the pose or the plain background of image 1. He sits relaxed on the top of a soft rounded hill at sunrise, a warm steaming mug in both '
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
        base = (f'The robot of images 1 and 2, exactly the same character, as his identity picture: {ATLAS.format(face=FACES["a"])} Do not keep the barbell, the bowl or the poses of the '
                'references. He stands upright, relaxed, both arms loosely at his sides, both hands empty and open. ')
        jobs = [job('atlas-lap', refs, base + f'{YOU}, friendly. The whole body from head to feet is inside the picture, facing the viewer straight on. '
                    + STYLE.format(cut=''), '3:4', 'Atlas identity picture, front'),
                job('atlas-lap-b', refs, base + f'{YOU}, friendly. The whole body from head to feet is inside the picture, body turned three-quarters towards the '
                    'left of the picture. ' + STYLE.format(cut=''), '3:4', 'Atlas identity picture, three-quarter')]
        tag = 'p1-atlas-lap'
    elif sys.argv[1] == 'faces':
        jobs, tag = [], 'p1-atlas-arc'
        for f in sys.argv[2:] or ['b', 'c']:
            jobs.append(job(f'atlas-arc-{f}', [IDENT], 'The robot from image 1, exactly the same character in exactly the same standing pose, the same body, colours and '
                            f'chest emblem: {ATLAS.format(face=FACES[f])} Change only what the visor shows, as described. {YOU}, friendly. The whole body from head to '
                            'feet is inside the picture, facing the viewer straight on. ' + STYLE.format(cut=''), '3:4', f'Atlas face variant {f}'))
    elif sys.argv[1] == 'motion':  # two extra stills of a finished scene, for the app's own motion: a blink and a glowing chest ring
        scene = sys.argv[2]; ref = f'raw/p1/pc-fig-{scene}-atlas-p1.webp'; ratio = SCENES[scene][0]; tag = f'p1-atlas-mozgas-{scene}'
        same = ('Image 1 again, unchanged: exactly the same picture, the same robot in the same pose, the same framing, objects, colours, light and plain background, '
                'every detail in exactly the same place and size. The only change: ')
        keep = ' Nothing else changes. One robot only, no person, no text, no logo other than the ring on his chest.'
        jobs = [job(f'{scene}-atlas-pislog', [ref], same + 'both of his eyes are closed in a calm blink: in the dark visor, in place of each glowing oval eye there is one short '
                    'thin softly glowing warm horizontal line, very slightly arched, like a gently closed eyelid. No open eyes, no mouth.' + keep, ratio, f'Atlas motion still: {scene}, eyes closed'),
                job(f'{scene}-atlas-ragyog', [ref], same + 'the small ring emblem in the middle of his chest is lit from within and glows softly: its five pastel bands are '
                    'brighter and luminous, and a soft warm halo of light spreads a little around the ring onto his chest. His eyes stay open exactly as in image 1.' + keep, ratio, f'Atlas motion still: {scene}, chest ring glowing')]
    else:
        jobs, tag = [], 'p1-atlas-' + '-'.join(a.replace('#', 'v').replace('@', '') for a in sys.argv[1:])[:60]
        for spec in sys.argv[1:]:
            spec, _, ver = spec.partition('#'); spec, _, face = spec.partition('@'); face = face or 'a'
            name = f'{spec}-atlas' + (f'-{face}' if face != 'a' else '') + (f'-{ver}' if ver else '')
            ident = IDENT if face == 'a' else next(x for x in (f'raw/p1/pc-fig-atlas-arc-{face}-p1.webp', f'raw/p1/pc-fig-atlas-arc-{face}-p1.png') if os.path.exists(os.path.join(ROOT, x)))
            if spec == 'hajnal': jobs.append(job(name, [IDENT], HAJNAL, '9:16', 'Atlas full-screen scene hajnal', big=True)); continue
            ratio, whole, what, frame = SCENES[spec]
            p = (f'The robot from image 1, exactly the same character, head, visor, eyes, body, colours and chest emblem: {ATLAS.format(face=FACES[face])} Do not keep the standing pose of '
                 f'image 1. {what} {frame} ' + STYLE.format(cut='' if whole else ' except the body at the bottom'))
            if spec == 'kihagy' and face == 'c':  # a caring scene must not smile
                p = p.replace('softly glowing upward-curved line as a gentle smiling mouth', 'softly glowing nearly straight line as a small gentle closed mouth, caring, not smiling')
            jobs.append(job(name, [ident], p, ratio, f'Atlas in his own role: {spec}, face {face}'))
    json.dump(dict(round='p1', round_cap_usd=1.5, jobs=jobs), open(os.path.join(ROOT, f'prompts/{tag}.batch.json'), 'w'), indent=1, ensure_ascii=False)
    print(len(jobs), 'jobs ->', f'prompts/{tag}.batch.json')
if __name__ == '__main__':
    main()

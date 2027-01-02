#!/usr/bin/env python3
"""atlas-set.py scenes <tag> <key>[#<version>] … | motion <tag> <pislog|ragyog> <key> … | keys [<group>]
The whole Atlas picture set (mezo-r36n9.611, round a1, cap 9.00 USD; owner 2027-01-02: „Mehet, 9 dollár — Pislogás
mindenhol, ragyogás ahol Atlas hozzád szól; főág és telefon is”).

The rule (docs/superpowers/research/atlas-porcelan/08-atlas-robot-jelenetek.md): Atlas never trains, eats, sleeps or
tires. He prepares, hands over, holds, measures, counts, celebrates and is there. The equipment shows the day. One prop
per scene, in his hand or right beside him. Face: two round warm eyes, no mouth. At the check-in he reacts to the answer,
he does not act out the state. Every scene is drawn from the identity picture alone (image 1). No name, no personal
data, no brand; only our own generated pictures are uploaded.

`manifest/atlas-set.json` names the accepted raw picture of each key; `motion` draws its two extra stills from that.
"""
import json, os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from atlas import ATLAS, FACES, STYLE, FLUX, BIG, IDENT, ROOT

ROUND, CAP = 'a1', 9.0
IDENT_W = 'raw/a1/pc-fig-atlas-lap-w-a1.webp'   # his chubby whole-body identity picture, drawn once from the set's own `suly`
BODY = ATLAS.format(face=FACES['a']) + (' The visor is plain black from edge to edge apart from the two eyes: it mirrors nothing, no coloured reflection of any object in it.'
                                       ' His proportions are exactly those of image 1: a big round head, a short, wide, chubby body and very short legs; '
                                       'he is small, about the height of a young child, never tall, never slim.')
YOU = 'His two round glowing eyes look straight at the viewer'
GLAD = f'{YOU}, bright and glad, the lower edge of each eye curved up a little like a smile.'
CALM = f'{YOU}, calm and attentive.'
CARE = f'{YOU}, large, soft and caring, his head tilted a little to one side.'
ARC = 'His eyes are closed in joy: each eye is one soft glowing arc curved upwards like a happy smiling eye.'
W = 'The whole body from head to feet is inside the picture, body turned three-quarters towards the left of the picture.'
H = ('Seen from the upper thighs up, body turned three-quarters towards the left of the picture: both legs begin below the waist and are cut off by the '
     'lower edge of the picture, the body never ends in the air.')
def on(x): return f'His two round glowing eyes look at {x}, calm and careful.'

# key: (ratio, whole body?, what he does, framing)
S = {
 # 1 — main pages
 'este': ('3:4', False, f'He holds out a steaming off-white ceramic mug of tea towards the viewer with both hands. {YOU}, calm and gentle.', H),
 'test': ('3:4', True, 'He stands upright with a soft yellow measuring tape hanging round his neck like a scarf; with one hand he holds an off-white clipboard '
          f'against his body, in the other hand a wooden pencil. {CALM}', W),
 'lab': ('3:4', True, 'He stands upright beside one large slate-grey weight plate that stands on its edge on the floor and reaches up to his chest; one hand rests on top '
         f'of the plate, the other hand is held out, palm up, inviting the viewer to begin. {YOU}, ready and encouraging.',
         'The whole body and the plate are inside the picture, body turned three-quarters towards the left of the picture.'),
 'futas': ('3:4', True, 'He waits at the start of a run for the viewer: in one raised hand he holds up a round silver stopwatch, thumb on its button; with the other hand '
           f'he holds out a slate-blue sports water bottle towards the viewer; a pair of light grey running shoes stands on the floor right beside his feet. {GLAD}',
           'The whole body and the shoes are inside the picture, body turned three-quarters towards the left of the picture.'),
 'kihagy': ('3:4', True, 'He brings comfort: a folded soft slate-blue blanket hangs over one forearm and with the other hand he holds out a steaming off-white mug towards '
            f'the viewer. {CARE}', W),
 # 2 — training days: the equipment shows the day
 'vall': ('3:4', False, f'He holds out one slate-grey dumbbell towards the viewer with both hands, offering it. {GLAD}', H),
 'hat': ('3:4', True, 'He holds up with both hands a short steel cable-machine handle bar with black rubber grips, a short loose piece of steel cable with a '
         f'snap hook hanging from its middle, and offers it to the viewer. {GLAD}', W),
 'mell': ('1:1', True, 'He stands behind the head end of a flat slate-grey padded training bench that points towards the viewer, and holds both hands out '
          f'over it, open, palms up, ready to spot the viewer. {YOU}, steady and reassuring.',
          'The whole body and the whole bench are inside the picture; the bench is short and seen from its end, the robot is the largest thing in the picture.'),
 'far': ('3:4', True, f'He holds out a flat honey-yellow resistance band loop, stretched a little between his two hands, offering it to the viewer. {GLAD}', W),
 'kar': ('3:4', False, f'He holds a short steel curl bar with a wavy middle across his two upturned palms and offers it to the viewer. {GLAD}', H),
 'torzs': ('3:4', True, f'He holds out a slate-grey medicine ball towards the viewer with both hands. {GLAD}', W),
 'ugras': ('3:4', True, 'He stands beside a light wooden jump box that reaches up to his chest, one hand resting on top of it; in the other raised hand he '
           f'holds a round silver stopwatch. {YOU}, ready and encouraging.', W + ' The box touches his side.'),
 'suly': ('3:4', True, 'He stands ready to count: an open off-white training notebook in one hand and a wooden pencil in the other; one slate-grey dumbbell '
          f'stands on the floor right beside his feet, touching his foot. {YOU}, ready and encouraging.', W),
 'terem': ('3:4', True, 'He holds up two slate-grey dumbbells of different sizes, a small one in one hand and a larger one in the other, as if asking the '
           f'viewer which one they want. {YOU}, friendly and asking, head tilted a little.', W),
 'szunet': ('3:4', True, 'He sits on a low slate-grey padded bench, feet dangling, and holds a round silver stopwatch in both hands in his lap. '
            + on('the stopwatch'), 'The whole body and the short bench are inside the picture, body turned three-quarters towards the left of the picture.'),
 'kesz': ('3:4', False, 'He holds out a folded white towel with one hand and a slate-blue sports water bottle with the other towards the viewer. ' + GLAD, H),
 'rekord': ('3:4', False, f'He holds a round gold medal up high in one raised hand by its short coral ribbon, showing it to the viewer and offering it to them; '
            f'the ribbon hangs from his hand, he does not wear it, nothing is round his neck. {YOU}, bright and sparkling, the lower edge of each eye curved up a little like a smile.', H),
 # 3 — sports
 'roplabda': ('3:4', True, f'He holds a white volleyball with both hands in front of his chest, about to toss it gently to the viewer. {GLAD}', W),
 'joga': ('1:1', True, 'He kneels on the floor and unrolls a turquoise yoga mat towards the viewer with both hands, the mat still half rolled. '
          f'His head is lifted to the viewer. {YOU}, calm and gentle.', 'The whole body and the short mat are inside the picture, body turned slightly towards the left of the picture.'),
 'tura': ('3:4', True, 'He is on a hike with the viewer: a small slate-blue backpack on his back, one foot up on a rounded grey rock, he has turned back '
          f'to the viewer and waves them on with one hand. {GLAD}', W + ' The rock is under his foot.'),
 'bicikli': ('3:4', False, f'He holds out a small slate-blue bicycle helmet with air vents towards the viewer with both hands; the helmet is clearly smaller than his head. {GLAD}', H),
 'uszas': ('3:4', False, 'He holds out a thick folded white towel on both forearms towards the viewer; a pair of slate-blue swimming goggles lies on top '
           f'of the towel. {GLAD}', H),
 'foci': ('3:4', True, f'He rolls a classic black-and-white football gently towards the viewer with the side of one foot, arms a little out for balance. {GLAD}',
          W + ' The ball touches his foot on the floor.'),
 'kosar': ('3:4', True, f'He holds an orange basketball with both hands at his chest, about to pass it to the viewer. {GLAD}', W),
 'tenisz': ('3:4', True, f'He holds out a yellow tennis ball on one open palm towards the viewer; a tennis racket is tucked under his other arm. {GLAD}', W),
 'trx': ('3:4', True, 'He holds out two black suspension-trainer handles towards the viewer, one in each hand; their flat yellow straps hang down from his '
         f'hands in short loose loops that end above the floor. {GLAD}', W),
 'cross': ('3:4', True, 'He sets one slate-grey kettlebell down on the floor in front of his feet with both hands on its handle, bending forward a little, '
           f'head lifted to the viewer. {YOU}, ready and encouraging.', W),
 'sport': ('3:4', True, f'He holds out a pair of light grey trainers, one shoe in each hand, towards the viewer. {GLAD}', W),
 # 4 — body data and scores: he looks at the object, never reacts to the number
 'merleg': ('3:4', True, 'He crouches beside a flat white bathroom scale with a blank dark display and notes something in a small off-white notebook with a '
            'wooden pencil. ' + on('the scale'), W + ' The scale lies on the floor touching his foot.'),
 'meres': ('3:4', False, f'He holds a soft yellow measuring tape stretched between his two hands in front of his body. {CALM}', H),
 'alvas': ('1:1', True, 'He keeps watch at night: he sits on the floor and holds a small dome-shaped night lamp with a warm dim glow in both hands in his lap. '
           f'{YOU}, open, soft and gentle, awake and watchful.', 'The whole body and the small lamp are inside the picture, body turned slightly towards the left of the picture.'),
 'ebredes': ('3:4', True, f'He holds up a small round off-white alarm clock with two little bells on top in both hands, showing it to the viewer; its face is '
             f'blank, with two plain hands and no numbers. {GLAD}', W),
 'regen': ('3:4', True, f'He holds out one thick turquoise foam roller, a plain smooth cylinder as long as his forearm, towards the viewer with both hands. {YOU}, calm and gentle.', W),
 'terheles': ('3:4', True, 'He holds out a slate-blue sports water bottle towards the viewer with one hand; the other forearm is raised to show a small '
              f'sports watch on his wrist, its little dark screen blank. {CARE}', W),
 'eletmod': ('3:4', True, 'He walks along in a relaxed stride beside the viewer, a small slate-blue shoulder bag across his body, his head turned to the '
             f'viewer. {GLAD}', W),
 'cel': ('3:4', True, 'He stands on top of a rounded grey rock and holds a thin pole with a small coral pennant planted on the rock beside him; with the '
         f'other hand he beckons the viewer to come up. {GLAD}', 'The whole body, the rock and the pennant are inside the picture, body turned three-quarters towards the left of the picture.'),
 # 5 — food: he serves, he never eats
 'etkezik': ('3:4', False, f'He lays the table for the viewer: he holds out an empty off-white plate with one hand and a steel fork with the other. {GLAD}', H),
 'fozes': ('3:4', False, 'He wears a small plain off-white apron tied round his body and stirs colourful vegetables in a steel frying pan with a wooden spoon; he '
           'holds the pan by its handle, every vegetable lies in the pan, nothing is in the air. ' + on('the pan'), H),
 'bevasarlas': ('3:4', False, f'He carries a full brown paper grocery bag in both arms, green leaves and a baguette sticking out of the top. {GLAD}', H),
 'kamra': ('3:4', False, 'He holds a glass preserving jar of pale beans up in front of his visor and inspects it; in the other hand an off-white clipboard. '
           + on('the jar'), H),
 'recept': ('3:4', False, 'He holds an open cookbook towards the viewer with one hand and points to a place on the page with one finger of the other; the '
            f'pages show only a small picture of a dish and soft blank grey lines, no readable text. {YOU}, friendly and helpful.', H),
 'foto': ('3:4', False, 'He holds a small plate of colourful food in one hand and points a small off-white compact camera at it with the other. '
          + on('the plate'), H),
 'alma': ('3:4', False, f'He holds out a red-and-green apple on one open palm towards the viewer. {GLAD}', H),
 'seta': ('3:4', True, f'He strolls calmly beside the viewer with his hands clasped behind his back, his head turned to the viewer. {YOU}, calm and content.', W),
 'viz': ('3:4', False, 'He pours water from a clear glass jug into a clear glass that he holds in the other hand. ' + on('the glass'), H),
 'kave': ('3:4', False, f'He carries a small round wooden tray with one small off-white cup of coffee on a saucer, a thin curl of steam above it, and offers '
          f'it to the viewer. {GLAD}', H),
 'kiegeszito': ('3:4', False, f'He holds out two small capsules on one open palm and a clear glass of water in the other hand towards the viewer. {CALM}', H),
 # 6 — the experts' pages
 'kiserlet': ('3:4', False, 'He holds a round glass flask with a little turquoise liquid up in front of his visor and studies it; in the other hand a small '
              'off-white notebook. ' + on('the flask'), H),
 'joslat': ('3:4', False, 'He holds a softly glowing pearl-white glass orb in both hands in front of his chest and looks into it. ' + on('the orb'), H),
 'velemeny': ('3:4', False, f'He listens and thinks: his head tilted to one side, one hand raised to the lower edge of his head like a hand on the chin, the '
              f'other arm across his body. {YOU}, thoughtful and attentive.', H),
 # 7 — planning, talk, celebration, system
 'tervez': ('3:4', False, 'He holds a slate-grey tablet with a blank softly lit screen in one hand and a stylus in the other, his head lifted from the '
            f'tablet to the viewer. {CALM}', H),
 'naptar': ('3:4', False, 'He holds a large off-white calendar sheet in front of his body with both hands and peeks over its top edge; the sheet shows a '
            f'plain grid of empty squares with a few small pastel dots, no numbers and no letters. {YOU}, playful and glad.', H),
 'szokas': ('3:4', False, 'He waters a small green plant in an off-white pot that he holds in one hand, with a small slate-blue watering can in the other. '
            + on('the plant'), H),
 'profil': ('3:4', False, 'He introduces himself: he stands upright with one open hand laid on his chest just beside the ring emblem, which stays fully '
            f'visible, and bows his head a little, politely. {GLAD}', H),
 'osszekotes': ('3:4', False, 'He holds out a smartwatch with a slate-blue strap on one open palm towards the viewer and touches its blank softly lit '
                f'screen with one finger of the other hand. {YOU}, friendly and helpful.', H),
 'nincsnet': ('3:4', False, 'He holds a small silver rod antenna high above his head with one raised hand, searching for a signal; the other hand is '
              'open at his side, puzzled. His two round glowing eyes look up at the antenna, a little puzzled.', H),
 'siker': ('3:4', False, f'He celebrates the viewer: both arms raised high above his head, hands open. {ARC}', H),
 'udvozles': ('3:4', False, f'He welcomes the viewer: one hand raised beside his head in a warm wave, the other hand open at his side, palm forward; the '
              f'ring emblem on his chest is clearly visible. {GLAD}', H),
 # 8 — daily check-in: he reacts to the answer (1 = lower third, 2 = middle, 3 = upper third)
 'ci-energy-1': ('3:4', False, f'He answers a tired viewer with care: he holds a soft folded slate-blue blanket against his chest with both arms. {CARE}', H),
 'ci-energy-2': ('3:4', False, f'He stands calmly, both hands folded together in front of his body. {CALM}', H),
 'ci-energy-3': ('3:4', False, f'He cheers with the viewer: both fists raised beside his head, leaning a little forward, eager. {GLAD}', H),
 'ci-mood-1': ('3:4', False, f'He answers a low mood with care: his head lowered a little, one hand held out to the viewer, palm up, offering it. {CARE}', H),
 'ci-mood-2': ('3:4', False, f'He stands calmly, one hand raised a little in a small hello. {CALM}', H),
 'ci-mood-3': ('3:4', False, f'He claps his hands together in front of his chest, glad with the viewer. {ARC}', H),
 'ci-stress-1': ('3:4', False, f'All is calm: he stands relaxed, both arms a little away from his body, hands open, palms forward. {ARC}', H),
 'ci-stress-2': ('3:4', False, f'He listens: his head tilted to one side, both hands held loosely together in front of his body. {CALM}', H),
 'ci-stress-3': ('3:4', False, f'He calms the viewer: both hands raised a little in front of him, palms down, a slow soothing gesture that says slow down. {CARE}', H),
 'ci-body-1': ('3:4', True, f'He pushes a small round off-white stool towards the viewer with both hands, inviting them to sit down. {CARE}',
               W + ' The stool stands on the floor touching his hands.'),
 'ci-body-2': ('3:4', False, f'He holds one hand out flat, palm down, and tilts it a little from side to side: so-so; the other hand rests on his side. {CALM}', H),
 'ci-body-3': ('3:4', False, f'He holds one closed fist out towards the viewer for a friendly fist bump. {GLAD}', H),
 'ci-mental-1': ('3:4', False, f'He helps a foggy head: he holds up a small softly glowing paper lantern in one hand towards the viewer. {CARE}', H),
 'ci-mental-3': ('3:4', False, f'He holds up a small softly glowing light bulb in one raised hand, delighted. {GLAD}', H),
 'ci-motivation-1': ('1:1', True, f'He waits patiently with the viewer: he sits on the floor with his legs out and pats the floor beside him with one hand, '
                     f'inviting the viewer to sit down for a moment. {CARE}', 'The whole body is inside the picture, turned slightly towards the left of the picture.'),
 'ci-motivation-3': ('3:4', False, f'He is ready to go with the viewer: leaning a little forward, one arm stretched out pointing ahead, the other fist at his side. {GLAD}', H),
 'ci-hunger-1': ('3:4', False, f'The meal was enough: he holds an empty clean off-white plate flat against his chest with both hands, content. {ARC}', H),
 'ci-hunger-3': ('3:4', False, f'He hurries to bring food to a hungry viewer: he holds out a round steel serving dish covered with a domed steel lid in both '
                 f'hands. {YOU}, wide and eager to help.', H),
 'ci-craving-1': ('3:4', False, f'He holds a closed round off-white biscuit tin under one arm and rests the other hand on its lid, relaxed and content. {GLAD}', H),
 'ci-craving-3': ('3:4', False, f'He holds a round off-white biscuit tin with both hands in front of his body, its lid a little open. {YOU}, soft and '
                  'understanding, his head tilted a little to one side.', H),
 'ci-rested-1': ('3:4', False, f'He answers a poorly rested viewer with care: he holds out a plump off-white pillow with both hands. {CARE}', H),
 'ci-rested-3': ('3:4', False, f'He greets a well rested viewer: he stands tall and gives a cheerful salute with one hand at the side of his head. {YOU}, bright and sparkling, '
                 'the lower edge of each eye curved up a little like a smile.', H),
 'ci-soreness-1': ('3:4', False, f'All good: he gives a thumbs-up with one hand, the other hand resting on his side. {GLAD}', H),
 'ci-soreness-3': ('3:4', False, f'He answers sore muscles with care: he holds out a soft slate-blue cold gel pack with both hands. {CARE}', H),
 'ci-pain-1': ('3:4', False, f'Nothing hurts: he holds both hands up at shoulder height, open, palms to the viewer, relaxed. {ARC}', H),
 'ci-pain-3': ('3:4', False, f'He answers pain with care: he leans a little towards the viewer and holds a small off-white first-aid case with one coral '
               f'stripe by its handle in both hands. {CARE}', H),
 'ci-digestion-1': ('3:4', False, f'He answers an upset stomach with care: he holds out a soft coral rubber hot-water bottle with both hands. {CARE}', H),
 'ci-digestion-3': ('3:4', False, f'All is well: he stands upright and relaxed with his hands clasped behind his back. {ARC}', H),
 'ci-connection-1': ('3:4', False, f'He answers loneliness with closeness: he leans in towards the viewer and holds out both hands, palms up, to take the '
                     f'viewer\'s hands. {CARE}', H),
 'ci-connection-3': ('3:4', False, f'He opens both arms wide towards the viewer for a hug. {ARC}', H),
 'ci-day-1': ('3:4', False, f'He answers a bad day with care: he holds an open slate-blue umbrella up and tilts it forward over the viewer, his head lowered '
              f'a little. {CARE}', H + ' The whole umbrella is inside the picture.'),
 'ci-day-3': ('3:4', False, f'He celebrates a good day: one hand raised high, open palm to the viewer, for a high five. {ARC}', H),
}
# pictures of the proof round that already follow the rule
REUSE = {'reggel': 'raw/p1/pc-fig-reggel-s-atlas-p1.webp', 'piheno': 'raw/p1/pc-fig-piheno-s-atlas-p1.webp', 'etel': 'raw/p1/pc-fig-etel-atlas-p1.webp', 'iras': 'raw/p1/pc-fig-iras-atlas-p1.webp',
         'beszelget': 'raw/p1/pc-fig-beszelget-atlas-2-p1.webp', 'ind-hajnal': 'raw/p1/pc-fig-hajnal-atlas-p1.webp'}
# 9 — full-screen opening scenes (9:16, 2K)
FULL = ('A full-bleed soft matte 3D illustration in sculpted matte clay-and-porcelain style. The only character is the robot from image 1, exactly the same '
        f'character: {BODY} Do not keep the pose or the plain background of image 1. ' '{scene} '
        'Composition for a phone screen: the scene fills the whole frame edge to edge; the robot is small to medium, in the middle band of the picture; the top '
        'tenth is open calm sky, and the lower third is calm, simple, softly lit ground with no objects, so text can sit on it. Calm pastel palette of milky '
        'white, mint green, soft teal and warm peach, glazed surfaces with a faint satin sheen and soft subsurface glow, gentle atmospheric depth, soft light '
        'from the upper left. No text, no letters, no numbers, no signs or symbols, no logo other than the ring on his chest, no frame, no border, one robot only, no person.')
F = {
 'ind-osszerak': 'He stands on a winding pale path across rolling porcelain hills and reaches up with one hand to set three glossy porcelain objects that '
                 'float in the sky before him into one row: a crescent moon, a small bowl of colourful salad sculpted in glaze and a small dumbbell, joined '
                 'by thin softly glowing teal threads into one gentle constellation. His eyes look up at the objects, glad.',
 'ind-emlek': 'He stands on a soft porcelain terrace at dusk among a gentle cloud of floating round porcelain discs like soft glowing bubbles, each holding '
              'one tiny sculpted keepsake: a running shoe, a bowl, a crescent moon, a notebook, a small dumbbell. He holds one warmly glowing disc with a '
              'tiny sculpted running shoe carefully in both hands and looks at it, keeping it safe. Every disc holds an object, never a sign, symbol or '
              'letter. Soft peach and lavender evening sky.',
 'ind-beszel': 'He sits relaxed on a big smooth porcelain pebble in a calm mint meadow, turned towards the viewer, one open hand lifted as if talking with '
               'them; his two round glowing eyes look at the viewer, glad. Beside him a gentle spiral of small porcelain tiles rises and stacks itself into a '
               'tidy little tower: blank calendar tiles, a tiny dumbbell, a small bowl, a crescent moon, like a plan being built.',
 'ind-rutin': 'He kneels on a soft porcelain meadow at the foot of rolling hills, setting down the last of a short row of large round porcelain stepping '
              'stones with one hand, and points with the other hand along the row towards a distant hilltop with a small soft pennant; on the three nearest '
              'stones sit tiny sculpted keepsakes: a small dumbbell, a small bowl of colourful salad and a crescent moon. His head is turned to the viewer, '
              'his eyes glad. Calm fresh morning light.',
 'ind-ismer': 'He stands, small in the frame and seen full length, in the middle of a calm mint porcelain meadow among gently rolling milky-white porcelain '
              'hills, facing the viewer, his two round glowing eyes on the viewer, both hands a little open; around him hover three small round porcelain '
              'discs, each holding one tiny sculpted object: a coiled tape measure, a small bathroom scale and a little warm flame. Every disc holds an '
              'object, never a sign, symbol or letter. Soft late-morning light.',
 'ind-konyha': 'He stands behind a low rounded porcelain counter that stands in a calm mint meadow among rolling hills, and with one hand lays the last '
               'green leaf on a plate of colourful food on the counter, while the other hand slides the plate a little towards the viewer; a small bowl and '
               'a little jug stand on the counter. His eyes look at the viewer, glad. Soft late-afternoon light.',
}
GROUPS = {
 'fo': ['este', 'test'],
 'edzes': ['vall', 'hat', 'mell', 'far', 'kar', 'torzs', 'ugras', 'suly', 'terem', 'szunet', 'kesz', 'rekord'],
 'sport': ['roplabda', 'joga', 'tura', 'bicikli', 'uszas', 'foci', 'kosar', 'tenisz', 'trx', 'cross', 'sport'],
 'test': ['merleg', 'meres', 'alvas', 'ebredes', 'regen', 'terheles', 'eletmod', 'cel'],
 'etel': ['etkezik', 'fozes', 'bevasarlas', 'kamra', 'recept', 'foto', 'alma', 'seta', 'viz', 'kave', 'kiegeszito'],
 'egyeb': ['kiserlet', 'joslat', 'velemeny', 'tervez', 'naptar', 'szokas', 'profil', 'osszekotes', 'nincsnet', 'siker', 'udvozles'],
 'ci': [k for k in S if k.startswith('ci-')],
 'ind': list(F),
}
ALL = list(S) + list(F) + list(REUSE)
# where he speaks to the user: the chest ring lights up there
GLOW = ['reggel', 'este', 'etel', 'iras', 'test', 'piheno', 'beszelget', 'profil', 'udvozles', 'velemeny', 'naptar', 'siker', 'rekord', 'kesz', 'cel'] + \
       ['ind-hajnal'] + list(F)
ACC = os.path.join(ROOT, 'manifest/atlas-set.json')
def accepted(): return json.load(open(ACC)) if os.path.exists(ACC) else dict(REUSE)
def name(key): return ('pc-' + key) if key.startswith('ind-') else 'pc-fig-' + key   # the catalog name

def job(jid, refs, prompt, ratio, purpose, big=False):
    return dict(id=jid, kind='image', family='PORCELAN', concepts=['porcelan'], screens=['Atlas'], purpose=purpose, **(BIG if big else FLUX),
                input=dict(prompt=prompt, aspect_ratio=ratio, resolution='2k' if big else '1k', enable_prompt_expansion=False, output_format='png'),
                files=dict(image_urls=refs), out=f'raw/{ROUND}/{jid}.png')

def main():
    mode, tag = sys.argv[1], sys.argv[2] if len(sys.argv) > 2 else ''
    if mode == 'keys':
        print(' '.join(GROUPS[tag] if tag else ALL)); return
    jobs = []
    if mode == 'ident':
        jobs.append(job(f'pc-fig-atlas-lap-w-{ROUND}', ['raw/a1/pc-fig-suly-a1.webp'], 'The robot from image 1, exactly the same character with exactly the same proportions, '
                        f'as his identity picture: {BODY} Do not keep the notebook, the pencil, the dumbbell or the pose of image 1. He stands upright and relaxed, both arms '
                        f'loosely at his sides, both hands empty and open. {YOU}, friendly. {W} ' + STYLE.format(cut=''), '3:4', 'Atlas whole-body identity picture, chubby'))
    if mode == 'scenes':
        for spec in sys.argv[3:]:
            key, _, ver = spec.partition('#'); jid = f'{name(key)}' + (f'-v{ver}' if ver else '') + f'-{ROUND}'
            if key in F: jobs.append(job(jid, [IDENT], FULL.format(scene=F[key]), '9:16', f'Atlas full-screen scene {key}', big=True)); continue
            ratio, whole, what, frame = S[key]
            # whole-body scenes came out lanky from the frontal identity picture: they are drawn from a chubby whole-body picture of the set instead
            ref, drop = (IDENT_W, 'the standing pose') if whole and os.path.exists(os.path.join(ROOT, IDENT_W)) else (IDENT, 'the standing pose')
            p = (f'The robot from image 1, exactly the same character, head, visor, eyes, body, colours and chest emblem: {BODY} Do not keep {drop} '
                 f'of image 1. {what} {frame} ' + STYLE.format(cut='' if whole else ' except the body at the bottom'))
            jobs.append(job(jid, [ref], p, ratio, f'Atlas, helper role: {key}'))
    elif mode == 'motion':   # an extra still of an accepted picture: eyes closed, or the chest ring lit
        kind, acc = sys.argv[3], accepted()
        same = ('Image 1 again, unchanged: exactly the same picture, the same robot in the same pose, the same framing, objects, colours, light and background, '
                'every detail in exactly the same place and size. The only change: ')
        keep = ' Nothing else changes. One robot only, no person, no text, no logo other than the ring on his chest.'
        how = dict(pislog='both of his eyes are closed in a calm blink: in the dark visor, in place of each glowing eye there is one short thin softly glowing '
                          'warm horizontal line, very slightly arched, like a gently closed eyelid. No open eyes, no mouth.',
                   ragyog='the small ring emblem in the middle of his chest is lit from within and glows softly: its five pastel bands are brighter and '
                          'luminous, and a soft warm halo of light spreads a little around the ring onto his chest. His eyes stay exactly as in image 1.')[kind]
        for spec in sys.argv[4:]:
            key, _, ver = spec.partition('#'); big = key.startswith('ind-')
            ratio = '9:16' if big else (S[key][0] if key in S else {'iras': '1:1', 'piheno': '1:1'}.get(key, '3:4'))
            jobs.append(job(f'{name(key)}-{kind}' + (f'-v{ver}' if ver else '') + f'-{ROUND}', [acc[key]], same + how + keep, ratio, f'Atlas motion still: {key}, {kind}', big=big))
    out = os.path.join(ROOT, f'prompts/{ROUND}-{tag}.batch.json')
    json.dump(dict(round=ROUND, round_cap_usd=CAP, jobs=jobs), open(out, 'w'), indent=1, ensure_ascii=False)
    print(len(jobs), 'jobs ->', f'prompts/{ROUND}-{tag}.batch.json')

if __name__ == '__main__':
    main()

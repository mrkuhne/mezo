"""Build index.html (the tiers + credits economic model) from page_template.html and the audit's model.json."""
import json, pathlib
here = pathlib.Path(__file__).parent
d = json.load(open(here.parent / 'ai-koltseg-audit' / 'model.json'))
out = {'f': [{'k': f['key'], 'n': f['name'], 'g': f['group'], 'usd': f['usd'], 'unit': f['unit'], 'ul': f['unit_label'], 'src': f['src']} for f in d['features']],
       'total': d['total_usd'], 'after453': d['after453_usd'], 'afteraudit': d['after_audit_usd'], 'capped': d['capped_usd']}
tpl = (here / 'page_template.html').read_text()
(here / 'index.html').write_text(tpl.replace('/*DATA*/', json.dumps(out, ensure_ascii=False, separators=(',', ':'))))

"""Offline localization draft check. From root: python3 docs/localization/verify_locale_kit.py.

Optional --kit points at the staged kit root. No code, save, network, or store writes.
Structural QA is necessary, not linguistic or app-runtime QA.
"""
from pathlib import Path
import argparse, collections, json, re, sys

def unique_pairs(rows):
    result = {}
    for k, v in rows:
        if k in result:
            raise ValueError(f'duplicate JSON key: {k}')
        result[k] = v
    return result

def load(p):
    return json.loads(p.read_text(encoding='utf-8'), object_pairs_hook=unique_pairs)

TOKEN = re.compile(r'\{\w+\}|\[\[[\w:]+\]\]')
EMOJI = re.compile(r'[\U0001F300-\U0001FAFF\u2600-\u27BF\u2B00-\u2BFF]')
def tokens(t): return collections.Counter(TOKEN.findall(t))
def table(p): return {k:v for k,v in load(p).items() if not k.startswith('_')}
def exempt(k):
    return k.startswith(('item.', 'friend.', 'area.')) or (
        k.startswith('decor.') and k not in {
            'decor.title','decor.progress','decor.done','decor.areaLocked','decor.bringsFriend'})

def main():
    ap = argparse.ArgumentParser()
    ap.add_argument('--root', type=Path, default=Path('.'))
    ap.add_argument('--kit', type=Path)
    args = ap.parse_args()
    root=args.root
    kit=args.kit or root/'docs/localization'
    en=table(root/'assets/i18n/en.json'); ko=table(root/'assets/i18n/ko.json')
    store=load(root/'docs/store/store.json')
    promo=load(root/'tool/promo/store/text/en.json')
    errors=[]
    def check(cond, msg):
        if not cond: errors.append(msg)
    check(set(en)==set(ko), 'EN/KO key drift; reconcile source first')
    for lang, locale in [('tr', 'tr-TR'), ('de', 'de-DE')]:
        folder=kit/lang
        tr=table(folder/f'{lang}.json')
        check(set(en)==set(tr), f'{lang}: missing {sorted(set(en)-set(tr))}; extra {sorted(set(tr)-set(en))}')
        for k,v in tr.items():
            # 24-hour clock: like es/id/vi, the am/pm words stay empty
            check(isinstance(v,str) and (bool(v.strip()) or k in {'time.am','time.pm'}), f'{lang}: blank/non-string {k}')
            if k not in en or not isinstance(v,str): continue
            check(tokens(v)==tokens(en[k]), f'{lang}: token mismatch {k}')
            check(v.count('\n') in (en[k].count('\n'), ko[k].count('\n')), f'{lang}: newline mismatch {k}')
            check(exempt(k) or not EMOJI.search(v), f'{lang}: invalid UI emoji {k}')
            check(not re.search(r'ZXQ\d|QXZ|\ufffd',v,re.I), f'{lang}: marker/replacement residue {k}')
            if re.fullmatch(r'friend\..+\.name',k):
                check(v==en[k], f'{lang}: canonical name mismatch {k}')
        st=load(folder/f'store-{locale}.json')
        loc=st['locale']; products=st['productText']
        check(loc['code']==locale and loc['shots']==lang and loc['default'] is False,f'{lang}: store locale')
        for f,n in [('title',30),('short',80),('full',4000)]:
            check(0<len(loc[f])<=n,f'{lang}: {f} length {len(loc[f])}/{n}')
        check(set(products['oneTime'])==set(store['productText']['oneTime']), f'{lang}: IAP ID mismatch')
        for pid, values in products['oneTime'].items():
            check(set(values)=={lang} and isinstance(values[lang],list) and len(values[lang])==2 and all(values[lang]), f'{lang}: IAP fields {pid}')
        check(products['subscription']['id']==store['productText']['subscription']['productId'],f'{lang}: subscription ID')
        check(set(products['subscription'][lang])==set(store['productText']['subscription']['en']), f'{lang}: subscription field drift')
        pp=load(folder/f'promo-store-text-{lang}.json')
        check(set(pp)==set(promo) and all(set(pp[k])==set(promo[k]) for k in pp if k in promo),f'{lang}: store shot text keys')
        ev=load(folder/f'promo-event-{lang}.json')
        check(set(ev)=={'onsen','cocoa'},f'{lang}: event IDs')
        for event,values in ev.items():
            check(values.get('id')==event and all(lang in values.get(k,{}) for k in ('dates','ribbon','badge')),f'{lang}: event values {event}')
        season=load(folder/f'promo-season-text-{lang}.json')
        check(season['locale']==lang and set(season['seasons'])=={'spring','summer','autumn','winter'}, f'{lang}: season keys')
        for sea,values in season['seasons'].items():
            check(set(values)=={'tag','only','end'} and all(values.values()),f'{lang}: season fields {sea}')
        print(f'{lang}: {len(tr)} strings; {sum(len(TOKEN.findall(x)) for x in tr.values())} token occurrences; 12 IAP + subscription; 4 seasons; 2 event drafts.')
    if errors:
        print('\n'.join(errors),file=sys.stderr)
        return 1
    print('PASS — structural QA only; native linguistic, app and visual QA are separate.')
    return 0
if __name__=='__main__': raise SystemExit(main())

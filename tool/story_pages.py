#!/usr/bin/env python3
"""Generate static story pages for the web output; never part of the APK."""
import html
import json
import re
import sys
from pathlib import Path
from xml.etree.ElementTree import Element, SubElement, ElementTree

catalog, output, origin = Path(sys.argv[1]), Path(sys.argv[2]), sys.argv[3].rstrip('/')
index=json.loads(catalog.read_text(encoding='utf-8'))
voices=[v for v in index['voices'] if v['kind']=='generated' and v['coverage']=='full']
clips={c['path']:c['url'] for c in index['clips'] if c.get('kind')=='story'}
root=output/'stories'; root.mkdir(parents=True,exist_ok=True)
h=lambda x: html.escape(str(x),quote=True)
base='/Hams'
sitemap=Element('urlset',xmlns='http://www.sitemaps.org/schemas/sitemap/0.9')
def add_sitemap(url): SubElement(SubElement(sitemap,'url'),'loc').text=url
for url in (origin+'/', origin+'/stories/'): add_sitemap(url)

def head(title,description,canonical,lang='ar'):
 return f'''<!doctype html><html lang="{lang}" dir="{'rtl' if lang=='ar' else 'ltr'}"><head>
 <meta charset="utf-8"><meta name="viewport" content="width=device-width, initial-scale=1">
 <meta name="theme-color" content="#102035"><title>{h(title)}</title>
 <meta name="description" content="{h(description)}"><link rel="canonical" href="{h(canonical)}">
 <meta property="og:type" content="website"><meta property="og:title" content="{h(title)}">
 <meta property="og:description" content="{h(description)}"><meta property="og:url" content="{h(canonical)}">
 <link rel="icon" href="{base}/icons/icon-192.png" type="image/png">
 <link rel="stylesheet" href="{base}/stories/story.css"></head>'''

links={}
for lang,stories in index['languages'].items():
 if lang not in ('ar','en'): continue
 ar=lang=='ar'
 t=lambda a,e:a if ar else e
 links[lang]=[]
 for story in stories:
    sid=story['id']; assert re.fullmatch(rf'{lang}-\d\d',sid)
    theme=story['theme']; assert theme in {'rain','sea','desert','home','travel','kids'}
    number=int(sid.rsplit('-',1)[1]); title=story['title']
    text=story['paragraphs']; assert text
    desc=' '.join(text[0].split()); desc=desc if len(desc)<=145 else desc[:145].rsplit(' ',1)[0]+'…'
    canonical=f'{origin}/stories/{sid}/'; rel=f'{base}/stories/{sid}/'
    page_title=f'{title} | {t("حكايات همس قبل النوم", "Hams Bedtime Stories")}'
    # A story can arrive in one voice and be filled in with the others later,
    # so a page offers only the voices that actually have a clip for it.
    have=[v for v in voices if f'{lang}-{v["id"]}-{number:02}.m4a' in clips]
    urls={v['id']:clips[f'{lang}-{v["id"]}-{number:02}.m4a'] for v in have}
    options=''.join(f'<option value="{h(v["id"])}">{h(v[t("name_ar","name_en")])}</option>' for v in have)
    paragraphs='\n'.join('<p>'+h(p)+'</p>' for p in text)
    links[lang].append(f'<li><a href="{rel}">{h(title)}</a></li>')
    add_sitemap(canonical)
    page=root/sid; page.mkdir(exist_ok=True)
    labels={'play':t('شغّل عيّنة ٣٠ ثانية','Play 30-second sample'), 'pause':t('وقّف العيّنة','Pause sample'), 'done':t('العيّنة خلصت. تقدر تفتح الحكاية كاملة.','Sample ended. You can open the full story.'), 'copied':t('اللينك اتنسخ.','Link copied.'), 'manual':t('انسخ اللينك من الخانة.','Copy the link from the field.'),'unsupported':t('الصوت محتاج متصفح بيدعم Opus. على آيفون استخدم iOS 18.4 أو أحدث.','This audio requires Opus in Ogg. On iPhone, use iOS 18.4 or later.'),'failed':t('مش قادر يشغّل العيّنة دلوقتي.','Could not play the sample right now.')}
    params=json.dumps({'id':sid,'urls':urls,'labels':labels},ensure_ascii=False).replace('<','\\u003c')
    page.joinpath('index.html').write_text(head(page_title,desc,canonical,lang)+f'''
 <body><main><nav><a href="{base}/">همس</a><a href="{base}/stories/">{t('كل الحكايات','All stories')}</a></nav>
 <div class="scene" style="background-image:url('{base}/assets/assets/scenes/{theme}.webp')" aria-hidden="true"></div>
 <h1>{h(title)}</h1><p class="lead">{t('حكاية قبل النوم بالمصري','An English bedtime story')}</p>
 <section class="actions" aria-label="{t('استمع','Listen')}">
 <label for="voice">{t('اختار الصوت','Choose a voice')}</label><select id="voice">{options}</select>
 <div class="buttons"><button id="sample" type="button">{h(labels['play'])}</button>
 <a class="button secondary" id="full" href="{base}/#/story/{sid}">{t('افتح الحكاية كاملة','Open full player')}</a>
 <button class="secondary" id="share" type="button">{t('انسخ لينك الحكاية','Copy story link')}</button></div>
 <input id="link" readonly hidden aria-label="{t('لينك الحكاية','Story link')}">
 <p id="status" role="status" aria-live="polite"></p>
 </section><article><h2>{t('الحكاية كاملة','Full story text')}</h2>{paragraphs}</article>
 <footer>{t('مجاني، من غير إعلانات ومن غير تسجيل.','Free. No ads. No signup.')}</footer></main>
 <script id="hams-data" type="application/json">{params}</script><script src="{base}/stories/story.js" defer></script></body></html>''',encoding='utf-8')
root.joinpath('index.html').write_text(head('حكايات همس | Hams stories','Bedtime stories in Egyptian Arabic and English. Listen free without ads or signup.',origin+'/stories/')+f'''
<body><main><nav><a href="{base}/">افتح همس · Open Hams</a></nav><h1>حكايات همس</h1><p>مجاني، من غير إعلانات ومن غير تسجيل.</p>
<section lang="ar" dir="rtl"><h2>بالمصري</h2><ul>{''.join(links.get('ar',[]))}</ul></section>
<section lang="en" dir="ltr"><h2>In English</h2><p>Free. No ads. No signup.</p><ul>{''.join(links.get('en',[]))}</ul></section></main></body></html>''',encoding='utf-8')
ElementTree(sitemap).write(output/'sitemap.xml',encoding='utf-8',xml_declaration=True)
print('Static story pages generated:', {language:len(rows) for language,rows in links.items()})

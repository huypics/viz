"""Create Viz-original transparent Lottie stickers; no third-party media."""
import json, math, zipfile
from pathlib import Path
OUT=Path('Viz/StickerAssets'); OUT.mkdir(parents=True, exist_ok=True)

def polygon(points, color):
    path={'i':[[0,0] for _ in points],'o':[[0,0] for _ in points],'v':points,'c':True}
    return [{'ty':'sh','ks':{'a':0,'k':path}},{'ty':'fl','c':{'a':0,'k':color+[1]},'o':{'a':0,'k':100},'r':1}]

def ellipse(pos,size,color):
    return [{'ty':'el','p':{'a':0,'k':pos},'s':{'a':0,'k':size}},{'ty':'fl','c':{'a':0,'k':color+[1]},'o':{'a':0,'k':100},'r':1}]

def group(items):
    return {'ty':'gr','it':items+[{'ty':'tr','p':{'a':0,'k':[0,0]},'a':{'a':0,'k':[0,0]},'s':{'a':0,'k':[100,100]},'r':{'a':0,'k':0},'o':{'a':0,'k':100}}]}

def star(points=5, outer=75, inner=34):
    return [[math.cos(-math.pi/2+i*math.pi/points)*(outer if i%2==0 else inner),math.sin(-math.pi/2+i*math.pi/points)*(outer if i%2==0 else inner)] for i in range(points*2)]

icons={
'hearts': [group(polygon([[0,72],[-68,2],[-72,-35],[-50,-68],[-14,-66],[0,-48],[14,-66],[50,-68],[72,-35],[68,2]], [.95,.25,.40]))],
'emoji': [group(ellipse([0,0],[155,155],[1,.78,.22])),group(ellipse([-28,-17],[12,20],[.15,.13,.18])),group(ellipse([28,-17],[12,20],[.15,.13,.18])),group(polygon([[-41,26],[-25,42],[0,48],[25,42],[41,26],[31,54],[0,62],[-31,54]],[.15,.13,.18]))],
'celebration':[group(polygon(star(6,72,25),[1,.56,.17])),group(ellipse([-67,-58],[18,18],[.23,.85,.78])),group(ellipse([64,49],[16,16],[.73,.46,1]))],
'arrows':[group(polygon([[-77,-23],[16,-23],[16,-52],[79,0],[16,52],[16,23],[-77,23]],[.20,.83,.74]))],
'sparkles':[group(polygon(star(4,74,19),[.98,.83,.35])),group(polygon([[52,-72],[59,-54],[77,-47],[59,-40],[52,-22],[45,-40],[27,-47],[45,-54]],[1,.95,.75]))],
'travel':[group(polygon([[-78,16],[79,-65],[30,75],[4,20],[-21,52],[-28,13]],[.34,.72,.98]))],
'nature':[group(ellipse([0,-43],[62,85],[.97,.51,.64])),group(ellipse([41,18],[85,62],[.97,.51,.64])),group(ellipse([-41,18],[85,62],[.97,.51,.64])),group(ellipse([0,0],[45,45],[1,.79,.28]))],
'social':[group(polygon([[-70,-61],[70,-61],[70,47],[0,47],[-35,75],[-35,47],[-70,47]],[.33,.81,.9])),group(ellipse([-32,-8],[13,13],[1,1,1])),group(ellipse([0,-8],[13,13],[1,1,1])),group(ellipse([32,-8],[13,13],[1,1,1]))],
'decorative':[group(ellipse([0,0],[150,150],[.55,.36,.94])),group(ellipse([0,0],[95,95],[.12,.10,.20])),group(ellipse([0,0],[45,45],[.98,.65,.36]))],
}
for name, shapes in icons.items():
    animation={
        'v':'5.7.4','fr':30,'ip':0,'op':60,'w':256,'h':256,'nm':'Viz '+name.title(),'ddd':0,'assets':[],
        'layers':[{'ddd':0,'ind':1,'ty':4,'nm':name,'sr':1,'ks':{
            'o':{'a':0,'k':100},'r':{'a':1,'k':[{'t':0,'s':[0],'e':[14]},{'t':30,'s':[14],'e':[-14]},{'t':60,'s':[-14]}]},
            'p':{'a':0,'k':[128,128,0]},'a':{'a':0,'k':[0,0,0]},
            's':{'a':1,'k':[{'t':0,'s':[70,70,100],'e':[106,106,100]},{'t':15,'s':[106,106,100],'e':[96,96,100]},{'t':30,'s':[96,96,100],'e':[106,106,100]},{'t':45,'s':[106,106,100],'e':[70,70,100]},{'t':60,'s':[70,70,100]}]}},
            'shapes':shapes,'ip':0,'op':60,'st':0,'bm':0}],
        'markers':[]}
    (OUT/(name+'.json')).write_text(json.dumps(animation,separators=(',',':')))
manifest={'version':'1','generator':'Viz original sticker generator','author':'Viz','activeAnimationId':'hearts',
          'animations':[{'id':'hearts','autoplay':True,'loop':True}]}
with zipfile.ZipFile(OUT/'hearts.lottie','w',compression=zipfile.ZIP_DEFLATED) as archive:
    archive.writestr('manifest.json',json.dumps(manifest,separators=(',',':')))
    archive.write(OUT/'hearts.json','animations/hearts.json')
(OUT/'hearts.json').unlink()
print(f'Generated {len(icons)} original Lottie JSON stickers')

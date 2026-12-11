#!/usr/bin/env python3
"""DRUM-08C static design evidence. Run from repository root; requires Pillow."""
from pathlib import Path
from PIL import Image, ImageDraw, ImageFont, ImageOps, ImageFilter
import json
import math
R=Path('.'); OUT=R/'docs/design/drum08/mockups'; OUT.mkdir(parents=True,exist_ok=True)
AS=R/'BeatLab/Resources/Assets.xcassets'
FONT='/System/Library/Fonts/STHeiti Medium.ttc'
GLYPHS=set()
C={'canvas':'#F7F3E3','surface':'#FFFFFF','ink':'#142D39','green':'#245740','gold':'#F5CF76','night':'#142D39','teal':'#36B8BE','orange':'#EF984F','soft':'#E4EDE5','muted':'#405B50'}
def rgb(s): return tuple(bytes.fromhex(s.lstrip('#')))
def ratio(a,b):
 def l(h):
  x=[v/255 for v in rgb(h)]; x=[v/12.92 if v<=.04045 else ((v+.055)/1.055)**2.4 for v in x]; return .2126*x[0]+.7152*x[1]+.0722*x[2]
 a,b=sorted([l(a),l(b)]); return (b+.05)/(a+.05)
PAIRS=[('ink','canvas'),('ink','surface'),('green','surface'),('green','canvas'),('muted','canvas'),('muted','surface'),('surface','green'),('night','gold'),('surface','night'),('gold','night'),('night','teal'),('night','orange'),('green','soft'),('ink','soft')]
def asset(name):
 p=AS/(name+'.imageset'); j=json.loads((p/'Contents.json').read_text()); name=next(x['filename'] for x in j['images'] if x.get('filename')); return Image.open(p/name).convert('RGBA')
def contain(im,name,box):
 a=asset(name); a.thumbnail((int((box[2]-box[0])*im.s),int((box[3]-box[1])*im.s)),Image.Resampling.LANCZOS); im.im.alpha_composite(a,(int(box[0]*im.s+(box[2]-box[0])*im.s/2-a.width/2),int(box[3]*im.s-a.height)))
class Screen:
 def __init__(self,w=402,h=874,s=3,bg='canvas'):
  self.w=w; self.h=h; self.s=s; self.im=Image.new('RGBA',(w*s,h*s),C.get(bg,bg)); self.d=ImageDraw.Draw(self.im)
 def box(self,b,fill,r=16,outline=None,width=1): self.d.rounded_rectangle(tuple(int(x*self.s) for x in b),radius=int(r*self.s),fill=C.get(fill,fill),outline=C.get(outline,outline),width=width*self.s)
 def icon(self,x,y,kind,color='green',size=18):
  d=self.d; q=self.s; c=C.get(color,color); X=lambda v:int((x+v*size)*q); Y=lambda v:int((y+v*size)*q); w=max(2,int(q*1.6))
  def line(points): d.line([(X(a),Y(b)) for a,b in points],fill=c,width=w,joint='curve')
  if kind=='home': line([(0,.45),(.5,0),(1,.45)]); line([(.16,.4),(.16,1),(.84,1),(.84,.4)]); line([(.43,1),(.43,.67),(.6,.67),(.6,1)])
  elif kind=='metro': line([(.15,1),(.35,.05),(.65,.05),(.85,1),(.15,1)]); line([(.5,.75),(.72,.25)])
  elif kind=='music': line([(.6,.15),(.6,.8)]); line([(.6,.15),(.95,.05),(.95,.65)]); d.ellipse((X(.2),Y(.72),X(.61),Y(.94)),fill=c); d.ellipse((X(.57),Y(.58),X(.96),Y(.8)),fill=c)
  elif kind=='check': line([(.08,.52),(.38,.82),(.94,.14)])
  elif kind=='lock': d.rounded_rectangle((X(.15),Y(.43),X(.85),Y(.95)),radius=int(.1*size*q),outline=c,width=w); d.arc((X(.27),Y(.02),X(.73),Y(.67)),180,360,fill=c,width=w)
  elif kind=='play': d.polygon([(X(.2),Y(.05)),(X(.9),Y(.5)),(X(.2),Y(.95))],fill=c)
  elif kind=='pause': d.rectangle((X(.2),Y(.08),X(.38),Y(.92)),fill=c); d.rectangle((X(.62),Y(.08),X(.8),Y(.92)),fill=c)
  elif kind in ('undo','redo'):
   if kind=='undo': d.arc((X(.12),Y(.18),X(.9),Y(.9)),190,345,fill=c,width=w); line([(.1,.48),(.1,.16),(.4,.18)])
   else: d.arc((X(.1),Y(.18),X(.88),Y(.9)),195,350,fill=c,width=w); line([(.9,.48),(.9,.16),(.6,.18)])
  elif kind=='down': line([(.1,.3),(.5,.7),(.9,.3)])
 def text(self,x,y,t,size=15,color='ink',anchor='lt'):
  font=ImageFont.truetype(FONT,int(size*self.s)); missing=font.getmask(chr(0x10ffff)); signature=(missing.size,bytes(missing))
  for ch in t:
   if ch.isspace(): continue
   mask=font.getmask(ch); GLYPHS.add(ch)
   if not mask.getbbox() or (mask.size,bytes(mask))==signature: raise ValueError(f'Missing glyph U+{ord(ch):04X} {ch!r}')
  self.d.text((int(x*self.s),int(y*self.s)),t,font=font,fill=C.get(color,color),anchor=anchor)
 def line(self,p,fill,width=1): self.d.line([(int(x*self.s),int(y*self.s)) for x,y in p],fill=C.get(fill,fill),width=width*self.s)
 def status(self,dark=False):
  fg='surface' if dark else 'ink'; self.text(22,14,'9:41',13,fg); self.box((self.w-42,16,self.w-22,25),fg,3); self.box((self.w-19,18,self.w-17,23),fg,1); self.box((self.w/2-54,8,self.w/2+54,34),'#000000',15)
 def homebar(self,dark=False): self.box((self.w/2-65,self.h-9,self.w/2+65,self.h-5),'surface' if dark else 'ink',3)
 def button(self,b,label,primary=True):
  self.box(b,'green' if primary else 'soft',16); self.text((b[0]+b[2])/2+8,(b[1]+b[3])/2,label,16,'surface' if primary else 'green','mm'); self.icon((b[0]+b[2])/2-len(label)*8-16,(b[1]+b[3])/2-7,'play' if label != '返回' else 'undo','surface' if primary else 'green',14)
 def tab(self,active):
  y=self.h-92; self.box((16,y,self.w-16,y+66),'surface',23, 'soft');
  for i,(icon,label) in enumerate([('home','首頁'),('metro','節拍器'),('music','練習')]):
   x=16+(self.w-32)*(i+.5)/3
   if label==active:self.box((x-48,y+6,x+48,y+60),'soft',18)
   self.icon(x-9,y+10,icon,size=18); self.text(x,y+37,label,12,'green','mt')
  self.homebar()
 def save(self,name): self.im.convert('RGB').save(OUT/name,optimize=True)
def header(s,title,sub=None):
 s.status(); s.text(20,60,title,25,'green');
 if sub:s.text(20,93,sub,13,'muted')
def home(short=False):
 s=Screen(375,667,2) if short else Screen(); header(s,'森林音樂冒險','Forest Music Adventure'); w=s.w
 if not short:
  s.box((20,126,w-20,304),'surface',24); s.text(38,145,'今天的冒險',13,'green'); s.text(38,171,'第 4 關',16); s.text(38,196,'八分左右手',23,'green'); s.text(38,231,'65 BPM  ·  4 小節',13,'muted'); contain(s,'HomeDinosaur',(w-154,135,w-28,284)); s.button((38,267,209,315),'開始冒險')
  s.text(20,342,'冒險足跡',20,'green'); s.text(w-20,349,'3 / 10 關','13' if False else 13,'muted','rt')
  rows=[('✓','第 1 關  找到大拍','完成'),('✓','第 2 關  左右輪流','完成'),('✓','第 3 關  一拍兩下','完成'),('4','第 4 關  八分左右手','下一關'),('🔒','第 5 關  更多挑戰','未解鎖')]; start=381
 else:
  s.text(20,125,'冒險足跡',21,'green'); s.text(w-20,132,'3 / 10 關',13,'muted','rt'); rows=[('✓','第 3 關  一拍兩下','完成'),('4','第 4 關  八分左右手','下一關'),('5','第 5 關','未解鎖'),('6','第 6 關','未解鎖'),('7','第 7 關','未解鎖'),('8','第 8 關','未解鎖'),('9','第 9 關','未解鎖'),('10','第 10 關','未解鎖')]; start=160
 step=68 if not short else 46
 for i,(num,title,state) in enumerate(rows):
  y=start+i*step; s.box((20,y,w-20,y+step-7),'surface',14); s.box((30,y+7,65,y+step-14),'soft',10); s.icon(40,y+(step-7)/2-7,'check' if num=='✓' else 'lock',size=14) if num in ('✓','🔒') else s.text(47,y+(step-7)/2,num,14,'green','mm'); s.text(76,y+12,title,14); s.text(w-32,y+14,state,12,'muted','rt')
 s.text(w/2,s.h-113,'向下捲動查看更多',12,'muted','mm'); s.tab('首頁'); return s
def metro(short=False,ax=False):
 s=Screen(375,667,2) if short else Screen(); w=s.w; header(s,'節拍器','找到舒服的速度');
 if ax:
  s.text(20,124,'速度',27,'green'); s.text(20,165,'80 BPM',48,'green'); s.text(20,232,'目前第 1 拍，共 4 拍',24); s.button((20,278,w-20,340),'開始節拍'); s.text(20,365,'速度調整',25,'green'); s.text(20,407,'−5       −1       +1       +5',25); s.text(20,467,'跟著拍，設定速度',23); s.text(20,520,'拍號、細分與聲音設定',23); s.text(20,562,'向下捲動查看更多',19,'muted'); s.tab('節拍器'); return s
 s.box((20,118,w-20,350),'surface',24); s.text(38,135,'速度',14,'muted'); s.icon(w-150,135,'undo',size=14); s.text(w-132,135,'復原',13,'green'); s.icon(w-92,135,'redo',size=14); s.text(w-74,135,'重做',13,'green'); s.text(w/2,158,'80',48,'green','mt'); s.text(w/2,217,'BPM',14,'muted','mt'); s.line([(46,254),(w-46,254)],'green',3); s.box((w/2-8,246,w/2+8,262),'gold',8)
 for x,t in zip([57,135,w-135,w-57],['−5','−1','+1','+5']): s.box((x-31,274,x+31,321),'soft',12); s.text(x,298,t,16,'green','mm')
 s.text(w/2,330,'跟著拍，設定速度',13,'green','mm')
 s.box((20,366,w-20,462),'surface',20); s.text(36,379,'目前第 1 拍 / 4 拍',15,'green');
 for i,x in enumerate([70,145,220,295]):
  if x>w-35:continue
  s.box((x-21,405,x+21,447),'green' if i==0 else 'soft',21); s.text(x,426,str(i+1),17,'surface' if i==0 else 'green','mm')
 s.button((20,475,w-20,525),'開始節拍')
 if not short:
  s.text(20,548,'節拍設定',19,'green'); s.box((20,581,w-20,720),'surface',20); s.text(36,597,'拍號  4/4       細分  八分音符',15); s.text(36,632,'各拍：重音 / 一般 / 靜音',15); s.text(36,667,'音量 · 音色 · 數拍 · 預備拍',15); s.text(36,698,'Gap 靜音挑戰 · Ladder 慢慢加快',13,'muted')
 else:s.text(20,542,'拍號、細分、聲音與挑戰設定',13,'green')
 s.tab('節拍器'); return s
def prep():
 s=Screen(); header(s,'準備演奏','第 4 關 · 八分左右手'); s.box((20,124,382,280),'surface',24); s.text(38,145,'練習模式',14,'muted'); s.text(38,176,'左右手輪流',23,'green'); s.text(38,219,'左手  L     ／     右手  R',17); s.text(38,252,'65 BPM  ·  4 小節',14,'muted'); s.text(20,316,'技巧',20,'green'); s.box((20,350,382,480),'soft',20); s.text(40,372,'聽一聽，再輪流打',18); s.text(40,412,'先右手，接著左手。',15,'muted'); s.button((20,509,382,562),'播放示範',False); s.button((20,580,382,636),'開始演奏'); s.button((20,650,382,700),'返回',False); s.homebar(); return s
MEM=['BandTriceratopsHappy','BandPterodactylHappy','BandAnkylosaurusHappy','BandBrachiosaurusHappy']
def game(n=0,paused=False,miss=False,joining=False):
 s=Screen(bg='night'); bg=asset('DrummerStageTreehouseBg'); bg=ImageOps.fit(bg,(s.w*s.s,430*s.s),Image.Resampling.LANCZOS); s.im.alpha_composite(bg,(0,68*s.s)); s.d=ImageDraw.Draw(s.im)
 # The four full-size source parts share a canvas origin; crop only after composition.
 for i,name in enumerate(MEM):
  if i<n:
   x=[42,105,252,315][i]; y=[218,194,194,218][i]
   glow=Image.new('RGBA',s.im.size); gd=ImageDraw.Draw(glow); gd.ellipse(((x-10)*3,(y+30)*3,(x+65)*3,(y+150)*3),fill=(255,224,136,32)); s.im.alpha_composite(glow.filter(ImageFilter.GaussianBlur(15*3)))
   member=asset(name); member=Image.alpha_composite(member,asset(name.replace('Happy','Instrument'))); member=member.crop(member.getbbox()); member.thumbnail((70*3,115*3),Image.Resampling.LANCZOS); s.im.alpha_composite(member,(int((x+27)*3-member.width/2),int((y+125)*3-member.height)))
  else:
   side=i%2; x=0 if side==0 else 350; y=245+(i//2)*38
   member=asset(name.replace('Happy','Base')); member=member.crop(member.getbbox()); member.thumbnail((48*3,58*3),Image.Resampling.LANCZOS); a=member.getchannel('A'); member=ImageOps.grayscale(member).convert('RGBA'); member.putalpha(a.point(lambda v:int(v*.58))); s.im.alpha_composite(member,(x*3,y*3))
 for side in ('Left','Right'):
  x=0 if side=='Left' else 330; contain(s,'DrummerStageFoliage'+side,(x,230,x+72,355))
 for i in range(n,4):
  x=2 if i%2==0 else 352; y=245+(i//2)*38; s.box((x,y+35,x+48,y+53),'night',8); s.text(x+24,y+44,'等待',10,'surface','mm')
 hero=asset('DrumDinoBody')
 for part in ['DrumDinoHead','DrumDinoArmLeft','DrumDinoArmRight']: hero=Image.alpha_composite(hero,asset(part))
 hero=hero.crop(hero.getbbox()); hero.thumbnail((125*3,155*3),Image.Resampling.LANCZOS); s.im.alpha_composite(hero,(int(201*3-hero.width/2),int(360*3-hero.height)))
 contain(s,'DrummerMiniDrumLeft',(126,318,166,360)); contain(s,'DrummerMiniDrumRight',(236,318,276,360))
 if joining:
  s.box((252,165,372,191),'night',10); s.text(312,178,'翼龍加入中',12,'gold','mm'); s.line([(350,220),(325,205),(305,210)],'gold',2); s.line([(305,210),(314,203)],'gold',2); s.line([(305,210),(316,213)],'gold',2)
  for x,y in [(339,200),(322,216),(359,210)]: s.line([(x-4,y),(x+4,y)],'gold',1); s.line([(x,y-4),(x,y+4)],'gold',1)
 # Translucent tracks, coloured boundaries and perspective guides.
 layer=Image.new('RGBA',s.im.size); d=ImageDraw.Draw(layer); q=s.s
 def poly(points,color): d.polygon([(int(x*q),int(y*q)) for x,y in points],fill=color)
 poly([(75,390),(201,390),(201,700),(20,700)],(21,135,145,85)); poly([(201,390),(327,390),(382,700),(201,700)],(170,94,42,85)); s.im.alpha_composite(layer); s.d=ImageDraw.Draw(s.im)
 for a,b,col in [((75,390),(20,700),'teal'),((201,390),(201,700),'gold'),((327,390),(382,700),'orange')]: s.line([a,b],col,2)
 for y in (445,510,580,650):
  f=(y-390)/310
  for x,col in [(138-28*f,'teal'),(264+28*f,'orange')]: s.line([(x-7-5*f,y-4),(x,y+2),(x+7+5*f,y-4)],col,1)
 for x,y,t,col in [(125,476,'L','teal'),(276,543,'R','orange'),(102,602,'L','teal')]:
  s.box((x-25,y-16,x+25,y+16),'night',16,col,2); s.text(x,y,t,17,'surface','mm')
 s.box((20,58,382,159),'night',18); s.text(35,70,'第 4 關 · 八分左右手',16,'surface'); s.text(35,100,f'森林樂團 {n}/4',18,'gold'); s.text(35,132,('等待夥伴加入' if n==0 else '夥伴正在演奏'),12,'surface'); s.icon(344,80,'pause','surface',18); s.status(True)
 for x,t,col in [(100,'左 L','teal'),(302,'右 R','orange')]: s.box((x-70,706,x+70,790),col,38); s.text(x,748,t,23,'night','mm')
 if miss: s.box((71,582,331,630),'night',16); s.text(201,606,'沒跟上，再試一次',16,'surface','mm')
 if paused:
  s.box((40,350,362,610),'night',24,'gold',2); s.text(201,380,'暫停演奏',24,'surface','mt'); s.text(201,421,'準備好再繼續',15,'surface','mt'); s.button((62,460,340,512),'繼續演奏'); s.box((62,526,340,578),'gold',16); s.text(201,552,'返回選關',16,'night','mm')
 s.homebar(True); return s
def result():
 s=Screen(bg='night'); s.status(True); s.text(201,80,'演奏完成！',27,'gold','mt'); s.text(201,122,'第 4 關 · 八分左右手',16,'surface','mt');
 for i in range(2): contain(s,MEM[i],(75+i*145,170,180+i*145,320))
 s.text(201,336,'森林樂團 2/4',20,'gold','mt'); s.text(201,372,'三角龍、翼龍加入了演奏',14,'surface','mt'); s.box((20,416,382,572),'#FFFFFF',24); s.text(42,438,'這次的表現',18,'green'); s.text(42,478,'命中  26 / 32',19); s.text(42,522,'65 BPM  ·  已完成',15,'muted'); s.box((20,608,382,665),'gold',16); s.text(201,636,'下一關',17,'night','mm'); s.box((20,679,382,736),'surface',16); s.text(201,707,'再演奏一次',17,'green','mm'); s.homebar(True); return s
def main():
 screens=[('01-home.png',home()),('02-metronome.png',metro()),('03-preparation.png',prep()),('04-game-waiting-0of4.png',game()),('05-game-joined-2of4.png',game(2)),('05b-game-joining.png',game(1,joining=True)),('06-game-4of4.png',game(4)),('07-game-paused.png',game(2,True)),('08-game-miss.png',game(2,False,True)),('09-result.png',result()),('10-home-short-375x667.png',home(True)),('11-metronome-short-375x667.png',metro(True)),('12-metronome-ax5.png',metro(ax=True))]
 for name,s in screens:s.save(name)
 thumbw=250; thumbh=544; sheet=Image.new('RGB',(4*270+20,math.ceil(len(screens)/4)*590+20),C['night']); d=ImageDraw.Draw(sheet); font=ImageFont.truetype(FONT,15)
 for i,(name,s) in enumerate(screens):
  x=20+(i%4)*270; y=20+(i//4)*590; a=s.im.convert('RGB'); a.thumbnail((thumbw,thumbh),Image.Resampling.LANCZOS); sheet.paste(a,(x+(thumbw-a.width)//2,y+25)); s_check=Screen(); s_check.text(0,0,name,5); d.text((x,y),name,font=font,fill='white')
 sheet.save(OUT/'contact-sheet.png',optimize=True)
 for a,b in PAIRS:print(f'{a}/{b}: {ratio(C[a],C[b]):.2f}:1')
 print(f'Glyph check: PASS ({len(GLYPHS)} unique non-whitespace characters; compared with .notdef)'); print('wrote',len(screens)+1,'PNGs')
if __name__=='__main__':main()

import re,sys
src,dst=sys.argv[1:3]
s=open(src).read()
# y of the caption line ("Fig. N." text); drop every <text> at or below it, then cut the canvas
m=[(float(y),t) for y,t in re.findall(r'<text[^>]*\by="([\d.]+)"[^>]*>\s*(Fig\.\s*\d+\.)',s)]
if not m:
    open(dst,'w').write(s); print('no caption',src); sys.exit()
y0=max(y for y,_ in m)
def keep(mm):
    y=re.search(r'\by="([\d.]+)"',mm.group(0))
    return '' if (y and float(y.group(1))>=y0-2) else mm.group(0)
s=re.sub(r'<text\b[^>]*>.*?</text>',keep,s,flags=re.S)
h=y0-22
s=re.sub(r'(<svg[^>]*\bheight=")[\d.]+(")',lambda q:q.group(1)+'%g'%h+q.group(2),s,count=1)
s=re.sub(r'(viewBox="[\d.\-]+ [\d.\-]+ [\d.]+ )[\d.]+(")',lambda q:q.group(1)+'%g'%h+q.group(2),s,count=1)
s=re.sub(r'(<rect[^>]*width="[\d.]+%?"[^>]*height=")[\d.]+(%?"[^>]*fill="#ffffff")',lambda q:q.group(1)+'%g'%h+q.group(2),s,count=1)
open(dst,'w').write(s); print('cut at',y0,src)

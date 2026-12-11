import base64, subprocess, re, zlib, os, glob
from fontTools.ttLib import TTFont

# 게임에 쓰는 글자만 뽑아 core.gd 맨 끝 "# ---------- 글꼴 데이터" 아래에 넣어요.
# - 주아체(Jua, OFL): 한국어와 영어
# - 본고딕(Noto Sans CJK Bold, OFL): 주아체에 없는 글자(일본어 가나·한자, 중국어 한자, 몇몇 기호).
#   같은 한자라도 일본어·중국어 모양이 달라서 일본어판(JP)과 중국어판(SC) 두 벌을 따로 뽑아요.
SRC = '/home/claude/jeonrae/source'
p = SRC + '/core.gd'
s = open(p).read()
s = re.sub(r'\n\n# ---------- 글꼴 데이터.*', '', s, flags=re.S).rstrip('\n')

def code_chars(text):
    lines = [l for l in text.splitlines() if not l.lstrip().startswith('#')]
    return set(c for c in '\n'.join(lines) if ord(c) > 127)

code = s + '\n' + '\n'.join(open(f).read() for f in sorted(glob.glob(SRC + '/chapter*.gd')) + [SRC + '/home.gd', SRC + '/lang_en.gd'])
code_set = code_chars(code)
ja_set = code_chars(open(SRC + '/lang_ja.gd').read())
zh_set = code_chars(open(SRC + '/lang_zh.gd').read())
extra = set('“”♥★☆')
chars = sorted(code_set | ja_set | zh_set | extra)
text = ''.join(chr(i) for i in range(32, 127)) + ''.join(chars)
open('/tmp/fonts/subset.txt', 'w').write(text)
subprocess.check_call(['pyftsubset', '/tmp/fonts/Jua-Regular.ttf', '--text-file=/tmp/fonts/subset.txt', '--output-file=/tmp/fonts/jua-sub.ttf', '--layout-features=', '--no-hinting', '--desubroutinize'])
b = open('/tmp/fonts/jua-sub.ttf', 'rb').read()
cm = TTFont('/tmp/fonts/Jua-Regular.ttf').getBestCmap()

# 본고딕 찾기: 컴퓨터에 깔린 ttc(0=JP, 2=SC) → 없으면 npm 의 Google Fonts 묶음에서 받기
def cjk_source(lang):
    ttc = '/usr/share/fonts/opentype/noto/NotoSansCJK-Bold.ttc'
    if os.path.exists(ttc):
        return ttc, {'ja': 0, 'zh': 2}[lang]
    pkg = {'ja': 'noto-sans-jp', 'zh': 'noto-sans-sc'}[lang]
    d = '/tmp/fonts/npm_' + lang
    os.makedirs(d, exist_ok=True)
    if not glob.glob(d + '/package/**/*700Bold.ttf', recursive=True):
        tgz = subprocess.check_output(['npm', 'pack', '@expo-google-fonts/' + pkg, '--silent'], cwd=d).decode().strip().splitlines()[-1]
        subprocess.check_call(['tar', 'xzf', tgz], cwd=d)
    return glob.glob(d + '/package/**/*700Bold.ttf', recursive=True)[0], 0

def cjk_subset(lang, want):
    want = sorted(c for c in want if ord(c) not in cm)
    path, num = cjk_source(lang)
    txt = '/tmp/fonts/subset_%s.txt' % lang
    open(txt, 'w').write(' ' + ''.join(want))
    out = '/tmp/fonts/cjk-%s.otf' % lang
    subprocess.check_call(['pyftsubset', path, '--font-number=%d' % num, '--text-file=' + txt, '--output-file=' + out, '--layout-features=', '--no-hinting', '--desubroutinize', '--name-IDs=*'])
    f = TTFont(out)
    have = f.getBestCmap()
    miss = ''.join(c for c in want if ord(c) not in have)
    print(lang, len(want), 'chars, missing:', miss)
    return open(out, 'rb').read()

ja = cjk_subset('ja', code_set | ja_set | extra)
zh = cjk_subset('zh', code_set | zh_set | extra)
print('missing in Jua:', ''.join(c for c in chars if ord(c) not in cm))

def pack(x):
    return base64.b64encode(zlib.compress(x, 9)).decode()

s += '\n\n# ---------- 글꼴 데이터 (주아체·본고딕 Noto Sans CJK, 모두 SIL OFL 라이선스, 압축됨) ----------\n'
s += 'const FONT_B64 := "' + pack(b) + '"\n'
s += 'const FONT_JA_B64 := "' + pack(ja) + '"\n'
s += 'const FONT_ZH_B64 := "' + pack(zh) + '"\n'
open(p, 'w').write(s)
print(len(chars), 'chars')

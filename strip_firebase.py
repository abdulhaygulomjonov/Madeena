#!/usr/bin/env python3
"""
inject.py DAN KEYIN ishga tushadi (repo ildizidan: python3 strip_firebase.py).
Android loyihadan Firebase (push yangiliklar, Firebase AI) ni to'liq olib tashlaydi:
  - MadeenaFcm.java, FbAi.java va google-services.json o'chiriladi
  - AndroidManifest.xml dan Firebase servis va meta-data olib tashlanadi
  - gradle fayllaridan firebase / google-services qatorlari olib tashlanadi
  - Java fayllarda Firebase ga tegishli metodlar (masalan newsSet, aiAsk) o'chiriladi
Oxirida Firebase izi qolsa, xato bilan to'xtaydi va qaysi qatorlar qolganini ko'rsatadi.
"""
import os, re, sys

JD = 'android/app/src/main/java/uz/sanalar/app'
MF = 'android/app/src/main/AndroidManifest.xml'
TOK = re.compile(r'firebase|FbAi|FirebaseMessaging|FirebaseAI|google-services', re.I)


def rd(p):
    return open(p, encoding='utf8').read()


def wr(p, s):
    open(p, 'w', encoding='utf8').write(s)


def code_mask(src):
    """Har bir belgi uchun True = oddiy kod (izoh va satr ichida emas)."""
    n = len(src)
    m = [True] * n
    i = 0
    while i < n:
        c = src[i]
        two = src[i:i + 2]
        if two == '//':
            j = src.find('\n', i)
            j = n if j < 0 else j
            for k in range(i, j):
                m[k] = False
            i = j
        elif two == '/*':
            j = src.find('*/', i + 2)
            j = n if j < 0 else j + 2
            for k in range(i, j):
                m[k] = False
            i = j
        elif src[i:i + 3] == '"""':
            j = src.find('"""', i + 3)
            j = n if j < 0 else j + 3
            for k in range(i, j):
                m[k] = False
            i = j
        elif c in '"\'':
            j = i + 1
            while j < n and src[j] != c:
                j += 2 if src[j] == '\\' else 1
            j = min(n, j + 1)
            for k in range(i, j):
                m[k] = False
            i = j
        else:
            i += 1
    return m


def members(src):
    """Sinfning 1-darajali a'zolari (metod, maydon, ichki sinf) chegaralari."""
    m = code_mask(src)
    n = len(src)
    depth = 0
    out = []
    start = None
    i = 0
    while i < n:
        c = src[i]
        if m[i]:
            if c == '{':
                depth += 1
                if depth == 2 and start is None:
                    pass
            elif c == '}':
                depth -= 1
                if depth == 1 and start is not None:
                    j = i + 1
                    k = j
                    while k < n and src[k] in ' \t\r\n':
                        k += 1
                    if k < n and m[k] and src[k] == ';':
                        j = k + 1
                    out.append((start, j))
                    start = None
                    i = j
                    continue
            elif c == ';' and depth == 1 and start is not None:
                out.append((start, i + 1))
                start = None
            elif depth == 1 and start is None and not c.isspace():
                start = i
        elif depth == 1 and start is None:
            start = i
        i += 1
    return out


def strip_java(path):
    s = rd(path)
    if not TOK.search(s):
        return False
    s = re.sub(r'^import\s+[\w.]*(firebase|Firebase)[\w.*]*;\s*\n', '', s, flags=re.M)
    api = os.path.basename(path) == 'NativeApi.java'
    for a, b in reversed(members(s)):
        seg = s[a:b]
        # faqat JS ko'prigi (NativeApi) metodlari o'chiriladi; boshqa fayllarda
        # (masalan MainActivity) hech narsa o'chirilmaydi, qolgan iz oxirida xabar qilinadi
        if TOK.search(seg) and (api or '@JavascriptInterface' in seg):
            s = s[:a] + s[b:]
    wr(path, s)
    return True


def main():
    if not os.path.isdir('android'):
        print('android papkasi topilmadi (cap add android dan keyin ishga tushiring)')
        sys.exit(1)
    for f in ('MadeenaFcm.java', 'FbAi.java'):
        p = os.path.join(JD, f)
        if os.path.exists(p):
            os.remove(p)
            print('o\'chirildi:', p)
    for p in ('google-services.json', 'android/app/google-services.json'):
        if os.path.exists(p):
            os.remove(p)
            print('o\'chirildi:', p)
    if os.path.exists(MF):
        s = rd(MF)
        s = re.sub(r'\s*<service\b[^>]*"\.?(?:uz\.sanalar\.app\.)?MadeenaFcm"[^>]*?(?:/>|>.*?</service>)', '', s, flags=re.S)
        s = re.sub(r'\s*<meta-data\b[^>]*firebase[^>]*/>', '', s, flags=re.I)
        wr(MF, s)
    for g in ('android/app/build.gradle', 'android/build.gradle'):
        if os.path.exists(g):
            L = [l for l in rd(g).split('\n') if not re.search(r'firebase|google-services|com\.google\.gms', l, re.I)]
            wr(g, '\n'.join(L))
    if os.path.isdir(JD):
        for f in sorted(os.listdir(JD)):
            if f.endswith('.java') and strip_java(os.path.join(JD, f)):
                print('tozalandi:', f)
    bad = []
    for root, _, files in os.walk('android/app/src'):
        for f in files:
            if f.endswith(('.java', '.xml', '.kt')):
                p = os.path.join(root, f)
                for n, l in enumerate(rd(p).split('\n'), 1):
                    if TOK.search(l):
                        bad.append('%s:%d: %s' % (p, n, l.strip()))
    for g in ('android/app/build.gradle', 'android/build.gradle'):
        if os.path.exists(g):
            for n, l in enumerate(rd(g).split('\n'), 1):
                if TOK.search(l):
                    bad.append('%s:%d: %s' % (g, n, l.strip()))
    if bad:
        print('DIQQAT: Firebase izlari qoldi:')
        print('\n'.join(bad))
        sys.exit(1)
    print('Firebase to\'liq olib tashlandi')


main()

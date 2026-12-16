import re as _re
VOWELS = "aeiouæɑɐɒɔəɛɜɪʊʌɚɝœøɘɵɤyʏ"
def ny_accent(ph, strength):
    """Push espeak IPA toward a 1960s-70s New York (Brooklyn) accent."""
    words = ph.split(" ")
    out = []
    for w in words:
        # -ing -> -in'
        w = _re.sub(r"ɪŋ(?=[^a-zɪŋ]*$)", "ɪn", w)
        # non-rhotic: r-colored schwa -> schwa, r after a vowel (not before a vowel) dropped
        w = w.replace("ɚ", "ə").replace("ɝ", "ɜː")
        w = _re.sub(r"([ɛɪʊ])ː?ɹ(?![" + VOWELS + r"ˈˌ])", r"\1ə", w)
        w = _re.sub(r"([ɑɔoaə])(ː?)ɹ(?![" + VOWELS + r"ˈˌ])", r"\1ː", w)
        # cawfee / tawk: raised, gliding THOUGHT vowel
        w = w.replace("ɔː", "ʊə").replace("ɔ", "ʊə") if strength >= 1 else w.replace("ɔː", "oə")
        # short-a tensing (NY split): man, bad, ask
        w = _re.sub(r"æ(?=[nmdbgsfθʃv])", "ɛə", w)
        # th-stopping: dese, dem, dose (and tink for the heavy hitters)
        if strength >= 1:
            w = _re.sub(r"^(ˈ|ˌ)?ð", lambda m: (m.group(1) or "") + "d", w)
        if strength >= 2:
            w = _re.sub(r"^(ˈ|ˌ)?θ", lambda m: (m.group(1) or "") + "t", w)
        # PRICE vowel backed
        w = w.replace("aɪ", "ɑɪ")
        out.append(w)
    return " ".join(out)

TEXT_SLANG = [(r"\bgoing to\b", "gonna"), (r"\bwant to\b", "wanna"), (r"\bgot to\b", "gotta"), (r"\byou\b", "ya"), (r"\bdon't know\b", "dunno"), (r"\bkind of\b", "kinda"), (r"\bout of\b", "outta"), (r"\babout\b", "about")]
def slang(t, strength):
    if strength < 1: return t
    for a, b in TEXT_SLANG:
        if b == "ya" and strength < 2: continue
        t = _re.sub(a, b, t, flags=_re.I)
    return t

"""Paths for the screenshot renderer (same rules as config.rb)."""
import os, glob
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
GAME = os.path.abspath(os.environ.get('CON_GAME') or os.path.join(ROOT, 'game'))
GFX = os.path.join(GAME, 'Graphics')

def font():
    for pat in ('Font*/KTXPGlowRound-SemiBold.ttf', 'Graphics/Font*/KTXPGlowRound-SemiBold.ttf', '**/KTXPGlowRound-SemiBold.ttf'):
        hits = glob.glob(os.path.join(GAME, pat), recursive=True)
        if hits:
            return hits[0]
    raise SystemExit('KTXPGlowRound-SemiBold.ttf not found in the game folder (%s)' % GAME)

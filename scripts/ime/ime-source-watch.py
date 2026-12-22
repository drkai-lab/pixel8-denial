#!/usr/bin/env python3
# Sync fcitx5 IME with squeekboard globe-key language cycling.
# When org.gnome.desktop.input-sources "current" changes (globe/preferences
# key on the keyboard), switch the IME to match. ime-switch sets the same
# index itself, so this is a no-op in that direction (state already matches).
import gi, subprocess, os
gi.require_version('Gio','2.0')
from gi.repository import Gio, GLib
MAP={0:'keyboard-us',1:'mozc',2:'pinyin',3:'pinyin-tw',4:'keyboard-id'}
STATE=os.path.expanduser('~/.local/state/ime-switch/state')
settings=Gio.Settings.new('org.gnome.desktop.input-sources')
def on_changed(s,key):
    if key!='current':
        return
    idx=s.get_uint('current')
    target=MAP.get(idx)
    if not target:
        return
    try:
        cur=open(STATE).read().strip()
    except Exception:
        cur='keyboard-us'
    if cur!=target:
        subprocess.Popen([os.path.expanduser('~/.local/bin/ime-switch'),target])
settings.connect('changed',on_changed)
GLib.MainLoop().run()

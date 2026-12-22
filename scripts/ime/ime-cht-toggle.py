#!/usr/bin/env python3
# Toggle fcitx5 chttrans (Simplified<->Traditional conversion) via D-Bus
# InputContext Ctrl+Shift+F. Used by ime-switch for Traditional Pinyin.
import gi, time
gi.require_version('Gio','2.0')
from gi.repository import Gio, GLib
bus=Gio.bus_get_sync(Gio.BusType.SESSION,None)
def call(path,iface,method,params=None,reply=None):
    return bus.call_sync('org.fcitx.Fcitx5',path,iface,method,params,reply,Gio.DBusCallFlags.NONE,-1,None)
r=call('/org/freedesktop/portal/inputmethod','org.fcitx.Fcitx.InputMethod1','CreateInputContext',
       GLib.Variant('(a(ss))',([('program','ime-switch')],)),GLib.VariantType('(oay)'))
ic=r.unpack()[0]
call(ic,'org.fcitx.Fcitx.InputContext1','FocusIn')
call(ic,'org.fcitx.Fcitx.InputContext1','SetCapability',GLib.Variant('(t)',(2,)))
time.sleep(0.3)
call(ic,'org.fcitx.Fcitx.InputContext1','ProcessKeyEvent',
     GLib.Variant('(uuubu)',(0x46,0,5,False,0)),GLib.VariantType('(b)'))
time.sleep(0.5)
call(ic,'org.fcitx.Fcitx.InputContext1','FocusOut')
call(ic,'org.fcitx.Fcitx.InputContext1','DestroyIC')
print('chttrans toggled')

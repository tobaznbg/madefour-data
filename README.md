# made four Data

WoW Forever addon: the one door between the game and the outside for made four addons. They record on your computer;
Data keeps it and syncs it with the made four cloud only when you allowed the automatic sync (asked once, changeable in
Options › AddOns › made four Data or with `/m4-data`). Without it the exchange works by hand as text (export / import).
What the addons receive comes the same way.

Tests (LuaJIT, Lua 5.1 like the game): `luajit tests/codec_test.lua && luajit tests/store_test.lua && luajit tests/ui_smoke_test.lua && python3 tests/locale_check.py && python3 tests/toc_check.py`

Languages: the code writes English (`L["..."]`), `locale/<code>.lua` translates (German so far).

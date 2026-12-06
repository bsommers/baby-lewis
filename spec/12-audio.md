# 12 — Audio

## Ambience (layered, per district and per fog density)
- **Soho:** distant hooves on setts, cart wheels, a church bell (the quarter hours), muffled voices from the pub, dripping, a dog, a costermonger's call in the early evening, the creak of the pump handle.
- **Riverfront:** lapping water, hull creak, rope strain, gulls (dawn only), a distant steam paddler's thrash, a foghorn (rare), the wharf crane's block and tackle.
- **Fog** muffles and narrows: a low-pass on distant sources scales with local fog density, and reverb tails lengthen.
- **Gas lamps:** a faint hiss within 3 m.

## Music
Small chamber ensemble (cello, viola, piano, clarinet, harmonium), with a sparse solo cello theme for Clara. Investigation cues are minimal ostinatos. Chase/brawl cues bring in percussion (frame drum, low piano clusters). The music system crossfades stems by mode (explore / tension / combat / reveal).

Source: commissioned or self-composed. The factory `compose-music-sfx` skill can generate placeholders. No licensed period recordings.

## Foley
Boots on setts, timber and mud; skirt and coat rustle; paper and ledger handling; type cases (metal sorts); punches, cloth grabs, bottle breaks, splashes.

## Voice
Slice: placeholder VO from `dialog.export` scripts. Ship target: cast actors with London accents across classes. Lip-sync per `05`. Subtitles are always available.

## Tech
Godot audio buses: Master → {Music, Ambience, SFX, Voice}. `AudioStreamPlayer3D` with an attenuation and fog low-pass. Use the reverb zones (Area3D) for courts, pub, warehouse and open river.

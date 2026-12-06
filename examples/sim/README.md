# Rokid Glasses Simulator

Open http://localhost:8788/sim/ while the example server runs (loopback only).

- Add a lens screen: put `screens/<name>.html` (480x352, black background, green `#40ff5e`) and list it in `SCREENS` in `index.html`.
- A screen may define `window.SIM_FLAGS = { name: { label, photo?, world?, demo?, lens?, caption? } }` and `window.onSim(event)`.
  Events: `{type:'state',text}`, `{type:'caption',text}`, `{type:'photo',gauge?,failed?}`, `{type:'flag',name}`.
- Open Controls to pick a gauge or play a scene. The panel starts closed.
- Jump to a feature: click a flag, press its number key, or open `/sim/#flag=<name>`.
- Enter = temple tap (take photo). The dotted box is the centre crop the server sends to the AI.

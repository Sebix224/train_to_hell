/* Cykl pięciu stacji. Kolejność jest stała, zmienia się tylko podróż. */
TTH.Stations = [
  { pos: 1, world: 'mosiadz', name: 'Zaułek Mosiężny', kind: 'safe', table: 'mosiadz', desc: 'Świat pary. Ludzie wsiadają do pracy i naprawdę w to wierzą.' },
  { pos: 2, world: 'czern1', name: 'Bezimienna', kind: 'black', table: 'czern', desc: 'Czarny przystanek. Licz pasażerów.' },
  { pos: 3, world: 'szklo', name: 'Szklane Ogrody', kind: 'safe', table: 'szklo', desc: 'Świat szkła. Wracają tu do domów, których nikt inny nie widzi.' },
  { pos: 4, world: 'czern2', name: 'Odwrotna', kind: 'black', table: 'czern', desc: 'Czarny przystanek. Patrz na twarze.' },
  { pos: 5, world: 'kosci', name: 'Stacja Kości', kind: 'demon', table: null, desc: 'Tu czeka demon.' },
];

TTH.stationAt = function (n) {
  return TTH.Stations[(((n - 1) % 5) + 5) % 5];
};

<?php
// ---------- 4.9 : charte « Signal » — nouvelle couleur d'accent par défaut (uniquement si l'ancienne valeur par défaut n'a pas été personnalisée) ----------
return [
    "UPDATE settings SET v = '#5B3DF5' WHERE k = 'primary_color' AND LOWER(v) IN ('#0071e3', '#0032fa', '')",
];

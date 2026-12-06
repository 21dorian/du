<?php
// ---------- 4.13 : charte Foulo « Bracelet » — nouvelle couleur d'accent et nouveau nom par défaut (seulement si les anciennes valeurs par défaut n'ont pas été personnalisées) ----------
return [
    "UPDATE settings SET v = '#E0156F' WHERE k = 'primary_color' AND LOWER(v) IN ('#5b3df5', '#0071e3', '#0032fa', '')",
    "UPDATE settings SET v = 'Foulo' WHERE k = 'platform_name' AND v = 'Entrevo'",
];

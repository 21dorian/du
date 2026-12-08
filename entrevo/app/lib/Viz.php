<?php
declare(strict_types=1);

/**
 * Petits éléments de visualisation rendus côté serveur (sans JS) : mini-courbe, anneau de remplissage, variation.
 * Couleurs : série = bleu #E0156F (contraste ≥ 3:1 sur fond clair), atténué = gris neutre.
 */
final class Viz
{
    public const SERIES = '#E0156F';
    public const MUTED = '#7d8699';

    /** Mini-courbe (12+ points) : la courbe en gris, le dernier point en accent. */
    public static function sparkline(array $values, int $w = 120, int $h = 32): string
    {
        $values = array_values(array_map('floatval', $values));
        $n = count($values);
        if ($n < 2) return '';
        $max = max($values) ?: 1;
        $pts = [];
        foreach ($values as $i => $v) $pts[] = round($i / ($n - 1) * ($w - 6) + 3, 1) . ',' . round($h - 4 - ($v / $max) * ($h - 8), 1);
        $last = explode(',', end($pts));
        return '<svg class="spark" viewBox="0 0 ' . $w . ' ' . $h . '" width="' . $w . '" height="' . $h . '" aria-hidden="true">'
            . '<polyline points="' . implode(' ', $pts) . '" fill="none" stroke="' . self::MUTED . '" stroke-width="2" stroke-linejoin="round" stroke-linecap="round"/>'
            . '<circle cx="' . $last[0] . '" cy="' . $last[1] . '" r="4" fill="' . self::SERIES . '" stroke="#fff" stroke-width="2"/></svg>';
    }

    /** Anneau de remplissage (jauge). La piste est un ton plus clair de la même teinte. */
    public static function ring(?float $pct, string $center = '', int $size = 84): string
    {
        $r = ($size - 12) / 2; $c = 2 * M_PI * $r; $p = $pct === null ? 0 : max(0, min(100, $pct));
        $color = $p >= 95 ? '#d92d3a' : self::SERIES;
        return '<svg class="ring" viewBox="0 0 ' . $size . ' ' . $size . '" width="' . $size . '" height="' . $size . '" role="img" aria-label="' . e($center ?: round($p) . ' %') . '">'
            . '<circle cx="' . $size / 2 . '" cy="' . $size / 2 . '" r="' . $r . '" fill="none" stroke="#F0E9F1" stroke-width="8" class="ring-track"/>'
            . '<circle cx="' . $size / 2 . '" cy="' . $size / 2 . '" r="' . $r . '" fill="none" stroke="' . $color . '" stroke-width="8" stroke-linecap="round" class="ring-arc" stroke-dasharray="' . round($c * $p / 100, 2) . ' ' . round($c, 2) . '" transform="rotate(-90 ' . $size / 2 . ' ' . $size / 2 . ')"/>'
            . '<text x="50%" y="50%" text-anchor="middle" dominant-baseline="central" font-family="Archivo,sans-serif" font-stretch="68%" font-weight="800" font-size="' . round($size / 5) . '" fill="#1B1033" class="ring-txt">' . e($center ?: ($pct === null ? '∞' : round($p) . '%')) . '</text></svg>';
    }

    /** Couleurs des anneaux concentriques sur fond nuit (ordre fixe, validé daltonisme et contraste). */
    public const RINGS_DARK = ['#FF5C9E', '#14A877', '#B37E1F', '#D6589B'];

    /**
     * Anneaux concentriques (un par élément, du plus grand au plus petit) sur fond nuit.
     * $items : [['pct' => 0..100, 'label' => 'Pass 3 jours · 158 / 1500'], ...] (4 max ; la couleur suit la position).
     */
    public static function rings(array $items, string $big, string $small, int $size = 220): string
    {
        $items = array_slice(array_values($items), 0, 4); $n = count($items); $mid = $size / 2;
        $sw = $n > 3 ? 12 : 14; $gap = $n > 3 ? 6 : 7;
        $aria = implode(', ', array_map(fn($i) => $i['label'], $items));
        $out = '<svg class="rings" viewBox="0 0 ' . $size . ' ' . $size . '" width="' . $size . '" height="' . $size . '" role="img" aria-label="' . e($big . ' ' . $small . ($aria ? ' : ' . $aria : '')) . '">';
        foreach ($items as $k => $it) {
            $r = $mid - $sw / 2 - 2 - $k * ($sw + $gap); if ($r < 20) break;
            $c = 2 * M_PI * $r; $p = max(0, min(100, (float)$it['pct'])); $len = $p > 0 ? max($sw * 0.6, $c * $p / 100) : 0;
            $out .= '<circle cx="' . $mid . '" cy="' . $mid . '" r="' . round($r, 2) . '" fill="none" stroke="#3A2363" stroke-width="' . $sw . '"/>';
            if ($len > 0) $out .= '<circle cx="' . $mid . '" cy="' . $mid . '" r="' . round($r, 2) . '" fill="none" stroke="' . self::RINGS_DARK[$k] . '" stroke-width="' . $sw . '" stroke-linecap="round" stroke-dasharray="' . round(min($len, $c), 2) . ' ' . round($c, 2) . '" transform="rotate(-90 ' . $mid . ' ' . $mid . ')"><title>' . e($it['label']) . '</title></circle>';
        }
        $fs = $n > 3 ? round($size / 8) : round($size / 6.5);
        $out .= '<text x="50%" y="' . round($mid - $fs * 0.15) . '" text-anchor="middle" font-family="Archivo,sans-serif" font-stretch="68%" font-weight="800" font-size="' . $fs . '" fill="#fff">' . e($big) . '</text>'
            . '<text x="50%" y="' . round($mid + $fs * 0.75) . '" text-anchor="middle" font-family="Archivo,sans-serif" font-size="' . max(11, round($size / 17)) . '" fill="#F5B3CF">' . e($small) . '</text></svg>';
        return $out;
    }

    /** Variation signée vs la période précédente (vert si c'est mieux, rouge si c'est moins bien), avec flèche (pas la couleur seule). */
    public static function delta(float $cur, float $prev, string $period = 'vs période préc.', bool $upIsGood = true): string
    {
        if ($prev == 0.0) return $cur > 0 ? '<span class="delta up">▲ nouveau</span> <small>' . e($period) . '</small>' : '<small class="muted">— ' . e($period) . '</small>';
        $d = ($cur - $prev) / abs($prev) * 100;
        $good = $upIsGood ? $d >= 0 : $d <= 0;
        return '<span class="delta ' . ($good ? 'up' : 'down') . '">' . ($d >= 0 ? '▲ +' : '▼ ') . e(number_format($d, abs($d) < 10 ? 1 : 0, ',', ' ')) . ' %</span> <small>' . e($period) . '</small>';
    }

    /** Données d'un graphique pour charts.js (+ tableau accessible). */
    public static function chart(string $type, array $data, string $title, string $format = 'money', int $height = 240): string
    {
        $json = e(json_encode(['type' => $type, 'format' => $format] + $data, JSON_UNESCAPED_UNICODE));
        $rows = '';
        foreach ($data['labels'] ?? [] as $i => $l) {
            $rows .= '<tr><td>' . e($l) . '</td>';
            foreach ($data['series'] as $s) $rows .= '<td class="num">' . e($format === 'money' ? money((int)($s['values'][$i] ?? 0)) : (string)($s['values'][$i] ?? 0)) . '</td>';
            $rows .= '</tr>';
        }
        $head = '<th>' . e($data['xlabel'] ?? '') . '</th>' . implode('', array_map(fn($s) => '<th class="num">' . e($s['name']) . '</th>', $data['series']));
        return '<div class="viz" data-chart="' . $json . '" style="height:' . $height . 'px" role="img" aria-label="' . e($title) . '"></div>'
            . '<details class="viz-table"><summary>Voir les données</summary><div class="table-wrap"><table class="table"><thead><tr>' . $head . '</tr></thead><tbody>' . $rows . '</tbody></table></div></details>';
    }
}
